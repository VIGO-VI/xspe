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
  (defun spuair-plan-form (ssa)
    "the form that writes SSA's steps into the module of SH, a leaf through LEAF"
    `(let* (,@(mapcar (lambda (step)
                        (destructuring-bind (var op rkind okinds &rest args) step
                          (let ((form (air-emit-step (list* var op rkind okinds
                                                            (mapcar (lambda (a)
                                                                      (if (and (symbolp a)
                                                                               (char= (char (symbol-name a) 0) #\%))
                                                                          a
                                                                          `(funcall leaf ',a)))
                                                                    args))
                                                      'sh `(air-lane-code ,rkind 4))))
                            (list var form))))
                      ssa))
       ,(first (car (last ssa)))))

  (defmacro define-spuair-emitters ()
    (let ((cases nil))
      (dolist (p (spu-air-tilings))
        (destructuring-bind (name cost ssa plan) p
          (declare (ignore cost plan))
          (when ssa
            (push `(,name ,(spuair-plan-form ssa)) cases))))
      `(defun spuair-plan (sh name leaf)
         "the AIR id of SPU instruction NAME's covered plan on the ids LEAF gives, or 0"
         (declare (ignorable sh leaf))
         (case name ,@(nreverse cases) (otherwise 0)))))

  (define-spuair-emitters))
