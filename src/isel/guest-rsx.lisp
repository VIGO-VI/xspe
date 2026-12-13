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
  (export '(*rsx-shader-isas* rsx-expand-fmap rsx-source-leaf-p rsx-flat rsx-lane-map rsx-plan-ssa
            rsx-fp-units rsx-vp-units +rsx-vp-params+ +rsx-fp-params+
            define-rsx-viewport-params define-rsx-bank-words))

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
    (and (consp x) (symbolp (car x))
         (member (symbol-name (car x)) '("VP-SRC" "VP-SRCX" "FP-SRC" "FP-SRCX") :test #'string=)))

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

  (defun rsx-hide-sources (form)
    "FORM with each source operand (FP-SRC k, VP-SRC k, ...) replaced by a marker symbol, and
     the markers' sources: (form . ((marker . source) ...)). The pair names its operands before
     any canonicalization, so a macro expansion of them cannot change what a lane reads."
    (let ((al nil) (n 0))
      (labels ((walk (x)
                 (cond ((atom x) x)
                       ((eq (car x) 'quote) x)
                       ((rsx-source-leaf-p x)
                        (let ((g (intern (format nil "RSXSRC~D" (incf n)) :isel)))
                          (push (cons g x) al)
                          g))
                       (t (cons (walk (car x)) (walk (cdr x)))))))
        (cons (walk form) (nreverse al)))))

  (defun rsx-restore-sources (form al)
    "FORM with the markers of AL put back to their source operands"
    (cond ((atom form) (or (cdr (assoc form al)) form))
          ((eq (car form) 'quote) form)
          (t (cons (rsx-restore-sources (car form) al) (rsx-restore-sources (cdr form) al)))))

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
                   (let* ((hidden (rsx-hide-sources v))
                          (canon (canon (rsx-expand-fmap (car hidden)))))
                     (lane-map (rsx-restore-sources canon (cdr hidden))
                               (mapcar (lambda (f) (cons (first f) (third f))) (insn-fields insn))
                               :operand-p #'rsx-source-leaf-p))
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

  ;; ---- the texture units a program samples (what of the key its code depends on)

  (defmacro rsx-index (isa name)
    (insn-index (find-insn isa (intern (symbol-name name) :isa.rsx))))

  (defun rsx-fp-units (address)
    "the texture units the fragment program at ADDRESS samples (bit u: unit u)"
    (declare (type u32 address))
    (let ((s 0) (units 0))
      (declare (type u32 s units))
      (loop
        (when (>= s 1023) (return units))
        (let* ((insn (isa.rsx:fp-fetch address s)) (op (isa.rsx:fp-opcode insn)))
          (when (or (= op #x17) (= op #x18) (= op #x19) (= op #x2F) (= op #x31) (= op #x33) (= op #x34))
            (setq units (logior units (ash 1 (ldb (byte 4 113) insn)))))
          (setq s (+ s 1 (isa.rsx:fp-has-constant insn)))
          (when (= (ldb (byte 1 96) insn) 1) (return units))))))

  (defun rsx-vp-units (program start)
    "the vertex texture units the vertex program from START samples (straight
   from START to the end bit; bit u: unit u)"
    (declare (type (simple-array (unsigned-byte 32) (2176)) program) (type u32 start))
    (let ((s start) (units 0))
      (declare (type u32 s units))
      (loop
        (when (>= s 544) (return units))
        (let ((insn (isa.rsx:vp-word program s)))
          (when (= (isa.rsx:vp-decode-vec insn) (rsx-index isa.rsx::rsx-vpv vtxl))
            (setq units (logior units (ash 1 (ldb (byte 2 40) insn)))))
          (when (= (ldb (byte 1 0) insn) 1) (return units)))
        (setq s (+ s 1)))))

)

;;; ---- the RSX's presenter side, shared by every host pair --------------------------------

  (defmacro define-rsx-viewport-params (name put ysign)
    "NAME: the RSX viewport's A at AT and B at AT + 16 for a host viewport over the
   whole pass, through PUT (the host's put32). A = (w/W, ysign*h/H, 1, 1) and
   B = ((2x + w - W)/W, ysign*(2y + h - H)/H, 0, 0) for the viewport x y w h and the
   pass W x H: pos * A + w * B lands where the RSX's viewport puts it. YSIGN is -1
   for a host whose clip Y points up (Metal) and 1 for one whose clip Y points down
   (Vulkan), because the RSX's clip Y points down."
    `(defun ,name (g at)
       (declare (type gfx g) (type u32 at))
       (let ((pw (float (max 1 (gfx-ref g pass width)) 1.0))
             (ph (float (max 1 (gfx-ref g pass height)) 1.0))
             (x (gfx-ref g viewport 0 x)) (w (gfx-ref g viewport 0 width))
             (y (gfx-ref g viewport 0 y)) (h (gfx-ref g viewport 0 height)))
         (,put at (f32-bits (/ w pw)))
         (,put (+ at 4) (f32-bits (* ,ysign (/ h ph))))
         (,put (+ at 8) (f32-bits 1.0))
         (,put (+ at 12) (f32-bits 1.0))
         (,put (+ at 16) (f32-bits (/ (- (+ (* 2.0 x) w) pw) pw)))
         (,put (+ at 20) (f32-bits (* ,ysign (/ (- (+ (* 2.0 y) h) ph) ph))))
         (,put (+ at 24) 0)
         (,put (+ at 28) 0))))

  (defmacro define-rsx-bank-words (name put put-constants viewport)
    "NAME: the RSX's vertex constant bank at AT through PUT and PUT-CONSTANTS, with
   the parameters at 512 and the viewport's A and B at 513 and 514 by VIEWPORT."
    `(defun ,name (g constants branch at)
       (declare (type gfx g) (type (simple-array (unsigned-byte 32) (1872)) constants)
                (type u32 branch at))
       (,put-constants at constants (* 16 +rsx-vp-params+))
       (loop for i from (* 16 +rsx-vp-params+) below (* 16 (+ +rsx-vp-params+ 4)) do
         (,put (+ at i) 0))
       (,put (+ at (* 16 +rsx-vp-params+)) (f32-bits (gfx-ref g raster point-size)))
       (,put (+ at (+ (* 16 +rsx-vp-params+) 4)) branch)
       (,viewport g (+ at (* 16 (+ +rsx-vp-params+ 1))))))
