;;;; grvexp.lisp - grv's expansions: a float kind as a graph of other kinds with its exact meaning, for a back end with no form of it.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; A back end whose host has no exact form of a float kind (gen 9's MATH is not correctly rounded; its cmp
;;;; of ne is unordered) still gives the kind its core meaning: the kind's node is made as an expansion,
;;;; a graph of kinds the host has, equal to the kind's meaning for every operand. Which kinds a back end
;;;; expands is decided when the kit is built (grvrules.lisp's GRV-HOST-KIND-PLANS: a kind with no plan and
;;;; an expansion here) and written in its plans file as GRV-EXPAND-SET, which fills *GRV-KIND-EXPAND*;
;;;; GRV-NODE makes the expansion in place of such a node (after folding: a kind on constants is folded).
;;;;
;;;;   fmad      fadd(fmul a b, c): two roundings (a host's MAD is fused: ffma)
;;;;   fmin2     select(flt b a, b, a); fmax2 select(flt a b, b, a): a compare and a blend, A when a NaN is
;;;;   fne       flt a b or flt b a (ordered, unequal)
;;;;   ffract    a - floor(a), the kind's two roundings
;;;;   fquant16  h2f(f2h(a))
;;;;   fdiv      integers: the significands' quotient by four integer divisions (26 bits and a sticky
;;;;             bit), rounded to nearest even, subnormal and overflowing results, the special operands
;;;;             (IEEE 754-2019 7.2 and 7.3; a NaN result the kit's quiet NaN, docs/float.md "NaN results")
;;;;   frcp      fdiv(1, a);  frsq  fdiv(1, fsqrt(a));  funpack-unorm8  fdiv(u2f(a & 255), 255)
;;;;   fpack-unorm8  fsat, * 255, then to the nearest integer, ties to even, from trunc and the fraction
;;;; Each is checked against GRV-FOLD of its kind on IEEE's special operands and random ones (isel_grvexp:
;;;; an expansion of constants folds to a constant), and run on the EU guest and the device
;;;; (tests/isa/i915/grvf*.lisp).

(in-package :isel)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defvar *grv-expansions* nil "(kind ...): the kinds grvexp.lisp expands")
  (defun grv-expansion-kinds () (reverse *grv-expansions*)))

