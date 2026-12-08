;;;; int.lisp - IA-64 integer instructions: the ALU (A-type), compares and tests, shifts, deposit and extract, the moves of the I- and X-units.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Each body follows the Operation of its instruction in [ITANIUM] Vol. 3,
;;;; 2.2 (named in its comment). The NaT bits (Vol. 1, 4.4.4): an ALU
;;;; result's NaT is the OR of its sources' NaTs; a compare or a test with
;;;; a NaT source writes its predicates as its compare type says (Table
;;;; 2-15). Every GR target is checked (check_target_register): GR0 or a
;;;; stacked register past the frame is an Illegal Operation fault.

(in-package :isa.ia64)

;;; ---- the ALU ---------------------------------------------------------------

;; add: register form, and r2 + r3 + 1 (A1)
(defia64 ("add") (:r1 :r2 :r3)
  (check-gr-target r1)
  (set-gr r1 (wrap 64 (+ (gr r2) (gr r3))) (logior (gnat r2) (gnat r3))))
(defia64 ("add") (:r1 :r2 :r3 :c1)
  (check-gr-target r1)
  (set-gr r1 (wrap 64 (+ (gr r2) (gr r3) 1)) (logior (gnat r2) (gnat r3))))
;; adds (A4), addl (A5: r3 one of GR0-GR3)
(defia64 ("adds") (:r1 :imm14 :r3)
  (check-gr-target r1)
  (set-gr r1 (wrap 64 (+ (imm14) (gr r3))) (gnat r3)))
(defia64 ("addl") (:r1 :imm22 :r3_2)
  (check-gr-target r1)
  (set-gr r1 (wrap 64 (+ (imm22) (gr r3))) (gnat r3)))

;; sub: r2 - r3, r2 - r3 - 1, imm8 - r3 (A1, A3)
(defia64 ("sub") (:r1 :r2 :r3)
  (check-gr-target r1)
  (set-gr r1 (wrap 64 (- (gr r2) (gr r3))) (logior (gnat r2) (gnat r3))))
(defia64 ("sub") (:r1 :r2 :r3 :c1)
  (check-gr-target r1)
  (set-gr r1 (wrap 64 (- (gr r2) (gr r3) 1)) (logior (gnat r2) (gnat r3))))
(defia64 ("sub") (:r1 :imm8 :r3)
  (check-gr-target r1)
  (set-gr r1 (wrap 64 (- (imm8) (gr r3))) (gnat r3)))

