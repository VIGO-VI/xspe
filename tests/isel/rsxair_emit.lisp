;;;; rsxair_emit.lisp - the RSX AIR emitter finishes a module (isel_rsxair_emit).
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :isel)

(let* ((sh (isa.air:make-air-shader))
       (leaf (lambda (x)
               (declare (ignore x))
               (isa.air::ais-const-v4f32 sh #x3F800000 #x40000000 #x40400000 #x40800000)))
       (n 0))
  (isa.air::ais-begin-compute sh)
  (dolist (p (rsx-air-plans))
    (when (and (fourth p) (< n 3))
      (let ((v (rsxair-plan sh (second p) leaf)))
        (unless (and (integerp v) (/= v 0))
          (error "rsxair: no plan for ~A" (second p)))
        (incf n))))
  (unless (>= n 3) (error "rsxair: fewer than 3 plans"))
  (let ((len (isa.air::ais-finish sh)))
    (format t "rsxair: ~D plans emitted, module ~D bytes, failed ~D~%" n len (isa.air::ais-failed sh))
    (when (or (= len 0) (/= (isa.air::ais-failed sh) 0))
      (error "rsxair: the module did not finish"))))
