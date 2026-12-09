;;;; qfloat.lisp - HVX's qfloat: the qf16 and qf32 elements, their sums, products and conversions.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; qfloat is HVX's intermediate format: a qf32 is a signed 24-bit
;;;; significand (bits 31-8, two's complement) and an 8-bit exponent (bits
;;;; 7-0, bias 127); a qf16 a signed 11-bit significand (bits 15-5) and a
;;;; 5-bit exponent (bias 15). An operation reads its operands (hf, sf, qf16,
;;;; qf32) as "unfloats" (QEMU's name: a value with the exponent it came
;;;; with), adds or multiplies them exactly, then rounds and saturates the
;;;; result into a qfloat. Facts from QEMU [QEMUHEX]
;;;; target/hexagon/mmvec/hvx_qfloat.c, mmvec_qfloat.h, macros.h (fQFADD,
;;;; fQFMPY, fPARSEQF_EXT, fCONVERT_*) and the softfloat parts they call
;;;; (fpu/softfloat-parts.c.inc canonicalize, addsub, mul;
;;;; softfloat-parts-addsub.c.inc add_normal, sub_normal), read and
;;;; written again here; the Qualcomm HVX PRM was not read.
;;;;
;;;;   legacy       V68-V73 (QEMU's qfloat_is_extended: V79 and later) is
;;;;                the legacy format, the only one here: the element is all
;;;;                there is (no extension bits). V79's extended qfloat (four
;;;;                more bits an element in the vector, LREQ) is refused (a
;;;;                later model's instructions run, then refuse)
;;;;   parse        an hf or sf: its exponent (the subnormals' the least
;;;;                normal one) and its value as softfloat canonicalizes it
;;;;                (zero, normal, denormal, infinity, NaN); a qf: the value
;;;;                of its significand with a 1 appended (sig * 2 + 1, half an
;;;;                ulp: legacy_parse_qf32/16)
;;;;   add, mpy     softfloat's exact sum (jammed beyond 64 bits) or product
;;;;                (jammed), then legacy_rnd_sat_qf: an exponent from the
;;;;                operands' (the larger, or their sum), saturation above
;;;;                and below, a rounding with thresholds of its own
;;;;   convert      a qf32 or qf16 to sf or hf: the value rounded to nearest
;;;;                even (core's fround-parts)
;;;;
;;;; Where QEMU's model of a case is an assert (it aborts, as QEMU
;;;; 11.2.0-rc1 does): a NaN operand of an add or a product, an infinity
;;;; minus an infinity, an infinity times zero (softfloat's NaN rules with a
;;;; zero float_status), a subnormal or infinite result reaching
;;;; legacy_round_n: the instruction is refused (+refused-hvx+), never a
;;;; result QEMU cannot vouch for. Those are QEMU idiosyncrasies (a crash),
;;;; the hardware's results there are *unverified*.
;;;;
;;;; A value in flight is one integer (ctil has no multiple values): a
;;;; parts (softfloat's FloatParts64) in bits 0-83, an unfloat's own fields
;;;; above (QP- and QU- below). The unfloat of every field zero is 0: QEMU's
;;;; INIT_UNFLOAT.

(in-package :isa.hexagon)

;;; ---- the packed values --------------------------------------------------------------------

;; parts: frac 63-0 (the binary point after bit 63), exp 79-64 (signed), class 82-80, sign 83
(defconstant +qc-zero+ 0)
(defconstant +qc-normal+ 1)
(defconstant +qc-denormal+ 2)                ; softfloat's float_class_denormal: a subnormal operand
(defconstant +qc-inf+ 3)
(defconstant +qc-nan+ 4)
(defmacro qp-frac (p) `(ldb (byte 64 0) ,p))
(defmacro qp-exp (p) `(sext 16 (ldb (byte 16 64) ,p)))
(defmacro qp-cls (p) `(ldb (byte 3 80) ,p))
(defmacro qp-sign (p) `(ldb (byte 1 83) ,p))
(defmacro qp-make (cls sign exp frac)
  `(the (unsigned-byte 128)
        (logior (ldb (byte 64 0) ,frac) (ash (ldb (byte 16 0) ,exp) 64) (ash ,cls 80) (ash ,sign 83))))
(defmacro qp-parts (u) `(ldb (byte 84 0) ,u))
;; an unfloat: its parts, exp 99-84 (signed), inf 100, nan 101, sign 102 (QEMU's int, 0 or 1), zero 103
(defmacro qu-exp (u) `(sext 16 (ldb (byte 16 84) ,u)))
(defmacro qu-inf (u) `(ldb (byte 1 100) ,u))
(defmacro qu-nan (u) `(ldb (byte 1 101) ,u))
(defmacro qu-sign (u) `(ldb (byte 1 102) ,u))
(defmacro qu-zero (u) `(ldb (byte 1 103) ,u))
(defmacro qu-make (parts exp inf nan sign zero)
  `(the (unsigned-byte 128)
        (logior ,parts (ash (ldb (byte 16 0) ,exp) 84) (ash ,inf 100) (ash ,nan 101) (ash ,sign 102) (ash ,zero 103))))
;; the semantics write an unfloat's sign and exp (u.sign = !u.sign; v.exp = E_MIN_EXTQF16)
(define-setf-expander qu-sign (u)
  (let ((g (gensym "V")))
    (values nil nil (list g) `(progn (setq ,u (dpb (logand ,g 1) (byte 1 102) ,u)) ,g) `(qu-sign ,u))))
(define-setf-expander qu-exp (u)
  (let ((g (gensym "V")))
    (values nil nil (list g) `(progn (setq ,u (dpb (ldb (byte 16 0) ,g) (byte 16 84) ,u)) ,g) `(qu-exp ,u))))

;; is_unfloat_neg: the parts' sign, negated by the unfloat's
(defmacro qu-neg (u) `(logxor (qp-sign ,u) (qu-sign ,u)))
;; qfloat_unfloat_parts: the parts with the unfloat's sign applied
(defmacro qu-parts (u) `(logxor (qp-parts ,u) (ash (qu-sign ,u) 83)))

;;; ---- softfloat's parts ------------------------------------------------------------------------

;; FRAC >> C with the bits shifted out jammed into bit 0 (fracN(shrjam))
(defmacro qf-shrjam (frac c)
  (let ((f (gensym "F")) (n (gensym "C")))
    `(let ((,f ,frac) (,n ,c))
       (declare (type (unsigned-byte 64) ,f) (type (unsigned-byte 32) ,n))
       (cond ((= ,n 0) ,f)
             ((< ,n 64) (logior (ash ,f (- ,n)) (if (= (ldb (byte ,n 0) ,f) 0) 0 1)))
             (t (if (= ,f 0) 0 1))))))

;; the IEEE value RAW of WIDTH bits (EB exponent bits, FB fraction bits) canonicalized with a zero
;; float_status (canonicalize: a subnormal normalized, class denormal; an infinity or NaN keeps the
;; raw exponent)
(defmacro qf-canon (raw width eb fb)
  (let ((r (gensym "R")) (e (gensym "E")) (f (gensym "F")) (s (gensym "S"))
        (bias (1- (ash 1 (1- eb)))) (emax (1- (ash 1 eb))) (shift (- 63 fb)))
    `(let* ((,r ,raw) (,s (ldb (byte 1 ,(1- width)) ,r)) (,e (ldb (byte ,eb ,fb) ,r)) (,f (ldb (byte ,fb 0) ,r)))
       (cond ((and (= ,e 0) (= ,f 0)) (qp-make +qc-zero+ ,s 0 0))
             ((= ,e 0)
              (let ((n (clz 64 ,f)))
                (qp-make +qc-denormal+ ,s (- ,(+ (- shift bias) 1) n) (wrap 64 (ash ,f n)))))
             ((and (= ,e ,emax) (= ,f 0)) (qp-make +qc-inf+ ,s ,emax 0))
             ((= ,e ,emax) (qp-make +qc-nan+ ,s ,emax (ash ,f ,shift)))
             (t (qp-make +qc-normal+ ,s (- ,e ,bias) (logior (ash ,f ,shift) #x8000000000000000)))))))

(defmacro qc-normals-p (c) `(or (= ,c +qc-normal+) (= ,c +qc-denormal+)))

;; parts64_addsub (A + B) with a zero float_status: exact but for the bits jammed; the cases QEMU
;; asserts on (a NaN: pick_nan with no propagation rule; inf - inf: default_nan with no pattern) refused
(defhexfn (qf-addsub (unsigned-byte 128)) ((a (unsigned-byte 128)) (b (unsigned-byte 128)))
  (let ((ac (qp-cls a)) (bc (qp-cls b)) (as (qp-sign a)) (bs (qp-sign b))
        (ae (qp-exp a)) (be (qp-exp b)) (af (qp-frac a)) (bf (qp-frac b)))
    (declare (type (signed-byte 32) ae be) (type (unsigned-byte 64) af bf))
    (when (or (= ac +qc-nan+) (= bc +qc-nan+)) (refuse +refused-hvx+))
    (cond
      ((/= as bs)
       (cond
         ((and (qc-normals-p ac) (qc-normals-p bc))
          ;; sub_normal
          (let ((d (- ae be)) (s as) (e ae) (f 0))
            (declare (type (signed-byte 32) d e) (type (unsigned-byte 64) f) (type (unsigned-byte 1) s))
            (cond ((> d 0) (setq f (wrap 64 (- af (qf-shrjam bf d)))))
                  ((< d 0) (setq e be s (logxor s 1) f (wrap 64 (- bf (qf-shrjam af (- d))))))
                  ((< af bf) (setq f (- bf af) s (logxor s 1)))
                  (t (setq f (- af bf))))
            (if (= f 0)
                (qp-make +qc-zero+ 0 e 0)              ; exact: the sign of round-to-nearest
                (let ((n (clz 64 f))) (qp-make ac s (- e n) (wrap 64 (ash f n)))))))
         ((and (= ac +qc-zero+) (= bc +qc-zero+)) (qp-make ac 0 ae af))
         ((and (= ac +qc-inf+) (= bc +qc-inf+)) (refuse +refused-hvx+) 0)
         ((= ac +qc-inf+) a)
         ((= bc +qc-inf+) b)
         ((= bc +qc-zero+) a)
         (t b)))
      ((and (qc-normals-p ac) (qc-normals-p bc))
       ;; add_normal
       (let ((d (- ae be)) (e ae) (x af) (y bf))
         (declare (type (signed-byte 32) d e) (type (unsigned-byte 64) x y))
         (cond ((> d 0) (setq y (qf-shrjam y d)))
               ((< d 0) (setq x (qf-shrjam x (- d)) e be)))
         (let ((sum (+ x y)))
           (if (>= sum (ash 1 64))
               (qp-make ac as (+ e 1) (logior (qf-shrjam (wrap 64 sum) 1) #x8000000000000000))
               (qp-make ac as e sum)))))
      ((and (= ac +qc-zero+) (= bc +qc-zero+)) a)
      ((or (= ac +qc-inf+) (= bc +qc-inf+)) (qp-make +qc-inf+ as ae af))
      ((= bc +qc-zero+) a)
      (t b))))

;; parts64_mul with a zero float_status; inf * 0 and a NaN refused (QEMU asserts)
(defhexfn (qf-mul (unsigned-byte 128)) ((a (unsigned-byte 128)) (b (unsigned-byte 128)))
  (let ((ac (qp-cls a)) (bc (qp-cls b)) (s (logxor (qp-sign a) (qp-sign b))))
    (cond
      ((and (qc-normals-p ac) (qc-normals-p bc))
       (let* ((p (* (qp-frac a) (qp-frac b)))
              (f (logior (ldb (byte 64 64) p) (if (= (ldb (byte 64 0) p) 0) 0 1)))
              (e (+ (qp-exp a) (qp-exp b) 1)))
         (declare (type (unsigned-byte 64) f) (type (signed-byte 32) e))
         (if (logbitp 63 f)
             (qp-make +qc-normal+ s e f)
             (qp-make +qc-normal+ s (- e 1) (wrap 64 (+ f f))))))
      ((or (and (= ac +qc-inf+) (= bc +qc-zero+)) (and (= ac +qc-zero+) (= bc +qc-inf+))
           (= ac +qc-nan+) (= bc +qc-nan+))
       (refuse +refused-hvx+) 0)
      ((or (= ac +qc-inf+) (= bc +qc-inf+)) (qp-make +qc-inf+ s 0 0))
      (t (qp-make +qc-zero+ s 0 0)))))

;;; ---- parsing: hf, sf, qf16, qf32 to unfloats ---------------------------------------------------

;; parse_hf, parse_sf: the exponent (at least the least normal one), the canonical parts unsigned, the sign apart
(defmacro qf-parse-ieee (raw width eb fb)
  (let ((p (gensym "P")) (r (gensym "R")) (bias (1- (ash 1 (1- eb)))))
    `(let* ((,r ,raw) (,p (qf-canon ,r ,width ,eb ,fb)) (c (qp-cls ,p)))
       (qu-make (ldb (byte 83 0) ,p)
                (max (- (ldb (byte ,eb ,fb) ,r) ,bias) ,(- 1 bias))
                (if (= c +qc-inf+) 1 0) (if (= c +qc-nan+) 1 0) (ldb (byte 1 ,(1- width)) ,r)
                (if (= c +qc-zero+) 1 0)))))
(defhexfn (qf-parse-hf (unsigned-byte 128)) ((a (unsigned-byte 16))) (qf-parse-ieee a 16 5 10))
(defhexfn (qf-parse-sf (unsigned-byte 128)) ((a (unsigned-byte 32))) (qf-parse-ieee a 32 8 23))

;; legacy_parse_qf32/16: the significand with a 1 appended, its magnitude normalized; the sign apart
(defmacro qf-parse-legacy (raw width eb bias mant)
  (let ((r (gensym "R")))
    `(let* ((,r ,raw)
            (sig (logior (sext ,(- width eb -1) (ldb (byte ,(- width eb -1) ,(1- eb)) ,r)) 1))
            (mag (abs sig))
            (n (clz 32 mag))
            (ex (- (ldb (byte ,eb 0) ,r) ,bias)))
       (declare (type (unsigned-byte 32) mag))
       (qu-make (qp-make +qc-normal+ 0 (- (+ ex 31) n ,mant) (ash mag (+ 32 n)))
                ex 0 0 (ldb (byte 1 ,(1- width)) ,r) 0))))
(defhexfn (qf-parse-qf32 (unsigned-byte 128)) ((a (unsigned-byte 32))) (qf-parse-legacy a 32 8 127 23))
(defhexfn (qf-parse-qf16 (unsigned-byte 128)) ((a (unsigned-byte 16))) (qf-parse-legacy a 16 5 15 10))

;;; ---- rounding and saturation: legacy_rnd_sat_qf --------------------------------------------------

;; legacy_round_n: the rounded significand's numerator N, the rounded value N * 2^-(FRAC + 1), or with
;; HALF (returned in bit 0 of the high word: N + HALF * 2^64, N as a 64-bit two's complement) N * 2^-(FRAC + 2)
(defhexfn (qf-round-n (unsigned-byte 65))
    ((frac (unsigned-byte 64)) (sign (unsigned-byte 1)) (pexp (signed-byte 32)) (exp (signed-byte 32))
     (fb (unsigned-byte 8)) (adj (unsigned-byte 1)) (midpoint (unsigned-byte 1)))
  (let ((shift (+ 65 (- exp pexp) (- fb) adj)))
    (declare (type (signed-byte 32) shift))
    (cond
      ((>= shift 64) (if (= sign 1) #xFFFFFFFFFFFFFFFF 1))
      ((<= shift 0)
       (let ((m (wrap 64 (ash frac (- shift)))))
         (if (= sign 1) (wrap 64 (- m)) m)))
      (t
       (let* ((mask (1- (ash 1 shift)))
              (low (if (= sign 1) (logand (wrap 64 (- frac)) mask) (logand frac mask)))
              (base (if (= sign 1)
                        (- (* 4 (ash (wrap 64 (+ frac mask)) (- shift))))
                        (* 4 (ash frac (- shift))))))
         (declare (type (signed-byte 68) base))
         (cond
           ((= midpoint 1)
            (when (< shift 41) (refuse +refused-hvx+))   ; QEMU's g_assert
            (cond ((<= low (ash 3 (- shift 3))) (wrap 64 (+ base 1)))
                  ((<= low (ash 5 (- shift 3))) (logior (ash 1 64) (wrap 64 (+ base 2))))
                  (t (wrap 64 (+ base 3)))))
           ((<= low (ash 1 (- shift 1))) (wrap 64 (+ base 1)))
           (t (wrap 64 (+ base 3)))))))))

;; legacy_rnd_sat_qf: the parts P rounded into a qf of SIZE (32 or 16) bits at the exponent EXP
(defhexfn (qf-rnd-sat (unsigned-byte 32)) ((size (unsigned-byte 8)) (exp (signed-byte 32)) (p (unsigned-byte 128)))
  (let* ((fb (if (= size 32) 23 10)) (emax (if (= size 32) 128 16)) (emin (if (= size 32) -127 -15))
         (bias (if (= size 32) 127 15)) (mask (if (= size 32) #x7FFFFF #x3FF)) (eb (if (= size 32) 8 5))
         (cls (qp-cls p)) (sign (qp-sign p)) (pexp (qp-exp p)) (frac (qp-frac p))
         (neg2 (and (= sign 1) (= pexp (+ exp 1)) (= frac #x8000000000000000)))
         (ovf (and (/= cls +qc-zero+) (>= pexp (+ exp 1)) (not neg2)))
         (sig 0) (e 0))
    (declare (type (unsigned-byte 32) sig) (type (signed-byte 32) e))
    (cond
      ((= cls +qc-zero+) (return-from hex-sem 0))
      ((or (>= exp (+ emax 1)) (and ovf (= exp emax)))
       (setq sig (logand (wrap 32 (- sign 1)) mask) e (+ emax bias)))
      ((<= exp (- emin 2))
       (setq sig (logand (wrap 32 (- sign)) mask) e (+ emin bias)))
      (t
       ;; legacy_round_n asserts a normal value
       (unless (= cls +qc-normal+) (refuse +refused-hvx+))
       (let* ((adj (if (or (= exp (- emin 1)) (and ovf (< exp emax))) 1 0))
              (mid (if (and (= adj 0) (>= exp emin) (< exp emax)) 1 0))
              (r (mcall qf-round-n frac sign pexp exp fb adj mid))
              (half (ldb (byte 1 64) r))
              (n (ldb (byte 64 0) r))
              (m (if (logbitp 63 n) (wrap 64 (- n)) n)))
         (setq sig (logand (ash m (- (+ half 1))) mask))
         (when (= sign 1) (setq sig (wrap 32 (lognot sig))))
         (setq e (+ exp bias adj half)))))
    (wrap 32 (logior (ash (logior (ash sign fb) (logand sig mask)) eb) (ldb (byte eb 0) e)))))

;;; ---- the operations ----------------------------------------------------------------------------

;; V79's extended qfloat is not described yet: its instructions refuse
(defmacro qf-legacy-only ()
  `(when (>= (hex-version) 79) (refuse +refused-hvx+)))

;; fQFADD (legacy_qf_add): the exponent is the larger operand's, at least the other's significand's
(defhexfn (qf-add (unsigned-byte 32)) ((size (unsigned-byte 8)) (a (unsigned-byte 128)) (b (unsigned-byte 128)))
  (qf-legacy-only)
  (let* ((r (mcall qf-addsub (qu-parts a) (qu-parts b)))
         (exp (if (> (qu-exp a) (qu-exp b)) (max (qp-exp a) (qu-exp b)) (max (qp-exp b) (qu-exp a)))))
    (mcall qf-rnd-sat size exp r)))

;; fQFMPY (legacy_qf_mpy): the exponent is the operands' sum
(defhexfn (qf-mpy (unsigned-byte 32)) ((size (unsigned-byte 8)) (a (unsigned-byte 128)) (b (unsigned-byte 128)))
  (qf-legacy-only)
  (mcall qf-rnd-sat size (+ (qu-exp a) (qu-exp b)) (mcall qf-mul (qu-parts a) (qu-parts b))))

;; fCONVERT_QF32_TO_SF, _QF32_TO_HF, _QF16_TO_HF (legacy_conv_*): the value rounded to nearest even
(defmacro qf-conv (to u)
  (let ((v (gensym "U")))
    `(let ((,v ,u))
       (fround-parts ,to :rne (qu-sign ,v) (- (qp-exp ,v) 63) (qp-frac ,v)))))
(defhexfn qf32-to-sf ((a (unsigned-byte 32))) (qf-legacy-only) (qf-conv :f32 (mcall qf-parse-qf32 a)))
(defhexfn qf32-to-hf ((a (unsigned-byte 32))) (qf-legacy-only) (qf-conv :f16 (mcall qf-parse-qf32 a)))
(defhexfn qf16-to-hf ((a (unsigned-byte 32))) (qf-legacy-only) (qf-conv :f16 (mcall qf-parse-qf16 (wrap 16 a))))

;; qf_max_sf, qf_min_sf, qf_max_hf, qf_min_hf (hvx_ieee_fp.c): +NaN above +inf, -NaN below -inf (the
;; NaN operand itself), else the IEEE maximum or minimum (hvxfp.lisp)
(defmacro qf-minmax (fmt a b max)
  `(let ((pa (and (fnan-p ,fmt ,a) (= (fsign ,fmt ,a) 0))) (na (and (fnan-p ,fmt ,a) (= (fsign ,fmt ,a) 1)))
          (pb (and (fnan-p ,fmt ,b) (= (fsign ,fmt ,b) 0))) (nb (and (fnan-p ,fmt ,b) (= (fsign ,fmt ,b) 1))))
      (cond ((or pa nb) ,(if max a b))
            ((or pb na) ,(if max b a))
            (t ,(if max `(fmax ,fmt ,a ,b) `(fmin ,fmt ,a ,b))))))
(defhexfn qf-max-sf ((a (unsigned-byte 32)) (b (unsigned-byte 32))) (qf-minmax :f32 a b t))
(defhexfn qf-min-sf ((a (unsigned-byte 32)) (b (unsigned-byte 32))) (qf-minmax :f32 a b nil))
(defhexfn qf-max-hf ((a (unsigned-byte 32)) (b (unsigned-byte 32)))
  (let ((a (wrap 16 a)) (b (wrap 16 b))) (qf-minmax :f16 a b t)))
(defhexfn qf-min-hf ((a (unsigned-byte 32)) (b (unsigned-byte 32)))
  (let ((a (wrap 16 a)) (b (wrap 16 b))) (qf-minmax :f16 a b nil)))

;;; ---- the semantics' f-macros ----------------------------------------------------------------------
;;;
;;; An unfloat local (`unfloat u = fPARSEHF(...)`) is a variable of the type :unfloat (csem.lisp), its
;;; members sign and exp places (qu-sign, qu-exp); the element types qf16 and qf32 are csem's
;;; *cs-vec-members*. The extension bits (GET_VEXT, the AEXT arguments) are V79's: not read.

(defcprim fPARSEHF (a) (values `(mcall qf-parse-hf (wrap 16 ,(cs-expr a))) :unfloat))
;; fPARSESF: V81's USR.FPDAZ reads subnormals as zeros (is_daz_mode): V81 is extended qfloat, refused
(defcprim fPARSESF (a) (values `(mcall qf-parse-sf (wrap 32 ,(cs-expr a))) :unfloat))
(defcprim fPARSEQF_EXT (size v idx)
  (ecase size
    (16 (values `(mcall qf-parse-qf16 ,(cs-expr `(:index (:member ,v qf16) ,idx))) :unfloat))
    (32 (values `(mcall qf-parse-qf32 ,(cs-expr `(:index (:member ,v qf32) ,idx))) :unfloat))))
(defcprim is_unfloat_neg (u) (values `(qu-neg ,(cs-expr u)) :s32))
(defcprim hex_unfloat_zero () (values 0 :unfloat))
(defcrw INIT_UNFLOAT (u) `(:decl :unfloat ,u (hex_unfloat_zero)))
(defcprim E_MIN_EXTQF16 () (values -15 :s32))
(defcprim E_MIN_EXTQF32 () (values -255 :s32))

;; fQFADD(SIZE, V, A, B), fQFMPY: V's element i (the loop's) <- the rounded sum or product
(defcprim hex_qf_add (size a b) (values `(mcall qf-add ,size ,(cs-expr a) ,(cs-expr b)) :u32))
(defcprim hex_qf_mpy (size a b) (values `(mcall qf-mpy ,size ,(cs-expr a) ,(cs-expr b)) :u32))
(defcrw fQFADD (size v a b)
  `(:= (:index (:member ,v ,(if (= size 32) 'qf32 'qf16)) i) (hex_qf_add ,size ,a ,b)))
(defcrw fQFMPY (size v a b)
  `(:= (:index (:member ,v ,(if (= size 32) 'qf32 'qf16)) i) (hex_qf_mpy ,size ,a ,b)))

(defcprim fCONVERT_QF32_TO_SF (a aext) (declare (ignore aext)) (values `(mcall qf32-to-sf (wrap 32 ,(cs-expr a))) :u32))
(defcprim fCONVERT_QF32_TO_HF (a aext) (declare (ignore aext)) (values `(mcall qf32-to-hf (wrap 32 ,(cs-expr a))) :u16))
(defcprim fCONVERT_QF16_TO_HF (a aext) (declare (ignore aext)) (values `(mcall qf16-to-hf (wrap 32 ,(cs-expr a))) :u16))

(defcprim qf_max_sf (a b &rest ignore) (declare (ignore ignore)) (values `(mcall qf-max-sf (wrap 32 ,(cs-expr a)) (wrap 32 ,(cs-expr b))) :u32))
(defcprim qf_min_sf (a b &rest ignore) (declare (ignore ignore)) (values `(mcall qf-min-sf (wrap 32 ,(cs-expr a)) (wrap 32 ,(cs-expr b))) :u32))
(defcprim qf_max_hf (a b &rest ignore) (declare (ignore ignore)) (values `(mcall qf-max-hf (wrap 32 ,(cs-expr a)) (wrap 32 ,(cs-expr b))) :u16))
(defcprim qf_min_hf (a b &rest ignore) (declare (ignore ignore)) (values `(mcall qf-min-hf (wrap 32 ,(cs-expr a)) (wrap 32 ,(cs-expr b))) :u16))
