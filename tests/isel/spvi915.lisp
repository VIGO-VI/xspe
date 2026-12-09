;;;; spvi915.lisp - SPIR-V's integer operations on gen 9's EU forms (src/isel/spvi915.lisp): every plan proved by SAT.
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :isel)

(multiple-value-bind (proved total results) (spvi915-prove-all)
  (let ((*print-pretty* nil))
    (dolist (r results)
      (format t "~A -> ~S (cost ~S, ~A)~%" (first r) (and (third r) (plan-ssa (third r))) (second r) (fourth r))))
  (format t "spv->i915 int: ~D/~D proved by SAT~%" proved total))
