;;;; cost.lisp - every described wasm instruction is priceable by the generic CPU model.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; There is no measured wasm engine model in the build's default: a host
;;;; with no model is priced by the semantic kinds of its instruction bodies
;;;; against GENERIC-CPU (src/isa/wasm/cost.lisp), so this test checks that
;;;; every described instruction with semantics yields kinds that model
;;;; prices. The measured engine models (cost/jsc.lisp, cost/v8.lisp) load
;;;; too and must agree on the same rows.

(in-package :isa.wasm)

(let ((n 0) (bad 0) (kinds nil))
  (dolist (i (isa-insn-list 'wasm))
    (when (insn-body i)
      (multiple-value-bind (e kind) (wasm-insn-cost i)
        (incf n)
        (cond (e (when kind (pushnew kind kinds)))
              (t (incf bad) (format t "UNPRICED ~A~%" (insn-name i)))))))
  (format t "~D instructions, ~D kinds~%" n (length kinds))
  (format t "kinds: ~{~A~^ ~}~%" (sort (mapcar #'symbol-name kinds) #'string<))
  (format t "~D unpriced~%" bad)
  (unless (= bad 0)
    (error "some described wasm instructions have no price")))
