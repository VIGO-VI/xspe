;;;; fpp.lisp - IA-64 parallel floating point: pairs of singles in an FR's significand, and the instructions that move them (fpack, fmix, fsxt, fswap, fpmerge).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; A parallel FP operand is a pair of IEEE singles in the significand of
;;;; an FR: the high one in bits 63-32, the low one in 31-0, whatever the
;;;; exponent and sign ([ITANIUM] Vol. 1, 5.1.3; Vol. 3, fp_reg_read_hi and
;;;; _lo). A result is the pair with exponent 0x1003E and sign 0 (Vol. 3,
;;;; each instruction's Operation). FR1 as an operand is the register
;;;; format's 1.0: its halves are -0.0 and +0.0 (Vol. 3, fpma).
;;;;
;;;; Each half is computed as the scalar instruction (fp.lisp) computes its
;;;; operand, in core's :f32 (src/core/float.lisp): IEEE single precision
;;;; and range whatever the status field's pc and wre (Vol. 1, Table 5-6,
;;;; "A pair of IEEE real singles"), rounded by its rc. A NaN operand gives
;;;; itself quieted (bit 22), in the scalar's order; an invalid operation
;;;; the single QNaN Indefinite 0xFFC00000. The flags of the two halves are
;;;; ORed into the status field (fp_update_fpsr), and an enabled one is a
;;;; fault before the target is written (v d z) or a trap after (o u i). A
;;;; NaTVal source gives NaTVal. Flush to zero is refused, as in fp.lisp.
;;;;
;;;; fprcpa and fprsqrta clear p2 instead of a Software Assist fault where
;;;; Newton-Raphson iterations may fail (Vol. 3, limits_check), and still
;;;; give the approximation. The manual does not give those limits: the
;;;; ones here are the usual conditions for single precision, and agree with
;;;; qemu-ia64 and nephrite-ia64 at the cases tests/isa/ia64/qemu/fpplim.s
;;;; runs *(unverified)*.

(in-package :isa.ia64)

(defconstant +sp-indefinite+ #xFFC00000 "the single QNaN Indefinite")

(defmacro fr-hi (x) `(bit-field ,x 32 32))
(defmacro fr-lo (x) `(bit-field ,x 0 32))
;; the pair HI LO as an FR: exponent 0x1003E, sign 0
(defmacro fr-pair (hi lo) `(fr-int (logior (ash ,hi 32) ,lo)))

(defun ia64-sp-nan-p (x)
  (declare (type (unsigned-byte 32) x))
  (and (= (bit-field x 23 8) 255) (/= (bit-field x 0 23) 0)))
(defun ia64-sp-snan-p (x)
  (declare (type (unsigned-byte 32) x))
  (and (ia64-sp-nan-p x) (= (bit-at x 22) 0)))
(defun ia64-sp-denormal-p (x)
  "the D flag's operand: a single denormal"
  (declare (type (unsigned-byte 32) x))
  (and (= (bit-field x 23 8) 0) (/= (bit-field x 0 23) 0)))
(defun ia64-sp-exp (x)
  "the unbiased exponent of the finite non-zero single X, normalized (a denormal below -126)"
  (declare (type (unsigned-byte 32) x))
  (let ((e (bit-field x 23 8)))
    (if (= e 0) (- -126 (- 23 (- (integer-length (bit-field x 0 23)) 1))) (- e 127))))

;; the NaN that a half gives, of the operands A B C in priority order (0 for
;; an absent one): the first NaN quieted, else 0 (not a NaN: no single NaN is 0)
(defmacro sp-nan-of (&rest xs)
  (if xs
      `(if (ia64-sp-nan-p ,(car xs)) (logior ,(car xs) #x400000) (sp-nan-of ,@(cdr xs)))
      0))
(defmacro sp-snan-flag (&rest xs) `(if (or ,@(mapcar (lambda (x) `(ia64-sp-snan-p ,x)) xs)) 1 0))
(defmacro sp-d-flag (&rest xs) `(if (or ,@(mapcar (lambda (x) `(ia64-sp-denormal-p ,x)) xs)) 1 0))

