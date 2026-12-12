;;;; spuairemit.lisp - the SPU guest onto AIR: the generated emitter.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The plans are spuair.lisp's. DEFINE-AIR-EMITTER turns each plan into a
;;;; case of SPUAIR-PLAN, the function a compute translator calls at run time.
;;;; A step's result and operand kinds are kept (PLAN-SSA-KINDS), so
;;;; AIR-EMIT-STEP writes each instruction at its own type; a leaf is resolved
;;;; by the caller's LEAF function, which gives the AIR id of the SPU operand
;;;; it names.

(in-package :isel)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (define-air-emitter spuair-plan spu-air-tilings (name cost ssa plan)))
