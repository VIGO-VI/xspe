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
  (defun usseair-source (p)
    "the function AIR-EMIT-PLAN-FORM calls for P's plan leaves: the instruction's source SLOT the
     leaf names, as (AREF SOURCES slot), or a static leaf evaluated as a constant vector; 0 for a
     leaf that is not a source. A pair cannot pass a function value, so the same plans are emitted
     again over an array indexed by slot (1..3). VBW-SRC is the translator's computed second
     operand, carried in slot 3."
    (let ((pairs (fifth p)))
      (lambda (leaf)
        (let ((found nil) (matched nil))
          (dolist (pair pairs)
            (when (eq (car pair) leaf)
              (setq matched t)
              (let ((form (cdr pair)))
                ;; (USSE-SRC n), (USSE-SRCC n) and (USSE-SRCN n) name slot n
                (cond ((and (consp form) (integerp (second form)))
                       (setq found (second form)))
                      ((and (symbolp form) (string= (symbol-name form) "VBW-SRC"))
                       (setq found 3))
                      ((and (consp form) (symbolp (car form))
                            (string= (symbol-name (car form)) "VBW-SRC"))
                       (setq found 3))))))
          (cond
            (found `(aref sources ,found))
            (matched 0)
            (t
             ;; a static plan leaf (VTSTMSK's USSE-TEST-ONES): its word at translation time
             (let ((vec `(let ((w (ldb (byte 32 0) ,leaf)))
                           (isa.air::ais-const-v4i32 sh w w w w))))
               (if (eq (second p) :f32)
                   `(isa.air::ais-cast sh isa.air::+aty-v4f32+ isa.air::+cast-bitcast+ ,vec)
                   vec))))))))

  (defmacro define-usseair-emitter ()
    (let ((cases nil) (arrays nil))
      (dolist (p (usseair-plans))
        (let* ((name (first p))
               (ssa (fourth p))
               (insn (find-insn 'isa.usse::usse name))
               (word (usse-word-bindings insn)))
          (when ssa
            (push `(,name (let ,word
                            (declare (ignorable ,@(mapcar #'first word) sh leaf))
                            ,(air-emit-plan-form ssa)))
                  cases)
            ;; an operation is named by a symbol, which has no runtime form, so this case is keyed by
            ;; the instruction index an instruction decodes to (USSE-DECODE)
            (push `(,(insn-index insn) (let ,word
                                         (declare (ignorable ,@(mapcar #'first word) sh sources))
                                         ,(air-emit-plan-form ssa (usseair-source p))))
                  arrays))))
      `(progn
         (defun usseair-plan (sh op leaf cpu insn)
           (declare (ignorable cpu insn))
           (case op ,@(nreverse cases) (otherwise 0)))
         ;; the same plans with the operands in a typed array, for a translator that runs in the
         ;; emitted kit, where a function value has no representation
         (defun usseair-plan-src (sh k sources cpu insn)
           (declare (type u32 k) (ignorable cpu insn))
           (case k ,@(nreverse arrays) (otherwise 0))))))
  (define-usseair-emitter))
