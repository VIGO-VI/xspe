;;;; spuairemit.lisp - the SPU guest onto AIR: the generated emitter.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The plans are spuair.lisp's. This file turns each plan into a case of
;;;; SPUAIR-PLAN, the function a compute translator calls at run time. A
;;;; step's result and operand kinds are kept (PLAN-SSA-KINDS), so
;;;; air-emit-step writes each instruction at its own type; a leaf is
;;;; resolved by the caller's LEAF function, which gives the AIR id of the
;;;; SPU operand it names.

(in-package :isel)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defmacro define-spuair-emitters ()
    (let ((cases nil))
      (dolist (p (spu-air-tilings))
        (destructuring-bind (name cost ssa plan) p
          (declare (ignore cost plan))
          (when ssa
            (push `(,name ,(air-emit-plan-form ssa)) cases))))
      `(defun spuair-plan (sh name leaf)
         "the AIR id of SPU instruction NAME's covered plan on the ids LEAF gives, or 0"
         (declare (ignorable sh leaf))
         (case name ,@(nreverse cases) (otherwise 0)))))

  (define-spuair-emitters))
