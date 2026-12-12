;;;; spuair_emit.lisp - the SPU AIR emitter finishes a module (isel_spuair_emit).
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :isel)

(let* ((sh (isa.air:make-air-shader))
       (leaf (lambda (x) (declare (ignore x)) (isa.air::ais-const-v4i32 sh 1 2 3 4))))
  (isa.air::ais-begin-compute sh)
  (dolist (name '(isa.spu::a isa.spu::andc))
    (let ((v (spuair-plan sh name leaf)))
      (unless (and (integerp v) (/= v 0)) (error "spuair: no plan for ~A" name))))
  (let ((len (isa.air::ais-finish sh)))
    (format t "spuair: a and andc emitted, module ~D bytes, failed ~D~%" len (isa.air::ais-failed sh))
    (when (or (= len 0) (/= (isa.air::ais-failed sh) 0))
      (error "spuair: the module did not finish"))))
