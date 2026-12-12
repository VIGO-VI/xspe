;;;; sxspvemit.lisp - the SX guest onto SPIR-V: the generated emitter.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The plans are sxspv.lisp's. This file turns each plan into a case of
;;;; PRESENT::SXSPV-EMIT, the function the presenter calls at run time. The
;;;; presenter loads before src/isel (src/files.cmake), so the function is in
;;;; its package and is defined here, after the plans.

(in-package :isel)

(defmacro define-sxspv-emitters ()
  (let ((cases nil))
    (dolist (p (sx-spv-plans))
      (destructuring-bind (op kind plan) p
        (push `((and (eq op ,op) (eql kind ,kind)) ,(sx-spv-plan-form plan)) cases)))
    `(defun present::sxspv-emit (module type op kind a b)
       "the SPIR-V id of neutral OP at SX kind KIND on A and B, or 0 when the cover has no plan"
       (declare (ignorable module type op kind a b))
       (cond ,@(nreverse cases) (t 0)))))

(define-sxspv-emitters)
