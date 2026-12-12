;;;; guest-rsx.lisp - the RSX's shader semantics read as lane maps: what both pairs match.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; An RSX vertex or fragment operation whose semantics writes a result from
;;;; a lane map of its sources (VP-VEC-WRITE, VP-SCA-WRITE, FP-WRITE) is read
;;;; here as lane variables, a lane body and the source forms, with its LET
;;;; and COND put in place as a cover reads them. The RSX -> SPIR-V pair
;;;; (rsxspv.lisp) and the RSX -> AIR pair (rsxair.lisp) both cover this one
;;;; reading; files.cmake loads this file before either pair, so the guest
;;;; side is written once.
;;;;
;;;; The lane functions around an operation (a source's modifiers and
;;;; precision, a result's scale and precision) are read the same way by both
;;;; pairs, from the RSX's own DEFLANEs, and stay in the pair that emits them.

(in-package :isel)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (export '(*rsx-shader-isas* rsx-expand-fmap rsx-source-leaf-p rsx-flat rsx-lane-map rsx-plan-ssa))

  (defparameter *rsx-shader-isas* '(isa.rsx::rsx-vpv isa.rsx::rsx-vps isa.rsx::rsx-fp)
    "the RSX shader ISAs a pair reads: vertex program, the vertex program's setup form, fragment program")

  (defun rsx-expand-fmap (form)
    "FMAP forms (core vocabulary written for people) as the VMAP they are"
    (cond ((atom form) form)
          ((eq (car form) 'quote) form)
          ((eq (car form) 'fmap) (rsx-expand-fmap (macroexpand-1 form)))
          (t (mapcar #'rsx-expand-fmap form))))

  (defun rsx-source-leaf-p (x)
    "a source form of an RSX shader: one of the operands a lane map reads"
    (and (consp x) (member (symbol-name (car x)) '("VP-SRC" "VP-SRCX" "FP-SRC" "FP-SRCX") :test #'string=)))

  (defun rsx-flat (form)
    "FORM with its LET and LET* bindings put in place and its COND as IFs, as a cover reads it"
    (cond ((atom form) form)
          ((eq (car form) 'quote) form)
          ((member (car form) '(let let*))
           (let ((body (car (last form))) (env nil))
             (dolist (b (second form))
               (push (cons (first b) (rsx-flat (if (eq (car form) 'let*) (sublis env (second b)) (second b))))
                     env))
             (rsx-flat (sublis env body))))
          ((eq (car form) 'cond)
           (let ((clauses (rest form)))
             (cond ((null clauses) (error "rsx: a COND with no clause that always holds"))
                   ((eq (first (first clauses)) t) (rsx-flat (second (first clauses))))
                   (t `(if ,(rsx-flat (first (first clauses))) ,(rsx-flat (second (first clauses)))
                           ,(rsx-flat (cons 'cond (rest clauses))))))))
          (t (mapcar #'rsx-flat form))))

  (defun rsx-lane-map (insn)
    "-> lane params, the lane body, the source forms (LANE-MAP of its one
     write, its LET and COND as a cover reads them); a constant written to
     every component (VEC4-SPLAT of a constant) is a lane body of no source;
     or nil when the semantics is not a result written from a lane map of
     sources"
    (let ((v (lane-write (insn-body insn) '("VP-VEC-WRITE" "VP-SCA-WRITE" "FP-WRITE"))))
      (cond ((null v) nil)
            ((and (consp v) (string= (symbol-name (car v)) "VEC4-SPLAT")
                  (or (integerp (second v)) (and (consp (second v)) (eq (car (second v)) 'fconst))))
             (values '(constant) (if (integerp (second v)) (second v) (f32-bits (float (third (second v)) 1.0))) '(nil)))
            (t (multiple-value-bind (params body sources)
                   (lane-map (canon (rsx-expand-fmap v)) (mapcar (lambda (f) (cons (first f) (third f))) (insn-fields insn))
                             :operand-p #'rsx-source-leaf-p)
                 (and params (values params (rsx-flat body) sources)))))))

  (defun rsx-plan-ssa (plan)
    "PLAN as SSA (PLAN-SSA's form), a step that appears again in the plan its first variable"
    (let ((out nil) (n 0) (seen nil))
      (labels ((emit (p)
                 (cond ((eq (car p) :leaf) (second p))
                       ((cdr (assoc p seen :test #'equal)))
                       (t (let ((args (mapcar #'emit (cddddr p)))
                                (v (intern (format nil "%~D" (incf n)) :isel)))
                            (push (list* v (second p) args) out)
                            (push (cons p v) seen)
                            v)))))
        (emit plan)
        (nreverse out)))))