;; addp4: the 32-bit sum, with bits 62:61 from r3's bits 31:30 (A1, A4)
(defmacro addp4-result (sum r3v)
  `(logior (wrap 32 ,sum) (ash (bit-field ,r3v 30 2) 61)))
(defia64 ("addp4") (:r1 :r2 :r3)
  (check-gr-target r1)
  (set-gr r1 (addp4-result (+ (gr r2) (gr r3)) (gr r3)) (logior (gnat r2) (gnat r3))))
(defia64 ("addp4") (:r1 :imm14 :r3)
  (check-gr-target r1)
  (set-gr r1 (addp4-result (+ (imm14) (gr r3)) (gr r3)) (gnat r3)))

;; shladd, shladdp4: r2 shifted by count2 (1-4) plus r3 (A2)
(defia64 ("shladd") (:r1 :r2 :cnt2a :r3)
  (check-gr-target r1)
  (set-gr r1 (wrap 64 (+ (ash (gr r2) (count2a)) (gr r3))) (logior (gnat r2) (gnat r3))))
(defia64 ("shladdp4") (:r1 :r2 :cnt2a :r3)
  (check-gr-target r1)
  (set-gr r1 (addp4-result (+ (ash (gr r2) (count2a)) (gr r3)) (gr r3)) (logior (gnat r2) (gnat r3))))

;; and, andcm, or, xor: register and imm8 forms (A1, A3)
(defmacro logic-op (m a b)
  (ecase m
    (:and `(logand ,a ,b))
    (:andcm `(logandc2 ,a ,b))
    (:or `(logior ,a ,b))
    (:xor `(logxor ,a ,b))))
(defia64 ("and" "andcm" "or" "xor") (:r1 :r2 :r3)
  (check-gr-target r1)
  (set-gr r1 (wrap 64 (logic-op %m (gr r2) (gr r3))) (logior (gnat r2) (gnat r3))))
(defia64 ("and" "andcm" "or" "xor") (:r1 :imm8 :r3)
  (check-gr-target r1)
  (set-gr r1 (wrap 64 (logic-op %m (imm8) (gr r3))) (gnat r3)))

;;; ---- compares and tests ------------------------------------------------------
;;;
;;; The compare types (Vol. 3, cmp, Table 2-15): the completers :unc, :and,
;;; :or, :or :andcm (or.andcm), or none (normal). A body gives REL, the
;;; relation's value, and NAT, 1 when a source is a NaT. p1 = p2 is an
;;; Illegal Operation fault when the qualifying predicate is 1, or always
;;; with unc; with unc and the predicate 0 both targets are cleared.

(defmacro pred-pair (c rel nat)
  (let ((r (gensym "REL")) (n (gensym "NAT")))
    `(let ((,r ,rel) (,n ,nat))
       ,(cond
          ((and (has-c c :or) (has-c c :andcm))
           `(when (and (= ,n 0) (= ,r 1)) (set-pred p1 1) (set-pred p2 0)))
          ((has-c c :or)
           `(when (and (= ,n 0) (= ,r 1)) (set-pred p1 1) (set-pred p2 1)))
          ((has-c c :and)
           `(when (or (= ,n 1) (= ,r 0)) (set-pred p1 0) (set-pred p2 0)))
          (t
           `(if (= ,n 1)
                (progn (set-pred p1 0) (set-pred p2 0))
                (progn (set-pred p1 ,r) (set-pred p2 (- 1 ,r)))))))))

;; the body of a compare or a test, qualified as Table 2-15 says (the
;; encoding's own qp handling: (:qp :self))
(defmacro compare-body (c rel nat)
  `(if (= (pred qp) 1)
       (if (= p1 p2)
           (raise :illegal)
           (pred-pair ,c ,rel ,nat))
       ,(if (has-c c :unc)
            `(if (= p1 p2)
                 (raise :illegal)
                 (progn (set-pred p1 0) (set-pred p2 0)))
            nil)))

;; the relation of a compare: CMP4 compares the low 32 bits, sign- or
;; zero-extended as the relation is signed or not (Vol. 3, cmp4)
(defmacro crel (c m a b)
  (let* ((w (if (eq m :cmp4) 32 64))
         (sa (if (= w 32) `(sext 32 (wrap 32 ,a)) `(sext 64 ,a)))
         (sb (if (= w 32) `(sext 32 (wrap 32 ,b)) `(sext 64 ,b)))
         (ua `(wrap ,w ,a)) (ub `(wrap ,w ,b)))
    (cond ((has-c c :eq) `(b2i (= ,ua ,ub)))
          ((has-c c :ne) `(b2i (/= ,ua ,ub)))
          ((has-c c :ltu) `(b2i (< ,ua ,ub)))
          ((has-c c :leu) `(b2i (<= ,ua ,ub)))
          ((has-c c :gtu) `(b2i (> ,ua ,ub)))
          ((has-c c :geu) `(b2i (>= ,ua ,ub)))
          ((has-c c :lt) `(b2i (< ,sa ,sb)))
          ((has-c c :le) `(b2i (<= ,sa ,sb)))
          ((has-c c :gt) `(b2i (> ,sa ,sb)))
          ((has-c c :ge) `(b2i (>= ,sa ,sb)))
          (t (error "CREL: no relation in ~S" c)))))

;; cmp, cmp4 (A6, A7, A8)
(defia64 ("cmp" "cmp4") (:p1 :p2 :r2 :r3) (:qp :self)
  (compare-body %c (crel %c %m (gr r2) (gr r3)) (logior (gnat r2) (gnat r3))))
(defia64 ("cmp" "cmp4") (:p1 :p2 :gr0 :r3) (:qp :self)
  (compare-body %c (crel %c %m 0 (gr r3)) (gnat r3)))
