;;;; usseairemit.lisp - the USSE guest onto AIR: the generated emitter.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The plans are usseair.lisp's. The USSE word's fields decide a static
;;;; choice when the word is translated, so each case binds the fields of its
;;;; own instruction from the word (INSN) and the scratch invocation (CPU).
;;;; A step's kinds are kept (PLAN-SSA-KINDS), so AIR-EMIT-STEP writes each
;;;; instruction at its own type; a leaf is resolved by the caller's LEAF
;;;; function, which gives the AIR id of the USSE source it names.

(in-package :isel)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defmacro define-usseair-emitter ()
    (let ((cases nil))
      (dolist (p (usseair-plans))
        (let* ((name (first p))
               (ssa (fourth p))
               (insn (find-insn 'isa.usse::usse name))
               (word (usse-word-bindings insn)))
          (when ssa
            (push `(,name (let ,word
                            (declare (ignorable ,@(mapcar #'first word) sh leaf))
                            ,(air-emit-plan-form ssa)))
                  cases))))
      `(defun usseair-plan (sh op leaf cpu insn)
         (declare (ignorable cpu insn))
         (case op ,@(nreverse cases) (otherwise 0)))))
  (define-usseair-emitter))
