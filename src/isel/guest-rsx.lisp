;;;; guest-rsx.lisp - the RSX's shader semantics read as lane maps: what both pairs match.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; An RSX vertex or fragment operation whose semantics writes a result from
;;;; a lane map of its sources (VP-VEC-WRITE, VP-SCA-WRITE, FP-WRITE) is read
;;;; here as lane variables, a lane body and the source forms, with its LET
;;;; and COND put in place as a cover reads them. The RSX -> SPIR-V pair
;;;; (rsxspv.lisp) and the RSX -> AIR plans (guest-rsx.lisp's AIR section) both cover this one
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
            define-rsx-viewport-params define-rsx-bank-words
            *rsx-lane-functions* *rsx-vec-functions* rsx-inline-lanes rsx-lane-body
            rsx-lane-uncovered rsx-lane-plan-value rsx-lane-plan rsx-lane-cover
            rsx-vec-cover rsx-vec-plan rsx-vec-value))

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

;; ---- the lane and vector functions around an operation, shared by both pairs ----------------------
;;; The guest reading of the RSX's DEFLANEs and DEFVECs. The pair supplies
;;; its host table and vector cost; the cover, the plan value and the static
;;; choices are the same for SPIR-V and AIR.

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defparameter *rsx-lane-functions*
    '(isa.rsx::fp-operand-lane isa.rsx::fp-scale-lane isa.rsx::fp-half-if
      isa.rsx::fp-result-precision)
    "the RSX lane functions both pairs cover (FP-RESULT-LANE as its three steps, each its own
     emitter: one emitter of all their choices together would repeat the steps under each)")

  (defparameter *rsx-vec-functions*
    '(isa.rsx::vp-operand-value isa.rsx::fp-operand-value core::shade-write-merge)
    "the vector functions both pairs cover (operand values, masked and conditional write)")

  (defun rsx-inline-lanes (x)
    "X with the lane functions it calls inlined and float constants as their bits"
    (cond ((atom x) x)
          ((eq (car x) 'quote) x)
          ((eq (car x) 'fconst) (f32-bits (float (third x) 1.0)))
          ((assoc (car x) *shade-lanes*)
           (destructuring-bind (params body) (rest (assoc (car x) *shade-lanes*))
             (rsx-inline-lanes (sublis (mapcar #'cons params (mapcar #'rsx-inline-lanes (rest x)))
                                       body))))
          (t (mapcar #'rsx-inline-lanes x))))

  (defun rsx-lane-body (name)
    "-> the parameters and the body of lane function NAME, the lane functions it calls inlined
     and float constants as their bits"
    (let ((entry (or (assoc name *shade-lanes*) (error "rsx: ~S is no lane function (DEFLANE)" name))))
      (values (second entry) (rsx-inline-lanes (third entry)))))

  (defun rsx-lane-uncovered (plan &optional path)
    "the static tests on the way to the first choice of PLAN with no cover, or nil"
    (cond ((null plan) (or (reverse path) '(t)))
          ((eq (car plan) :leaf) nil)
          ((eq (car plan) :static) (or (rsx-lane-uncovered (third plan) (cons (second plan) path))
                                       (rsx-lane-uncovered (fourth plan) (cons (list 'not (second plan)) path))))
          (t (some (lambda (p) (rsx-lane-uncovered p path)) (cddddr plan)))))

  (defun rsx-lane-plan-value (plan bindings tiles)
    "PLAN's value on BINDINGS ((variable value) ...), its tiles from TILES: each step the body
     of its tile (the tiles' bodies are the host semantics), a static test evaluated"
    (labels ((value (p)
               (case (car p)
                 (:leaf (let ((x (second p))) (if (integerp x) x (second (assoc x bindings)))))
                 (:static (if (eval `(let ,bindings (declare (ignorable ,@(mapcar #'first bindings))) ,(second p)))
                              (value (third p))
                              (value (fourth p))))
                 (t (let ((op (second p)) (kind (third p)) (okinds (fourth p)) (subs (cddddr p)))
                      (let ((tile (find-if (lambda (tl) (and (equal (getf tl :op) op) (eq (getf tl :rkind) kind)
                                                             (equal (getf tl :okinds) okinds)))
                                           tiles)))
                        (eval `(let ,(mapcar (lambda (v s) (list v (value s)))
                                             (getf tile :params) subs)
                                 (declare (ignorable ,@(getf tile :params)))
                                 ,(getf tile :body)))))))))
      (value plan)))

  (defun rsx-lane-plan (name host)
    "-> cost and plan of lane function NAME covered under HOST: its body covered as a v4f32 lane,
     its first parameter the lane, the others static"
    (multiple-value-bind (params body) (rsx-lane-body name)
      (let ((lane (list (first params))))
        (with-isel-host (host)
          (let ((*alternatives* nil) (*uwidth-leaf* nil) (*cover-retry-cycles* t)
                (*static-p* (lambda (test) (not (mentions-p test lane)))))
            (cover (explicit-conditions (canon body)) :f32 lane (make-hash-table :test 'equal)))))))

  (defun rsx-lane-cover (lane body kind host)
    "-> cost and plan of BODY as a lane of KIND on the lane variable LANE, the other variables
     static, under HOST"
    (with-isel-host (host)
      (let ((*alternatives* nil) (*uwidth-leaf* nil) (*cover-retry-cycles* t)
            (*static-p* (lambda (test) (not (mentions-p test (list lane))))))
        (cover (explicit-conditions (canon (rsx-inline-lanes body))) kind (list lane)
               (make-hash-table :test 'equal)))))

  (defun rsx-vec-cover (x vecs lane-host vec-cost)
    "-> cost and plan of the vec4 expression X over the vec4 parameters VECS (the others
     static), or nil; LANE-HOST covers the condition's lanes and VEC-COST prices :shuffle and
     :select"
    (labels ((fail () (return-from rsx-vec-cover (values nil nil)))
             (sub (e) (multiple-value-bind (c p) (rsx-vec-cover e vecs lane-host vec-cost)
                        (unless c (fail)) (values c p)))
             (static-p (e) (not (mentions-p e vecs))))
      (cond
        ((member x vecs) (values 0 (list :vleaf x)))
        ((atom x) (fail))
        ((and (eq (car x) 'if) (static-p (second x)))
         (multiple-value-bind (ca pa) (sub (third x))
           (multiple-value-bind (cb pb) (sub (fourth x))
             (values (max ca cb) (list :vstatic (second x) pa pb)))))
        ((eq (car x) 'vec4-swizzle)
         (unless (static-p (third x)) (fail))
         (multiple-value-bind (c p) (sub (second x))
           (values (+ c (funcall vec-cost :shuffle)) (list :shuffle p (third x)))))
        ((and (eq (car x) 'vec4-merge) (static-p (fourth x)))
         (multiple-value-bind (ca pa) (sub (second x))
           (multiple-value-bind (cb pb) (sub (third x))
             (values (+ ca cb (funcall vec-cost :shuffle)) (list :merge pa pb (fourth x))))))
        ((and (eq (car x) 'vec4-merge) (consp (fourth x)) (eq (car (fourth x)) 'logand)
              (static-p (second (fourth x))) (consp (third (fourth x)))
              (eq (car (third (fourth x))) 'shade-cond-mask))
         (destructuring-bind (cc sel a b c) (rest (third (fourth x)))
           (unless (static-p `(,sel ,a ,b ,c)) (fail))
           (multiple-value-bind (lcost lplan)
               (rsx-lane-cover 'f `(shade-cond-lane f (logior ,a (ash ,b 1) (ash ,c 2))) :bool lane-host)
             (unless lcost (fail))
             (multiple-value-bind (ca pa) (sub (second x))
               (multiple-value-bind (cb pb) (sub (third x))
                 (multiple-value-bind (cc0 pc) (sub cc)
                   (values (+ ca cb cc0 lcost (* 2 (funcall vec-cost :shuffle)) (funcall vec-cost :select))
                           (list :merge pa
                                 (list :select (list :lanes lplan (list :shuffle pc sel) 'f) pb pa)
                                 (second (fourth x))))))))))
        ((and (eq (car x) 'vmap) (eql (second x) 32) (consp (third x)) (eq (car (third x)) 'lambda)
              (= (length (second (third x))) 1) (= (length x) 4))
         (let ((lane (first (second (third x)))))
           (multiple-value-bind (lcost lplan) (rsx-lane-cover lane (third (third x)) :f32 lane-host)
             (unless lcost (fail))
             (multiple-value-bind (c p) (sub (fourth x))
               (values (+ c lcost) (list :lanes lplan p lane))))))
        (t (fail)))))

  (defun rsx-vec-plan (name lane-host vec-cost)
    "-> cost, plan and parameters of vector function NAME (DEFVEC), under LANE-HOST and VEC-COST"
    (let ((entry (or (assoc name *shade-vecs*) (error "rsx: ~S is no vector function (DEFVEC)" name))))
      (destructuring-bind (params body) (rest entry)
        (let ((vecs (mapcar #'first (remove-if-not (lambda (p) (eq (second p) 'vec4)) params))))
          (multiple-value-bind (cost plan)
              (rsx-vec-cover (rsx-flat (canon (rsx-expand-fmap body))) vecs lane-host vec-cost)
            (values cost plan params))))))

  (defun rsx-vec-value (plan bindings lane-plan-value)
    "PLAN's value on BINDINGS ((variable value) ...): the vector operations by their meaning, a
     lane plan by its host's tiles (LANE-PLAN-VALUE), a static test evaluated"
    (labels ((ev (form) (eval `(let ,bindings (declare (ignorable ,@(mapcar #'first bindings))) ,form)))
             (value (p)
               (ecase (car p)
                 (:vleaf (second (assoc (second p) bindings)))
                 (:vstatic (if (ev (second p)) (value (third p)) (value (fourth p))))
                 (:shuffle (vec4-swizzle (value (second p)) (ev (third p))))
                 (:merge (vec4-merge (value (second p)) (value (third p)) (ev (fourth p))))
                 (:select (let ((b (value (second p))) (n (value (third p))) (o (value (fourth p))))
                            (vlanes 32 (k) (if (= (lane 32 b k) 1) (lane 32 n k) (lane 32 o k)))))
                 (:lanes (let ((v (value (third p))) (lane (fourth p)))
                           (vlanes 32 (k) (funcall lane-plan-value
                                                   (second p)
                                                   (cons (list lane (lane 32 v k)) bindings))))))))
      (value plan))))

(eval-when (:compile-toplevel :load-toplevel :execute)
  (export '(rsx-shade-key make-rsx-shade-key rsk-output-mask rsk-clip-control rsk-vtex-kind rsk-shader-control
            rsk-texcoord-control rsk-tex-kind rsk-tex-control rsk-tex-remap rsk-tex-size rsk-tex-depth rsk-two-side rsk-flat rsk-targets rsk-alpha-test
            rsk-alpha-func rsk-window-origin rsk-srgb-output rsk-debug rsx-mix rsx-shade-key-hash))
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
  ;; packed 3-bit canonical swizzles (r + g<<3 + b<<6 + a<<9), used when tex-control bit 14 unpacks depth as colour
  (tex-remap (make-array 16 :element-type '(unsigned-byte 16) :initial-element #x0D63)
   :type (simple-array (unsigned-byte 16) (16)))
  ;; 1: SET_SHADER_PACKER encodes linear RGB outputs to sRGB
  (srgb-output 0 :type u1)
  ;; the unit's size (width in the low 16, height in the high 16): unnormalised coordinates
  (tex-size (make-array 16 :element-type '(unsigned-byte 32) :initial-element 0)
   :type (simple-array (unsigned-byte 32) (16)))
  ;; the 3D depth of the unit, for unnormalised 3D coordinates
  (tex-depth (make-array 16 :element-type '(unsigned-byte 32) :initial-element 0)
   :type (simple-array (unsigned-byte 32) (16)))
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
              (let ((tc (aref (rsk-tex-control k) i)))
                (setq h (rsx-mix h (logior (ash i 32) (aref (rsk-tex-kind k) i) (ash tc 8))))
                (when (logbitp 14 tc) (setq h (rsx-mix h (aref (rsk-tex-remap k) i)))))
              ;; unnormalised coordinates divide by the unit's size: it is part of the code, and
              ;; a 3D unit also divides by its depth
              (when (logbitp 12 (aref (rsk-tex-control k) i))
                (setq h (rsx-mix h (aref (rsk-tex-size k) i)))
                (when (= (aref (rsk-tex-kind k) i) 2)
                  (setq h (rsx-mix h (aref (rsk-tex-depth k) i)))))))
          (setq h (rsx-mix h (logior (rsk-two-side k) (ash (rsk-flat k) 1) (ash (rsk-targets k) 2)
                                     (ash (rsk-alpha-test k) 8) (ash (rsk-alpha-func k) 9)
                                     (ash (rsk-window-origin k) 12) (ash (rsk-debug k) 13)
                                     (ash (rsk-srgb-output k) 21))))))
    h))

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
)

;;; ---- the AIR host's lane and vector cover, and the emitter -------------------------------
;;; The AIR host layer is loaded only in builds with AIR as a host, so these definitions exist only
;;; there. The RSX -> SPIR-V pair (rsxspv.lisp) loads this file without them.

(eval-when (:compile-toplevel :load-toplevel :execute)
  (when (fboundp 'air-int-tiles)
    (export '(rsx-air-tiles rsx-air-host rsx-air-plans print-rsxair-plans
              *rsx-air-lanes* *rsx-air-vecs* rsx-air-lane-tiles rsx-air-lane-leaf-p
              rsx-air-lane-host rsx-air-lane-plan rsx-air-lane-plan-value rsx-air-lane-uncovered
              rsx-air-lane-body rsx-air-vec-cost rsx-air-vec-plan rsx-air-vec-value))

    (defun rsx-air-tiles ()
      "the AIR host layer's float tiles under *AIR-FENV* that the builder can write"
      (remove-if-not (lambda (tile) (assoc (getf tile :op) *air-emit-ops* :test #'equal))
                     (air-float-tiles *air-fenv*)))

    (defun rsx-air-host ()
      "the AIR host table for a float lane, as rsxspv.lisp's spv-float-host is for SPIR-V"
      (list :tiles #'rsx-air-tiles
            :leaf-p #'air-leaf-p
            :cost #'air-tile-cost
            :operand #'gpu-operand-value
            :emitter #'air-emit-step))

    ;; PLAN-SSA-KINDS is tile.lisp's, shared with the SX and SPU AIR pairs.

    (defun rsx-air-plans ()
      "for each RSX shader operation: (isa name cost ssa sources) with the SSA
       plan over lane leaves (sources, integer constants), or cost nil
       (LANE-TILINGS on the AIR float tiles)"
      (let ((*tile-index* nil))
        (loop for isa in *rsx-shader-isas*
              append (let ((ts (lane-tilings (isa-insn-list isa) #'rsx-lane-map (rsx-air-host) :f32)))
                       (mapcar (lambda (insn)
                                 (let ((x (assoc insn ts)))
                                   (if x
                                       (destructuring-bind (i cost plan params sources) x
                                         (declare (ignore i))
                                         (list isa (insn-name insn) cost
                                               (and cost (plan-ssa-kinds plan))
                                               (mapcar #'cons params sources)))
                                       (list isa (insn-name insn) nil nil nil))))
                               (isa-insn-list isa))))))

    (defun rsx-air-emit-plans ()
      "the plan table with the guest sources in place of the tile params"
      (mapcar (lambda (p)
                (list (first p) (second p) (third p)
                      (and (fourth p) (sublis (fifth p) (fourth p)))
                      (fifth p)))
              (rsx-air-plans)))

    ;; ---- the lane and vector functions around an operation, with the AIR host -----------------

    (defparameter *rsx-air-lanes* *rsx-lane-functions*
      "the RSX lane functions covered by AIR operations")
    (defparameter *rsx-air-vecs* *rsx-vec-functions*
      "the RSX vector functions covered by AIR operations")

    (defvar *rsx-air-lane-tiles* nil)

    (defun rsx-air-lane-tiles ()
      "the AIR float tiles under *AIR-FENV*, the integer tiles, and the bitcasts between a float
       lane and its bits"
      (or *rsx-air-lane-tiles*
          (setq *rsx-air-lane-tiles*
                (append (air-float-tiles *air-fenv*) (air-int-tiles)
                        (remove nil (list (air-tile "bitcast" :u32 '(:f32) :lanes 1)
                                          (air-tile "bitcast" :f32 '(:u32) :lanes 1)))))))

    (defun rsx-air-lane-leaf-p (expr kind leaves)
      "a lane variable as the float it is, a constant as either kind"
      (or (and (eq kind :f32) (member expr leaves))
          (and (member kind '(:f32 :u32)) (integerp expr))
          (and (eq kind :bool) (member expr '(0 1)))))

    (defun rsx-air-lane-host ()
      "the host table of the AIR lane and vector passes"
      (list :tiles #'rsx-air-lane-tiles :leaf-p #'rsx-air-lane-leaf-p :cost #'air-tile-cost
            :operand #'gpu-operand-value :emitter #'air-emit-step))

    (defun rsx-air-lane-body (name)
      "-> the parameters and the body of lane function NAME, the lane functions it calls inlined and
       float constants as their bits"
      (rsx-lane-body name))

    (defun rsx-air-lane-plan (name)
      "-> cost and plan of lane function NAME: its body covered as a v4f32 lane under the AIR tiles,
       its first parameter the lane, the others static"
      (rsx-lane-plan name (rsx-air-lane-host)))

    (defun rsx-air-lane-uncovered (plan &optional path)
      "the static tests on the way to the first choice of PLAN with no cover, or nil"
      (rsx-lane-uncovered plan path))

    (defun rsx-air-lane-plan-value (plan bindings)
      "PLAN's value on BINDINGS ((variable value) ...): each step the body of its AIR tile
       semantics, a static test evaluated"
      (rsx-lane-plan-value plan bindings (rsx-air-lane-tiles)))

    (defun rsx-air-vec-cost (op)
      "the AIR price of the vector plan's operations: a shuffle is a register permute (the SPIR-V
       cost model's free OpVectorShuffle), a select the AIR cost model's select"
      (ecase op (:shuffle 0)
                (:select (air-tile-cost "select" :f32))))

    (defun rsx-air-vec-plan (name)
      "-> cost, plan and parameters of vector function NAME (DEFVEC) under the AIR tiles"
      (rsx-vec-plan name (rsx-air-lane-host) #'rsx-air-vec-cost))

    (defun rsx-air-vec-value (plan bindings)
      "PLAN's value on BINDINGS ((variable value) ...): the vector operations by their meaning, a
       lane plan by its AIR tiles' bodies, a static test evaluated"
      (rsx-vec-value plan bindings #'rsx-air-lane-plan-value))

    (defun print-rsxair-plans ()
      "the covered operations, one a line, then the count"
      (let ((ps (rsx-air-plans)) (*print-pretty* nil))
        (dolist (p ps)
          (when (third p)
            (format t "~(~A ~A~) [~D]~{ ~S~}~%" (first p) (second p) (third p)
                    (sublis (mapcar (lambda (s) (cons (car s) (list* (intern (string-downcase (symbol-name (car (cdr s)))) :keyword)
                                                                    (cddr s))))
                                    (fifth p))
                            (fourth p)))))
        (dolist (isa *rsx-shader-isas*)
          (let ((mine (remove isa ps :key #'first :test-not #'eq)))
            (format t "~(~A~): ~D operations, ~D covered by AIR operations; by hand:~{ ~(~A~)~}~%"
                    isa (length mine) (count-if #'third mine)
                    (mapcar #'second (remove-if #'third mine)))))))

    ;; ---- the emitter --------------------------------------------------------------------------

    (defun rsx-air-lane-const-form (x kind)
      "the AIR vector constant of the 32-bit integer X at KIND"
      (case kind
        ((:f32 :u32 :bool) (air-v4-splat-form kind x))
        (otherwise (error "rsxair: no lane constant of kind ~S" kind))))

    (defun rsx-air-lane-plan-kind (plan)
      "the result kind of a lane plan: its root operation's kind, or a branch's when it is static"
      (case (car plan)
        (:leaf :f32)
        (:static (or (and (third plan) (rsx-air-lane-plan-kind (third plan)))
                     (and (fourth plan) (rsx-air-lane-plan-kind (fourth plan)))
                     :f32))
        (:op (third plan))
        (otherwise :f32)))

    (defun rsx-air-lane-form (plan lane &optional (kind :f32))
      "the AIR builder form for PLAN, a lane plan on the vector LANE producing KIND"
      (labels ((emit (p k)
                 (case (car p)
                   (:leaf
                    (let ((x (second p)))
                      (cond ((eq x lane) x)
                            ((integerp x) (rsx-air-lane-const-form x k))
                            (t (error "rsxair: unknown lane leaf ~S" x)))))
                   (:static
                    (let ((then (third p)) (else (fourth p)))
                      (unless (and then else)
                        (error "rsxair: a static choice has an uncovered branch"))
                      (list 'if (second p) (emit then k) (emit else k))))
                   (:op
                    (destructuring-bind (op rk okinds &rest subs) (cdr p)
                      (let ((args (loop for s in subs for sub-kind in okinds
                                        collect (emit s sub-kind))))
                        (air-emit-step (list* '%v op rk okinds args) 'sh (air-lane-code rk 4)))))
                   (otherwise (error "rsxair: unknown plan node ~S" p)))))
        (emit plan kind)))

    (defun rsx-air-vec-form (plan)
      "the AIR builder form for PLAN, a vector plan of the RSX DEFVECs"
      (labels ((form (p)
                 (ecase (car p)
                   (:vleaf (second p))
                   (:vstatic
                    (let ((then (third p))
                          (else (fourth p)))
                      (unless (and then else)
                        (error "rsxair: a static vector choice has an uncovered branch"))
                      (list 'if (second p) (form then) (form else))))
                   (:shuffle
                    (let ((value (form (second p))) (mask (third p)))
                      `(let ((%v ,value) (%s ,mask))
                         ,(air-v4-swizzle-form '%v '%s))))
                   (:merge
                    (let ((old (form (second p))) (new (form (third p))) (mask (fourth p)))
                      `(let ((%o ,old) (%n ,new) (%m ,mask))
                         ,(air-v4-merge-form '%o '%n '%m))))
                   (:select
                    (let ((cond (form (second p))) (new (form (third p))) (old (form (fourth p))))
                      `(let ((%c ,cond) (%n ,new) (%o ,old))
                         ,(air-v4-select-form '%c '%n '%o))))
                   (:lanes
                    (let* ((lplan (second p))
                           (vplan (third p))
                           (lane (fourth p))
                           (kind (rsx-air-lane-plan-kind lplan)))
                      (let ((vform (form vplan)))
                        `(let ((,lane ,vform))
                           ,(rsx-air-lane-form lplan lane kind))))))))
        (form plan)))

    (defmacro define-rsx-air-lanes ()
      `(progn
         ,@(mapcar (lambda (name)
                     (multiple-value-bind (params body) (rsx-air-lane-body name)
                       (declare (ignore body))
                       (multiple-value-bind (cost plan) (rsx-air-lane-plan name)
                         (unless cost (error "rsxair: no cover of lane function ~S" name))
                         (let ((miss (rsx-air-lane-uncovered plan)))
                           (when miss (error "rsxair: lane function ~S has no cover where ~S" name miss)))
                         (let ((lane (first params)))
                           `(defun ,(intern (format nil "RSXAIR-LANE-~A" (symbol-name name)) :isel) (sh ,@params)
                              ,(format nil "~(~A~) on the v4f32 ~(~A~), as matched (cost ~D)" name lane cost)
                              (declare (type u32 ,lane)
                                       (type u8 ,@(rest params))
                                       (ignorable ,@(rest params)))
                              ,(rsx-air-lane-form plan lane :f32))))))
                   *rsx-air-lanes*)))

    (define-rsx-air-lanes)

    (defmacro define-rsx-air-vecs ()
      `(progn
         ,@(mapcar (lambda (name)
                     (multiple-value-bind (cost plan params) (rsx-air-vec-plan name)
                       (unless cost (error "rsxair: no cover of vector function ~S" name))
                       `(defun ,(intern (format nil "RSXAIR-VEC-~A" (symbol-name name)) :isel)
                            (sh ,@(mapcar #'first params))
                          ,(format nil "~(~A~) on v4f32 ids, as matched (cost ~D)" name cost)
                          (declare ,@(mapcar (lambda (p)
                                               `(type ,(if (eq (second p) 'vec4) 'u32 (second p)) ,(first p)))
                                             params)
                                   (ignorable ,@(mapcar #'first params)))
                          ,(rsx-air-vec-form plan))))
                   *rsx-air-vecs*)))

    (define-rsx-air-vecs)

    (defun rsx-air-source (form)
      "the form that reads source FORM from the SOURCES array; a constant leaf is a v4f32 constant"
      (cond
        ((integerp form) (air-v4-splat-form :f32 form))
        ((and (consp form)
              (member (symbol-name (car form)) '("VP-SRC" "FP-SRC" "VP-SRCX" "FP-SRCX") :test #'string=))
         (let ((k (second form)))
           (if (member (symbol-name (car form)) '("VP-SRCX" "FP-SRCX") :test #'string=)
               (air-v4-swizzle-form `(aref sources ,k) 0)
               `(aref sources ,k))))
        (t 0)))

    (define-air-emitter rsxair-plan rsx-air-emit-plans (isa name cost ssa sources)
      :params (sh plan sources) :kind plan :source rsx-air-source)))
