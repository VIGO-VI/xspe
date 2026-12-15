;;;; spuair.lisp - SPU -> AIR: the SPU's lane maps covered by AIR operations.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The pair front-end of the SPU (src/isa/spu) as a guest and AIR
;;;; (src/isa/air) as a host, as spuspv.lisp is for SPIR-V. The guest reading
;;;; is guest-spu.lisp's, written once for both pairs; the host tiles are the
;;;; AIR host layer's integer set (air.lisp), priced by the AIR cost model
;;;; (src/isa/air/cost.lisp, from ucas). The cheapest cover of each 32-bit
;;;; lane map becomes a plan, and prove-spu-air checks every plan against the
;;;; SPU semantics, lane-wise, for every value of its operands.
;;;;
;;;; The float instructions stay on the SPU's own path: their lane maps are
;;;; binary64 expressions (spu-wide/spu-narrow, FADD/FMUL/FDIV/FSQRT/FCVT at
;;;; :F64), while the AIR host has only 32-bit lanes and its builder has no
;;;; binary64 type. Metal rejects double. A float lane map is therefore a
;;;; declared refusal, not a silent approximation in f32; it is tracked as a
;;;; separate SPU float follow-up.

(in-package :isel)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (export '(spu-air-tiles spu-air-host spu-air-tilings print-spu-air-tilings
            prove-spu-air print-spu-air-proofs))

  (defun spu-air-tiles (&optional (lanes 4))
    "the AIR host's integer and boolean tiles at LANES that the builder can write"
    (remove-if-not (lambda (tile) (assoc (getf tile :op) *air-emit-ops* :test #'equal))
                   (air-int-tiles lanes)))

  (defun spu-air-host (&optional (lanes 4))
    "the AIR host table for a lane of words, as spv.lisp's :spv-int is for SPIR-V"
    (list :tiles (lambda () (spu-air-tiles lanes))
          :leaf-p #'air-leaf-p
          :cost #'air-tile-cost
          :operand #'gpu-operand-value
          :emitter #'air-emit-step))

  (defun spu-air-tilings (&optional (lanes 4))
    "for each SPU 32-bit lane map: (name cost ssa plan), cost nil when the AIR
     tiles cover none (LANE-TILINGS), its lane variables back to the guest
     operands"
    (mapcar (lambda (x)
              (destructuring-bind (insn cost plan params args) x
                (let ((back (mapcar #'cons params args)))
                  (list (insn-name insn) cost (sublis back (and cost (plan-ssa-kinds plan)))
                        (and cost (sublis-leaves back plan))))))
            (lane-tilings (isa-insn-list 'isa.spu::spu) #'spu-lane-map (spu-air-host lanes) :u32)))

  (defun print-spu-air-tilings ()
    "the AIR coverings, one a line, then the count and the declared gaps"
    (let ((ts (spu-air-tilings)) (*print-pretty* nil))
      (dolist (x ts)
        (when (second x)
          (format t "~(~A~) [~D]~{ ~S~}~%" (first x) (second x) (third x))))
      (format t "spu -> air: ~D 32-bit lane maps, ~D covered by AIR operations~%"
              (length ts) (count-if #'second ts))
      (format t "not covered:~{ ~(~A~)~}~%" (mapcar #'first (remove-if #'second ts)))))

  (defun prove-spu-air ()
    "((name status microseconds) ...) for every SPU lane covering by AIR"
    (loop for (name cost ssa plan) in (spu-air-tilings)
          when plan
            collect (multiple-value-bind (r us)
                        (timed
                          (multiple-value-bind (params body args) (spu-lane-map (find-insn 'isa.spu::spu name))
                            (let ((host (catch 'unprovable
                                          (host-plan-expr (leaves-back plan (mapcar #'cons args params))
                                                          (spu-air-host)))))
                              (if (eq (car host) :unsupported)
                                  host
                                  (prove-same `(wrap 32 ,body) `(wrap 32 ,host)
                                              :fields (mapcar (lambda (p) (cons p 32)) params))))))
                      (list name r us))))

  (defun print-spu-air-proofs ()
    (prove-report "spu -> air" (prove-spu-air))))
