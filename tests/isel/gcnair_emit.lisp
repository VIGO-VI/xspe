;;;; gcnair_emit.lisp - the GCN AIR emitter finishes a module (isel_gcnair_emit).
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :isel)

(let* ((sh (isa.air:make-air-shader))
       (leaf (lambda (x)
               (declare (ignore x))
               (isa.air::ais-const-v4i32 sh 1 2 3 4)))
       (n 0))
  (isa.air::ais-begin-compute sh)
  (dolist (p (gcn-air-tilings))
    (when (and (fourth p) (< n 3))
      (let ((v (gcnair-plan sh (first p) leaf)))
        (unless (and (integerp v) (/= v 0))
          (error "gcnair: no plan for ~A" (first p)))
        (incf n))))
  (unless (>= n 3) (error "gcnair: fewer than 3 plans"))
  (let ((len (isa.air::ais-finish sh)))
    (format t "gcnair: ~D plans emitted, module ~D bytes, failed ~D~%" n len (isa.air::ais-failed sh))
    (when (or (= len 0) (/= (isa.air::ais-failed sh) 0))
      (error "gcnair: the module did not finish"))))