(defmacro defgrv-expand (kind params &body body)
  "the expansion of KIND: BODY makes its nodes of the operands PARAMS (nodes) -> its value's node"
  (let ((fn (intern (format nil "GRV-EXPAND-~:@(~A~)" kind))))
    `(progn
       (eval-when (:compile-toplevel :load-toplevel :execute)
         (grv-kind-number ,kind)
         (pushnew ,kind *grv-expansions* :test #'string=))
       (defun ,fn ,params
         (declare (type u32 ,@params))
         ,@body))))

(defmacro gx (n) "the constant N" `(grv "const" :imm ,n))

;;; ---- comparisons, rounding, binary16

(defgrv-expand "fmad" (a b c) (grv "fadd" (grv "fmul" a b) c))
(defgrv-expand "fmin2" (a b) (grv "select" (grv "flt" b a) b a))
(defgrv-expand "fmax2" (a b) (grv "select" (grv "flt" a b) b a))
(defgrv-expand "fne" (a b) (grv "bor" (grv "flt" a b) (grv "flt" b a)))
(defgrv-expand "ffract" (a) (grv "fsub" a (grv "ffloor" a)))
(defgrv-expand "fquant16" (a) (grv "h2f" (grv "f2h" a)))

;;; ---- division

(defparameter *grvx-e* 0 "GRVX-NORM's exponent")
(defparameter *grvx-r* 0 "GRVX-DIV-STEP's remainder")

(defun grvx-sel (c a b) (declare (type u32 c a b)) (grv "select" c a b))

(defun grvx-norm (x)
  "the significand of the finite nonzero float X normalized to [2^23, 2^24) -> its node; the exponent
   (signed, the significand's unit 2^(e - 150)) in *GRVX-E*"
  (declare (type u32 x))
  (let* ((e (grv "and" (grv "shr" x (gx 23)) (gx 255)))
         (m (grv "and" x (gx #x7FFFFF)))
         (sub (grv "eq" e (gx 0)))
         (mf (grvx-sel sub m (grv "or" m (gx #x800000))))
         ;; a subnormal's leading zeros past the 8 of a normal significand (0 for a normal one)
         (sh (grvx-sel sub (grv "sub" (grv "clz" mf) (gx 8)) (gx 0))))
    (declare (type u32 e m sub mf sh))
    (setq *grvx-e* (grv "sub" (grvx-sel sub (gx 1) e) sh))
    (grv "shl" mf sh)))

(defun grvx-div-step (r mb k)
  "floor(R * 2^K / MB) and the remainder in *GRVX-R* (R < MB < 2^24, K <= 8)"
  (declare (type u32 r mb k))
  (let* ((n (grv "shl" r (gx k))) (q (grv "udiv" n mb)))
    (declare (type u32 n q))
    (setq *grvx-r* (grv "sub" n (grv "mul" q mb)))
    q))

(defun grvx-fdiv (a b)
  "A / B, binary32, rounded to nearest even, of integer kinds"
  (declare (type u32 a b))
  (let* ((s (grv "and" (grv "xor" a b) (gx #x80000000)))
         (aa (grv "and" a (gx #x7FFFFFFF))) (ab (grv "and" b (gx #x7FFFFFFF)))
         (nan-a (grv "ult" (gx #x7F800000) aa)) (nan-b (grv "ult" (gx #x7F800000) ab))
         (inf-a (grv "eq" aa (gx #x7F800000))) (inf-b (grv "eq" ab (gx #x7F800000)))
         (zero-a (grv "eq" aa (gx 0))) (zero-b (grv "eq" ab (gx 0)))
         (nan (grv "bor" (grv "bor" nan-a nan-b) (grv "bor" (grv "band" inf-a inf-b) (grv "band" zero-a zero-b))))
         (inf (grv "bor" inf-a zero-b)) (zero (grv "bor" zero-a inf-b))
         (ma (grvx-norm aa)) (ea *grvx-e*)
         (mb (grvx-norm ab)) (eb *grvx-e*)
         ;; ma * 2^25 / mb in four steps: 9, 8, 8 and 1 bits
         (q1 (grvx-div-step ma mb 8)) (r1 *grvx-r*)
         (q2 (grvx-div-step r1 mb 8)) (r2 *grvx-r*)
         (q3 (grvx-div-step r2 mb 8)) (r3 *grvx-r*)
         (q4 (grvx-div-step r3 mb 1)) (r4 *grvx-r*)
         (q (grv "or" (grv "or" (grv "shl" q1 (gx 17)) (grv "shl" q2 (gx 9))) (grv "or" (grv "shl" q3 (gx 1)) q4)))
         (sticky (grv "ne" r4 (gx 0)))
         ;; [2^25, 2^26): the significand, a guard bit and a round bit; the biased exponent e
         (big (grv "ule" (gx #x2000000) q))
         (m (grvx-sel big q (grv "shl" q (gx 1))))
         (e (grv "add" (grv "sub" ea eb) (grvx-sel big (gx 127) (gx 126))))
         ;; a subnormal result: shifted right 1 - e more (at most 31), the bits shifted out sticky
         (tiny (grv "slt" e (gx 1)))
         (shn (grv "sub" (gx 1) e))
         (sh (grvx-sel tiny (grvx-sel (grv "slt" shn (gx 31)) shn (gx 31)) (gx 0)))
         (lost (grv "and" m (grv "sub" (grv "shl" (gx 1) sh) (gx 1))))
         (st (grv "bor" sticky (grv "ne" lost (gx 0))))
         (m2 (grv "shr" m sh))
         (mant (grv "shr" m2 (gx 2)))
         (rb (grv "ne" (grv "and" m2 (gx 2)) (gx 0)))
         (st2 (grv "bor" st (grv "ne" (grv "and" m2 (gx 1)) (gx 0))))
         (up (grv "band" rb (grv "bor" st2 (grv "ne" (grv "and" mant (gx 1)) (gx 0)))))
         (mr (grv "add" mant (grvx-sel up (gx 1) (gx 0))))
         ;; the exponent field below the significand's unit bit: e - 1, or 0 for a subnormal
         (bits (grv "add" (grv "shl" (grvx-sel tiny (gx 0) (grv "sub" e (gx 1))) (gx 23)) mr))
         (ovf (grv "bor" (grv "band" (grv "bnot" tiny) (grv "slt" (gx 254) e))
                   (grv "ule" (gx #x7F800000) bits)))
         (fin (grv "or" s (grvx-sel ovf (gx #x7F800000) bits))))
    (declare (type u32 s aa ab nan-a nan-b inf-a inf-b zero-a zero-b nan inf zero ma ea mb eb q1 r1 q2 r2 q3 r3
                   q4 r4 q sticky big m e tiny shn sh lost st m2 mant rb st2 up mr bits ovf fin))
    (grvx-sel nan (gx #x7FC00000)
              (grvx-sel inf (grv "or" s (gx #x7F800000))
                        (grvx-sel zero s fin)))))

(defgrv-expand "fdiv" (a b) (grvx-fdiv a b))
(defgrv-expand "frcp" (a) (grvx-fdiv (gx #x3F800000) a))
(defgrv-expand "frsq" (a) (grvx-fdiv (gx #x3F800000) (grv "fsqrt" a)))
(defgrv-expand "funpack-unorm8" (a) (grvx-fdiv (grv "u2f" (grv "and" a (gx 255))) (gx #x437F0000)))

;;; ---- packing

(defgrv-expand "fpack-unorm8" (a)
  ;; fsat: 1 above 1, A above 0, else +0 (a NaN too); then * 255, exact below 2^24: the integer part and
  ;; the fraction, up when the fraction is above a half, or a half and the integer odd
  (let* ((c (grvx-sel (grv "flt" (gx #x3F800000) a) (gx #x3F800000) (grvx-sel (grv "flt" (gx 0) a) a (gx 0))))
         (x (grv "fmul" c (gx #x437F0000)))
         (r (grv "ftrunc" x)) (f (grv "fsub" x r)) (i (grv "f2u" r))
         (up (grv "bor" (grv "flt" (gx #x3F000000) f)
                  (grv "band" (grv "feq" f (gx #x3F000000)) (grv "ne" (grv "and" i (gx 1)) (gx 0))))))
    (declare (type u32 c x r f i up))
    (grv "add" i (grvx-sel up (gx 1) (gx 0)))))

;;; ---- the run time's dispatch

(defmacro grv-expand-case (kind a b c)
  "the expansion of KIND on A B C -> its node"
  `(case ,kind
     ,@(loop for k in (grv-expansion-kinds)
             collect (let ((n (length (grv-kind-prop k :params))))
                       `(,(grv-kind-number k)
                         (,(intern (format nil "GRV-EXPAND-~:@(~A~)" k)) ,@(subseq (list a b c) 0 n)))))
     (t 0)))

(defun grv-expand (kind a b c)
  "the expansion of node kind KIND on A B C (GRV-NODE, *GRV-KIND-EXPAND*)"
  (declare (type u32 kind a b c))
  (grv-expand-case kind a b c))

(defmacro grv-expand-set (&rest kinds)
  "the kinds KINDS (names) expanded: a back end's plans file sets them, at build time (a DEFPARAMETER's
   value) -> their count"
  `(progn ,@(loop for k in kinds collect `(setf (aref *grv-kind-expand* ,(grv-kind-number k)) 1)) ,(length kinds)))
