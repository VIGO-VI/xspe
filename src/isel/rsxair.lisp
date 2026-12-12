;;;; rsxair.lisp - RSX programs -> AIR: each RSX shader operation covered by AIR operations, as plans.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The pair front-end of the RSX's vertex and fragment programs
;;;; (src/isa/rsx/vp.lisp, fp.lisp) as a guest and AIR (src/isa/air) as a
;;;; host, as rsxspv.lisp is for SPIR-V. The guest reading is guest-rsx.lisp's,
;;;; written once for both pairs; the host tiles are the AIR host layer's
;;;; float set (air.lisp) under the strict AIR float environment, priced by
;;;; the AIR cost model (src/isa/air/cost.lisp, from ucas). The cheapest cover
;;;; of each lane body becomes a plan.
;;;;
;;;; The lane functions around an operation (a source's modifiers and
;;;; precision, a result's scale and precision: fp.lisp's DEFLANEs) are
;;;; matched by rsxspv.lisp's lane and vector passes, which are written in the
;;;; core vocabulary and do not name SPIR-V; this file's host table is the
;;;; only SPIR-V-to-AIR difference. A host op the AIR builder cannot write is
;;;; not a tile (air.lisp's *AIR-EMIT-OPS*), so the cover cannot choose one.

(in-package :isel)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (export '(rsx-air-tiles rsx-air-host rsx-air-plans print-rsxair-plans))

  (defun rsx-air-tiles ()
    "the AIR host layer's float tiles under *AIR-FENV* that the builder can write"
    (remove-if-not (lambda (tile) (assoc (getf tile :op) *air-emit-ops* :test #'equal))
                   (air-float-tiles *air-fenv*)))

  (defun rsx-air-host ()
    "the AIR host table for a float lane, as rsxspv.lisp's spv-float-host is for SPIR-V"
    (list :tiles #'rsx-air-tiles
          :leaf-p #'air-leaf-p
          :cost #'air-tile-cost
          :operand #'gpu-operand-value
          :emitter #'air-emit-step))

  (defun rsx-air-plan-ssa (plan)
    "PLAN as steps (var op rkind okinds args...), a step repeated once. Unlike
     rsx-plan-ssa this keeps the kinds, because air-emit-step writes each step
     at its own result type."
    (let ((out nil) (n 0) (seen nil))
      (labels ((emit (p)
                 (cond ((eq (car p) :leaf) (second p))
                       ((cdr (assoc p seen :test #'equal)))
                       (t (destructuring-bind (op rkind okinds &rest kids) (cdr p)
                            (let ((args (mapcar #'emit kids))
                                  (v (intern (format nil "%~D" (incf n)) :isel)))
                              (push (list* v op rkind okinds args) out)
                              (push (cons p v) seen)
                              v))))))
        (if (eq (car plan) :leaf)
            (list (list :leaf (second plan)))
            (progn (emit plan) (nreverse out))))))

  (defun rsx-air-plans ()
    "for each RSX shader operation: (isa name cost ssa sources) with the SSA
     plan over lane leaves (sources, integer constants), or cost nil
     (LANE-TILINGS on the AIR float tiles)"
    (loop for isa in *rsx-shader-isas*
          append (let ((ts (lane-tilings (isa-insn-list isa) #'rsx-lane-map (rsx-air-host) :f32)))
                   (mapcar (lambda (insn)
                             (let ((x (assoc insn ts)))
                               (if x
                                   (destructuring-bind (i cost plan params sources) x
                                     (declare (ignore i))
                                     (list isa (insn-name insn) cost
                                           (and cost (rsx-air-plan-ssa plan))
                                           (mapcar #'cons params sources)))
                                   (list isa (insn-name insn) nil nil nil))))
                           (isa-insn-list isa)))))

  (defun print-rsxair-plans ()
    "the covered operations, one a line, then the count"
    (let ((ps (rsx-air-plans)) (*print-pretty* nil))
      (dolist (p ps)
        (when (third p)
          (format t "~(~A ~A~) [~D]~{ ~S~}~%" (first p) (second p) (third p)
                  (sublis (mapcar (lambda (s) (cons (car s) (list* (intern (string-downcase (symbol-name (car (cdr s)))) :keyword)
                                                                  (cddr s))))
                                  (fifth p))
                          (fourth p)))))
      (dolist (isa *rsx-shader-isas*)
        (let ((mine (remove isa ps :key #'first :test-not #'eq)))
          (format t "~(~A~): ~D operations, ~D covered by AIR operations; by hand:~{ ~(~A~)~}~%"
                  isa (length mine) (count-if #'third mine)
                  (mapcar #'second (remove-if #'third mine))))))))
