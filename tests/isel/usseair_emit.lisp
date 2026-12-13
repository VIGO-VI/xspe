;;;; usseair_emit.lisp - the USSE AIR emitter finishes a module (isel_usseair_emit).
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :isel)

(defun usseair-test-static-p (ssa)
  "1 when SSA has a static choice step"
  (let ((found nil))
    (dolist (s ssa) (when (eq (second s) :static) (setq found t)))
    found))

(let* ((sh (isa.air:make-air-shader))
       (leaf (lambda (x)
               (declare (ignore x))
               (isa.air::ais-const-v4f32 sh #x3F800000 #x40000000 #x40400000 #x40800000)))
       (n 0))
  (isa.air::ais-begin-compute sh)
  (dolist (p (usseair-plans))
    (when (and (fourth p) (not (usseair-test-static-p (fourth p)))
               (every (lambda (s) (assoc (second s) *air-emit-ops* :test #'equal)) (fourth p))
               (< n 3))
      (let ((v (usseair-plan sh (first p) leaf 0 0)))
        (unless (and (integerp v) (/= v 0))
          (error "usseair: no plan for ~A" (first p)))
        (incf n))))
  (unless (>= n 3) (error "usseair: fewer than 3 plans"))
  (let ((len (isa.air::ais-finish sh)))
    (format t "usseair: ~D plans emitted, module ~D bytes, failed ~D~%" n len (isa.air::ais-failed sh))
    (when (or (= len 0) (/= (isa.air::ais-failed sh) 0))
      (error "usseair: the module did not finish"))))
