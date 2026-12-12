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
    (dolist (p (sx-air-plans))
      (destructuring-bind (op kind plan) p
        (push `((and (eq op ,op) (eql kind ,kind)) ,(sx-air-plan-form plan)) cases)))
    `(defun present::sxair-emit (state type op kind a b)
       "the AIR id of neutral OP at SX kind KIND on A and B, or 0 when the cover has no plan"
       (declare (ignorable state type op kind a b))
       (cond ,@(nreverse cases) (t 0)))))

(define-sxair-emitters)