;; the end of a parallel instruction: the halves' flags into status field N,
;; then the result R (an FR value)
(defmacro fpp-finish (n flags d r)
  `(let ((k (ia64-fp-flags cpu ,n ,flags ,d)))
     (when (= k 1) (raise :float :access :fault))
     (set-fr f1 ,r)
     (when (= k 2) (raise :float :access :trap))))

;;; ---- fpma, fpms, fpnma (F1) -----------------------------------------------------
;;;
;;; As fma (fp.lisp) per half: f3 x f4 + f2, - f2, or -(f3 x f4) + f2;
;;; with f2 = f0 only the product (fpmpy, fpnmpy). NaN priority f4, f2, f3.

(defun ia64-fpma-half (x y z rm kind nof2)
  "the half of fpma (KIND 0), fpms (1) or fpnma (2) of f3's X, f4's Y and f2's Z, NOF2 1 for f2 = f0; ->
   the single, the core flags, the D flag"
  (declare (type (unsigned-byte 32) x y z) (type (unsigned-byte 3) rm) (type (unsigned-byte 2) kind)
           (type bit nof2))
  (let ((nan (sp-nan-of y z x)) (d (sp-d-flag x y z)))
    (if (/= nan 0)
        (values nan (sp-snan-flag x y z) d)
        (let* ((a (if (= kind 2) (logxor x #x80000000) x))
               (c (if (= kind 1) (logxor z #x80000000) z))
               (r (if (= nof2 1) (fmul :f32 rm a y) (ffma :f32 rm a y c)))
               (fl (if (= nof2 1) (fflags fmul :f32 rm a y) (fflags ffma :f32 rm a y c))))
          (values (if (ia64-sp-nan-p r) +sp-indefinite+ r) fl d)))))

(defmacro fpma-body (c m)
  (let ((n (sf-of c)) (kind (ecase m (:fpma 0) (:fpms 1) (:fpnma 2))))
    `(progn
       (check-fr-target f1)
       (let ((a (fr f3)) (b (fr f4)) (z (fr f2)))
         (if (or (= a +natval+) (= b +natval+) (= z +natval+))
             (set-fr f1 +natval+)
             (let* ((sfv (sfield ,n)) (rm (sf-rm sfv)) (nof2 (if (= f2 0) 1 0)))
               (fp-ftz-check sfv)
               (multiple-value-bind (rh fh dh) (ia64-fpma-half (fr-hi a) (fr-hi b) (fr-hi z) rm ,kind nof2)
                 (multiple-value-bind (rl fl dl) (ia64-fpma-half (fr-lo a) (fr-lo b) (fr-lo z) rm ,kind nof2)
                   (fpp-finish ,n (logior fh fl) (logior dh dl) (fr-pair rh rl))))))))))
(defia64 ("fpma" "fpms" "fpnma") (:f1 :f3 :f4 :f2) (fpma-body %c %m))

;;; ---- fpcmp (F8) --------------------------------------------------------------------
;;;
;;; Each half's relation as a mask of 32 ones or zeros. lt, le, nlt and nle
;;; signal V for any NaN, eq, neq, unord and ord for a signaling one (Vol.
;;; 3, Table 2-30).

(defmacro fpcmp-rel (c x y)
  (cond ((has-c c :eq) `(feq :f32 ,x ,y))
        ((has-c c :lt) `(flt :f32 ,x ,y))
        ((has-c c :le) `(fle :f32 ,x ,y))
        ((has-c c :unord) `(funord :f32 ,x ,y))
        ((has-c c :neq) `(- 1 (feq :f32 ,x ,y)))
        ((has-c c :nlt) `(- 1 (flt :f32 ,x ,y)))
        ((has-c c :nle) `(- 1 (fle :f32 ,x ,y)))
        (t `(- 1 (funord :f32 ,x ,y)))))
(defmacro fpcmp-v (c x y)
  (if (or (has-c c :lt) (has-c c :le) (has-c c :nlt) (has-c c :nle))
      `(if (or (ia64-sp-nan-p ,x) (ia64-sp-nan-p ,y)) 1 0)
      `(sp-snan-flag ,x ,y)))

