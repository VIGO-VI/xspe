;;;; eusem.lisp - what gen 9's integer EU instructions compute on one 32-bit lane, in core's vocabulary, with their price.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; A form is one instruction with its types and modifiers, as the code generator writes it (euenc.lisp),
;;;; on one channel of SIMD8 or SIMD16: its sources are :u32 lanes (a D or UD register's dword) or :bool
;;;; lanes (a flag bit: 0 or 1). The isel host layer (src/isel/i915.lisp) makes a tile of each, and the
;;;; pair spvi915.lisp covers SPIR-V's integer operations with them, each plan proved by SAT.
;;;;
;;;;   (defi915-sem name (params) rkind (okinds) :cost n :emit (op cmod src1-negate src-type) [:max-exec n] body)
;;;;
;;;; :emit says how euenc.lisp writes the form: the opcode, the condition modifier (0 none, 1 z, 2 nz,
;;;; 3 g, 4 ge, 5 l, 6 le: Mesa's gen_enums.h; for math, its function), the last source negated (an add
;;;; that subtracts, a mov that negates), and the
;;;; sources' type ("ud" or "d"; the comparisons and sel's minimum and maximum read it). A :bool result
;;;; is the flag that a cmp writes; a :bool source is a predicate.
;;;;
;;;; Facts ([MESAINTEL] 26.3.1, src/intel/compiler/brw/brw_from_nir.cpp): shl, shr and asr read the low 5
;;;; bits of a 32-bit shift count (the comment on nir_op_ishl: 0x1f for all types but Q and UQ); the
;;;; minimum and maximum are sel with the condition modifier l and ge (emit_minmax); a 32-bit integer
;;;; product is mul (nir_op_imul; gen 9 has integer dword multiplication, intel_device_info.c's
;;;; GFX8_FEATURES); the quotient is math INT DIV QUOTIENT (function 12; the remainder 13, gen_enums.h),
;;;; whose signed remainder takes the dividend's sign ("the sign table for INT DIV in the Ivy Bridge
;;;; PRM"). A division by 0 or INT_MIN / -1 is undefined here, as in SPIR-V.
;;;;
;;;; :max-exec is the widest execution size the hardware takes the form in (no limit when absent): integer
;;;; division is SIMD8 only ([MESAINTEL] brw_lower_simd_width.cpp: "Integer division is limited to SIMD8 on
;;;; all generations"; a SIMD16 one gave lanes 8 to 15 other lanes' quotients on the UHD 630). A code
;;;; generator splits a wider one into SIMD8 halves; the EU guest refuses it (euexec.lisp).
;;;;
;;;; The price is the cycles the EU is busy issuing the instruction, from Mesa's model of gen 9
;;;; (brw_analysis_performance.cpp, instruction_desc for ver < 11, 32-bit types: db_1 + db_sx for one
;;;; SIMD8 instruction): 2 for the ALU forms, 26 for INT DIV.

(in-package :isa.i915)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defvar *i915-sems* nil "((name :params ... :rkind ... :okinds ... :cost ... :emit ... :body ...) ...)")

  (defun i915-sem-list () (reverse *i915-sems*))

  (defun i915-sem (name)
    (or (find name *i915-sems* :key #'first :test #'string=) (error "no EU semantics ~A (eusem.lisp)" name))))

(defmacro defi915-sem (name params rkind okinds &rest rest)
  (let ((cost (getf rest :cost 2)) (emit (getf rest :emit)) (max-exec (getf rest :max-exec 32))
        (body (car (last rest))))
    `(eval-when (:compile-toplevel :load-toplevel :execute)
       (setq *i915-sems* (cons '(,name :params ,params :rkind ,rkind :okinds ,okinds :cost ,cost :emit ,emit
                                       :max-exec ,max-exec :body ,body)
                               (remove ,name *i915-sems* :key #'first :test #'string=)))
       ,name)))

;;; ---- arithmetic and logic
(defi915-sem "add" (a b) :u32 (:u32 :u32) :emit ("add" 0 0 "ud") (wrap 32 (+ a b)))
(defi915-sem "add.neg" (a b) :u32 (:u32 :u32) :emit ("add" 0 1 "ud") (wrap 32 (- a b)))
(defi915-sem "mov.neg" (a) :u32 (:u32) :emit ("mov" 0 1 "d") (wrap 32 (- (sext 32 a))))
(defi915-sem "mul" (a b) :u32 (:u32 :u32) :emit ("mul" 0 0 "ud") (wrap 32 (* a b)))
(defi915-sem "and" (a b) :u32 (:u32 :u32) :emit ("and" 0 0 "ud") (logand a b))
(defi915-sem "or" (a b) :u32 (:u32 :u32) :emit ("or" 0 0 "ud") (logior a b))
(defi915-sem "xor" (a b) :u32 (:u32 :u32) :emit ("xor" 0 0 "ud") (logxor a b))
(defi915-sem "not" (a) :u32 (:u32) :emit ("not" 0 0 "ud") (wrap 32 (lognot a)))
(defi915-sem "shl" (a b) :u32 (:u32 :u32) :emit ("shl" 0 0 "ud") (wrap 32 (ash a (logand b 31))))
(defi915-sem "shr" (a b) :u32 (:u32 :u32) :emit ("shr" 0 0 "ud") (ash a (- (logand b 31))))
(defi915-sem "asr" (a b) :u32 (:u32 :u32) :emit ("asr" 0 0 "d") (wrap 32 (ash (sext 32 a) (- (logand b 31)))))

;;; ---- bits: CBIT counts the bits set (nir_op_bit_count), LZD the leading zeros, 32 of 0 (nir_op_uclz):
;;; [MESAINTEL] brw_from_nir.cpp; brw_analysis_performance.cpp prices them as the other ALU forms
(defi915-sem "cbit" (a) :u32 (:u32) :emit ("cbit" 0 0 "ud") (logcount a))
(defi915-sem "lzd" (a) :u32 (:u32) :emit ("lzd" 0 0 "ud") (- 32 (integer-length a)))

;;; ---- minimum and maximum: sel with a condition modifier
(defi915-sem "sel.l.ud" (a b) :u32 (:u32 :u32) :emit ("sel" 5 0 "ud") (if (< a b) a b))
(defi915-sem "sel.ge.ud" (a b) :u32 (:u32 :u32) :emit ("sel" 4 0 "ud") (if (>= a b) a b))
(defi915-sem "sel.l.d" (a b) :u32 (:u32 :u32) :emit ("sel" 5 0 "d") (if (< (sext 32 a) (sext 32 b)) a b))
(defi915-sem "sel.ge.d" (a b) :u32 (:u32 :u32) :emit ("sel" 4 0 "d") (if (>= (sext 32 a) (sext 32 b)) a b))

;;; ---- division: math INT DIV
(defi915-sem "math.quot.ud" (a b) :u32 (:u32 :u32) :cost 26 :max-exec 8 :emit ("math" 12 0 "ud")
  (if (= b 0) (undefined-behavior) (floor a b)))
(defi915-sem "math.rem.ud" (a b) :u32 (:u32 :u32) :cost 26 :max-exec 8 :emit ("math" 13 0 "ud")
  (if (= b 0) (undefined-behavior) (mod a b)))
(defi915-sem "math.quot.d" (a b) :u32 (:u32 :u32) :cost 26 :max-exec 8 :emit ("math" 12 0 "d")
  (if (or (= b 0) (and (= a #x80000000) (= b #xFFFFFFFF))) (undefined-behavior)
      (wrap 32 (truncate (sext 32 a) (sext 32 b)))))
(defi915-sem "math.rem.d" (a b) :u32 (:u32 :u32) :cost 26 :max-exec 8 :emit ("math" 13 0 "d")
  (if (or (= b 0) (and (= a #x80000000) (= b #xFFFFFFFF))) (undefined-behavior)
      (wrap 32 (rem (sext 32 a) (sext 32 b)))))

;;; ---- comparisons: cmp to a flag
(defi915-sem "cmp.z" (a b) :bool (:u32 :u32) :emit ("cmp" 1 0 "ud") (b2i (= a b)))
(defi915-sem "cmp.nz" (a b) :bool (:u32 :u32) :emit ("cmp" 2 0 "ud") (b2i (/= a b)))
(defi915-sem "cmp.l.ud" (a b) :bool (:u32 :u32) :emit ("cmp" 5 0 "ud") (b2i (< a b)))
(defi915-sem "cmp.le.ud" (a b) :bool (:u32 :u32) :emit ("cmp" 6 0 "ud") (b2i (<= a b)))
(defi915-sem "cmp.g.ud" (a b) :bool (:u32 :u32) :emit ("cmp" 3 0 "ud") (b2i (> a b)))
(defi915-sem "cmp.ge.ud" (a b) :bool (:u32 :u32) :emit ("cmp" 4 0 "ud") (b2i (>= a b)))
(defi915-sem "cmp.l.d" (a b) :bool (:u32 :u32) :emit ("cmp" 5 0 "d") (b2i (< (sext 32 a) (sext 32 b))))
(defi915-sem "cmp.le.d" (a b) :bool (:u32 :u32) :emit ("cmp" 6 0 "d") (b2i (<= (sext 32 a) (sext 32 b))))
(defi915-sem "cmp.g.d" (a b) :bool (:u32 :u32) :emit ("cmp" 3 0 "d") (b2i (> (sext 32 a) (sext 32 b))))
(defi915-sem "cmp.ge.d" (a b) :bool (:u32 :u32) :emit ("cmp" 4 0 "d") (b2i (>= (sext 32 a) (sext 32 b))))

;;; ---- predicates (flags) and a predicated sel
(defi915-sem "and.f" (a b) :bool (:bool :bool) :emit ("and" 0 0 "uw") (logand a b))
(defi915-sem "or.f" (a b) :bool (:bool :bool) :emit ("or" 0 0 "uw") (logior a b))
(defi915-sem "xor.f" (a b) :bool (:bool :bool) :emit ("xor" 0 0 "uw") (logxor a b))
(defi915-sem "not.f" (a) :bool (:bool) :emit ("xor" 0 0 "uw") (logxor a 1))
(defi915-sem "sel" (a b c) :u32 (:u32 :u32 :bool) :emit ("sel" 0 0 "ud") (if (= c 1) a b))
