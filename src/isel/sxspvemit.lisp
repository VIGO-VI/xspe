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
    (dolist (op *sx-spv-ops*)
      (dolist (kind *sx-spv-kinds*)
        (let ((plan (sx-spv-plan op kind)))
          (push `((and (eq op ,op) (eql kind ,kind))
                  ,(if plan
                       (sx-spv-plan-form plan)
                       `(present::sxb-unsupported
                         ,(format nil "sxspv: no plan for ~(~A~) at kind ~D" op kind))))
                cases))))
    `(defun present::sxspv-emit (module type op kind a b)
       "the SPIR-V id of neutral OP at SX kind KIND on A and B, or a refusal naming the gap"
       (declare (ignorable module type op kind a b))
       (let ((bool-type (present::sxb-type 2)))
         (cond ,@(nreverse cases)
               (t (present::sxb-unsupported "sxspv: the operation is not in the guest")))))))

(define-sxspv-emitters)
