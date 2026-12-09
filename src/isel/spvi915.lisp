;;;; spvi915.lisp - SPIR-V -> gen 9 EU: SPIR-V's integer operations covered by the EU's forms, each plan proved by SAT.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The pair of the GPU host XSPE_GPU=i915 for the shaders the presenter builds as SPIR-V (sx.lisp: the
;;;; texture decoders and detilers). Each operation of *SPVI915-INT-SPECS* is matched on the host table
;;;; :i915-scalar (i915.lisp, from src/isa/i915/eusem.lisp) by SPV-MATCH-INT-ON (spv.lisp): the cover
;;;; of its semantics, proved equal by SAT under its definedness; or one form proved equal. A plan is
;;;; a tree of EU forms; i915-tile-emit says how euenc.lisp writes each.
;;;;
;;;;   (spvi915-match op rkind okinds)   -> (values cost plan :proved), or nil nil :unmatched
;;;;   (spvi915-prove-all)               -> (values proved total ((op cost plan status) ...))

(in-package :isel)

;; the larger of two: taking Y when X < Y is taking Y when Y >= X (when X = Y the arms are equal), the
;; form sel.ge reads (eusem.lisp); true on any host
(defrewrite max-as-ge (x y) (if (= (b2i (< x y)) 1) y x) (if (= (b2i (>= y x)) 1) y x))

(eval-when (:compile-toplevel :load-toplevel :execute)
  (export '(spvi915-match spvi915-prove-all))

  (defparameter *spvi915-int-specs*
    '(("OpIAdd" :u32 (:u32 :u32)) ("OpISub" :u32 (:u32 :u32)) ("OpIMul" :u32 (:u32 :u32))
      ("OpSNegate" :u32 (:u32)) ("OpUDiv" :u32 (:u32 :u32)) ("OpSDiv" :u32 (:u32 :u32))
      ("OpUMod" :u32 (:u32 :u32)) ("OpSRem" :u32 (:u32 :u32))
      ("OpBitwiseAnd" :u32 (:u32 :u32)) ("OpBitwiseOr" :u32 (:u32 :u32)) ("OpBitwiseXor" :u32 (:u32 :u32))
      ("OpNot" :u32 (:u32))
      ("OpShiftLeftLogical" :u32 (:u32 :u32)) ("OpShiftRightLogical" :u32 (:u32 :u32))
      ("OpShiftRightArithmetic" :u32 (:u32 :u32))
      ("OpIEqual" :bool (:u32 :u32)) ("OpINotEqual" :bool (:u32 :u32))
      ("OpUGreaterThan" :bool (:u32 :u32)) ("OpUGreaterThanEqual" :bool (:u32 :u32))
      ("OpULessThan" :bool (:u32 :u32)) ("OpULessThanEqual" :bool (:u32 :u32))
      ("OpSGreaterThan" :bool (:u32 :u32)) ("OpSGreaterThanEqual" :bool (:u32 :u32))
      ("OpSLessThan" :bool (:u32 :u32)) ("OpSLessThanEqual" :bool (:u32 :u32))
      ("OpLogicalAnd" :bool (:bool :bool)) ("OpLogicalOr" :bool (:bool :bool))
      ("OpLogicalNotEqual" :bool (:bool :bool)) ("OpLogicalNot" :bool (:bool))
      ("OpSelect" :u32 (:bool :u32 :u32))
      ((glsl "UMin") :u32 (:u32 :u32)) ((glsl "UMax") :u32 (:u32 :u32))
      ((glsl "SMin") :u32 (:u32 :u32)) ((glsl "SMax") :u32 (:u32 :u32)))
    "the integer operations SX writes (sx.lisp), and the comparisons, logic and selection around them")

  (defun spvi915-match (op rkind okinds)
    (spv-match-int-on op rkind okinds (isel-host :i915-scalar)))

  (defun spvi915-prove-all ()
    (let* ((rs (mapcar (lambda (s) (destructuring-bind (op rk oks) s
                                     (multiple-value-bind (c plan status) (spvi915-match op rk oks)
                                       (list op c plan status))))
                       *spvi915-int-specs*)))
      (values (count :proved rs :key #'fourth) (length rs) rs))))
