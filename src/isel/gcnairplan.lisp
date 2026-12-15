;;;; gcnairplan.lisp - the GCN guest onto AIR: the generated emitter.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The plans are gcnair.lisp's. DEFINE-AIR-EMITTER turns each proved plan
;;;; into a case of GCNAIR-PLAN, the function a compute translator calls at run
;;;; time. A step's kinds are kept (PLAN-SSA-KINDS), so AIR-EMIT-STEP writes
;;;; each instruction at its own type; a leaf is resolved by the caller's LEAF
;;;; function, which gives the AIR id of the GCN operand it names.

(in-package :isel)

(eval-when (:compile-toplevel :load-toplevel :execute)
  ;; the GCN register files hold 32-bit patterns; an f32 plan's sources are bitcast from those
  ;; bits and its result back to them, as the AIR instructions require typed operands
  (defun gcnair-cast (kind lanes form)
    "FORM, an AIR id of bits, as the operand of KIND (bitcast to f32)"
    (if (eq kind :f32)
        `(isa.air::ais-cast sh ,(if (= lanes 4) 'isa.air::+aty-v4f32+ 'isa.air::+aty-f32+)
                            isa.air::+cast-bitcast+ ,form)
        form))
  (defun gcnair-uncast (kind lanes form)
    "FORM, the result of KIND (f32), as the 32-bit pattern the GCN register file holds"
    (if (eq kind :f32)
        `(isa.air::ais-cast sh ,(if (= lanes 4) 'isa.air::+aty-v4i32+ 'isa.air::+aty-i32+)
                            isa.air::+cast-bitcast+ ,form)
        form))
  (define-air-emitter gcnair-plan gcn-air-tilings (name kind cost ssa plan)
    :coerce gcnair-cast :result-coerce gcnair-uncast))