(defia64 ("cmp" "cmp4") (:p1 :p2 :imm8 :r3) (:qp :self)
  (compare-body %c (crel %c %m (wrap 64 (imm8)) (gr r3)) (gnat r3)))
(defia64 ("cmp4") (:p1 :p2 :imm8u4 :r3) (:qp :self)
  (compare-body %c (crel %c %m (wrap 64 (imm8)) (gr r3)) (gnat r3)))

;; tbit: bit pos6 of r3 (I16); tnat: r3's NaT (I17)
(defia64 ("tbit") (:p1 :p2 :r3 :pos6) (:qp :self)
  (compare-body %c (if (c? %c :nz) (bit-at (gr r3) pos6b) (- 1 (bit-at (gr r3) pos6b))) (gnat r3)))
(defia64 ("tnat") (:p1 :p2 :r3) (:qp :self)
  (compare-body %c (if (c? %c :nz) (gnat r3) (- 1 (gnat r3))) 0))

;;; ---- shifts, deposit, extract ----------------------------------------------

;; shl, shr, shr.u by a register (I7, I5): counts past 63 give 0 (or the
;; sign) [ITANIUM] Vol. 3, shl, shr
(defia64 ("shl") (:r1 :r2 :r3)
  (check-gr-target r1)
  (set-gr r1 (if (> (gr r3) 63) 0 (wrap 64 (ash (gr r2) (gr r3)))) (logior (gnat r2) (gnat r3))))
(defia64 ("shr") (:r1 :r3 :r2)
  (check-gr-target r1)
  (set-gr r1 (if (c? %c :u)
                 (if (> (gr r2) 63) 0 (ash (gr r3) (- (gr r2))))
                 (wrap 64 (ash (sext 64 (gr r3)) (- (min (gr r2) 63)))))
          (logior (gnat r2) (gnat r3))))

;; shrp: the 128-bit r2:r3 shifted right by count6 (I10)
(defia64 ("shrp") (:r1 :r2 :r3 :cnt6)
  (check-gr-target r1)
  (set-gr r1 (wrap 64 (ash (logior (ash (gr r2) 64) (gr r3)) (- count6d))) (logior (gnat r2) (gnat r3))))

;; extr, extr.u: len6 bits from pos6, sign- or zero-extended (I11); a
;; field past bit 63 is cut there
(defia64 ("extr") (:r1 :r3 :pos6 :len6)
  (check-gr-target r1)
  (let ((len (min (len6) (- 64 pos6b))))
    (set-gr r1 (if (c? %c :u)
                   (wrap 64 (bit-field (gr r3) pos6b len))
                   (wrap 64 (sext len (bit-field (gr r3) pos6b len))))
            (gnat r3))))

