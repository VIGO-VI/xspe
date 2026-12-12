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
  (define-air-emitter gcnair-plan gcn-air-tilings (name kind cost ssa plan)))
