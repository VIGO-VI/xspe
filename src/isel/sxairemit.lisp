;;;; sxairemit.lisp - the SX guest onto AIR: the generated emitter.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The plans are sxair.lisp's. This file turns each plan into a case of
;;;; PRESENT::SXAIR-EMIT, the function the presenter calls at run time. The
;;;; presenter loads before src/isel (src/files.cmake), so the function is in
;;;; its package and is defined here, after the plans.

(in-package :isel)

(defmacro define-sxair-emitters ()
  (let ((cases nil))
    (dolist (op *sx-air-ops*)
      (dolist (kind *sx-air-kinds*)
        (let ((plan (sx-air-plan op kind)))
          (push `((and (eq op ,op) (eql kind ,kind))
                  ,(if plan
                       (sx-air-plan-form plan)
                       `(present::sxb-unsupported
                         ,(format nil "sxair: no plan for ~(~A~) at kind ~D" op kind))))
                cases))))
    `(defun present::sxair-emit (state type op kind a b)
       "the AIR id of neutral OP at SX kind KIND on A and B, or a refusal naming the gap"
       (declare (ignorable state type op kind a b))
       (cond ,@(nreverse cases)
             (t (present::sxb-unsupported "sxair: the operation is not in the guest"))))))

(define-sxair-emitters)