(defmacro fpcmp-body (c)
  (let ((n (sf-of c)))
    `(progn
       (check-fr-target f1)
       (let ((a (fr f2)) (b (fr f3)))
         (if (or (= a +natval+) (= b +natval+))
             (set-fr f1 +natval+)
             (let ((xh (fr-hi a)) (yh (fr-hi b)) (xl (fr-lo a)) (yl (fr-lo b)))
               (fpp-finish ,n (logior (fpcmp-v ,c xh yh) (fpcmp-v ,c xl yl)) (sp-d-flag xh yh xl yl)
                           (fr-pair (if (= (fpcmp-rel ,c xh yh) 1) #xFFFFFFFF 0)
                                    (if (= (fpcmp-rel ,c xl yl) 1) #xFFFFFFFF 0)))))))))
(defia64 ("fpcmp") (:f1 :f2 :f3) (fpcmp-body %c))

;;; ---- fpmin, fpmax, fpamin, fpamax (F8) ----------------------------------------------
;;;
;;; fpmin: f2's half when it is less than f3's, else f3's; fpmax: f2's when
;;; f3's is less; fpamin and fpamax compare the magnitudes. A NaN makes the
;;; compare false (f3's half) and signals V as fpcmp.lt.

(defmacro fpminmax-half (m x y)
  (let ((ax (if (member m '(:fpamin :fpamax)) `(logand ,x #x7FFFFFFF) x))
        (ay (if (member m '(:fpamin :fpamax)) `(logand ,y #x7FFFFFFF) y)))
    `(if (= ,(if (member m '(:fpmin :fpamin)) `(flt :f32 ,ax ,ay) `(flt :f32 ,ay ,ax)) 1) ,x ,y)))

(defmacro fpminmax-body (c m)
  (let ((n (sf-of c)))
    `(progn
       (check-fr-target f1)
       (let ((a (fr f2)) (b (fr f3)))
         (if (or (= a +natval+) (= b +natval+))
             (set-fr f1 +natval+)
             (let ((xh (fr-hi a)) (yh (fr-hi b)) (xl (fr-lo a)) (yl (fr-lo b)))
               (fpp-finish ,n (if (or (ia64-sp-nan-p xh) (ia64-sp-nan-p yh) (ia64-sp-nan-p xl) (ia64-sp-nan-p yl)) 1 0)
                           (sp-d-flag xh yh xl yl)
                           (fr-pair (fpminmax-half ,m xh yh) (fpminmax-half ,m xl yl)))))))))
(defia64 ("fpmin" "fpmax" "fpamin" "fpamax") (:f1 :f2 :f3) (fpminmax-body %c %m))

;;; ---- fpcvt (F10) --------------------------------------------------------------------
;;;
;;; Each half rounded to a 32-bit integer (signed or unsigned, by rc or
;;; toward 0); a NaN or a value out of range signals V and gives the 32-bit
;;; integer indefinite 0x80000000 (Vol. 3, fpcvt.fx).

(defmacro fpcvt-half (u x rm)
  (let ((lo (if u 0 (- (ash 1 31)))) (hi (if u (1- (ash 1 32)) (1- (ash 1 31)))))
    `(if (ia64-sp-nan-p ,x)
         (values #x80000000 1)
         (let ((fl (fflags fcvt-to-int :f32 ,rm ,x ,lo ,hi)))
           (if (/= (logand fl 1) 0)
               (values #x80000000 1)
               (values (wrap 32 (fcvt-to-int :f32 ,rm ,x ,lo ,hi)) (logand fl #x10)))))))

(defmacro fpcvt-body (c)
  (let ((n (sf-of c)) (u (has-c c :fxu)))
    `(progn
       (check-fr-target f1)
       (let ((a (fr f2)))
         (if (= a +natval+)
             (set-fr f1 +natval+)
             (let* ((sfv (sfield ,n)) (rm ,(if (has-c c :trunc) 2 `(sf-rm sfv))))
               (fp-ftz-check sfv)
               (multiple-value-bind (rh fh) (fpcvt-half ,u (fr-hi a) rm)
                 (multiple-value-bind (rl fl) (fpcvt-half ,u (fr-lo a) rm)
                   (fpp-finish ,n (logior fh fl) (sp-d-flag (fr-hi a) (fr-lo a)) (fr-pair rh rl))))))))))
(defia64 ("fpcvt") (:f1 :f2) (fpcvt-body %c))

;;; ---- fprcpa, fprsqrta (F6, F7) -------------------------------------------------------
;;;
;;; Each half as frcpa and frsqrta (fp.lisp), the approximation from the
;;; same tables, the result a single; p2 the AND of the halves'. A qp of 0
;;; clears p2 (Vol. 3, fprcpa: "If PR qp is 0, PR p2 is cleared").

(defun ia64-sp-fr (x)
  "the finite non-zero single X normalized: its sign, its register exponent, its significand (bit 63 set)"
  (declare (type (unsigned-byte 32) x))
  (ia64-normalize (ia64-fr-from-single x)))
(defun ia64-sp-of-fr (sg e s)
  "the register value of sign SG, exponent E and significand S as a single: exact for an approximation in the
   single range (11 bits); below it a denormal, above it an infinity, as the references give *(unverified)*"
  (declare (type bit sg) (type (signed-byte 20) e) (type (unsigned-byte 64) s))
  (fround-parts :f32 0 sg (- e #xFFFF 63) s))

(defun ia64-fprcpa-half (x y)
  "the half of fprcpa of f2's X and f3's Y: the single, p2's half, the core flags, the D flag"
  (declare (type (unsigned-byte 32) x y))
  (let ((nan (sp-nan-of y x)) (d (sp-d-flag x y))
        (sg (logxor (bit-at x 31) (bit-at y 31)))
        (xz (fzero-p :f32 x)) (yz (fzero-p :f32 y)) (xi (finf-p :f32 x)) (yi (finf-p :f32 y)))
    (cond ((/= nan 0) (values nan 0 (sp-snan-flag x y) d))
          ((or (and xi yi) (and xz yz)) (values +sp-indefinite+ 0 1 d))
          ((and yz (not xi)) (values (logior (ash sg 31) #x7F800000) 0 2 d))
          (xi (values (logior (ash sg 31) #x7F800000) 0 0 d))
          ((or yi xz) (values (ash sg 31) 0 0 d))
          (t
           ;; the approximation; p2 0 past the limits: f3's (its reciprocal out of
           ;; the normal range), f2's or the quotient's *(unverified)*
           (let ((ey (ia64-sp-exp y)) (ex (ia64-sp-exp x)))
             (multiple-value-bind (s e m) (ia64-sp-fr y)
               (values (ia64-sp-of-fr s (- #x1FFFF 2 e)
                                      (logior (ash 1 63) (ash (aref *ia64-recip-table* (bit-field m 55 8)) 53)))
                       (if (or (<= ey -127) (>= ey 125) (>= (- ex ey) 127) (<= (- ex ey) -125) (<= ex -104)) 0 1)
                       0 d)))))))

(defmacro fprcpa-body (c)
  (let ((n (sf-of c)))
    `(if (= (pred qp) 0)
         (set-pred p2 0)
         (progn
           (check-fr-target f1)
           (let ((a (fr f2)) (b (fr f3)))
             (if (or (= a +natval+) (= b +natval+))
                 (progn (set-fr f1 +natval+) (set-pred p2 0))
                 (multiple-value-bind (rh ph fh dh) (ia64-fprcpa-half (fr-hi a) (fr-hi b))
                   (multiple-value-bind (rl pl fl dl) (ia64-fprcpa-half (fr-lo a) (fr-lo b))
                     (when (= (ia64-fp-flags cpu ,n (logior fh fl) (logior dh dl)) 1)
                       (raise :float :access :fault))
                     (set-fr f1 (fr-pair rh rl))
                     (set-pred p2 (logand ph pl))))))))))
(defia64 ("fprcpa") (:f1 :p2 :f2 :f3) (:qp :self) (fprcpa-body %c))

(defun ia64-fprsqrta-half (y)
  "the half of fprsqrta of f3's Y: the single, p2's half, the core flags, the D flag"
  (declare (type (unsigned-byte 32) y))
  (let ((nan (sp-nan-of y)) (d (sp-d-flag y)))
    (cond ((/= nan 0) (values nan 0 (sp-snan-flag y) d))
          ((fzero-p :f32 y) (values (logior (logand y #x80000000) #x7F800000) 0 0 d))
          ((= (bit-at y 31) 1) (values +sp-indefinite+ 0 1 d))
          ((finf-p :f32 y) (values 0 0 0 d))
          (t
           (multiple-value-bind (s e m) (ia64-sp-fr y)
             (declare (ignore s))
             (values (ia64-sp-of-fr 0 (- #xFFFE (ash (- e #xFFFF) -1))
                                    (logior (ash 1 63)
                                            (ash (aref *ia64-recip-sqrt-table*
                                                       (logior (ash (logand e 1) 7) (bit-field m 56 7)))
                                                 53)))
                     (if (<= (ia64-sp-exp y) -104) 0 1)
                     0 d))))))

(defmacro fprsqrta-body (c)
  (let ((n (sf-of c)))
    `(if (= (pred qp) 0)
         (set-pred p2 0)
         (progn
           (check-fr-target f1)
           (let ((b (fr f3)))
             (if (= b +natval+)
                 (progn (set-fr f1 +natval+) (set-pred p2 0))
                 (multiple-value-bind (rh ph fh dh) (ia64-fprsqrta-half (fr-hi b))
                   (multiple-value-bind (rl pl fl dl) (ia64-fprsqrta-half (fr-lo b))
                     (when (= (ia64-fp-flags cpu ,n (logior fh fl) (logior dh dl)) 1)
                       (raise :float :access :fault))
                     (set-fr f1 (fr-pair rh rl))
                     (set-pred p2 (logand ph pl))))))))))
(defia64 ("fprsqrta") (:f1 :p2 :f3) (:qp :self) (fprsqrta-body %c))

;;; ---- the moves (F9): fpmerge, fpack, fmix, fsxt, fswap -----------------------------
;;;
;;; Bits of the significands, no flags (Vol. 3, each instruction's
;;; Operation); fpack converts each FR to a single as stfs stores it
;;; (fp_single).

(defmacro fpp-move (value)
  `(progn
     (check-fr-target f1)
     (if (or (= (fr f2) +natval+) (= (fr f3) +natval+))
         (set-fr f1 +natval+)
         (let ((a (fr-sig (fr f2))) (b (fr-sig (fr f3))))
           (set-fr f1 (fr-int ,value))))))

;; fpmerge.ns, .s, .se: the signs (and exponents) of f2's halves, the rest of f3's
(defia64 ("fpmerge") (:f1 :f2 :f3)
  (fpp-move (c-case %c
              (:ns (logxor (logior (logand a #x8000000080000000) (logand b #x7FFFFFFF7FFFFFFF)) #x8000000080000000))
              (:se (logior (logand a #xFF800000FF800000) (logand b #x007FFFFF007FFFFF)))
              (t (logior (logand a #x8000000080000000) (logand b #x7FFFFFFF7FFFFFFF))))))
(defia64 ("fpack") (:f1 :f2 :f3)
  (fpp-move (logior (ash (ia64-fr-to-single (fr f2)) 32) (ia64-fr-to-single (fr f3)))))
;; fmix.l, .r, .lr: the left (hi) or right (lo) halves of f2 and f3
(defia64 ("fmix") (:f1 :f2 :f3)
  (fpp-move (c-case %c
              (:lr (logior (logand a #xFFFFFFFF00000000) (logand b #xFFFFFFFF)))
              (:l (logior (logand a #xFFFFFFFF00000000) (ash b -32)))
              (t (logior (ash (logand a #xFFFFFFFF) 32) (logand b #xFFFFFFFF))))))
;; fsxt.l, .r: f2's left (right) sign extended to 32 bits, f3's left (right)
(defia64 ("fsxt") (:f1 :f2 :f3)
  (fpp-move (c-case %c
              (:l (logior (if (= (bit-at a 63) 1) #xFFFFFFFF00000000 0) (ash b -32)))
              (t (logior (if (= (bit-at a 31) 1) #xFFFFFFFF00000000 0) (logand b #xFFFFFFFF))))))
;; fswap, .nl, .nr: f3's right as the left, f2's left as the right; .nl and .nr negate that half
(defia64 ("fswap") (:f1 :f2 :f3)
  (fpp-move (logxor (logior (ash (logand b #xFFFFFFFF) 32) (ash a -32))
                    (c-case %c (:nl #x8000000000000000) (:nr #x80000000) (t 0)))))
