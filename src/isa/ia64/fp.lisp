;;;; fp.lisp - IA-64 floating point: the 82-bit register format, the FPSR, the fma family, compares and classes, frcpa and frsqrta, conversions, the FR loads and stores, getf and setf.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The register format ([ITANIUM] Vol. 1, 5.1.2-5.1.3, Table 5-2): a sign
;;;; (bit 81), a 17-bit exponent (80-64, bias 65535) and a 64-bit
;;;; significand with an explicit integer bit (63). Exponent 0x1FFFF is the
;;;; infinities (integer bit 1, fraction 0) and the NaNs (integer bit 1,
;;;; fraction not 0; quiet with bit 62); with the integer bit 0 it is
;;;; unsupported. Exponent 0 with a significand not 0 is the double-extended
;;;; denormals and pseudo-denormals: the value 2^-16382 x i.f, the same as
;;;; exponent 0xC001. NaTVal (+natval+) is sign 0, exponent 0x1FFFE,
;;;; significand 0. An integer (fcvt.fx, setf.sig, xma) is the significand
;;;; with exponent 0x1003E and sign 0.
;;;;
;;;; The arithmetic is core's IEEE primitives (src/core/float.lisp) on the
;;;; formats :ext82 ... (the register layout, IEEE's rules for exponent 0,
;;;; the rounding precision and exponent range of Vol. 1, Table 5-6: the
;;;; completer .s or .d, or the status field's pc, and its wre). An operand
;;;; of exponent 0 enters as exponent 0xC001, the same value; core's result
;;;; is normalized, and IA64-FR-CLAMP gives it the register format's
;;;; encoding: a result below the range's least normal exponent (0xFF81
;;;; single, 0xFC01 double, 0xC001 double-extended, 0x0001 register range)
;;;; is held at that exponent with its significand shifted right, and a
;;;; double-extended denormal takes exponent 0 (Vol. 1, 5.2.3). A NaN
;;;; operand gives itself, quieted, in the order f4, f2, f3 (Vol. 1, 5.4.6);
;;;; an invalid operation gives the QNaN Indefinite (sign 1, exponent
;;;; 0x1FFFF, significand 0xC000000000000000).
;;;;
;;;; The FPSR (Vol. 1, 5.2.2, Figure 5-5): the trap disables in bits 5-0
;;;; (v d z o u i), the status fields sf0-sf3 of 13 bits from bit 6: ftz 0,
;;;; wre 1, pc 3-2, rc 5-4, td 6, the flags v d z o u i in 12-7. A flag is
;;;; set in the field the completer .s0-.s3 names. An enabled exception
;;;; (its trap bit 0 and the field's td 0) is a Floating-point Exception
;;;; fault (v d z) or trap (o u i). Flush to zero (ftz 1) is refused. The
;;;; Software Assist cases of frcpa and frsqrta (operands at the ends of the
;;;; range, which hardware leaves to a system handler) are computed as
;;;; ordinary operands. The parallel instructions (pairs of singles) are
;;;; fpp.lisp's.
;;;;
;;;; Underflow is detected after rounding *(unverified)*.

(in-package :isa.ia64)

(defconstant +fr-indefinite+ (logior (ash 1 81) (ash #x1FFFF 64) #xC000000000000000))
(defconstant +fr-int-exp+ #x1003E)
(defconstant +fr-none+ (ash 1 82) "no special result: the arithmetic is to be done")

(defmacro fr-sign (x) `(bit-at ,x 81))
(defmacro fr-exp (x) `(bit-field ,x 64 17))
(defmacro fr-sig (x) `(bit-field ,x 0 64))
(defmacro fr-pack (sign exp sig) `(logior (ash ,sign 81) (ash ,exp 64) ,sig))
(defmacro fr-int (v) "the integer V (64 bits) in the register format" `(fr-pack 0 +fr-int-exp+ (wrap 64 ,v)))

(defun ia64-fr-nan-p (x)
  (declare (type (unsigned-byte 82) x))
  (and (= (fr-exp x) #x1FFFF) (= (bit-at x 63) 1) (/= (bit-field x 0 63) 0)))
(defun ia64-fr-unsupported-p (x)
  (declare (type (unsigned-byte 82) x))
  (and (= (fr-exp x) #x1FFFF) (= (bit-at x 63) 0)))
(defun ia64-fr-in (x)
  "X as an operand of the :ext82 formats: exponent 0 as 0xC001"
  (declare (type (unsigned-byte 82) x))
  (if (and (= (fr-exp x) 0) (/= (fr-sig x) 0))
      (fr-pack (fr-sign x) #xC001 (fr-sig x))
      x))
(defun ia64-fr-denormal-p (x)
  "a denormal or unnormal operand (the D flag): the integer bit 0, the significand not 0, not NaTVal"
  (declare (type (unsigned-byte 82) x))
  (and (/= (fr-exp x) #x1FFFF) (/= x +natval+) (/= (fr-sig x) 0)
       (or (= (fr-exp x) 0) (= (bit-at x 63) 0))))

(defun ia64-fr-clamp (r emin)
  "core's result R in the register encoding of a range whose least normal exponent is EMIN"
  (declare (type (unsigned-byte 82) r) (type (unsigned-byte 17) emin))
  (let ((e (fr-exp r)) (s (fr-sig r)))
    (if (or (= s 0) (= e #x1FFFF))
        (if (= s 0) (fr-pack (fr-sign r) 0 0) r)
        (let ((e1 (if (= e 0) 1 e)))
          (if (< e1 emin)
              (let ((s1 (ash s (- e1 emin))))
                (fr-pack (fr-sign r) (if (and (= emin #xC001) (= (bit-at s1 63) 0)) 0 emin) s1))
              (fr-pack (fr-sign r) (if (and (= emin #xC001) (= e1 #xC001) (= (bit-at s 63) 0)) 0 e1) s))))))

(defun ia64-fr-quiet (x)
  "the NaN X quieted"
  (declare (type (unsigned-byte 82) x))
  (logior x (ash 1 62)))

(defun ia64-fp-special (a b c)
  "the result of NaN or unsupported operands A B C (in priority order; 0 for an absent one): the first NaN
   quieted, the QNaN Indefinite for an unsupported one, else +fr-none+"
  (declare (type (unsigned-byte 82) a b c))
  (cond ((or (ia64-fr-unsupported-p a) (ia64-fr-unsupported-p b) (ia64-fr-unsupported-p c)) +fr-indefinite+)
        ((ia64-fr-nan-p a) (ia64-fr-quiet a))
        ((ia64-fr-nan-p b) (ia64-fr-quiet b))
        ((ia64-fr-nan-p c) (ia64-fr-quiet c))
        (t +fr-none+)))

(defun ia64-fp-special-flags (a b c)
  "the V flag (1) of A B C: a signaling NaN or an unsupported operand"
  (declare (type (unsigned-byte 82) a b c))
  (if (or (ia64-fr-unsupported-p a) (ia64-fr-unsupported-p b) (ia64-fr-unsupported-p c)
          (and (ia64-fr-nan-p a) (= (bit-at a 62) 0)) (and (ia64-fr-nan-p b) (= (bit-at b 62) 0))
          (and (ia64-fr-nan-p c) (= (bit-at c 62) 0)))
      1 0))

;;; ---- the FPSR ------------------------------------------------------------------

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun sf-of (c)
    "the status field the completers C name (.s0-.s3; sf0 when none)"
    (cond ((has-c c :s1) 1) ((has-c c :s2) 2) ((has-c c :s3) 3) (t 0))))

(defmacro sfield (n) `(bit-field (arr +ar-fpsr+) ,(+ 6 (* 13 n)) 13))
;; the rounding mode code of core (src/core/float.lisp) of the field's rc
(defmacro sf-rm (sfv) `(case (bit-field ,sfv 4 2) (0 0) (1 4) (2 3) (t 2)))

;; the core flags FLAGS (and D, 1 for a denormal operand) into status field
;; N; an enabled one interrupts (fault before the target is written, trap
;; after: the trap here leaves the target written)
(defun ia64-fp-flags (cpu n flags d)
  "status field N's flags ORed with the core FLAGS and D; -> 1 for an enabled fault (v d z), 2 for an enabled
   trap (o u i), else 0"
  (declare (type ia64 cpu) (type (unsigned-byte 2) n) (type (unsigned-byte 5) flags) (type (unsigned-byte 1) d))
  (let* ((fpsr (aref (ia64-ar cpu) +ar-fpsr+))
         (f (logior (logand flags 1) (ash d 1) (ash (logand flags 30) 1)))
         (pos (+ 6 (* 13 n)))
         (td (bit-at fpsr (+ pos 6)))
         (en (if (= td 1) 0 (logandc2 f (bit-field fpsr 0 6)))))
    (setf (aref (ia64-ar cpu) +ar-fpsr+) (logior fpsr (ash f (+ pos 7))))
    (cond ((/= (logand en 7) 0) 1) ((/= en 0) 2) (t 0))))

;;; ---- the computation models (Vol. 1, Table 5-6) -------------------------------------
;;;
;;; (fp-model c sfv body) is BODY once per model the completers C and the
;;; status field SFV's pc and wre can select, with FMT the core format and
;;; EMIN the range's least normal exponent replaced in it.

(defmacro fp-model (c sfv &rest body)
  (flet ((at (fmt emin) `(progn ,@(sublis (list (cons 'fmt fmt) (cons 'emin emin)) body))))
    (cond ((has-c c :s) `(if (= (bit-at ,sfv 1) 1) ,(at :ext82/p24 1) ,(at :ext82/s #xFF81)))
          ((has-c c :d) `(if (= (bit-at ,sfv 1) 1) ,(at :ext82/p53 1) ,(at :ext82/d #xFC01)))
          (t `(if (= (bit-at ,sfv 1) 1)
                  (case (bit-field ,sfv 2 2) (0 ,(at :ext82/p24 1)) (2 ,(at :ext82/p53 1)) (t ,(at :ext82 1)))
                  (case (bit-field ,sfv 2 2) (0 ,(at :ext82/x24 #xC001)) (2 ,(at :ext82/x53 #xC001))
                    (t ,(at :ext82/x #xC001))))))))

;; the end of an arithmetic instruction: R (core's) clamped, a NaN as the
;; QNaN Indefinite, the flags, f1
(defmacro fp-finish (n r flags emin d)
  `(let* ((r0 ,r) (r1 (if (ia64-fr-nan-p r0) +fr-indefinite+ (ia64-fr-clamp r0 ,emin)))
          (k (ia64-fp-flags cpu ,n ,flags ,d)))
     (when (= k 1) (raise :float :access :fault))
     (set-fr f1 r1)
     (when (= k 2) (raise :float :access :trap))))

;; the status field's ftz is refused
(defmacro fp-ftz-check (sfv)
  `(when (= (bit-at ,sfv 0) 1) (refuse +refused-undescribed+)))

;;; ---- the fma family (F1) ---------------------------------------------------------
;;;
;;; fma: f3 x f4 + f2; fms: f3 x f4 - f2; fnma: -(f3 x f4) + f2. With f2 = f0
;;; only the product is rounded (Vol. 3, fma: "if (f2 != 0)"), so that a
;;; -0 product stays -0 (fmpy, fnorm and fcvt.xuf are these forms).

(defmacro fma-body (c m)
  (let ((n (sf-of c)))
    `(progn
       (check-fr-target f1)
       (let ((a (fr f3)) (b (fr f4)) (z (if (= f2 0) 0 (fr f2))))
         (if (or (= a +natval+) (= b +natval+) (= z +natval+))
             (set-fr f1 +natval+)
             (let ((sp (ia64-fp-special b z a)) (sfv (sfield ,n)))
               (fp-ftz-check sfv)
               (if (/= sp +fr-none+)
                   (fp-finish ,n sp (ia64-fp-special-flags b z a) 1 0)
                   (let* ((rm (sf-rm sfv))
                          (x ,(if (eq m :fnma) `(logxor (ia64-fr-in a) (ash 1 81)) `(ia64-fr-in a)))
                          (y (ia64-fr-in b))
                          (w ,(if (eq m :fms) `(logxor (ia64-fr-in z) (ash 1 81)) `(ia64-fr-in z)))
                          (d (if (or (ia64-fr-denormal-p a) (ia64-fr-denormal-p b) (ia64-fr-denormal-p z)) 1 0)))
                     (fp-model ,c sfv
                       (if (= f2 0)
                           (fp-finish ,n (fmul fmt rm x y) (fflags fmul fmt rm x y) emin d)
                           (fp-finish ,n (ffma fmt rm x y w) (fflags ffma fmt rm x y w) emin d)))))))))))

(defia64 ("fma" "fms" "fnma") (:f1 :f3 :f4 :f2) (fma-body %c %m))

;; xma.l, xma.h, xma.hu (F2): the integer product of the significands plus
;; f2's, its low or high 64 bits (signed for .h)
(defmacro xma-value (c)
  (cond ((has-c c :l) `(wrap 64 (+ (* (fr-sig a) (fr-sig b)) (fr-sig z))))
        ((has-c c :hu) `(bit-field (+ (* (fr-sig a) (fr-sig b)) (fr-sig z)) 64 64))
        (t `(wrap 64 (ash (+ (* (sext 64 (fr-sig a)) (sext 64 (fr-sig b))) (sext 64 (fr-sig z))) -64)))))
(defia64 ("xma") (:f1 :f3 :f4 :f2)
  (check-fr-target f1)
  (let ((a (fr f3)) (b (fr f4)) (z (fr f2)))
    (if (or (= a +natval+) (= b +natval+) (= z +natval+))
        (set-fr f1 +natval+)
        (set-fr f1 (fr-int (xma-value %c))))))

;;; ---- the bitwise instructions (F3, F9) ----------------------------------------------

;; fselect, fand, fandcm, for, fxor: on the significands, the result an
;; integer (exponent 0x1003E, sign 0); a NaTVal source gives NaTVal
(defmacro fbits-body (sources value)
  `(progn
     (check-fr-target f1)
     (if (or ,@(mapcar (lambda (s) `(= (fr ,s) +natval+)) sources))
         (set-fr f1 +natval+)
         (set-fr f1 (fr-int ,value)))))
(defia64 ("fselect") (:f1 :f3 :f4 :f2)
  (fbits-body (f2 f3 f4) (logior (logand (fr-sig (fr f3)) (fr-sig (fr f2)))
                                 (logandc2 (fr-sig (fr f4)) (fr-sig (fr f2))))))
(defia64 ("fand") (:f1 :f2 :f3) (fbits-body (f2 f3) (logand (fr-sig (fr f2)) (fr-sig (fr f3)))))
(defia64 ("fandcm") (:f1 :f2 :f3) (fbits-body (f2 f3) (logandc2 (fr-sig (fr f2)) (fr-sig (fr f3)))))
(defia64 ("for") (:f1 :f2 :f3) (fbits-body (f2 f3) (logior (fr-sig (fr f2)) (fr-sig (fr f3)))))
(defia64 ("fxor") (:f1 :f2 :f3) (fbits-body (f2 f3) (logxor (fr-sig (fr f2)) (fr-sig (fr f3)))))

;; fmerge.s, .ns, .se (F9): a sign (or the sign and exponent) of f2, the
;; rest of f3 (fmov, fneg, fabs are its forms); no NaTVal special case
;; beyond the operands' own (Vol. 3, fmerge)
(defia64 ("fmerge") (:f1 :f2 :f3)
  (check-fr-target f1)
  (if (or (= (fr f2) +natval+) (= (fr f3) +natval+))
      (set-fr f1 +natval+)
      (set-fr f1 (c-case %c
                   (:ns (fr-pack (- 1 (fr-sign (fr f2))) (fr-exp (fr f3)) (fr-sig (fr f3))))
                   (:se (fr-pack (fr-sign (fr f2)) (fr-exp (fr f2)) (fr-sig (fr f3))))
                   (t (fr-pack (fr-sign (fr f2)) (fr-exp (fr f3)) (fr-sig (fr f3))))))))

;;; ---- compares and classes (F4, F5) ------------------------------------------------

;; fcmp: eq, lt, le, unord (gt, ge, neq ... are forms of them); a NaTVal
;; source clears both targets; a signaling NaN, or any NaN for lt and le,
;; sets V
(defmacro fcmp-rel (c)
  (cond ((has-c c :eq) `(feq :ext82 x y))
        ((has-c c :lt) `(flt :ext82 x y))
        ((has-c c :le) `(fle :ext82 x y))
        (t `(funord :ext82 x y))))
(defmacro fcmp-body (c)
  (let ((n (sf-of c)) (signal (or (has-c c :lt) (has-c c :le))))
    `(compare-body ,c
       (let* ((a (fr f2)) (b (fr f3)))
         (if (or (= a +natval+) (= b +natval+))
             0
             (let ((x (ia64-fr-in a)) (y (ia64-fr-in b))
                   (v (if (or (ia64-fr-unsupported-p a) (ia64-fr-unsupported-p b)
                              (and (ia64-fr-nan-p a) ,(if signal t `(= (bit-at a 62) 0)))
                              (and (ia64-fr-nan-p b) ,(if signal t `(= (bit-at b 62) 0))))
                          1 0)))
               (when (= (ia64-fp-flags cpu ,n v (if (or (ia64-fr-denormal-p a) (ia64-fr-denormal-p b)) 1 0)) 1)
                 (raise :float :access :fault))
               (if (or (ia64-fr-unsupported-p a) (ia64-fr-unsupported-p b))
                   ,(if (has-c c :unord) 1 0)
                   (fcmp-rel ,c)))))
       (if (or (= (fr f2) +natval+) (= (fr f3) +natval+)) 1 0))))
(defia64 ("fcmp") (:p1 :p2 :f2 :f3) (:qp :self) (fcmp-body %c))

;; fclass.m (F5): the classes of fclass9
(defun ia64-fclass (x k)
  "1 if X is of a class of the fclass9 K (Vol. 3, fclass)"
  (declare (type (unsigned-byte 82) x) (type (unsigned-byte 9) k))
  (let* ((e (fr-exp x)) (s (fr-sig x))
         (nat (= x +natval+))
         (nan (ia64-fr-nan-p x))
         (inf (and (= e #x1FFFF) (= s (ash 1 63))))
         (unsup (ia64-fr-unsupported-p x))
         (zero (and (= e 0) (= s 0)))
         (unorm (and (not nat) (not zero) (/= e #x1FFFF) (or (= (bit-at s 63) 0) (= e 0))))
         (norm (and (not nat) (/= e #x1FFFF) (/= e 0) (= (bit-at s 63) 1)))
         (sign-ok (or (and (= (bit-at k 0) 1) (= (fr-sign x) 0)) (and (= (bit-at k 1) 1) (= (fr-sign x) 1)))))
    (if (or (and sign-ok (not nat) (not nan) (not unsup)
                 (or (and (= (bit-at k 2) 1) zero) (and (= (bit-at k 3) 1) unorm)
                     (and (= (bit-at k 4) 1) norm) (and (= (bit-at k 5) 1) inf)))
            (and (= (bit-at k 6) 1) nan (= (bit-at s 62) 0))
            (and (= (bit-at k 7) 1) nan (= (bit-at s 62) 1))
            (and (= (bit-at k 8) 1) nat))
        1 0)))
(defia64 ("fclass") (:p1 :p2 :f2 :immu9) (:qp :self)
  (compare-body %c (ia64-fclass (fr f2) (logior (ash fclass7c 2) fc2))
                (if (and (= (fr f2) +natval+) (= (bit-at fclass7c 6) 0)) 1 0)))

;;; ---- minimum and maximum (F8) --------------------------------------------------------

;; fmin, fmax: f2 when f2 < f3 (f3 < f2), else f3; famin, famax compare
;; the magnitudes. A NaN makes the compare false (V set): f3.
(defmacro fminmax-body (c m)
  (let ((n (sf-of c)))
    `(progn
       (check-fr-target f1)
       (let ((a (fr f2)) (b (fr f3)))
         (if (or (= a +natval+) (= b +natval+))
             (set-fr f1 +natval+)
             (let* ((x ,(if (member m '(:famin :famax)) `(logandc2 (ia64-fr-in a) (ash 1 81)) `(ia64-fr-in a)))
                    (y ,(if (member m '(:famin :famax)) `(logandc2 (ia64-fr-in b) (ash 1 81)) `(ia64-fr-in b)))
                    (bad (or (ia64-fr-nan-p a) (ia64-fr-nan-p b) (ia64-fr-unsupported-p a)
                             (ia64-fr-unsupported-p b)))
                    (k (ia64-fp-flags cpu ,n (if bad 1 0)
                                      (if (or (ia64-fr-denormal-p a) (ia64-fr-denormal-p b)) 1 0))))
               (when (= k 1) (raise :float :access :fault))
               (set-fr f1 (if (and (not bad)
                                   (= ,(if (member m '(:fmin :famin)) `(flt :ext82 x y) `(flt :ext82 y x)) 1))
                              a b))))))))
(defia64 ("fmin" "fmax" "famin" "famax") (:f1 :f2 :f3) (fminmax-body %c %m))

;;; ---- frcpa, frsqrta (F6, F7) --------------------------------------------------------

(defparameter *ia64-recip-table*
  (make-array 256 :element-type '(unsigned-byte 16) :initial-contents '(
   #x3fc #x3f4 #x3ec #x3e4 #x3dd #x3d5 #x3cd #x3c6 #x3be #x3b7 #x3af #x3a8 #x3a1 #x399 #x392 #x38b
   #x384 #x37d #x376 #x36f #x368 #x361 #x35b #x354 #x34d #x346 #x340 #x339 #x333 #x32c #x326 #x320
   #x319 #x313 #x30d #x307 #x300 #x2fa #x2f4 #x2ee #x2e8 #x2e2 #x2dc #x2d7 #x2d1 #x2cb #x2c5 #x2bf
   #x2ba #x2b4 #x2af #x2a9 #x2a3 #x29e #x299 #x293 #x28e #x288 #x283 #x27e #x279 #x273 #x26e #x269
   #x264 #x25f #x25a #x255 #x250 #x24b #x246 #x241 #x23c #x237 #x232 #x22e #x229 #x224 #x21f #x21b
   #x216 #x211 #x20d #x208 #x204 #x1ff #x1fb #x1f6 #x1f2 #x1ed #x1e9 #x1e5 #x1e0 #x1dc #x1d8 #x1d4
   #x1cf #x1cb #x1c7 #x1c3 #x1bf #x1bb #x1b6 #x1b2 #x1ae #x1aa #x1a6 #x1a2 #x19e #x19a #x197 #x193
   #x18f #x18b #x187 #x183 #x17f #x17c #x178 #x174 #x171 #x16d #x169 #x166 #x162 #x15e #x15b #x157
   #x154 #x150 #x14d #x149 #x146 #x142 #x13f #x13b #x138 #x134 #x131 #x12e #x12a #x127 #x124 #x120
   #x11d #x11a #x117 #x113 #x110 #x10d #x10a #x107 #x103 #x100 #x0fd #x0fa #x0f7 #x0f4 #x0f1 #x0ee
   #x0eb #x0e8 #x0e5 #x0e2 #x0df #x0dc #x0d9 #x0d6 #x0d3 #x0d0 #x0cd #x0ca #x0c8 #x0c5 #x0c2 #x0bf
   #x0bc #x0b9 #x0b7 #x0b4 #x0b1 #x0ae #x0ac #x0a9 #x0a6 #x0a4 #x0a1 #x09e #x09c #x099 #x096 #x094
   #x091 #x08e #x08c #x089 #x087 #x084 #x082 #x07f #x07c #x07a #x077 #x075 #x073 #x070 #x06e #x06b
   #x069 #x066 #x064 #x061 #x05f #x05d #x05a #x058 #x056 #x053 #x051 #x04f #x04c #x04a #x048 #x045
   #x043 #x041 #x03f #x03c #x03a #x038 #x036 #x033 #x031 #x02f #x02d #x02b #x029 #x026 #x024 #x022
   #x020 #x01e #x01c #x01a #x018 #x015 #x013 #x011 #x00f #x00d #x00b #x009 #x007 #x005 #x003 #x001
))
  "RECIP_TABLE of [ITANIUM] Vol. 3, frcpa")

(defparameter *ia64-recip-sqrt-table*
  (make-array 256 :element-type '(unsigned-byte 16) :initial-contents '(
   #x1a5 #x1a0 #x19a #x195 #x18f #x18a #x185 #x180 #x17a #x175 #x170 #x16b #x166 #x161 #x15d #x158
   #x153 #x14e #x14a #x145 #x140 #x13c #x138 #x133 #x12f #x12a #x126 #x122 #x11e #x11a #x115 #x111
   #x10d #x109 #x105 #x101 #x0fd #x0fa #x0f6 #x0f2 #x0ee #x0ea #x0e7 #x0e3 #x0df #x0dc #x0d8 #x0d5
   #x0d1 #x0ce #x0ca #x0c7 #x0c3 #x0c0 #x0bd #x0b9 #x0b6 #x0b3 #x0b0 #x0ad #x0a9 #x0a6 #x0a3 #x0a0
   #x09d #x09a #x097 #x094 #x091 #x08e #x08b #x088 #x085 #x082 #x07f #x07d #x07a #x077 #x074 #x071
   #x06f #x06c #x069 #x067 #x064 #x061 #x05f #x05c #x05a #x057 #x054 #x052 #x04f #x04d #x04a #x048
   #x045 #x043 #x041 #x03e #x03c #x03a #x037 #x035 #x033 #x030 #x02e #x02c #x029 #x027 #x025 #x023
   #x020 #x01e #x01c #x01a #x018 #x016 #x014 #x011 #x00f #x00d #x00b #x009 #x007 #x005 #x003 #x001
   #x3fc #x3f4 #x3ec #x3e5 #x3dd #x3d5 #x3ce #x3c7 #x3bf #x3b8 #x3b1 #x3aa #x3a3 #x39c #x395 #x38e
   #x388 #x381 #x37a #x374 #x36d #x367 #x361 #x35a #x354 #x34e #x348 #x342 #x33c #x336 #x330 #x32b
   #x325 #x31f #x31a #x314 #x30f #x309 #x304 #x2fe #x2f9 #x2f4 #x2ee #x2e9 #x2e4 #x2df #x2da #x2d5
   #x2d0 #x2cb #x2c6 #x2c1 #x2bd #x2b8 #x2b3 #x2ae #x2aa #x2a5 #x2a1 #x29c #x298 #x293 #x28f #x28a
   #x286 #x282 #x27d #x279 #x275 #x271 #x26d #x268 #x264 #x260 #x25c #x258 #x254 #x250 #x24c #x249
   #x245 #x241 #x23d #x239 #x235 #x232 #x22e #x22a #x227 #x223 #x220 #x21c #x218 #x215 #x211 #x20e
   #x20a #x207 #x204 #x200 #x1fd #x1f9 #x1f6 #x1f3 #x1f0 #x1ec #x1e9 #x1e6 #x1e3 #x1df #x1dc #x1d9
   #x1d6 #x1d3 #x1d0 #x1cd #x1ca #x1c7 #x1c4 #x1c1 #x1be #x1bb #x1b8 #x1b5 #x1b2 #x1af #x1ac #x1aa
))
  "RECIP_SQRT_TABLE of [ITANIUM] Vol. 3, frsqrta")

(defun ia64-normalize (x)
  "the finite non-zero X (an :ext82 operand) with its integer bit 1: its exponent may pass the 17 bits'
   range below (an integer)"
  (declare (type (unsigned-byte 82) x))
  (let* ((s (fr-sig x)) (k (- 64 (integer-length s))))
    (values (fr-sign x) (- (fr-exp x) k) (wrap 64 (ash s k)))))

;; frcpa f1, p2 = f2, f3: the special cases' IEEE quotient with p2 = 0, else
;; the table's approximation of 1/f3 with p2 = 1
(defmacro frcpa-body (c)
  (let ((n (sf-of c)))
    `(if (= (pred qp) 0)
         (set-pred p2 0)
         (progn
           (check-fr-target f1)
           (let ((a (fr f2)) (b (fr f3)))
             (if (or (= a +natval+) (= b +natval+))
                 (progn (set-fr f1 +natval+) (set-pred p2 0))
                 (let ((sp (ia64-fp-special b a 0))
                       (d (if (or (ia64-fr-denormal-p a) (ia64-fr-denormal-p b)) 1 0))
                       (x (ia64-fr-in a)) (y (ia64-fr-in b)))
                   (cond
                     ((/= sp +fr-none+) (fp-finish ,n sp (ia64-fp-special-flags b a 0) 1 0) (set-pred p2 0))
                     ;; inf/inf, 0/0: V; x/0: Z; inf/x, x/inf, 0/x: the exact result
                     ((or (and (finf-p :ext82 x) (finf-p :ext82 y)) (and (fzero-p :ext82 x) (fzero-p :ext82 y)))
                      (fp-finish ,n +fr-indefinite+ 1 1 d) (set-pred p2 0))
                     ((fzero-p :ext82 y)
                      (fp-finish ,n (fr-pack (logxor (fr-sign a) (fr-sign b)) #x1FFFF (ash 1 63)) 2 1 d)
                      (set-pred p2 0))
                     ((finf-p :ext82 x)
                      (fp-finish ,n (fr-pack (logxor (fr-sign a) (fr-sign b)) #x1FFFF (ash 1 63)) 0 1 d)
                      (set-pred p2 0))
                     ((or (finf-p :ext82 y) (fzero-p :ext82 x))
                      (fp-finish ,n (fr-pack (logxor (fr-sign a) (fr-sign b)) 0 0) 0 1 d)
                      (set-pred p2 0))
                     (t
                      (multiple-value-bind (sg e s) (ia64-normalize y)
                        (when (= (ia64-fp-flags cpu ,n 0 d) 1) (raise :float :access :fault))
                        (set-fr f1 (fr-pack sg (wrap 17 (- #x1FFFF 2 e))
                                            (logior (ash 1 63) (ash (aref *ia64-recip-table* (bit-field s 55 8)) 53))))
                        (set-pred p2 1)))))))))))
;; a qp of 0 clears p2 (Vol. 3, frcpa: "If PR qp is 0, PR p2 is cleared")
(defia64 ("frcpa") (:f1 :p2 :f2 :f3) (:qp :self) (frcpa-body %c))

;; frsqrta f1, p2 = f3: NaN, a negative operand (V), zero and +inf give
;; themselves (or the NaN) with p2 = 0, else the table's 1/sqrt(f3), p2 = 1.
;; FP_REG_EXP_HALF is 0xFFFE, the exponent of 0.5 *(unverified)*.
(defmacro frsqrta-body (c)
  (let ((n (sf-of c)))
    `(if (= (pred qp) 0)
         (set-pred p2 0)
         (progn
           (check-fr-target f1)
           (let ((b (fr f3)))
             (if (= b +natval+)
                 (progn (set-fr f1 +natval+) (set-pred p2 0))
                 (let ((sp (ia64-fp-special b 0 0))
                       (d (if (ia64-fr-denormal-p b) 1 0))
                       (y (ia64-fr-in b)))
                   (cond
                     ((/= sp +fr-none+) (fp-finish ,n sp (ia64-fp-special-flags b 0 0) 1 0) (set-pred p2 0))
                     ((fzero-p :ext82 y) (fp-finish ,n (fr-pack (fr-sign b) 0 0) 0 1 d) (set-pred p2 0))
                     ((= (fr-sign b) 1) (fp-finish ,n +fr-indefinite+ 1 1 d) (set-pred p2 0))
                     ((finf-p :ext82 y) (fp-finish ,n b 0 1 d) (set-pred p2 0))
                     (t
                      (multiple-value-bind (sg e s) (ia64-normalize y)
                        (declare (ignore sg))
                        (when (= (ia64-fp-flags cpu ,n 0 d) 1) (raise :float :access :fault))
                        (set-fr f1 (fr-pack 0 (wrap 17 (- #xFFFE (ash (- e #xFFFF) -1)))
                                            (logior (ash 1 63)
                                                    (ash (aref *ia64-recip-sqrt-table*
                                                               (logior (ash (logand e 1) 7) (bit-field s 56 7)))
                                                         53))))
                        (set-pred p2 1)))))))))))
(defia64 ("frsqrta") (:f1 :p2 :f3) (:qp :self) (frsqrta-body %c))

;;; ---- conversions (F10, F11) ------------------------------------------------------------

;; fcvt.fx, fcvt.fxu (.trunc): f2 rounded to an integer (in the field's rc,
;; or toward 0), signed or unsigned; out of range or a NaN: V and the
;; integer indefinite 0x8000000000000000
(defmacro fcvt-body (c)
  (let ((n (sf-of c)) (u (has-c c :fxu)))
    `(progn
       (check-fr-target f1)
       (let ((a (fr f2)))
         (if (= a +natval+)
             (set-fr f1 +natval+)
             (let* ((sfv (sfield ,n))
                    (rm ,(if (has-c c :trunc) 2 `(sf-rm sfv)))
                    (x (ia64-fr-in a))
                    (bad (or (ia64-fr-unsupported-p a) (ia64-fr-nan-p a)))
                    (fl (if bad 1 (fflags fcvt-to-int :ext82 rm x ,(if u 0 (- (ash 1 63))) ,(if u (1- (ash 1 64)) (1- (ash 1 63))))))
                    (v (if (/= (logand fl 1) 0) (ash 1 63)
                           (wrap 64 (fcvt-to-int :ext82 rm x ,(if u 0 (- (ash 1 63))) ,(if u (1- (ash 1 64)) (1- (ash 1 63)))))))
                    (k (ia64-fp-flags cpu ,n (logand fl #x11) (if (ia64-fr-denormal-p a) 1 0))))
               (fp-ftz-check sfv)
               (when (= k 1) (raise :float :access :fault))
               (set-fr f1 (fr-int v))
               (when (= k 2) (raise :float :access :trap))))))))
(defia64 ("fcvt") (:f1 :f2) (:without :xf) (fcvt-body %c))

;; fcvt.xf: the signed integer in f2's significand, exactly
(defia64 ("fcvt") (:f1 :f2) (:with :xf)
  (check-fr-target f1)
  (let ((a (fr f2)))
    (if (= a +natval+)
        (set-fr f1 +natval+)
        (let* ((v (sext 64 (fr-sig a))) (m (abs v)))
          (set-fr f1 (if (= m 0)
                         0
                         (let ((k (- 64 (integer-length m))))
                           (fr-pack (if (< v 0) 1 0) (- #x1003E k) (wrap 64 (ash m k))))))))))

;;; ---- the FPSR instructions (F12, F13, F14) -------------------------------------------

;; fsetc: the field's control bits 6-0 ANDed with amask7, ORed with omask7;
;; sf0's are the base (Vol. 3, fsetc)
(defmacro fsetc-body (c)
  (let ((pos (+ 6 (* 13 (sf-of c)))))
    `(let* ((fpsr (arr +ar-fpsr+))
            (ctl (logior (logand (bit-field fpsr 6 7) amask7b) omask7c)))
       (set-arr +ar-fpsr+ (dpb ctl (byte 7 ,pos) fpsr)))))
(defia64 ("fsetc") (:immu7a :immu7b) (fsetc-body %c))
;; fclrf: the field's flags cleared
(defmacro fclrf-body (c)
  `(set-arr +ar-fpsr+ (dpb 0 (byte 6 ,(+ 13 (* 13 (sf-of c)))) (arr +ar-fpsr+))))
(defia64 ("fclrf") () (fclrf-body %c))
;; fchkf: a branch when the field has a flag sf0 has not, or one that is enabled
(defmacro fchkf-body (c)
  (let ((pos (+ 13 (* 13 (sf-of c)))))
    `(let* ((fpsr (arr +ar-fpsr+)) (f (bit-field fpsr ,pos 6)))
       (when (or (/= (logandc2 f (bit-field fpsr 13 6)) 0)
                 (/= (logandc2 f (bit-field fpsr 0 6)) 0))
         (br-taken (wrap 64 (+ (insn-pc) (tgt25))))))))
(defia64 ("fchkf") (:tgt25) (fchkf-body %c))

;;; ---- memory formats (Vol. 1, 5.1.3, Figures 5-4 to 5-7) --------------------------------

(defun ia64-fr-from-single (v)
  "the single V (32 bits) in the register format"
  (declare (type (unsigned-byte 32) v))
  (let ((s (bit-at v 31)) (e (bit-field v 23 8)) (m (bit-field v 0 23)))
    (cond ((= e 255) (fr-pack s #x1FFFF (logior (ash 1 63) (ash m 40))))
          ((= e 0) (if (= m 0) (fr-pack s 0 0) (fr-pack s #xFF81 (ash m 40))))
          (t (fr-pack s (+ e (- #xFFFF 127)) (logior (ash 1 63) (ash m 40)))))))
(defun ia64-fr-from-double (v)
  "the double V (64 bits) in the register format"
  (declare (type (unsigned-byte 64) v))
  (let ((s (bit-at v 63)) (e (bit-field v 52 11)) (m (bit-field v 0 52)))
    (cond ((= e 2047) (fr-pack s #x1FFFF (logior (ash 1 63) (ash m 11))))
          ((= e 0) (if (= m 0) (fr-pack s 0 0) (fr-pack s #xFC01 (ash m 11))))
          (t (fr-pack s (+ e (- #xFFFF 1023)) (logior (ash 1 63) (ash m 11)))))))
(defun ia64-fr-from-ext (v)
  "the double extended V (80 bits) in the register format"
  (declare (type (unsigned-byte 80) v))
  (let ((s (bit-at v 79)) (e (bit-field v 64 15)) (m (bit-field v 0 64)))
    (cond ((= e #x7FFF) (fr-pack s #x1FFFF m))
          ((= e 0) (fr-pack s 0 m))
          (t (fr-pack s (+ e (- #xFFFF #x3FFF)) m)))))
(defun ia64-fr-to-single (x)
  "the register value X as a single (truncated: it is rounded already)"
  (declare (type (unsigned-byte 82) x))
  (let ((e (fr-exp x)) (s (fr-sig x)))
    (logior (ash (fr-sign x) 31)
            (ash (cond ((= e #x1FFFF) 255) ((= (bit-at s 63) 0) 0) (t (wrap 8 (- e (- #xFFFF 127))))) 23)
            (bit-field s 40 23))))
(defun ia64-fr-to-double (x)
  "the register value X as a double (truncated)"
  (declare (type (unsigned-byte 82) x))
  (let ((e (fr-exp x)) (s (fr-sig x)))
    (logior (ash (fr-sign x) 63)
            (ash (cond ((= e #x1FFFF) 2047) ((= (bit-at s 63) 0) 0) (t (wrap 11 (- e (- #xFFFF 1023))))) 52)
            (bit-field s 11 52))))
(defun ia64-fr-to-ext (x)
  "the register value X as a double extended (80 bits)"
  (declare (type (unsigned-byte 82) x))
  (let ((e (fr-exp x)))
    (logior (ash (fr-sign x) 79)
            (ash (cond ((= e #x1FFFF) #x7FFF) ((= e 0) 0) (t (wrap 15 (- e (- #xFFFF #x3FFF))))) 64)
            (fr-sig x))))

;;; ---- getf, setf (M19, M18) ---------------------------------------------------------------

(defia64 ("getf") (:r1 :f2)
  (check-gr-target r1)
  (let ((a (fr f2)))
    (if (= a +natval+)
        (set-gr r1 0 1)
        (set-gr r1 (c-case %c
                     (:s (ia64-fr-to-single a))
                     (:d (ia64-fr-to-double a))
                     (:exp (logior (ash (fr-sign a) 17) (fr-exp a)))
                     (t (fr-sig a)))
                0))))
(defia64 ("setf") (:f1 :r2)
  (check-fr-target f1)
  (if (= (gnat r2) 1)
      (set-fr f1 +natval+)
      (let ((v (gr r2)))
        (set-fr f1 (c-case %c
                     (:s (ia64-fr-from-single (wrap 32 v)))
                     (:d (ia64-fr-from-double v))
                     (:exp (fr-pack (bit-at v 17) (bit-field v 0 17) (ash 1 63)))
                     (t (fr-int v)))))))

;;; ---- FR loads and stores (M6-M12) ------------------------------------------------------
;;;
;;; As the GR loads (mem.lisp): .s and .sa defer to NaTVal, .a .sa .c the
;;; ALAT with the FR's tag, the post-increment forms.

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun ldf-size (m c)
    "the bytes of FR load or store M (one register's) with completers C"
    (if (has-c c :fill) 16
        (ecase m ((:ldfs :stfs :ldfps) 4) ((:ldfd :stfd :ldf8 :stf8 :ldfpd :ldfp8) 8) ((:ldfe :stfe) 10)
          ((:ldf :stf) 16)))))

(defmacro fr-from-mem (m c a)
  (case (ldf-size m c)
    (4 `(ia64-fr-from-single (mem 32 ,a)))
    (8 (if (member m '(:ldfd :ldfpd)) `(ia64-fr-from-double (mem 64 ,a)) `(fr-int (mem 64 ,a))))
    (10 `(ia64-fr-from-ext (logior (mem 64 ,a) (ash (mem 16 (wrap 64 (+ ,a 8))) 64))))
    (t `(wrap 82 (logior (mem 64 ,a) (ash (mem 64 (wrap 64 (+ ,a 8))) 64))))))

(defmacro ldf-body (c m o)
  (let* ((size (ldf-size m c))
         (pair (member m '(:ldfps :ldfpd :ldfp8)))
         (align (if (= size 10) 16 (if pair (* 2 size) size)))
         (spec (or (has-c c :s) (has-c c :sa)))
         (adv (or (has-c c :a) (has-c c :sa)))
         (cclr (and (has-c c :c) (has-c c :clr)))
         (cnc (and (has-c c :c) (has-c c :nc)))
         (step (cond ((has-o o :imm9b) '(imm9b)) ((has-o o :r2) 'r2v) ((has-o o :c8) 8) ((has-o o :c16) 16))))
    `(progn
       (check-fr-target f1)
       ,@(when pair `((check-fr-target f2) (when (= (logand (logxor f1 f2) 1) 0) (raise :illegal))))
       ,@(when step `((check-gr-target r3)))
       (let ((r2v ,(if (has-o o :r2) '(gr r2) 0)) (r2n ,(if (has-o o :r2) '(gnat r2) 0))
             (a (gr r3)) (tag (ia64-fr-tag cpu f1)))
         (declare (ignorable r2v r2n))
         ,(if spec nil `(when (= (gnat r3) 1) (raise :nat-consumption)))
         (let ((defer ,(if spec `(if (or (= (gnat r3) 1) (unaligned-p a ,(if pair (* 2 size) size) ,align :load)) 1 0) 0)))
           ,@(unless spec
               `((when (unaligned-p a ,(if pair (* 2 size) size) ,(if (= size 10) 2 align) :load)
                   (setf (ia64-ifa cpu) a)
                   (raise :alignment :access :load))))
           (if ,(if (or cclr cnc) `(/= (ia64-alat-find cpu tag) 64) nil)
               ,(if cclr `(ia64-alat-inval cpu tag) nil)
               (progn
                 ,@(when (or cclr adv) `((ia64-alat-inval cpu tag)))
                 (if (= defer 1)
                     (progn (set-fr f1 +natval+) ,@(when pair `((set-fr f2 +natval+))))
                     (progn
                       (set-fr f1 (fr-from-mem ,m ,c a))
                       ,@(when pair `((set-fr f2 (fr-from-mem ,m ,c (wrap 64 (+ a ,size))))))
                       ,@(when (or cnc adv) `((ia64-alat-write cpu tag a ,(if pair (* 2 size) size)))))))))
         ,(when step
            `(set-gr r3 (wrap 64 (+ (gr r3) ,step)) ,(if (has-o o :r2) '(logior (gnat r3) r2n) '(gnat r3))))))))

(defia64 ("ldfs" "ldfd" "ldf8" "ldfe" "ldf") (:f1 :mr3) (ldf-body %c %m %o))
(defia64 ("ldfs" "ldfd" "ldf8" "ldfe" "ldf") (:f1 :mr3 :r2) (ldf-body %c %m %o))
(defia64 ("ldfs" "ldfd" "ldf8" "ldfe" "ldf") (:f1 :mr3 :imm9b) (ldf-body %c %m %o))
(defia64 ("ldfps" "ldfpd" "ldfp8") (:f1 :f2 :mr3) (ldf-body %c %m %o))
(defia64 ("ldfps") (:f1 :f2 :mr3 :c8) (ldf-body %c %m %o))
(defia64 ("ldfpd" "ldfp8") (:f1 :f2 :mr3 :c16) (ldf-body %c %m %o))

;; stfs stfd stf8 stfe stf.spill (M9, M10): NaTVal is a NaT consumption
;; but for the spill
(defmacro stf-body (c m o)
  (let ((size (ldf-size m c)) (spill (has-c c :spill)))
    `(let ((a (gr r3)) (v (fr f2)))
       ,(if (has-o o :imm9a) `(check-gr-target r3) nil)
       (when (or (= (gnat r3) 1) ,(if spill nil `(= v +natval+)))
         (raise :nat-consumption))
       (when (unaligned-p a ,size ,(if (= size 10) 2 size) :store)
         (setf (ia64-ifa cpu) a)
         (raise :alignment :access :store))
       ,(case size
          (4 `(set-mem 32 a (ia64-fr-to-single v)))
          (8 (if (eq m :stfd) `(set-mem 64 a (ia64-fr-to-double v)) `(set-mem 64 a (fr-sig v))))
          (10 `(let ((x (ia64-fr-to-ext v)))
                 (set-mem 64 a (wrap 64 x)) (set-mem 16 (wrap 64 (+ a 8)) (bit-field x 64 16))))
          (t `(progn (set-mem 64 a (wrap 64 v)) (set-mem 64 (wrap 64 (+ a 8)) (bit-field v 64 18)))))
       (ia64-alat-store cpu a ,size)
       ,(if (has-o o :imm9a) `(set-gr r3 (wrap 64 (+ a (imm9a))) (gnat r3)) nil))))
(defia64 ("stfs" "stfd" "stf8" "stfe" "stf") (:mr3 :f2) (stf-body %c %m %o))
(defia64 ("stfs" "stfd" "stf8" "stfe" "stf") (:mr3 :f2 :imm9a) (stf-body %c %m %o))
