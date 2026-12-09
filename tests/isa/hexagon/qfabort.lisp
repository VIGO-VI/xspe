;;;; qfabort.lisp - the element pairs QEMU aborts on are the ones qfloat.lisp refuses.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; tests/sys/cdsp/qfabort.lisp (made by qfgen.py ref) lists the pairs (instruction, Vu's element,
;;;; Vv's element) of qfgen.py's tables on which QEMU 11.2.0-rc1 aborts; cdsp_qf checks the others
;;;; against QEMU's output. Here each listed pair, through the element operation of its instruction
;;;; (fQFADD or fQFMPY of the parsed operands), must refuse (+refused-hvx+).

(in-package :isa.hexagon)

;; name -> (operation, result size, Vu's type, Vv's type)
(defparameter *qf-ops*
  '(("V6_vadd_hf" :add 16 :hf :hf) ("V6_vadd_qf16" :add 16 :qf16 :qf16) ("V6_vadd_qf16_mix" :add 16 :qf16 :hf)
    ("V6_vadd_qf32" :add 32 :qf32 :qf32) ("V6_vadd_qf32_mix" :add 32 :qf32 :sf) ("V6_vadd_sf" :add 32 :sf :sf)
    ("V6_vsub_hf" :sub 16 :hf :hf) ("V6_vsub_qf16" :sub 16 :qf16 :qf16) ("V6_vsub_qf16_mix" :sub 16 :qf16 :hf)
    ("V6_vsub_qf32" :sub 32 :qf32 :qf32) ("V6_vsub_qf32_mix" :sub 32 :qf32 :sf) ("V6_vsub_sf" :sub 32 :sf :sf)
    ("V6_vmpy_qf16" :mpy 16 :qf16 :qf16) ("V6_vmpy_qf16_hf" :mpy 16 :hf :hf) ("V6_vmpy_qf16_mix_hf" :mpy 16 :qf16 :hf)
    ("V6_vmpy_qf32" :mpy 32 :qf32 :qf32) ("V6_vmpy_qf32_sf" :mpy 32 :sf :sf) ("V6_vmpy_qf32_hf" :mpy 32 :hf :hf)
    ("V6_vmpy_qf32_mix_hf" :mpy 32 :qf16 :hf) ("V6_vmpy_qf32_qf16" :mpy 32 :qf16 :qf16)))

(defun qf-refuses-p (m name u v)
  "does the element operation of NAME on U and V refuse, in model M?"
  (let* ((e (or (cdr (assoc name *qf-ops* :test #'string=)) (error "qfabort: ~A?" name)))
         (cpu (make-hexagon))
         (parse (lambda (ty x)
                  (funcall (mfn m (ecase ty (:hf "QF-PARSE-HF") (:sf "QF-PARSE-SF")
                                    (:qf16 "QF-PARSE-QF16") (:qf32 "QF-PARSE-QF32")))
                           cpu x)))
         (a (funcall parse (third e) u))
         (b (funcall parse (fourth e) v)))
    ;; vsub: the second operand's unfloat sign flipped (v.sign = !v.sign)
    (when (eq (first e) :sub) (setq b (logxor b (ash 1 102))))
    (funcall (mfn m (if (eq (first e) :mpy) "QF-MPY" "QF-ADD")) cpu (second e) a b)
    (= (hex-refused cpu) +refused-hvx+)))

;; a model of V68-V78, whose qfloat is QEMU's legacy one (V79's extended one refuses every element)
(let ((m (find-if (lambda (m) (<= 68 (model-prop (intern (symbol-name m) :isa.hexagon) :version) 78))
                  (hexagon-models)))
      (bad 0))
  (unless m (error "qfabort: the build has no model of V68-V78"))
  (dolist (c *qf-aborts*)
    (incf *checks*)
    (unless (qf-refuses-p m (first c) (second c) (third c))
      (incf bad)
      (when (< bad 20) (format t "qfabort: ~A #x~X #x~X: QEMU aborts, not refused~%" (first c) (second c) (third c)))))
  (setq *fails* (+ *fails* bad))
  (format t "qfabort: ~D pairs, ~D not refused~%" (length *qf-aborts*) bad))
