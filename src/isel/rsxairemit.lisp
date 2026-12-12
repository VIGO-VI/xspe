;;;; rsxairemit.lisp - the RSX guest onto AIR: the generated emitter.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The plans are rsxair.lisp's. DEFINE-AIR-EMITTER turns each plan into a
;;;; case of RSXAIR-PLAN, the function a vertex translator calls at run time.
;;;; A step's kinds are kept (PLAN-SSA-KINDS), so AIR-EMIT-STEP writes each
;;;; instruction at its own type; a leaf is resolved by the caller's LEAF
;;;; function, which gives the AIR id of the RSX operand it names.

(in-package :isel)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (define-air-emitter rsxair-plan rsx-air-emit-plans (isa name cost ssa sources)))
