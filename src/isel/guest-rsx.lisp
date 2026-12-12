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

(defconstant +rsx-vp-params+ 512)       ; the vertex parameters' index in the constant bank
(defconstant +rsx-fp-params+ 4)         ; vec4s of fragment parameters before the constants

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

(eval-when (:compile-toplevel :load-toplevel :execute)
  (export '(rsx-shade-key make-rsx-shade-key rsk-output-mask rsk-clip-control rsk-vtex-kind rsk-shader-control
            rsk-texcoord-control rsk-tex-kind rsk-tex-control rsk-two-side rsk-flat rsk-targets rsk-alpha-test
            rsk-alpha-func rsk-window-origin rsk-debug rsx-mix rsx-shade-key-hash))
;;; ---- what of the RSX state changes the code ------------------------------------------------------

(defstruct (rsx-shade-key (:conc-name rsk-))
  ;; vertex
  (output-mask #xFFFFFFFF :type u32)    ; SET_VERTEX_ATTRIB_OUTPUT_MASK
  (clip-control 0 :type u32)            ; SET_USER_CLIP_PLANE_CONTROL: plane i in bits 4i..4i+3, 1 LT 2 GE
  (vtex-kind (make-array 4 :element-type '(unsigned-byte 8) :initial-element 1)
   :type (simple-array (unsigned-byte 8) (4)))
  ;; fragment
  (shader-control #x40 :type u32)       ; SET_SHADER_CONTROL: #x0E depth export, #x40 32-bit exports
  (texcoord-control (make-array 10 :element-type '(unsigned-byte 32) :initial-element 0)
   :type (simple-array (unsigned-byte 32) (10)))
  ;; texture kinds (none 0, 2d 1, 3d 2, cube 3, 2d-shadow 4, cube-shadow 5) and the
  ;; shader's share of their formats (the presenter's texture layer)
  (tex-kind (make-array 16 :element-type '(unsigned-byte 8) :initial-element 1)
   :type (simple-array (unsigned-byte 8) (16)))
  (tex-control (make-array 16 :element-type '(unsigned-byte 16) :initial-element 0)
   :type (simple-array (unsigned-byte 16) (16)))
  (two-side 0 :type u1)
  (flat 0 :type u1)
  (targets 1 :type u8)
  (alpha-test 0 :type u1)
  (alpha-func 7 :type u8)               ; a canonical compare-op
  (window-origin 0 :type u1)            ; 1: bottom left (WPOS.y counts up)
  (debug 0 :type u8))                   ; debugging aids: 1 every fragment magenta, 2 depth as grey

(defun rsx-mix (h v)
  (declare (type (unsigned-byte 64) h v))
  (wrap 64 (* (logxor h v) #x100000001B3)))

(defun rsx-shade-key-hash (k fragment units)
  "the hash of the parts of K the stage (FRAGMENT 1) is translated with; of
   the textures, only the UNITS the program samples (bit u: unit u)"
  (declare (type rsx-shade-key k) (type u1 fragment) (type u32 units))
  (let ((h #xCBF29CE484222325))
    (declare (type (unsigned-byte 64) h))
    (if (= fragment 0)
        (progn (setq h (rsx-mix h (rsk-output-mask k)) h (rsx-mix h (rsk-clip-control k)))
               (dotimes (i 4)
                 (when (logbitp i units) (setq h (rsx-mix h (logior (ash i 8) (aref (rsk-vtex-kind k) i)))))))
        (progn
          (setq h (rsx-mix h (rsk-shader-control k)))
          (dotimes (i 10) (setq h (rsx-mix h (aref (rsk-texcoord-control k) i))))
          (dotimes (i 16)
            (when (logbitp i units)
              (setq h (rsx-mix h (logior (ash i 32) (aref (rsk-tex-kind k) i) (ash (aref (rsk-tex-control k) i) 8))))))
          (setq h (rsx-mix h (logior (rsk-two-side k) (ash (rsk-flat k) 1) (ash (rsk-targets k) 2)
                                     (ash (rsk-alpha-test k) 8) (ash (rsk-alpha-func k) 9)
                                     (ash (rsk-window-origin k) 12) (ash (rsk-debug k) 13))))))
    h))

)
