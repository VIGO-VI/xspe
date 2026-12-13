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
  (defun rsx-air-source (form)
    "the form that reads source FORM from the SOURCES array"
    (if (and (consp form)
             (member (symbol-name (car form)) '("VP-SRC" "FP-SRC" "VP-SRCX" "FP-SRCX") :test #'string=))
        (let ((k (second form)))
          (if (member (symbol-name (car form)) '("VP-SRCX" "FP-SRCX") :test #'string=)
              `(isa.air::ais-swizzle sh (aref sources ,k) 0)
              `(aref sources ,k)))
        0))

  (define-air-emitter rsxair-plan rsx-air-emit-plans (isa name cost ssa sources)
    :params (sh plan sources) :kind plan :source rsx-air-source))
