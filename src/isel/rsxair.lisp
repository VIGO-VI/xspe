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
;;;; precision, a result's scale and precision: fp.lisp's DEFLANEs) and the
;;;; vector functions (vp.lisp's and fp.lisp's DEFVECs, shade.lisp's masked
;;;; write) are covered by the shared guest reading in guest-rsx.lisp, with
;;;; this file's AIR host table and AIR vector cost; rsxspv.lisp uses the same
;;;; passes with its SPIR-V table. A host op the AIR builder cannot write is
;;;; not a tile (air.lisp's *AIR-EMIT-OPS*), so the cover cannot choose one.

(in-package :isel)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (export '(rsx-air-tiles rsx-air-host rsx-air-plans print-rsxair-plans
            *rsx-air-lanes* *rsx-air-vecs* rsx-air-lane-tiles rsx-air-lane-leaf-p
            rsx-air-lane-host rsx-air-lane-plan rsx-air-lane-plan-value rsx-air-lane-uncovered
            rsx-air-lane-body rsx-air-vec-cost rsx-air-vec-plan rsx-air-vec-value))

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

  ;; PLAN-SSA-KINDS is tile.lisp's, shared with the SX and SPU AIR pairs.

  (defun rsx-air-plans ()
    "for each RSX shader operation: (isa name cost ssa sources) with the SSA
     plan over lane leaves (sources, integer constants), or cost nil
     (LANE-TILINGS on the AIR float tiles)"
    (let ((*tile-index* nil))
      (loop for isa in *rsx-shader-isas*
            append (let ((ts (lane-tilings (isa-insn-list isa) #'rsx-lane-map (rsx-air-host) :f32)))
                     (mapcar (lambda (insn)
                               (let ((x (assoc insn ts)))
                                 (if x
                                     (destructuring-bind (i cost plan params sources) x
                                       (declare (ignore i))
                                       (list isa (insn-name insn) cost
                                             (and cost (plan-ssa-kinds plan))
                                             (mapcar #'cons params sources)))
                                     (list isa (insn-name insn) nil nil nil))))
                             (isa-insn-list isa))))))

  (defun rsx-air-emit-plans ()
    "the plan table with the guest sources in place of the tile params"
    (mapcar (lambda (p)
              (list (first p) (second p) (third p)
                    (and (fourth p) (sublis (fifth p) (fourth p)))
                    (fifth p)))
            (rsx-air-plans)))

  ;; ---- the lane and vector functions around an operation, with the AIR host ---------------------

  (defparameter *rsx-air-lanes* *rsx-lane-functions*
    "the RSX lane functions covered by AIR operations")
  (defparameter *rsx-air-vecs* *rsx-vec-functions*
    "the RSX vector functions covered by AIR operations")

  (defvar *rsx-air-lane-tiles* nil)

  (defun rsx-air-lane-tiles ()
    "the AIR float tiles under *AIR-FENV*, the integer tiles, and the bitcasts between a float
     lane and its bits"
    (or *rsx-air-lane-tiles*
        (setq *rsx-air-lane-tiles*
              (append (air-float-tiles *air-fenv*) (air-int-tiles)
                      (remove nil (list (air-tile "bitcast" :u32 '(:f32) :lanes 1)
                                        (air-tile "bitcast" :f32 '(:u32) :lanes 1)))))))

  (defun rsx-air-lane-leaf-p (expr kind leaves)
    "a lane variable as the float it is, a constant as either kind"
    (or (and (eq kind :f32) (member expr leaves))
        (and (member kind '(:f32 :u32)) (integerp expr))
        (and (eq kind :bool) (member expr '(0 1)))))

  (defun rsx-air-lane-host ()
    "the host table of the AIR lane and vector passes"
    (list :tiles #'rsx-air-lane-tiles :leaf-p #'rsx-air-lane-leaf-p :cost #'air-tile-cost
          :operand #'gpu-operand-value :emitter #'air-emit-step))

  (defun rsx-air-lane-body (name)
    "-> the parameters and the body of lane function NAME, the lane functions it calls inlined and
     float constants as their bits"
    (rsx-lane-body name))

  (defun rsx-air-lane-plan (name)
    "-> cost and plan of lane function NAME: its body covered as a v4f32 lane under the AIR tiles,
     its first parameter the lane, the others static"
    (rsx-lane-plan name (rsx-air-lane-host)))

  (defun rsx-air-lane-uncovered (plan &optional path)
    "the static tests on the way to the first choice of PLAN with no cover, or nil"
    (rsx-lane-uncovered plan path))

  (defun rsx-air-lane-plan-value (plan bindings)
    "PLAN's value on BINDINGS ((variable value) ...): each step the body of its AIR tile
     semantics, a static test evaluated"
    (rsx-lane-plan-value plan bindings (rsx-air-lane-tiles)))

  (defun rsx-air-vec-cost (op)
    "the AIR price of the vector plan's operations: a shuffle is a register permute (the SPIR-V
     cost model's free OpVectorShuffle), a select the AIR cost model's select"
    (ecase op (:shuffle 0)
              (:select (air-tile-cost "select" :f32))))

  (defun rsx-air-vec-plan (name)
    "-> cost, plan and parameters of vector function NAME (DEFVEC) under the AIR tiles"
    (rsx-vec-plan name (rsx-air-lane-host) #'rsx-air-vec-cost))

  (defun rsx-air-vec-value (plan bindings)
    "PLAN's value on BINDINGS ((variable value) ...): the vector operations by their meaning, a
     lane plan by its AIR tiles' bodies, a static test evaluated"
    (rsx-vec-value plan bindings #'rsx-air-lane-plan-value))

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