;; dep: the low len bits of the source into r3 (merge, I14 and I15) or into
;; zero (dep.z, I12 and I13), at pos6 (63 - cpos), a field past bit 63 cut
(defmacro deposit (base src pos len)
  (let ((p (gensym "P")) (l (gensym "L")))
    `(let* ((,p ,pos) (,l (min ,len (- 64 ,p))))
       (wrap 64 (dpb ,src (byte ,l ,p) ,base)))))
(defia64 ("dep") (:r1 :r2 :r3 :cpos6c :len4)
  (check-gr-target r1)
  (set-gr r1 (deposit (gr r3) (gr r2) (- 63 cpos6d) (len4)) (logior (gnat r2) (gnat r3))))
(defia64 ("dep") (:r1 :imm1 :r3 :cpos6b :len6)
  (check-gr-target r1)
  (set-gr r1 (deposit (gr r3) (wrap 64 (sext 1 s)) (- 63 cpos6b) (len6)) (gnat r3)))
(defia64 ("dep") (:r1 :r2 :cpos6a :len6)
  (check-gr-target r1)
  (set-gr r1 (deposit 0 (gr r2) (- 63 cpos6c) (len6)) (gnat r2)))
(defia64 ("dep") (:r1 :imm8 :cpos6a :len6)
  (check-gr-target r1)
  (set-gr r1 (deposit 0 (wrap 64 (imm8)) (- 63 cpos6c) (len6)) 0))

;;; ---- sign and zero extension, counts -----------------------------------------

;; sxt, zxt (I29)
(defia64 ("sxt1" "sxt2" "sxt4" "zxt1" "zxt2" "zxt4") (:r1 :r3)
  (check-gr-target r1)
  (let ((w (m-case %m ((:sxt1 :zxt1) 8) ((:sxt2 :zxt2) 16) (t 32))))
    (set-gr r1 (m-case %m ((:sxt1 :sxt2 :sxt4) (wrap 64 (sext w (wrap w (gr r3)))))
                       (t (wrap w (gr r3))))
            (gnat r3))))

;; czx1, czx2: the index of the first zero byte or halfword, from the left
;; (.l) or the right (.r); the count of elements when there is none (I29)
(defmacro czx-scan (x esize left)
  (let ((n (floor 64 esize)) (g (gensym "X")))
    `(let ((,g ,x))
       (cond ,@(loop for k below n
                     for pos = (if left (* esize (- n 1 k)) (* esize k))
                     collect `((= (bit-field ,g ,pos ,esize) 0) ,k))
             (t ,n)))))
(defia64 ("czx1" "czx2") (:r1 :r3)
  (check-gr-target r1)
  (set-gr r1 (m-case %m (:czx1 (czx-scan (gr r3) 8 (c? %c :l))) (t (czx-scan (gr r3) 16 (c? %c :l))))
          (gnat r3)))

;; popcnt (I9)
(defia64 ("popcnt") (:r1 :r3)
  (check-gr-target r1)
  (set-gr r1 (popcnt 64 (gr r3)) (gnat r3)))

;; clz (I9): a model with CPUID[4].cz
(defia64 ("clz") (:r1 :r3) (:feature :cz)
  (check-gr-target r1)
  (set-gr r1 (clz 64 (gr r3)) (gnat r3)))

;; mpy4: the product of the low 32 bits, unsigned; mpyshl4: the same
;; shifted left 32 (I2): a model with CPUID[4].x2
(defia64 ("mpy4") (:r1 :r2 :r3) (:feature :x2)
  (check-gr-target r1)
  (set-gr r1 (* (wrap 32 (gr r2)) (wrap 32 (gr r3))) (logior (gnat r2) (gnat r3))))
(defia64 ("mpyshl4") (:r1 :r2 :r3) (:feature :x2)
  (check-gr-target r1)
  (set-gr r1 (wrap 64 (ash (* (wrap 32 (gr r2)) (wrap 32 (gr r3))) 32)) (logior (gnat r2) (gnat r3))))

;;; ---- moves -------------------------------------------------------------------

;; movl (X2): the 64-bit immediate of the X and L slots
(defia64 ("movl") (:r1 :immu64)
  (check-gr-target r1)
  (set-gr r1 (wrap 64 (imm64)) 0))

;; mov r1=ip (I25): the bundle's address
(defia64 ("mov") (:r1 :ip)
  (check-gr-target r1)
  (set-gr r1 (insn-pc) 0))

;; mov r1=pr (I25): the 64 predicates
(defia64 ("mov") (:r1 :pr)
  (check-gr-target r1)
  (set-gr r1 (reg pr) 0))

;; mov pr=r2,mask17 (I23): the predicates of mask17's bits from r2; a NaT
;; r2 is a Register NaT Consumption fault. PR0 stays 1.
(defia64 ("mov") (:pr :r2 :imm17)
  (if (= (gnat r2) 1)
      (raise :nat-consumption)
      (let ((m (wrap 64 (mask17))))
        (set-reg pr (logior 1 (logior (logandc2 (reg pr) m) (logand (gr r2) m)))))))

;; mov pr.rot=imm44 (I24): the rotating predicates PR16-PR63 from imm44
(defia64 ("mov") (:pr.rot :imm44)
  (set-reg pr (logior (bit-field (reg pr) 0 16) (logand (wrap 64 (imm44)) #xFFFFFFFFFFFF0000))))
