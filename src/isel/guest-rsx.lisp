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

;;; ---- the AIR program translator ---------------------------------------------------------
;;; Defined only when the AIR host translator layer is loaded; non-AIR pairs do not see it.

(eval-when (:compile-toplevel :load-toplevel :execute)
  (when (fboundp 'air-make-shader)
    ;;;; guest-rsx.lisp - RSX programs -> AIR at run time: the vertex path's sources, banks and epilogue.
    ;;;; SPDX-License-Identifier: GPL-3.0-or-later
    ;;;;
    ;;;; The run-time translator of the RSX/AIR pair. For each instruction of a
    ;;;; vertex program it reads the sources (registers, inputs, constants), writes
    ;;;; the operation through the plan the cover proved (guest-rsx.lisp:
    ;;;; RSXAIR-PLAN) and writes the result back (masks, saturation). The banks are
    ;;;; SSA value ids in this file's record, not the builder's memory: AIR's
    ;;;; builder has 64 temps and the RSX has four banks of 128 registers.
    ;;;;
    ;;;; Fragment programs lower their IFE branches and LOOP or REP bodies to AIR
    ;;;; blocks with merged register phis and their KIL to discard. Calls and
    ;;;; returns are still refused by name.
    ;;;; A half register lowers through its own f32 bank, where every finite value
    ;;;; and infinity a half write stores is exactly the f16 it would hold (a NaN
    ;;;; payload can differ). A register used both as R and as H needs the packed
    ;;;; form this bank does not carry and is refused by name. Each refusal is
    ;;;; counted in RSS-FAILURES, so a program that needs one is refused rather
    ;;;; than translated wrongly.

    (eval-when (:compile-toplevel :load-toplevel :execute)
      (export '(rsx-air-shade make-rsx-air-shade rsr-sh rsr-key rsr-count rsr-failures rsr-harness
                rsr-compute-harness rsr-const-count rsr-const-slot
                rsx-air-vp-translate rsx-air-fp-translate))

      (defstruct (rsx-air-shade (:conc-name rsr-))
        (sh (air-make-shader) :type air-shader)
        (key (make-rsx-shade-key) :type rsx-shade-key)
        (count 0 :type u32)
        (failures 0 :type u32)
        (harness 0 :type u1)
        ;; 1: translate as the differential test harness (compute kernel over a storage buffer)
        (compute-harness 0 :type u1)
        (r (make-array 128 :element-type '(unsigned-byte 32) :initial-element 0)
         :type (simple-array (unsigned-byte 32) (128)))
        (h (make-array 128 :element-type '(unsigned-byte 32) :initial-element 0)
         :type (simple-array (unsigned-byte 32) (128)))
        (r-use (make-array 48 :element-type '(unsigned-byte 8) :initial-element 0)
         :type (simple-array (unsigned-byte 8) (48)))
        (ccb (make-array 128 :element-type '(unsigned-byte 32) :initial-element 0)
         :type (simple-array (unsigned-byte 32) (128)))
        ;; saved register banks for IFE arms, per IFE depth plus loop depth (16 x 128)
        (if-r (make-array 2048 :element-type '(unsigned-byte 32) :initial-element 0)
         :type (simple-array (unsigned-byte 32) (2048)))
        (if-h (make-array 2048 :element-type '(unsigned-byte 32) :initial-element 0)
         :type (simple-array (unsigned-byte 32) (2048)))
        (if-ccb (make-array 2048 :element-type '(unsigned-byte 32) :initial-element 0)
         :type (simple-array (unsigned-byte 32) (2048)))
        (then-r (make-array 2048 :element-type '(unsigned-byte 32) :initial-element 0)
         :type (simple-array (unsigned-byte 32) (2048)))
        (then-h (make-array 2048 :element-type '(unsigned-byte 32) :initial-element 0)
         :type (simple-array (unsigned-byte 32) (2048)))
        (then-ccb (make-array 2048 :element-type '(unsigned-byte 32) :initial-element 0)
         :type (simple-array (unsigned-byte 32) (2048)))
        ;; the registers a loop body writes, and the loop header phi of each written entry
        (loop-wrote-r (make-array 512 :element-type '(unsigned-byte 8) :initial-element 0)
         :type (simple-array (unsigned-byte 8) (512)))
        (loop-wrote-h (make-array 512 :element-type '(unsigned-byte 8) :initial-element 0)
         :type (simple-array (unsigned-byte 8) (512)))
        (loop-wrote-ccb (make-array 512 :element-type '(unsigned-byte 8) :initial-element 0)
         :type (simple-array (unsigned-byte 8) (512)))
        (loop-phi-r (make-array 512 :element-type '(unsigned-byte 32) :initial-element 0)
         :type (simple-array (unsigned-byte 32) (512)))
        (loop-phi-h (make-array 512 :element-type '(unsigned-byte 32) :initial-element 0)
         :type (simple-array (unsigned-byte 32) (512)))
        (loop-phi-ccb (make-array 512 :element-type '(unsigned-byte 32) :initial-element 0)
         :type (simple-array (unsigned-byte 32) (512)))
        (loop-index (make-array 4 :element-type '(unsigned-byte 32) :initial-element 0)
         :type (simple-array (unsigned-byte 32) (4)))
        (loop-exit-r (make-array 512 :element-type '(unsigned-byte 32) :initial-element 0)
         :type (simple-array (unsigned-byte 32) (512)))
        (loop-exit-h (make-array 512 :element-type '(unsigned-byte 32) :initial-element 0)
         :type (simple-array (unsigned-byte 32) (512)))
        (loop-exit-ccb (make-array 512 :element-type '(unsigned-byte 32) :initial-element 0)
         :type (simple-array (unsigned-byte 32) (512)))
        (loop-exit-block (make-array 4 :element-type '(unsigned-byte 32) :initial-element 0)
         :type (simple-array (unsigned-byte 32) (4)))
        (loop-exit-any (make-array 4 :element-type '(unsigned-byte 8) :initial-element 0)
         :type (simple-array (unsigned-byte 8) (4)))
        (loop-entry-depth (make-array 4 :element-type '(unsigned-byte 32) :initial-element 0)
         :type (simple-array (unsigned-byte 32) (4)))
        (scan-loop-end (make-array 4 :element-type '(unsigned-byte 32) :initial-element 0)
         :type (simple-array (unsigned-byte 32) (4)))
        (func-wrote-r (make-array 128 :element-type '(unsigned-byte 8) :initial-element 0)
         :type (simple-array (unsigned-byte 8) (128)))
        (func-wrote-h (make-array 128 :element-type '(unsigned-byte 8) :initial-element 0)
         :type (simple-array (unsigned-byte 8) (128)))
        (func-wrote-ccb (make-array 128 :element-type '(unsigned-byte 8) :initial-element 0)
         :type (simple-array (unsigned-byte 8) (128)))
        (ret-r (make-array 2176 :element-type '(unsigned-byte 32) :initial-element 0)
         :type (simple-array (unsigned-byte 32) (2176)))
        (ret-h (make-array 2176 :element-type '(unsigned-byte 32) :initial-element 0)
         :type (simple-array (unsigned-byte 32) (2176)))
        (ret-ccb (make-array 2176 :element-type '(unsigned-byte 32) :initial-element 0)
         :type (simple-array (unsigned-byte 32) (2176)))
        (ret-block (make-array 17 :element-type '(unsigned-byte 32) :initial-element 0)
         :type (simple-array (unsigned-byte 32) (17)))
        (ret-any (make-array 17 :element-type '(unsigned-byte 8) :initial-element 0)
         :type (simple-array (unsigned-byte 8) (17)))
        (call-depth 0 :type u32)
        (call-entry-r (make-array 2048 :element-type '(unsigned-byte 32) :initial-element 0)
         :type (simple-array (unsigned-byte 32) (2048)))
        (call-entry-h (make-array 2048 :element-type '(unsigned-byte 32) :initial-element 0)
         :type (simple-array (unsigned-byte 32) (2048)))
        (call-entry-ccb (make-array 2048 :element-type '(unsigned-byte 32) :initial-element 0)
         :type (simple-array (unsigned-byte 32) (2048)))
        (closed 0 :type u1)
        (loops 0 :type u32)
        (o (make-array 16 :element-type '(unsigned-byte 32) :initial-element 0)
         :type (simple-array (unsigned-byte 32) (16)))
        (a 0 :type u32) (cc 0 :type u32) (v 0 :type u32)
        (reach (make-array 544 :element-type '(unsigned-byte 8) :initial-element 0)
         :type (simple-array (unsigned-byte 8) (544)))
        (leader (make-array 544 :element-type '(unsigned-byte 8) :initial-element 0)
         :type (simple-array (unsigned-byte 8) (544)))
        (work (make-array 64 :element-type '(unsigned-byte 32) :initial-element 0)
         :type (simple-array (unsigned-byte 32) (64)))
        (sources (make-array 3 :element-type '(unsigned-byte 32) :initial-element 0)
         :type (simple-array (unsigned-byte 32) (3)))
        (leaders (make-array 544 :element-type '(unsigned-byte 32) :initial-element 0)
         :type (simple-array (unsigned-byte 32) (544)))
        (tests (make-array 544 :element-type '(unsigned-byte 32) :initial-element 0)
         :type (simple-array (unsigned-byte 32) (544)))
        (blocks (make-array 544 :element-type '(unsigned-byte 32) :initial-element 0)
         :type (simple-array (unsigned-byte 32) (544)))
        (in-used 0 :type u32)                 ; the fragment interface slots the program reads
        (flow 0 :type u1)
        (pc 0 :type u32)
        (address 0 :type u32)
        (length 0 :type u32)
        (const-count 0 :type u32)
        (const-slot (make-array 256 :element-type '(unsigned-byte 32) :initial-element 0)
         :type (simple-array (unsigned-byte 32) (256)))
        (slot-const (make-array 1024 :element-type '(unsigned-byte 32) :initial-element 0)
         :type (simple-array (unsigned-byte 32) (1024))))

      ;; One canonical kind for every instruction the translator dispatches on,
      ;; and a per-ISA table from the description: kind 0 is "no plan", 1..N the
      ;; special ops below, +RSX-AIR-PLAN-BASE+ + i the i-th plan of
      ;; RSX-AIR-EMIT-PLANS. The emitter's case is keyed by the plan index, so
      ;; no instruction-name symbol is matched at run time.
      (defparameter *rsx-air-kinds*
        '(isa.rsx::vnop isa.rsx::varl isa.rsx::snop isa.rsx::vmov isa.rsx::mov
          isa.rsx::sbra isa.rsx::sbri isa.rsx::scal isa.rsx::scli isa.rsx::sret isa.rsx::sbrb isa.rsx::sclb
          isa.rsx::nop isa.rsx::fenct isa.rsx::fencb
          isa.rsx::cal isa.rsx::kil isa.rsx::ife isa.rsx::loop isa.rsx::rep isa.rsx::brk isa.rsx::ret
          isa.rsx::tex isa.rsx::txp isa.rsx::txd isa.rsx::vtxl isa.rsx::txb isa.rsx::txl))

      (defconstant +rsx-air-plan-base+ 64)

      (defun rsx-air-kind-of (name plans)
        "the kind of instruction NAME: its special code, its plan, or 0"
        (let ((special (position name *rsx-air-kinds* :test #'eq))
              ;; the emitter's case index counts the covered plans only, in plan order
              (plan (position name (remove-if-not #'third plans) :key #'second :test #'eq)))
          (cond (special (+ special 1))
                (plan (+ +rsx-air-plan-base+ plan))
                (t 0))))

      (defun rsx-air-kind-table (isa plans)
        "the kind of each instruction of ISA, in its definition order"
        (let* ((insns (isa-insn-list isa)) (n (length insns))
               (tbl (make-array n :element-type '(unsigned-byte 16) :initial-element 0)))
          (dotimes (i n)
            (setf (aref tbl i) (rsx-air-kind-of (insn-name (nth i insns)) plans)))
          tbl))

      (defmacro rsx-air-kind-vector (isa)
        "ISA's instruction kinds as a literal vector, from the same plan list the emitter is generated from"
        (let* ((plans (rsx-air-emit-plans)) (insns (isa-insn-list isa)))
          `(make-array ,(length insns) :element-type '(unsigned-byte 16)
                       :initial-contents ',(mapcar (lambda (in) (rsx-air-kind-of (insn-name in) plans))
                                                   insns))))

      (defparameter *rsx-air-vps-kind* (rsx-air-kind-vector isa.rsx::rsx-vps))
      (defparameter *rsx-air-vpv-kind* (rsx-air-kind-vector isa.rsx::rsx-vpv))
      (defparameter *rsx-air-fp-kind* (rsx-air-kind-vector isa.rsx::rsx-fp))

      (defun rsx-air-op-kind (which index)
        "the kind of instruction INDEX of the vertex ISA WHICH (0 scalar, 1 vector)"
        (declare (type u1 which) (type s32 index))
        (let ((tbl (if (= which 0) *rsx-air-vps-kind* *rsx-air-vpv-kind*)))
          (if (and (>= index 0) (< index (length tbl))) (aref tbl index) 0)))

      (defun rsx-air-fp-kind-of (index)
        "the kind of fragment instruction INDEX"
        (declare (type s32 index))
        (if (and (>= index 0) (< index (length *rsx-air-fp-kind*)))
            (aref *rsx-air-fp-kind* index)
            0))

      (defun rsx-air-kind-dim (kind)
        "the shade-dim of a texture kind (none 0, 2d 1, 3d 2, cube 3, 2d-shadow 4, cube-shadow 5)"
        (declare (type u8 kind))
        (case kind (2 (gfx-code shade-dim dim-3d)) ((3 5) (gfx-code shade-dim dim-cube))
              (otherwise (gfx-code shade-dim dim-2d))))

      (defun rsx-air-kind-flags (kind)
        "the shade-sample flags of a texture kind"
        (declare (type u8 kind))
        (if (or (= kind 4) (= kind 5)) +shade-sample-shadow+ 0))

      (defun rsx-air-kind-code (name)
        (declare (type symbol name))
        (+ 1 (position name *rsx-air-kinds* :test #'eq)))

      (defparameter *rsx-air-k-vnop* (rsx-air-kind-code 'isa.rsx::vnop))
      (defparameter *rsx-air-k-varl* (rsx-air-kind-code 'isa.rsx::varl))
      (defparameter *rsx-air-k-snop* (rsx-air-kind-code 'isa.rsx::snop))
      (defparameter *rsx-air-k-vmov* (rsx-air-kind-code 'isa.rsx::vmov))
      (defparameter *rsx-air-k-mov* (rsx-air-kind-code 'isa.rsx::mov))
      (defparameter *rsx-air-k-sbra* (rsx-air-kind-code 'isa.rsx::sbra))
      (defparameter *rsx-air-k-sbri* (rsx-air-kind-code 'isa.rsx::sbri))
      (defparameter *rsx-air-k-scal* (rsx-air-kind-code 'isa.rsx::scal))
      (defparameter *rsx-air-k-scli* (rsx-air-kind-code 'isa.rsx::scli))
      (defparameter *rsx-air-k-sret* (rsx-air-kind-code 'isa.rsx::sret))
      (defparameter *rsx-air-k-sbrb* (rsx-air-kind-code 'isa.rsx::sbrb))
      (defparameter *rsx-air-k-sclb* (rsx-air-kind-code 'isa.rsx::sclb))
      (defparameter *rsx-air-k-nop* (rsx-air-kind-code 'isa.rsx::nop))
      (defparameter *rsx-air-k-fenct* (rsx-air-kind-code 'isa.rsx::fenct))
      (defparameter *rsx-air-k-fencb* (rsx-air-kind-code 'isa.rsx::fencb))
      (defparameter *rsx-air-k-cal* (rsx-air-kind-code 'isa.rsx::cal))
      (defparameter *rsx-air-k-kil* (rsx-air-kind-code 'isa.rsx::kil))
      (defparameter *rsx-air-k-ife* (rsx-air-kind-code 'isa.rsx::ife))
      (defparameter *rsx-air-k-loop* (rsx-air-kind-code 'isa.rsx::loop))
      (defparameter *rsx-air-k-rep* (rsx-air-kind-code 'isa.rsx::rep))
      (defparameter *rsx-air-k-brk* (rsx-air-kind-code 'isa.rsx::brk))
      (defparameter *rsx-air-k-ret* (rsx-air-kind-code 'isa.rsx::ret))
      (defparameter *rsx-air-k-tex* (rsx-air-kind-code 'isa.rsx::tex))
      (defparameter *rsx-air-k-txp* (rsx-air-kind-code 'isa.rsx::txp))
      (defparameter *rsx-air-k-txd* (rsx-air-kind-code 'isa.rsx::txd))
      (defparameter *rsx-air-k-txb* (rsx-air-kind-code 'isa.rsx::txb))
      (defparameter *rsx-air-k-txl* (rsx-air-kind-code 'isa.rsx::txl))
      (defparameter *rsx-air-k-vtxl* (rsx-air-kind-code 'isa.rsx::vtxl))

      (defun rsx-air-flow-p (kind)
        "KIND is a vertex program's control flow"
        (declare (type u32 kind))
        (and (>= kind *rsx-air-k-sbra*) (<= kind *rsx-air-k-sclb*)))

      (defun rsx-air-fp-control-p (kind)
        "KIND is a fragment program's control that the slot walker refuses (IFE, KIL,
         LOOP and REP are lowered by RSX-AIR-FP-RANGE before they become instructions)"
        (declare (type u32 kind))
        (and (>= kind *rsx-air-k-cal*) (<= kind *rsx-air-k-ret*)))

      (defvar *rsx-air-fail-src* 0 "refusals: a source operand")
      (defvar *rsx-air-fail-write* 0 "refusals: a conditional or masked write")
      (defvar *rsx-air-fail-plan* 0 "refusals: no plan for the op")
      (defvar *rsx-air-fail-flow* 0 "refusals: control flow")

      (defun rsx-air-vp-scan (rs program start)
        "mark the slots reachable from START, the block leaders, whether the program branches"
        (declare (type rsx-air-shade rs) (type (simple-array (unsigned-byte 32) (2176)) program) (type u32 start))
        (let ((work (rsr-work rs)) (n 1) (bra 0))
          (declare (type u32 n) (type u1 bra))
          (dotimes (i 544) (setf (aref (rsr-reach rs) i) 0 (aref (rsr-leader rs) i) 0))
          (setf (rsr-flow rs) 0 (aref work 0) (min start 543) (aref (rsr-leader rs) (min start 543)) 1)
          (loop
            (when (= n 0) (return))
            (setq n (- n 1))
            (let ((s (aref work n)))
              (loop
                (when (or (>= s 544) (= (aref (rsr-reach rs) s) 1)) (return))
                (setf (aref (rsr-reach rs) s) 1)
                (let* ((insn (isa.rsx:vp-word program s))
                       (si (isa.rsx:vp-decode-sca insn))
                       (kind (rsx-air-op-kind 0 si))
                       (never (and (= (ldb (byte 1 109) insn) 1) (= (ldb (byte 3 106) insn) 0))))
                  (when (and (not never) (rsx-air-flow-p kind))
                    (setf (rsr-flow rs) 1)
                    (when (< (+ s 1) 544) (setf (aref (rsr-leader rs) (+ s 1)) 1))
                    (cond
                      ((= kind *rsx-air-k-sbra*) (setq bra 1))
                      ((or (= kind *rsx-air-k-sbri*) (= kind *rsx-air-k-scal*) (= kind *rsx-air-k-scli*)
                           (= kind *rsx-air-k-sbrb*) (= kind *rsx-air-k-sclb*))
                       (let ((target (isa.rsx:vp-target insn)))
                         (when (and (< target 544) (< n 64))
                           (setf (aref (rsr-leader rs) target) 1 (aref work n) target)
                           (setq n (+ n 1)))))
                      (t nil)))
                  (when (= (ldb (byte 1 0) insn) 1) (return))
                  (setq s (+ s 1))))))
          (when (= bra 1)
            (dotimes (i 544) (when (= (aref (rsr-reach rs) i) 1) (setf (aref (rsr-leader rs) i) 1))))
          (setf (rsr-in-used rs) 0)
          (dotimes (s 544)
            (when (= (aref (rsr-reach rs) s) 1)
              (let ((insn (isa.rsx:vp-word program s)))
                (dotimes (k 3)
                  (let* ((operand (ldb (byte 17 (case k (0 55) (1 38) (otherwise 21))) insn))
                         (type (ldb (byte 2 0) operand)))
                    (when (= type 2)
                      (setf (rsr-in-used rs) (logior (rsr-in-used rs) (ash 1 (ldb (byte 4 72) insn))))))))))
          ;; the vertex texture units a reachable vtxl samples: gfx 16 + u, at slot u - 16
          (dotimes (s 544)
            (when (= (aref (rsr-reach rs) s) 1)
              (let ((insn (isa.rsx:vp-word program s)))
                (let ((vi (isa.rsx:vp-decode-vec insn)))
                  (when (and (>= vi 0) (= (rsx-air-op-kind 1 vi) *rsx-air-k-vtxl*))
                    (let* ((u (ldb (byte 2 40) insn)) (unit (+ 16 u))
                           (iface (air-ash-iface (rsr-sh rs)))
                           (kind (aref (rsk-vtex-kind (rsr-key rs)) u)))
                      (declare (type u32 u unit) (type u8 kind))
                      (setf (sif-sampler-used iface) (logior (sif-sampler-used iface) (ash 1 unit))
                            (aref (sif-sampler-dim iface) unit) kind)))))))
          nil))

      (defun rsx-air-pc-set (rs v)
        "store the program counter V"
        (air-ais-store (rsr-sh rs) (rsr-pc rs) v 4))

      (defun rsx-air-vp-flow (rs insn slot)
        "the control of the block's last instruction SLOT: the next program counter"
        (declare (type rsx-air-shade rs) (type (unsigned-byte 128) insn) (type u32 slot))
        (let* ((sh (rsr-sh rs))
               (kind (rsx-air-op-kind 0 (isa.rsx:vp-decode-sca insn)))
               (next (air-ais-const-i32 sh (+ slot 1)))
               (target (air-ais-const-i32 sh (isa.rsx:vp-target insn))))
          (cond
            ((or (= kind *rsx-air-k-sbri*) (= kind *rsx-air-k-sbrb*))
             (if (= (ldb (byte 3 106) insn) 7)
                 (rsx-air-pc-set rs target)
                 (progn (incf (rsr-failures rs)) (rsx-air-pc-set rs next))))
            ((= kind *rsx-air-k-sbra*) (incf (rsr-failures rs)) (rsx-air-pc-set rs next))
            ((or (= kind *rsx-air-k-scal*) (= kind *rsx-air-k-scli*) (= kind *rsx-air-k-sclb*)
                 (= kind *rsx-air-k-sret*))
             (incf (rsr-failures rs)) (rsx-air-pc-set rs next))
            (t (rsx-air-pc-set rs next)))
          nil))

      (defun rsx-air-vp-dispatcher (rs program start)
        "the program as a loop over the private program counter, one block per leader"
        (declare (type rsx-air-shade rs) (type (simple-array (unsigned-byte 32) (2176)) program) (type u32 start))
        (let* ((sh (rsr-sh rs)) (leaders (rsr-leaders rs)) (tests (rsr-tests rs)) (blocks (rsr-blocks rs))
               (n 0))
          (declare (type u32 n))
          (dotimes (i 544)
            (when (and (= (aref (rsr-leader rs) i) 1) (= (aref (rsr-reach rs) i) 1))
              (setf (aref leaders n) i)
              (setq n (+ n 1))))
          (setf (rsr-pc rs) (air-ais-alloca sh +air-aty-i32+ +air-aty-ptr-i32-priv+ 4))
          (air-ais-store sh (rsr-pc rs) (air-ais-const-i32 sh start) 4)
          (let ((header (air-ais-begin-block sh)))
            (dotimes (k n) (setf (aref tests k) (air-ais-begin-block sh)))
            (dotimes (k n) (setf (aref blocks k) (air-ais-begin-block sh)))
            (let ((merge (air-ais-begin-block sh)))
              (air-ais-set-block sh 0)
              (air-ais-br sh header)
              (air-ais-set-block sh header)
              (let ((pc (air-ais-load sh +air-aty-i32+ (rsr-pc rs) 4)))
                (dotimes (k n)
                  (let ((i (aref leaders k)) (tst (aref tests k)) (blk (aref blocks k)))
                    (air-ais-set-block sh tst)
                    (let ((eq (air-ais-icmp sh +air-aty-i1+ +air-icmp-eq+ pc
                                                 (air-ais-const-i32 sh i))))
                      (air-ais-condbr sh eq blk
                                           (if (< (+ k 1) n) (aref tests (+ k 1)) merge)))))
              (dotimes (k n)
                (let ((i (aref leaders k)) (blk (aref blocks k)))
                  (air-ais-set-block sh blk)
                  (let ((s i))
                    (loop
                      (let* ((insn (isa.rsx:vp-word program s))
                             (kind (rsx-air-op-kind 0 (isa.rsx:vp-decode-sca insn))))
                        (rsx-air-vp-insn rs insn)
                        (cond ((rsx-air-flow-p kind)
                               (rsx-air-vp-flow rs insn s)
                               (air-ais-br sh header)
                               (return))
                              ((= (ldb (byte 1 0) insn) 1)
                               (air-ais-br sh merge)
                               (return))
                              ((or (>= (+ s 1) 544) (= (aref (rsr-leader rs) (+ s 1)) 1))
                               (rsx-air-pc-set rs (air-ais-const-i32 sh (+ s 1)))
                               (air-ais-br sh header)
                               (return))))
                      (setq s (+ s 1))))))
              (air-ais-set-block sh merge)
              nil)))))

      (defun rsx-air-input (rs slot)
        "the vec4 fragment/vertex input at SLOT: the interface parameter of a stage, or the harness
         buffer's input slot"
        (declare (type rsx-air-shade rs) (type u32 slot))
        (if (= (rsr-compute-harness rs) 1)
            (air-ais-harness-load (rsr-sh rs) slot)
            (air-ais-in (rsr-sh rs) slot)))

      (defun rsx-air-output (rs slot v)
        "write V to output SLOT: a stage output, or the harness buffer's output slot"
        (declare (type rsx-air-shade rs) (type u32 slot v))
        (if (= (rsr-compute-harness rs) 1)
            (air-ais-harness-store (rsr-sh rs) slot v)
            (air-ais-out (rsr-sh rs) slot v)))

      (defun rsx-air-fp-input-slot (rs loc)
        "the input slot a named fragment location LOC reads: its location in the harness buffer,
         else its compacted interface slot"
        (declare (type rsx-air-shade rs) (type u32 loc))
        (if (= (rsr-compute-harness rs) 1) loc (rsx-air-fp-slot (ldb (byte 8 0) loc))))

      (defun rsx-air-sources (rs s0 s1 s2)
        "the three source ids for the plan, in the record's array"
        (declare (type rsx-air-shade rs) (type u32 s0 s1 s2))
        (let ((a (rsr-sources rs)))
          (setf (aref a 0) s0 (aref a 1) s1 (aref a 2) s2)
          a))

      (defun rsx-air-vp-src (rs insn k)
        "source K of the VP instruction INSN as a v4 id"
        (declare (type rsx-air-shade rs) (type (unsigned-byte 128) insn) (type (unsigned-byte 2) k))
        (let* ((sh (rsr-sh rs))
               (operand (ldb (byte 17 (case k (0 55) (1 38) (otherwise 21))) insn))
               (abs (ldb (byte 1 (+ 117 k)) insn))
               (csrc (ldb (byte 10 76) insn)))
          (let ((raw (case (ldb (byte 2 0) operand)
                       (1 (aref (rsr-r rs) (ldb (byte 6 2) operand)))
                       (2 (rsx-air-input rs (ldb (byte 4 72) insn)))
                       (3 (if (< csrc 468)
                              (air-ais-buffer-load sh (aref (air-ash-bank-handle sh) 0)
                                                         +air-aty-v4f32+ +air-aty-ptr-v4f32-const+
                                                         (air-ais-const-i32 sh csrc) 0)
                              (air-ais-const-v4f32 sh 0 0 0 0)))
                       (otherwise (air-ais-const-v4f32 sh 0 0 0 0)))))
            (rsxair-vec-vp-operand-value sh raw (isa.rsx:vp-swizzle-sel operand) abs
                                         (ldb (byte 1 16) operand)))))

      (defun rsx-air-write-cond (condp code ccreg csel)
        "a write's condition, packed: CONDP (0: none), its CODE (SHADE-COND-LANE), the condition register,
         its swizzle"
        (declare (type u1 condp ccreg) (type (unsigned-byte 3) code) (type (unsigned-byte 8) csel))
        (logior (ash condp 12) (ash code 9) (ash ccreg 8) csel))

      (defun rsx-air-merge (rs old v mask wc)
        "the register OLD (an id) with V written in the lanes of MASK where the write condition WC holds"
        (declare (type rsx-air-shade rs) (type u32 old v wc) (type (unsigned-byte 4) mask))
        (let* ((sh (rsr-sh rs)) (condp (ldb (byte 1 12) wc)) (code (ldb (byte 3 9) wc))
               (cc (if (and (= condp 1) (/= code 0) (/= code 7))
                       (aref (rsr-ccb rs) (ldb (byte 1 8) wc))
                       old)))
          (rsxair-vec-shade-write-merge sh old v mask cc (ldb (byte 8 0) wc) code condp)))

      (defun rsx-air-store (rs bank i v mask wc)
        "register I of BANK := V in the lanes of MASK where the write condition WC holds"
        (declare (type rsx-air-shade rs) (type u32 bank i v wc) (type (unsigned-byte 4) mask))
        (if (= bank 2)
            (let* ((arr (rsr-o rs))
                   (old (aref arr i))
                   (new (rsx-air-merge rs old v mask wc)))
              (setf (aref arr i) new))
            (let* ((arr (if (= bank 1) (rsr-ccb rs) (if (= bank 3) (rsr-h rs) (rsr-r rs))))
                   (old (aref arr i))
                   (new (rsx-air-merge rs old v mask wc)))
              (setf (aref arr i) new))))

      (defun rsx-air-sat (rs v)
        "V saturated to [0, 1]"
        (let ((sh (rsr-sh rs)))
          (air-ais-call sh +air-ax-fmin-f32+ +air-aty-v4f32+ 2
                             (air-ais-call sh +air-ax-fmax-f32+ +air-aty-v4f32+ 2 v
                                                (air-ais-const-v4f32 sh 0 0 0 0) 0 0)
                             (air-ais-const-v4f32 sh #x3F800000 #x3F800000 #x3F800000 #x3F800000)
                             0 0)))

      (defun rsx-air-vp-write (rs insn v sca)
        "VP-WRITE-VEC (SCA 0) or VP-WRITE-SCA (SCA 1) of the value id V"
        (declare (type rsx-air-shade rs) (type (unsigned-byte 128) insn) (type u32 v) (type u1 sca))
        (let* ((v (if (= (ldb (byte 1 122) insn) 1) (rsx-air-sat rs v) v))
               (at (if (= sca 1) 17 13))
               (mask (logior (ldb (byte 1 (+ at 3)) insn) (ash (ldb (byte 1 (+ at 2)) insn) 1)
                             (ash (ldb (byte 1 (+ at 1)) insn) 2) (ash (ldb (byte 1 at) insn) 3)))
               (csel (logior (ldb (byte 2 104) insn) (ash (ldb (byte 2 102) insn) 2)
                             (ash (ldb (byte 2 100) insn) 4) (ash (ldb (byte 2 98) insn) 6)))
               (wc (rsx-air-write-cond (ldb (byte 1 109) insn) (ldb (byte 3 106) insn)
                                       (ldb (byte 1 121) insn) csel))
               (dst (ldb (byte 5 2) insn))
               (vres (ldb (byte 1 126) insn))
               (ccs (ldb (byte 1 121) insn)))
          (if (= sca 0)
              (let ((dtmp (ldb (byte 6 111) insn)))
                (unless (= dtmp 63) (rsx-air-store rs 0 dtmp v mask wc))
                (when (and (= vres 1) (< dst 16)) (rsx-air-store rs 2 dst v mask wc))
                (when (and (= dtmp 63) (= vres 0)) (rsx-air-store rs 1 ccs v mask wc)))
              (let ((stmp (ldb (byte 6 7) insn)))
                (cond ((/= stmp 63) (rsx-air-store rs 0 stmp v mask wc))
                      ((= vres 0) (when (< dst 16) (rsx-air-store rs 2 dst v mask wc)))
                      (t (rsx-air-store rs 1 ccs v mask wc)))))
          nil))

      (defun rsx-air-vp-sample (rs insn)
        "a 2D vertex texture sample of unit 16 + source 1's bits 2..3, 0 when refused"
        (declare (type rsx-air-shade rs) (type (unsigned-byte 128) insn))
        (let* ((sh (rsr-sh rs)) (u (ldb (byte 2 40) insn)) (unit (+ 16 u))
               (kind (aref (rsk-vtex-kind (rsr-key rs)) u))
               (coords (rsx-air-vp-src rs insn 0)))
          (declare (type u32 u unit coords) (type u8 kind))
          ;; the refusal is counted once by the caller with its reason, as the other ops are
          (unless (and (/= coords 0) (= kind (gfx-code texture-kind d2)))
            (return-from rsx-air-vp-sample 0))
          (let* ((x (air-ais-extractelt sh +air-aty-f32+ coords (air-ais-const-i32 sh 0)))
                 (y (air-ais-extractelt sh +air-aty-f32+ coords (air-ais-const-i32 sh 1)))
                 (v0 (air-ais-undef sh +air-aty-v2f32+))
                 (v1 (air-ais-insertelt sh +air-aty-v2f32+ v0 x (air-ais-const-i32 sh 0)))
                 (xy (air-ais-insertelt sh +air-aty-v2f32+ v1 y (air-ais-const-i32 sh 1)))
                 (lod (air-ais-extractelt sh +air-aty-f32+ coords (air-ais-const-i32 sh 3))))
            (declare (type u32 x y v0 v1 xy lod))
            (air-ais-sample-lod sh (air-ais-tex sh unit) (air-ais-samp sh unit) xy lod))))

      (defun rsx-air-vp-insn (rs insn)
        "one VP instruction's vector and scalar operations"
        (declare (type rsx-air-shade rs) (type (unsigned-byte 128) insn))
        (unless (and (= (ldb (byte 1 109) insn) 1) (= (ldb (byte 3 106) insn) 0))
          (let ((vi (isa.rsx:vp-decode-vec insn)) (si (isa.rsx:vp-decode-sca insn)))
            (let ((vk (rsx-air-op-kind 1 vi)) (sk (rsx-air-op-kind 0 si)))
              (cond ((< vi 0) (incf (rsr-failures rs)) (incf *rsx-air-fail-plan*))
                    ((= vk *rsx-air-k-vnop*) nil)
                    ((= vk *rsx-air-k-varl*) (incf (rsr-failures rs)) (incf *rsx-air-fail-plan*))
                    ;; a move is its source: the cover has no plan for a copy
                    ((= vk *rsx-air-k-vmov*)
                     (rsx-air-vp-write rs insn (rsx-air-vp-src rs insn 0) 0))
                    ((= vk *rsx-air-k-vtxl*)
                     (let ((v (rsx-air-vp-sample rs insn)))
                       (if (= v 0) (progn (incf (rsr-failures rs)) (incf *rsx-air-fail-plan*))
                           (rsx-air-vp-write rs insn v 0))))
                    (t (let* ((s0 (rsx-air-vp-src rs insn 0)) (s1 (rsx-air-vp-src rs insn 1))
                              (s2 (rsx-air-vp-src rs insn 2))
                              (v (if (>= vk +rsx-air-plan-base+)
                                     (rsxair-plan (rsr-sh rs) (- vk +rsx-air-plan-base+)
                                                  (rsx-air-sources rs s0 s1 s2))
                                     0)))
                         (if (= v 0) (progn (incf (rsr-failures rs)) (incf *rsx-air-fail-plan*))
                             (rsx-air-vp-write rs insn v 0)))))
              (cond ((< si 0) (incf (rsr-failures rs)) (incf *rsx-air-fail-plan*))
                    ((or (= sk *rsx-air-k-snop*) (rsx-air-flow-p sk)) nil)
                    (t (let* ((s2 (rsx-air-vp-src rs insn 2))
                              (v (if (>= sk +rsx-air-plan-base+)
                                     (rsxair-plan (rsr-sh rs) (- sk +rsx-air-plan-base+)
                                                  (rsx-air-sources rs 0 0 s2))
                                     0)))
                         (if (= v 0) (progn (incf (rsr-failures rs)) (incf *rsx-air-fail-plan*))
                             (rsx-air-vp-write rs insn v 1))))))))
        nil)

      (defun rsx-air-vp-init (rs)
        "the banks start as the zero vector"
        (let ((z (air-ais-const-v4f32 (rsr-sh rs) 0 0 0 0)))
          (dotimes (i 128)
            (setf (aref (rsr-r rs) i) z (aref (rsr-h rs) i) z (aref (rsr-ccb rs) i) z))
          (dotimes (i 16) (setf (aref (rsr-o rs) i) z))
          (setf (rsr-a rs) z (rsr-cc rs) z (rsr-v rs) z)))

      (defun rsx-air-fp-input-index (insn)
        "the fragment input location a named source reads: ATTR, or 4 + AREG when IDX
         asks for a texture input (an IDX source in a loop uses RSX-AIR-FP-INDEXED-INPUT)"
        (declare (type (unsigned-byte 128) insn))
        (if (= (ldb (byte 1 30) insn) 1)
            (+ 4 (ldb (byte 11 19) insn))
            (ldb (byte 4 109) insn)))

      (defun rsx-air-fp-slot (loc)
        "the interface slot of fragment input location LOC, 31 for none"
        (declare (type u8 loc))
        (case loc (0 0) (1 1) (2 2) (5 3) (7 4) (8 5) (9 6) (10 7) (11 8) (12 9) (13 10)
              (14 11) (15 12) (6 13) (3 15) (4 16) (otherwise 31)))

      (defun rsx-air-note-use (rs index half)
        "temporary INDEX is read or written as R (HALF 0) or as a half register"
        (declare (type rsx-air-shade rs) (type u32 index) (type u1 half))
        (let ((n (if (= half 1) (ash index -1) index)))
          (when (< n 48)
            (setf (aref (rsr-r-use rs) n)
                  (logior (aref (rsr-r-use rs) n) (if (= half 1) 2 1)))))
        nil)

      (defun rsx-air-mixed-p (rs n)
        "1 when R N is used both as R and as a half register"
        (declare (type rsx-air-shade rs) (type u32 n))
        (if (and (< n 48) (= (aref (rsr-r-use rs) n) 3)) 1 0))

      (defun rsx-air-fp-mark-writes (rs depth from to)
        "mark in DEPTH's table the R, H and condition entries the slots FROM up to TO
         write, so a loop header can carry each one in a phi"
        (declare (type rsx-air-shade rs) (type u32 depth from to))
        (let ((s from) (address (rsr-address rs)) (off (* depth 128)))
          (declare (type u32 s off))
          (dotimes (i 128)
            (setf (aref (rsr-loop-wrote-r rs) (+ off i)) 0
                  (aref (rsr-loop-wrote-h rs) (+ off i)) 0
                  (aref (rsr-loop-wrote-ccb rs) (+ off i)) 0))
          (loop
            (when (or (>= s to) (>= s 1023)) (return))
            (let* ((insn (isa.rsx:fp-fetch address s))
                   (c (isa.rsx:fp-has-constant insn))
                   (i (isa.rsx:fp-decode insn)))
              (when (>= i 0)
                (let ((kind (rsx-air-fp-kind-of i)))
                  (unless (or (rsx-air-fp-control-p kind)
                              (= kind *rsx-air-k-nop*)
                              (= kind *rsx-air-k-fenct*)
                              (= kind *rsx-air-k-fencb*))
                    (when (= (ldb (byte 1 126) insn) 0)
                      (if (= (ldb (byte 1 103) insn) 1)
                          (setf (aref (rsr-loop-wrote-h rs) (+ off (ldb (byte 6 97) insn))) 1)
                          (setf (aref (rsr-loop-wrote-r rs) (+ off (ldb (byte 6 97) insn))) 1)))
                    (when (= (ldb (byte 1 104) insn) 1)
                      (setf (aref (rsr-loop-wrote-ccb rs) (+ off (ldb (byte 1 94) insn))) 1)))))
              (setq s (+ s 1 c))))))

      (defun rsx-air-fp-mark-func-writes (rs to)
        "mark the R, H and condition entries the function writes up to TO"
        (declare (type rsx-air-shade rs) (type u32 to))
        (let ((s 0) (address (rsr-address rs)))
          (declare (type u32 s))
          (dotimes (i 128)
            (setf (aref (rsr-func-wrote-r rs) i) 0
                  (aref (rsr-func-wrote-h rs) i) 0
                  (aref (rsr-func-wrote-ccb rs) i) 0))
          (loop
            (when (or (>= s to) (>= s 1023)) (return))
            (let* ((insn (isa.rsx:fp-fetch address s))
                   (c (isa.rsx:fp-has-constant insn))
                   (i (isa.rsx:fp-decode insn)))
              (when (>= i 0)
                (let ((kind (rsx-air-fp-kind-of i)))
                  (unless (or (rsx-air-fp-control-p kind)
                              (= kind *rsx-air-k-nop*)
                              (= kind *rsx-air-k-fenct*)
                              (= kind *rsx-air-k-fencb*))
                    (when (= (ldb (byte 1 126) insn) 0)
                      (if (= (ldb (byte 1 103) insn) 1)
                          (setf (aref (rsr-func-wrote-h rs) (ldb (byte 6 97) insn)) 1)
                          (setf (aref (rsr-func-wrote-r rs) (ldb (byte 6 97) insn)) 1)))
                    (when (= (ldb (byte 1 104) insn) 1)
                      (setf (aref (rsr-func-wrote-ccb rs) (ldb (byte 1 94) insn)) 1)))))
              (setq s (+ s 1 c))))))

      (defun rsx-air-fp-scan (rs address)
        "the fragment program's length, the slots of its constants, the inputs it reads and how each R
         register is used (R, half, or both)"
        (declare (type rsx-air-shade rs) (type u32 address))
        (let ((s 0) (key (rsr-key rs)))
          (declare (type u32 s))
          (setf (rsr-const-count rs) 0 (rsr-in-used rs) 0 (rsr-loops rs) 0)
          (dotimes (i 48) (setf (aref (rsr-r-use rs) i) 0))
          ;; what the epilogue reads: one colour register per target (R0, R2, R3, R4), and R1 for depth
          (when (logtest (rsk-shader-control key) #x40)
            (let ((n (min 4 (max 1 (rsk-targets key)))))
              (dotimes (i n)
                (rsx-air-note-use rs (case i (0 0) (1 2) (2 3) (otherwise 4)) 0))))
          (when (logtest (rsk-shader-control key) #x0E)
            (rsx-air-note-use rs 1 0))
          (loop
            (when (>= s 1023) (return))
            (loop
              (when (= (rsr-loops rs) 0) (return))
              (when (< s (aref (rsr-scan-loop-end rs) (- (rsr-loops rs) 1))) (return))
              (setf (rsr-loops rs) (- (rsr-loops rs) 1)))
            (let* ((insn (isa.rsx:fp-fetch address s)) (c (isa.rsx:fp-has-constant insn)))
              (when (and (= c 1) (< (rsr-const-count rs) 252))
                (setf (aref (rsr-const-slot rs) (rsr-const-count rs)) (+ s 1)
                      (aref (rsr-slot-const rs) (+ s 1)) (rsr-const-count rs)
                      (rsr-const-count rs) (+ (rsr-const-count rs) 1)))
              (dotimes (k 3)
                (let* ((operand (ldb (byte 18 (case k (0 64) (1 32) (otherwise 0))) insn))
                       (type (ldb (byte 2 0) operand)))
                  (when (= type 1)
                    (if (and (= (ldb (byte 1 30) insn) 1) (> (rsr-loops rs) 0))
                        ;; an indexed input can name any of TEX0..9 when a loop selects it
                        (dotimes (k 10)
                          (let ((slot (rsx-air-fp-slot (+ 4 k))))
                            (when (< slot 31)
                              (setf (rsr-in-used rs)
                                    (logior (rsr-in-used rs) (ash 1 slot))))))
                        (let ((i (rsx-air-fp-input-index insn)))
                          (when (< i 15)
                            (let ((slot (rsx-air-fp-slot i)))
                              (when (< slot 31)
                                (setf (rsr-in-used rs)
                                      (logior (rsr-in-used rs) (ash 1 slot)))))))))))
              ;; each temporary source and the destination, as R or as a half register
              (let ((op (isa.rsx::fp-opcode insn)))
                (unless (isa.rsx::fp-flow-p op)
                  (dotimes (k 3)
                    (let ((o (ldb (byte 18 (case k (0 64) (1 32) (otherwise 0))) insn)))
                      (when (= (ldb (byte 2 0) o) 0)
                        (rsx-air-note-use rs (ldb (byte 6 2) o) (ldb (byte 1 8) o)))))
                  (when (= (ldb (byte 1 126) insn) 0)
                    (rsx-air-note-use rs (ldb (byte 6 97) insn) (ldb (byte 1 103) insn)))))
              ;; a texture sample marks its unit and its dimension, so ais-begin-fragment declares it
              (let ((i (isa.rsx:fp-decode insn)))
                (when (>= i 0)
                  (let ((kind (rsx-air-fp-kind-of i)))
                    (when (or (= kind *rsx-air-k-loop*) (= kind *rsx-air-k-rep*))
                      (let ((end (ash (ldb (byte 32 0) insn) -2)))
                        (when (< (rsr-loops rs) 4)
                          (setf (aref (rsr-scan-loop-end rs) (rsr-loops rs)) end)
                          (setf (rsr-loops rs) (+ (rsr-loops rs) 1)))))
                    (when (or (= kind *rsx-air-k-tex*) (= kind *rsx-air-k-txp*) (= kind *rsx-air-k-txd*)
                              (= kind *rsx-air-k-txb*) (= kind *rsx-air-k-txl*))
                      (let* ((unit (ldb (byte 4 113) insn))
                             (tk (aref (isel::rsk-tex-kind (rsr-key rs)) unit))
                             (dim (rsx-air-kind-dim tk))
                             (iface (air-ash-iface (rsr-sh rs))))
                        (setf (sif-sampler-used iface) (logior (sif-sampler-used iface) (ash 1 unit))
                              (aref (sif-sampler-dim iface) unit) dim
                              (aref (sif-sampler-flags iface) unit) (rsx-air-kind-flags tk)))))))
              (setq s (+ s 1 c))
              (when (= (ldb (byte 1 96) insn) 1) (return))))
          (rsx-air-fp-mark-func-writes rs s)
          (setf (rsr-length rs) s (rsr-loops rs) 0)
          nil))

      (defun rsx-air-fp-indexed-input (rs insn)
        "the vec4 an IDX source reads: TEX0..9 selected by the innermost loop index"
        (declare (type rsx-air-shade rs) (type (unsigned-byte 128) insn))
        (let* ((sh (rsr-sh rs)) (l (rsr-loops rs)))
          (if (= l 0)
              (let* ((i (+ 4 (ldb (byte 11 19) insn))) (slot (rsx-air-fp-input-slot rs i)))
                (if (and (< i 15) (< slot 31)) (rsx-air-input rs slot)
                    (air-ais-const-v4f32 sh 0 0 0 1)))
              (let* ((idx (aref (rsr-loop-index rs) (- l 1)))
                     (sum (air-ais-binop sh +air-aty-i32+ +air-binop-add+ idx
                                              (air-ais-const-i32 sh (ldb (byte 11 19) insn))))
                     (sv (air-ais-splat-i32 sh sum))
                     (v (air-ais-const-v4f32 sh 0 0 0 1)))
                (declare (type u32 idx sum sv v))
                (dotimes (k 10 v)
                  (let* ((kv (air-ais-const-v4i32 sh k k k k))
                         (c (air-ais-icmp sh +air-aty-v4i1+ +air-icmp-eq+ sv kv))
                         (slot (rsx-air-fp-input-slot rs (+ 4 k)))
                         (in (if (< slot 31) (rsx-air-input rs slot)
                                 (air-ais-const-v4f32 sh 0 0 0 1))))
                    (setq v (air-ais-select sh +air-aty-v4f32+ c in v))))))))

      (defun rsx-air-fp-src (rs insn k)
        "source K of the FP instruction INSN as a v4 id, or 0 when a named input is not supported"
        (declare (type rsx-air-shade rs) (type (unsigned-byte 128) insn) (type (unsigned-byte 2) k))
        (let* ((sh (rsr-sh rs))
               (operand (ldb (byte 18 (case k (0 64) (1 32) (otherwise 0))) insn))
               (type (ldb (byte 2 0) operand)) (index (ldb (byte 6 2) operand))
               (fp16 (ldb (byte 1 8) operand))
               (prec (ldb (byte 3 (case k (0 51) (1 54) (otherwise 57))) insn))
               (abs (ldb (byte 1 (case k (0 93) (1 50) (otherwise 18))) insn)))
          ;; a half source names H for a temporary; an input or constant has no H form, and a register
          ;; used both as R and as H needs the packed form this bank does not hold
          (when (and (= fp16 1)
                     (or (/= type 0) (= (rsx-air-mixed-p rs (ash index -1)) 1)))
            (incf (rsr-failures rs))
            (incf *rsx-air-fail-src*)
            (return-from rsx-air-fp-src 0))
          (when (and (= type 0) (= fp16 1) (= prec 1)) (setq prec 0))
          ;; input 14 is the SSA input and has no AIR fragment parameter; 15 and above are zero
          (when (and (= type 1) (/= (ldb (byte 1 30) insn) 1)
                     (= (rsx-air-fp-input-index insn) 14))
            (incf (rsr-failures rs))
            (incf *rsx-air-fail-src*)
            (return-from rsx-air-fp-src 0))
          (let* ((raw (case type
                        (0 (if (= fp16 1) (aref (rsr-h rs) index) (aref (rsr-r rs) index)))
                        (1 (if (= (ldb (byte 1 30) insn) 1)
                               (let ((v (rsx-air-fp-indexed-input rs insn)))
                                 (if (= (ldb (byte 1 31) insn) 1)
                                     (air-ais-fop
                                      sh +air-aty-v4f32+ +air-binop-mul+ v
                                      (air-ais-splat
                                       sh (air-ais-extractelt
                                           sh +air-aty-f32+ (rsx-air-input rs 0)
                                           (air-ais-const-i32 sh 3))))
                                     v))
                               (let ((i (rsx-air-fp-input-index insn)))
                                 (when (or (< i 4) (> i 13)) (setq prec 0))
                                 (let ((slot (rsx-air-fp-input-slot rs i)))
                                   (if (or (>= i 15) (>= slot 31))
                                       (air-ais-const-v4f32 sh 0 0 0 0)
                                       (let ((v (rsx-air-input rs slot)))
                                         (when (or (= i 1) (= i 2))
                                           (setq v (rsx-air-sat rs v)))
                                         (if (and (= (ldb (byte 1 31) insn) 1) (>= i 4) (<= i 13))
                                             (air-ais-fop
                                              sh +air-aty-v4f32+ +air-binop-mul+ v
                                              (air-ais-splat
                                               sh (air-ais-extractelt
                                                   sh +air-aty-f32+ (rsx-air-input rs 0)
                                                   (air-ais-const-i32 sh 3))))
                                             v)))))))
                        (2 (air-ais-buffer-load sh (aref (air-ash-bank-handle sh) 1)
                                                      +air-aty-v4f32+ +air-aty-ptr-v4f32-const+
                                                      (air-ais-const-i32 sh (+ +rsx-fp-params+
                                                                                     (aref (rsr-slot-const rs)
                                                                                           (+ (rsr-pc rs) 1)))) 0))
                        (otherwise (air-ais-const-v4f32 sh 0 0 0 0)))))
            ;; the 3-bit field again: ctil types a variable set in a branch as any integer
            (rsxair-vec-fp-operand-value sh raw (ldb (byte 8 9) operand) (ldb (byte 3 0) prec) abs
                                         (ldb (byte 1 17) operand)))))

      (defun rsx-air-fp-write (rs insn v)
        "the fragment result V written to its register, or a named refusal"
        (declare (type rsx-air-shade rs) (type (unsigned-byte 128) insn) (type u32 v))
        (let* ((sh (rsr-sh rs))
               (code (ldb (byte 3 82) insn))
               (ccreg (ldb (byte 1 95) insn))
               (csel (ldb (byte 8 85) insn))
               (mask (ldb (byte 4 105) insn))
               (scale (ldb (byte 3 60) insn))
               (dh (ldb (byte 1 103) insn))
               (prec (ldb (byte 2 118) insn))
               (ccm (ldb (byte 1 94) insn))
               (setcc (ldb (byte 1 104) insn)))
          (when (= code 0) (return-from rsx-air-fp-write nil))
          (let ((wc (rsx-air-write-cond 1 code ccreg csel)))
            (if (= (ldb (byte 1 126) insn) 1)
                (when (= setcc 1)
                  (let ((scaled (rsxair-lane-fp-scale-lane sh v scale)))
                    (rsx-air-store rs 1 ccm scaled mask wc)))
                (progn
                  ;; a half destination writes the H bank; a register used both as R and as H needs the
                  ;; packed form this bank does not hold
                  (when (and (= dh 1)
                             (= (rsx-air-mixed-p rs (ash (ldb (byte 6 97) insn) -1)) 1))
                    (incf (rsr-failures rs))
                    (incf *rsx-air-fail-write*)
                    (return-from rsx-air-fp-write nil))
                  (let* ((op (isa.rsx::fp-opcode insn))
                         (res (rsxair-lane-fp-result-precision
                               sh
                               (rsxair-lane-fp-half-if
                                sh
                                (rsxair-lane-fp-scale-lane sh v scale)
                                dh)
                               dh prec (ldb (byte 1 127) insn)
                               (if (isa.rsx::fp-exempt-p op) 1 0))))
                    (if (= dh 1)
                        (rsx-air-store rs 3 (ldb (byte 6 97) insn) res mask wc)
                        (rsx-air-store rs 0 (ldb (byte 6 97) insn) res mask wc))
                    (when (= setcc 1) (rsx-air-store rs 1 ccm res mask wc)))))))
        nil)

      (defun rsx-air-sample-signed (rs v mask)
        "V's channels in MASK expanded from an unsigned byte to a signed one: (b-256)/127 clamped at -1"
        (declare (type rsx-air-shade rs) (type u32 v) (type u8 mask))
        (let* ((sh (rsr-sh rs))
               (c255 (air-ais-splat sh (air-ais-const-f32 sh (f32-bits isa.rsx:+rsx-tex-snorm-scale+))))
               (c127h (air-ais-splat sh (air-ais-const-f32 sh (f32-bits isa.rsx:+rsx-tex-snorm-half+))))
               (c256 (air-ais-splat sh (air-ais-const-f32 sh (f32-bits isa.rsx:+rsx-tex-snorm-bias+))))
               (c127 (air-ais-splat sh (air-ais-const-f32 sh (f32-bits isa.rsx:+rsx-tex-snorm-max+))))
               (cm1 (air-ais-splat sh (air-ais-const-f32 sh (f32-bits isa.rsx:+rsx-tex-snorm-floor+))))
               (b (air-ais-fop sh +air-aty-v4f32+ +air-binop-mul+ v c255))
               (neg (air-ais-fcmp sh +air-aty-v4i1+ +air-fcmp-oge+ b c127h))
               (d (air-ais-fop sh +air-aty-v4f32+ +air-binop-sub+ b c256))
               (s (air-ais-select sh +air-aty-v4f32+ neg d b))
               (q (air-ais-fop sh +air-aty-v4f32+ +air-binop-sdiv+ s c127))
               (lo (air-ais-fcmp sh +air-aty-v4i1+ +air-fcmp-olt+ q cm1))
               (s2 (air-ais-select sh +air-aty-v4f32+ lo cm1 q)))
          (air-ais-merge sh v s2 mask)))

      (defun rsx-air-sample-srgb (rs v mask)
        "V's channels in MASK decoded from sRGB to linear, one channel at a time"
        (declare (type rsx-air-shade rs) (type u32 v) (type u8 mask))
        (let ((sh (rsr-sh rs)) (out v))
          (declare (type u32 out))
          (dotimes (c 4)
            (when (logbitp c mask)
              (let* ((i (air-ais-const-i32 sh c))
                     (x (air-ais-extractelt sh +air-aty-f32+ v i))
                     (lo (air-ais-fop sh +air-aty-f32+ +air-binop-mul+ x
                                           (air-ais-const-f32 sh (f32-bits isa.rsx:+rsx-tex-srgb-scale+))))
                     (t1 (air-ais-fop sh +air-aty-f32+ +air-binop-add+ x
                                           (air-ais-const-f32 sh (f32-bits isa.rsx:+rsx-tex-srgb-offset+))))
                     (t2 (air-ais-fop sh +air-aty-f32+ +air-binop-sdiv+ t1
                                           (air-ais-const-f32 sh (f32-bits isa.rsx:+rsx-tex-srgb-gain+))))
                     (hi (air-ais-call sh +air-ax-pow-f32+ +air-aty-f32+ 2 t2
                                            (air-ais-const-f32 sh (f32-bits isa.rsx:+rsx-tex-srgb-power+)) 0 0))
                     (small (air-ais-fcmp sh +air-aty-i1+ +air-fcmp-ole+ x
                                               (air-ais-const-f32 sh (f32-bits isa.rsx:+rsx-tex-srgb-threshold+))))
                     (d (air-ais-select sh +air-aty-f32+ small lo hi)))
                (setq out (air-ais-insertelt sh +air-aty-v4f32+ out d i)))))
          out))

      (defun rsx-air-sample-expand (rs v mask)
        "V's channels in MASK expanded: x * 2 - 1"
        (declare (type rsx-air-shade rs) (type u32 v) (type u8 mask))
        (let* ((sh (rsr-sh rs))
               (two (air-ais-splat sh (air-ais-const-f32 sh (f32-bits isa.rsx:+rsx-tex-expand-scale+))))
               (one (air-ais-splat sh (air-ais-const-f32 sh (f32-bits isa.rsx:+rsx-tex-expand-bias+))))
               (m (air-ais-fop sh +air-aty-v4f32+ +air-binop-mul+ v two))
               (e (air-ais-fop sh +air-aty-v4f32+ +air-binop-sub+ m one)))
          (air-ais-merge sh v e mask)))

      (defun rsx-air-sample-kill (rs v)
        "discard the fragment when V's alpha is 0: the kill block branches back to the continuation"
        (declare (type rsx-air-shade rs) (type u32 v))
        (let* ((sh (rsr-sh rs))
               (a (air-ais-extractelt sh +air-aty-f32+ v
                                           (air-ais-const-i32 sh isa.rsx:+rsx-tex-kill-component+)))
               (c (air-ais-fcmp sh +air-aty-i1+ +air-fcmp-oeq+ a
                                     (air-ais-const-f32 sh (f32-bits isa.rsx:+rsx-tex-kill-value+))))
               (cur (air-ash-cur-bb sh))
               (kill (air-ais-begin-block sh))
               (cont (air-ais-begin-block sh)))
          (declare (type u32 cur kill cont))
          (air-ais-set-block sh cur)
          (air-ais-condbr sh c kill cont)
          (air-ais-set-block sh kill)
          (air-ais-kill sh)
          (air-ais-br sh cont)
          (air-ais-set-block sh cont)
          nil))

      (defun rsx-air-fp-v2-of (sh v)
        "the x and y components of V as a v2f32"
        (declare (type u32 v))
        (let* ((v0 (air-ais-undef sh +air-aty-v2f32+))
               (v1 (air-ais-insertelt
                    sh +air-aty-v2f32+ v0
                    (air-ais-extractelt sh +air-aty-f32+ v (air-ais-const-i32 sh 0))
                    (air-ais-const-i32 sh 0))))
          (air-ais-insertelt
           sh +air-aty-v2f32+ v1
           (air-ais-extractelt sh +air-aty-f32+ v (air-ais-const-i32 sh 1))
           (air-ais-const-i32 sh 1))))

      (defun rsx-air-fp-v3-of (sh v)
        "the x, y and z components of V as a v3f32"
        (declare (type u32 v))
        (let* ((v0 (air-ais-undef sh +air-aty-v3f32+))
               (v1 (air-ais-insertelt
                    sh +air-aty-v3f32+ v0
                    (air-ais-extractelt sh +air-aty-f32+ v (air-ais-const-i32 sh 0))
                    (air-ais-const-i32 sh 0)))
               (v2 (air-ais-insertelt
                    sh +air-aty-v3f32+ v1
                    (air-ais-extractelt sh +air-aty-f32+ v (air-ais-const-i32 sh 1))
                    (air-ais-const-i32 sh 1))))
          (air-ais-insertelt
           sh +air-aty-v3f32+ v2
           (air-ais-extractelt sh +air-aty-f32+ v (air-ais-const-i32 sh 2))
           (air-ais-const-i32 sh 2))))

      (defun rsx-air-fp-sample (rs insn coords dx dy kind)
        "a 2D, 3D or cube texture sample or a 2D or cube shadow compare of the unit in INSN
         from COORDS, DX and DY the txd gradients, 0 when refused"
        (declare (type rsx-air-shade rs) (type (unsigned-byte 128) insn)
                 (type u32 coords dx dy kind))
        (let* ((sh (rsr-sh rs)) (unit (ldb (byte 4 113) insn))
               (control (aref (rsk-tex-control (rsr-key rs)) unit))
               (tk (aref (rsk-tex-kind (rsr-key rs)) unit)))
          (declare (type u8 unit tk) (type u32 control))
          ;; tex, txp, txd, txb and txl; an unbound unit samples its 2D dummy, and the unit must be
          ;; 2D, 3D, cube, 2D shadow or cube shadow
          (unless (and (or (= kind *rsx-air-k-tex*) (= kind *rsx-air-k-txp*)
                           (= kind *rsx-air-k-txd*) (= kind *rsx-air-k-txb*)
                           (= kind *rsx-air-k-txl*))
                       (or (= tk 0) (= tk 1) (= tk 2) (= tk 3) (= tk 4) (= tk 5)))
            (incf (rsr-failures rs))
            (return-from rsx-air-fp-sample 0))
          ;; the AIR gradient, bias and level samples for a 3D unit are refused
          (when (and (or (= kind *rsx-air-k-txd*) (= kind *rsx-air-k-txb*)
                         (= kind *rsx-air-k-txl*))
                     (= tk 2))
            (return-from rsx-air-fp-sample 0))
          ;; unnormalised coordinates divide by width, height and depth (1 for a cube, so x and y
          ;; scale and z stays). The gradients of a txd are not rescaled, so an unnormalised txd is
          ;; refused.
          (when (and (= kind *rsx-air-k-txd*) (= (ldb (byte 1 12) control) 1))
            (return-from rsx-air-fp-sample 0))
          (let* ((x (air-ais-extractelt sh +air-aty-f32+ coords (air-ais-const-i32 sh 0)))
                 (y (air-ais-extractelt sh +air-aty-f32+ coords (air-ais-const-i32 sh 1)))
                 (v (if (or (= tk 0) (= tk 1) (= tk 4))
                        (let* ((v0 (air-ais-undef sh +air-aty-v2f32+))
                               (v1 (air-ais-insertelt sh +air-aty-v2f32+ v0 x
                                                           (air-ais-const-i32 sh 0)))
                               (xy (air-ais-insertelt sh +air-aty-v2f32+ v1 y
                                                           (air-ais-const-i32 sh 1)))
                               ;; unnormalised coordinates are in texels: divided by the unit's size
                               (xy (if (= (ldb (byte 1 12) control) 1)
                                       (let* ((size (aref (rsk-tex-size (rsr-key rs)) unit))
                                              (wf (float (logand size #xFFFF) 1.0))
                                              (hf (float (ldb (byte 16 16) size) 1.0))
                                              (sv (air-ais-insertelt
                                                   sh +air-aty-v2f32+
                                                   (air-ais-insertelt
                                                    sh +air-aty-v2f32+
                                                    (air-ais-undef sh +air-aty-v2f32+)
                                                    (air-ais-const-f32 sh (f32-bits wf))
                                                    (air-ais-const-i32 sh 0))
                                                   (air-ais-const-f32 sh (f32-bits hf))
                                                   (air-ais-const-i32 sh 1))))
                                         (air-ais-fop sh +air-aty-v2f32+
                                                           +air-binop-sdiv+ xy sv))
                                       xy))
                               ;; txp divides the coordinates by w; a cube direction is not divided
                               (xy (if (= kind *rsx-air-k-txp*)
                                       (let* ((w (air-ais-extractelt
                                                  sh +air-aty-f32+ coords
                                                  (air-ais-const-i32 sh 3)))
                                              (w0 (air-ais-insertelt
                                                   sh +air-aty-v2f32+
                                                   (air-ais-undef sh +air-aty-v2f32+) w
                                                   (air-ais-const-i32 sh 0)))
                                              (w2 (air-ais-insertelt
                                                   sh +air-aty-v2f32+ w0 w
                                                   (air-ais-const-i32 sh 1))))
                                         (air-ais-fop sh +air-aty-v2f32+
                                                           +air-binop-sdiv+ xy w2))
                                       xy)))
                          (if (= tk 4)
                              (let ((ref (air-ais-extractelt
                                          sh +air-aty-f32+ coords
                                          (air-ais-const-i32 sh 2))))
                                (cond
                                  ((= kind *rsx-air-k-txd*)
                                   (air-ais-sample-compare-2d-grad
                                    sh (air-ais-tex sh unit) (air-ais-samp sh unit)
                                    xy ref (rsx-air-fp-v2-of sh dx) (rsx-air-fp-v2-of sh dy)))
                                  ((or (= kind *rsx-air-k-txb*) (= kind *rsx-air-k-txl*))
                                   (let ((lod (air-ais-extractelt sh +air-aty-f32+ dx
                                                                       (air-ais-const-i32 sh 0))))
                                     (if (= kind *rsx-air-k-txl*)
                                         (air-ais-sample-compare-2d
                                          sh (air-ais-tex sh unit) (air-ais-samp sh unit)
                                          xy ref 1 lod)
                                         (air-ais-sample-compare-2d
                                          sh (air-ais-tex sh unit) (air-ais-samp sh unit)
                                          xy ref 0 lod))))
                                  (t
                                   (air-ais-sample-compare-2d
                                    sh (air-ais-tex sh unit) (air-ais-samp sh unit)
                                    xy ref))))
                              (cond
                                ((= kind *rsx-air-k-txd*)
                                 (air-ais-sample-grad
                                  sh (air-ais-tex sh unit) (air-ais-samp sh unit)
                                  xy (rsx-air-fp-v2-of sh dx) (rsx-air-fp-v2-of sh dy)))
                                ((or (= kind *rsx-air-k-txb*) (= kind *rsx-air-k-txl*))
                                 (let ((lod (air-ais-extractelt sh +air-aty-f32+ dx
                                                                     (air-ais-const-i32 sh 0))))
                                   (if (= kind *rsx-air-k-txl*)
                                       (air-ais-sample-lod sh (air-ais-tex sh unit)
                                                                (air-ais-samp sh unit) xy lod)
                                       (air-ais-sample-bias sh (air-ais-tex sh unit)
                                                                 (air-ais-samp sh unit) xy lod))))
                                (t
                                 (air-ais-sample sh (air-ais-tex sh unit)
                                                      (air-ais-samp sh unit) xy)))))
                        (let* ((z (air-ais-extractelt sh +air-aty-f32+ coords
                                                           (air-ais-const-i32 sh 2)))
                               (v0 (air-ais-undef sh +air-aty-v3f32+))
                               (v1 (air-ais-insertelt sh +air-aty-v3f32+ v0 x
                                                           (air-ais-const-i32 sh 0)))
                               (v2 (air-ais-insertelt sh +air-aty-v3f32+ v1 y
                                                           (air-ais-const-i32 sh 1)))
                               (xyz (air-ais-insertelt sh +air-aty-v3f32+ v2 z
                                                            (air-ais-const-i32 sh 2)))
                               ;; unnormalised 3D coordinates are divided by width, height and depth
                               (xyz (if (= (ldb (byte 1 12) control) 1)
                                       (let* ((size (aref (rsk-tex-size (rsr-key rs)) unit))
                                              (wf (float (logand size #xFFFF) 1.0))
                                              (hf (float (ldb (byte 16 16) size) 1.0))
                                              (df (float (aref (rsk-tex-depth (rsr-key rs)) unit) 1.0))
                                              (sv (air-ais-insertelt
                                                   sh +air-aty-v3f32+
                                                   (air-ais-insertelt
                                                    sh +air-aty-v3f32+
                                                    (air-ais-insertelt
                                                     sh +air-aty-v3f32+
                                                     (air-ais-undef sh +air-aty-v3f32+)
                                                     (air-ais-const-f32 sh (f32-bits wf))
                                                     (air-ais-const-i32 sh 0))
                                                    (air-ais-const-f32 sh (f32-bits hf))
                                                    (air-ais-const-i32 sh 1))
                                                   (air-ais-const-f32 sh (f32-bits df))
                                                   (air-ais-const-i32 sh 2))))
                                         (air-ais-fop sh +air-aty-v3f32+
                                                           +air-binop-sdiv+ xyz sv))
                                       xyz))
                               ;; txp of 3D divides by w; the cube direction is not divided
                               (xyz (if (and (= kind *rsx-air-k-txp*) (= tk 2))
                                       (let* ((w (air-ais-extractelt
                                                  sh +air-aty-f32+ coords
                                                  (air-ais-const-i32 sh 3)))
                                              (w0 (air-ais-insertelt
                                                   sh +air-aty-v3f32+
                                                   (air-ais-undef sh +air-aty-v3f32+) w
                                                   (air-ais-const-i32 sh 0)))
                                              (w1 (air-ais-insertelt
                                                   sh +air-aty-v3f32+ w0 w
                                                   (air-ais-const-i32 sh 1)))
                                              (w3 (air-ais-insertelt
                                                   sh +air-aty-v3f32+ w1 w
                                                   (air-ais-const-i32 sh 2))))
                                         (air-ais-fop sh +air-aty-v3f32+
                                                           +air-binop-sdiv+ xyz w3))
                                       xyz)))
                          (cond
                            ((= tk 2)
                             (air-ais-sample-3d sh (air-ais-tex sh unit)
                                                     (air-ais-samp sh unit) xyz))
                            ((= tk 5)
                             (let ((ref (air-ais-extractelt
                                         sh +air-aty-f32+ coords
                                         (air-ais-const-i32 sh 3))))
                               (cond
                                 ((= kind *rsx-air-k-txd*)
                                  (air-ais-sample-compare-cube-grad
                                   sh (air-ais-tex sh unit) (air-ais-samp sh unit)
                                   xyz ref (rsx-air-fp-v3-of sh dx) (rsx-air-fp-v3-of sh dy)))
                                 ((or (= kind *rsx-air-k-txb*) (= kind *rsx-air-k-txl*))
                                  (let ((lod (air-ais-extractelt sh +air-aty-f32+ dx
                                                                      (air-ais-const-i32 sh 0))))
                                    (if (= kind *rsx-air-k-txl*)
                                        (air-ais-sample-compare-cube
                                         sh (air-ais-tex sh unit) (air-ais-samp sh unit)
                                         xyz ref 1 lod)
                                        (air-ais-sample-compare-cube
                                         sh (air-ais-tex sh unit) (air-ais-samp sh unit)
                                         xyz ref 0 lod))))
                                 (t
                                  (air-ais-sample-compare-cube
                                   sh (air-ais-tex sh unit) (air-ais-samp sh unit)
                                   xyz ref)))))
                            (t
                             (cond
                               ((= kind *rsx-air-k-txd*)
                                (air-ais-sample-cube-grad
                                 sh (air-ais-tex sh unit) (air-ais-samp sh unit)
                                 xyz (rsx-air-fp-v3-of sh dx) (rsx-air-fp-v3-of sh dy)))
                               ((or (= kind *rsx-air-k-txb*) (= kind *rsx-air-k-txl*))
                                (let ((lod (air-ais-extractelt sh +air-aty-f32+ dx
                                                                    (air-ais-const-i32 sh 0))))
                                  (if (= kind *rsx-air-k-txl*)
                                      (air-ais-sample-cube
                                       sh (air-ais-tex sh unit) (air-ais-samp sh unit)
                                       xyz 1 lod)
                                      (air-ais-sample-cube
                                       sh (air-ais-tex sh unit) (air-ais-samp sh unit)
                                       xyz 0 lod))))
                               (t
                                (air-ais-sample-cube
                                 sh (air-ais-tex sh unit) (air-ais-samp sh unit)
                                 xyz))))))))
                 (ops (isa.rsx:rsx-sample-ops control (ldb (byte 1 117) insn))))
            (dotimes (i 3)
              (let ((e (ldb (byte 8 (* 8 i)) ops)))
                (when (/= e 0)
                  (let ((op (ldb (byte 4 0) e)) (mask (ldb (byte 4 4) e)))
                    (declare (type u8 op mask))
                    (case op
                      (1 (setq v (rsx-air-sample-signed rs v mask)))
                      (2 (setq v (rsx-air-sample-srgb rs v mask)))
                      (otherwise (setq v (rsx-air-sample-expand rs v mask))))))))
            (when (logbitp 13 control) (rsx-air-sample-kill rs v))
            v)))

      (defun rsx-air-fp-insn (rs insn)
        "one fragment instruction's result"
        (declare (type rsx-air-shade rs) (type (unsigned-byte 128) insn))
        (let ((i (isa.rsx:fp-decode insn)))
          (when (< i 0) (incf (rsr-failures rs)) (incf *rsx-air-fail-flow*) (return-from rsx-air-fp-insn nil))
          (let ((kind (rsx-air-fp-kind-of i)))
            (cond ((or (= kind *rsx-air-k-nop*) (= kind *rsx-air-k-fenct*) (= kind *rsx-air-k-fencb*)) nil)
                  ((rsx-air-fp-control-p kind) (incf (rsr-failures rs)) (incf *rsx-air-fail-flow*))
                  ;; a move is its source: the cover has no plan for a copy
                  ((= kind *rsx-air-k-mov*)
                   (rsx-air-fp-write rs insn (rsx-air-fp-src rs insn 0)))
                  (t (let* ((s0 (rsx-air-fp-src rs insn 0)) (s1 (rsx-air-fp-src rs insn 1))
                            (s2 (rsx-air-fp-src rs insn 2)))
                       (cond
                         ((or (= kind *rsx-air-k-tex*) (= kind *rsx-air-k-txp*) (= kind *rsx-air-k-txd*)
                              (= kind *rsx-air-k-txb*) (= kind *rsx-air-k-txl*))
                          (let ((v (rsx-air-fp-sample rs insn s0 s1 s2 kind)))
                            (if (= v 0) (progn (incf (rsr-failures rs)) (incf *rsx-air-fail-plan*))
                                (rsx-air-fp-write rs insn v))))
                         (t (let ((v (if (>= kind +rsx-air-plan-base+)
                                         (rsxair-plan (rsr-sh rs) (- kind +rsx-air-plan-base+)
                                                      (rsx-air-sources rs s0 s1 s2))
                                         0)))
                              (if (= v 0) (progn (incf (rsr-failures rs)) (incf *rsx-air-fail-plan*))
                                  (rsx-air-fp-write rs insn v)))))))))
          nil))

      (defun rsx-air-fp-cond (rs insn)
        "the condition of a fragment flow instruction as an i1 AIR handle"
        (declare (type rsx-air-shade rs) (type (unsigned-byte 128) insn))
        (let* ((sh (rsr-sh rs))
               (code (ldb (byte 3 82) insn))
               (pred 0)
               (zero (air-ais-const-f32 sh 0))
               (any (air-ais-const-i32 sh 0)))
          (declare (type u8 code) (type u16 pred) (type u32 zero any))
          (when (= code 7) (return-from rsx-air-fp-cond (air-ais-const-i1 sh 1)))
          (when (= code 0) (return-from rsx-air-fp-cond (air-ais-const-i1 sh 0)))
          (setq pred (case code
                       (1 +air-fcmp-olt+)
                       (2 +air-fcmp-oeq+)
                       (3 +air-fcmp-ole+)
                       (4 +air-fcmp-ogt+)
                       (5 +air-fcmp-one+)
                       (otherwise +air-fcmp-oge+)))
          (let ((cvec (air-ais-swizzle
                       sh (aref (rsr-ccb rs) (ldb (byte 1 95) insn))
                       (ldb (byte 8 85) insn))))
            (declare (type u32 cvec))
            (dotimes (k 4)
              (let* ((idx (air-ais-const-i32 sh k))
                     (x (air-ais-extractelt sh +air-aty-f32+ cvec idx))
                     (b (air-ais-fcmp sh +air-aty-i1+ pred x zero))
                     (u (air-ais-cast sh +air-aty-i32+ +air-cast-zext+ b)))
                (declare (type u32 idx x b u))
                (setq any (air-ais-binop sh +air-aty-i32+ +air-binop-or+ any u)))))
          (air-ais-icmp sh +air-aty-i1+ +air-icmp-ne+ any
                             (air-ais-const-i32 sh 0))))

      (defun rsx-air-fp-if-save (rs depth)
        "save the current register banks as an IFE entry state at DEPTH"
        (declare (type rsx-air-shade rs) (type u32 depth))
        (let ((off (* depth 128)))
          (declare (type u32 off))
          (dotimes (i 128)
            (setf (aref (rsr-if-r rs) (+ off i)) (aref (rsr-r rs) i)
                  (aref (rsr-if-h rs) (+ off i)) (aref (rsr-h rs) i)
                  (aref (rsr-if-ccb rs) (+ off i)) (aref (rsr-ccb rs) i)))))

      (defun rsx-air-fp-if-restore (rs depth)
        "restore the IFE entry register banks at DEPTH"
        (declare (type rsx-air-shade rs) (type u32 depth))
        (let ((off (* depth 128)))
          (declare (type u32 off))
          (dotimes (i 128)
            (setf (aref (rsr-r rs) i) (aref (rsr-if-r rs) (+ off i))
                  (aref (rsr-h rs) i) (aref (rsr-if-h rs) (+ off i))
                  (aref (rsr-ccb rs) i) (aref (rsr-if-ccb rs) (+ off i))))))

      (defun rsx-air-fp-if-use-then (rs slot)
        "make the saved then state at SLOT the current banks"
        (declare (type rsx-air-shade rs) (type u32 slot))
        (let ((off (* slot 128)))
          (declare (type u32 off))
          (dotimes (i 128)
            (setf (aref (rsr-r rs) i) (aref (rsr-then-r rs) (+ off i))
                  (aref (rsr-h rs) i) (aref (rsr-then-h rs) (+ off i))
                  (aref (rsr-ccb rs) i) (aref (rsr-then-ccb rs) (+ off i))))))

      (defun rsx-air-fp-if-save-then (rs depth)
        "save the current register banks as the IFE then state at DEPTH"
        (declare (type rsx-air-shade rs) (type u32 depth))
        (let ((off (* depth 128)))
          (declare (type u32 off))
          (dotimes (i 128)
            (setf (aref (rsr-then-r rs) (+ off i)) (aref (rsr-r rs) i)
                  (aref (rsr-then-h rs) (+ off i)) (aref (rsr-h rs) i)
                  (aref (rsr-then-ccb rs) (+ off i)) (aref (rsr-ccb rs) i)))))

      (defun rsx-air-fp-exit-add (rs d cur)
        "add the register state at CUR to loop depth D's exit chain -> its exit block"
        (declare (type rsx-air-shade rs) (type u32 d cur))
        (let* ((sh (rsr-sh rs))
               (off (* d 128))
               (prev (aref (rsr-loop-exit-block rs) d))
               (any (aref (rsr-loop-exit-any rs) d)))
          (declare (type u32 off prev) (type u8 any))
          (when (> (+ (air-ash-bb-n sh) 1) (air-max-bbs))
            (incf (rsr-failures rs))
            (incf *rsx-air-fail-flow*)
            (return-from rsx-air-fp-exit-add 0))
          (let ((x (air-ais-begin-block sh)))
            (declare (type u32 x))
            (when (= (air-ais-failed sh) 1)
              (incf (rsr-failures rs))
              (incf *rsx-air-fail-flow*)
              (return-from rsx-air-fp-exit-add 0))
            (when (= any 1)
              (dotimes (i 128)
                (when (= (aref (rsr-loop-wrote-r rs) (+ off i)) 1)
                  (let ((new (aref (rsr-r rs) i)) (old (aref (rsr-loop-exit-r rs) (+ off i))))
                    (setf (aref (rsr-loop-exit-r rs) (+ off i))
                          (if (/= new old)
                              (air-ais-phi sh +air-aty-v4f32+ new cur old prev)
                              old))))
                (when (= (aref (rsr-loop-wrote-h rs) (+ off i)) 1)
                  (let ((new (aref (rsr-h rs) i)) (old (aref (rsr-loop-exit-h rs) (+ off i))))
                    (setf (aref (rsr-loop-exit-h rs) (+ off i))
                          (if (/= new old)
                              (air-ais-phi sh +air-aty-v4f32+ new cur old prev)
                              old))))
                (when (= (aref (rsr-loop-wrote-ccb rs) (+ off i)) 1)
                  (let ((new (aref (rsr-ccb rs) i)) (old (aref (rsr-loop-exit-ccb rs) (+ off i))))
                    (setf (aref (rsr-loop-exit-ccb rs) (+ off i))
                          (if (/= new old)
                              (air-ais-phi sh +air-aty-v4f32+ new cur old prev)
                              old)))))
              (air-ais-set-block sh prev)
              (air-ais-br sh x))
            (unless (= any 1)
              (dotimes (i 128)
                (when (= (aref (rsr-loop-wrote-r rs) (+ off i)) 1)
                  (setf (aref (rsr-loop-exit-r rs) (+ off i)) (aref (rsr-r rs) i)))
                (when (= (aref (rsr-loop-wrote-h rs) (+ off i)) 1)
                  (setf (aref (rsr-loop-exit-h rs) (+ off i)) (aref (rsr-h rs) i)))
                (when (= (aref (rsr-loop-wrote-ccb rs) (+ off i)) 1)
                  (setf (aref (rsr-loop-exit-ccb rs) (+ off i)) (aref (rsr-ccb rs) i)))))
            (setf (aref (rsr-loop-exit-block rs) d) x
                  (aref (rsr-loop-exit-any rs) d) 1)
            x)))

      (defun rsx-air-fp-ret-add (rs cur depth)
        "add the register state at CUR to the return chain at DEPTH -> its block"
        (declare (type rsx-air-shade rs) (type u32 cur depth))
        (let ((sh (rsr-sh rs)) (off (* depth 128)))
          (declare (type u32 off))
          (when (> (+ (air-ash-bb-n sh) 1) (air-max-bbs))
            (incf (rsr-failures rs))
            (incf *rsx-air-fail-flow*)
            (return-from rsx-air-fp-ret-add 0))
          (let ((x (air-ais-begin-block sh)))
            (declare (type u32 x))
            (when (= (air-ais-failed sh) 1)
              (incf (rsr-failures rs))
              (incf *rsx-air-fail-flow*)
              (return-from rsx-air-fp-ret-add 0))
            (if (= (aref (rsr-ret-any rs) depth) 1)
                (let ((prev (aref (rsr-ret-block rs) depth)))
                  (declare (type u32 prev))
                  (dotimes (i 128)
                    (when (= (aref (rsr-func-wrote-r rs) i) 1)
                      (let ((new (aref (rsr-r rs) i)) (old (aref (rsr-ret-r rs) (+ off i))))
                        (setf (aref (rsr-ret-r rs) (+ off i))
                              (if (/= new old)
                                  (air-ais-phi sh +air-aty-v4f32+ new cur old prev)
                                  old))))
                    (when (= (aref (rsr-func-wrote-h rs) i) 1)
                      (let ((new (aref (rsr-h rs) i)) (old (aref (rsr-ret-h rs) (+ off i))))
                        (setf (aref (rsr-ret-h rs) (+ off i))
                              (if (/= new old)
                                  (air-ais-phi sh +air-aty-v4f32+ new cur old prev)
                                  old))))
                    (when (= (aref (rsr-func-wrote-ccb rs) i) 1)
                      (let ((new (aref (rsr-ccb rs) i)) (old (aref (rsr-ret-ccb rs) (+ off i))))
                        (setf (aref (rsr-ret-ccb rs) (+ off i))
                              (if (/= new old)
                                  (air-ais-phi sh +air-aty-v4f32+ new cur old prev)
                                  old)))))
                  (air-ais-set-block sh prev)
                  (air-ais-br sh x))
                (dotimes (i 128)
                  (when (= (aref (rsr-func-wrote-r rs) i) 1)
                    (setf (aref (rsr-ret-r rs) (+ off i)) (aref (rsr-r rs) i)))
                  (when (= (aref (rsr-func-wrote-h rs) i) 1)
                    (setf (aref (rsr-ret-h rs) (+ off i)) (aref (rsr-h rs) i)))
                  (when (= (aref (rsr-func-wrote-ccb rs) i) 1)
                    (setf (aref (rsr-ret-ccb rs) (+ off i)) (aref (rsr-ccb rs) i)))))
            (setf (aref (rsr-ret-block rs) depth) x
                  (aref (rsr-ret-any rs) depth) 1)
            x)))

      (defun rsx-air-fp-loop (rs insn next end depth)
        "lower one LOOP or REP at NEXT whose body ends at END; returns END"
        (declare (type rsx-air-shade rs) (type (unsigned-byte 128) insn)
                 (type u32 next end depth))
        (let* ((sh (rsr-sh rs))
               (count (ldb (byte 8 34) insn))
               (start (ldb (byte 8 42) insn))
               (step (wrap 32 (sext 8 (ldb (byte 8 51) insn))))
               (code (ldb (byte 3 82) insn))
               (d (rsr-loops rs)))
          (declare (type u32 count start step d) (type u8 code))
          (cond
            ((or (<= end next) (= count 0) (= code 0) (>= d 4)) end)
            ((> (+ (air-ash-bb-n sh) (if (= code 7) 3 4)) (air-max-bbs))
             (incf (rsr-failures rs))
             (incf *rsx-air-fail-flow*)
             end)
            (t
             (let* ((cur (air-ash-cur-bb sh))
                    (header (air-ais-begin-block sh))
                    (latch (air-ais-begin-block sh))
                    (skip (if (= code 7) 0 (air-ais-begin-block sh)))
                    (cnt0 (air-ais-const-i32 sh count))
                    (idx0 (air-ais-const-i32 sh start))
                    (one (air-ais-const-i32 sh 1))
                    (zero (air-ais-const-i32 sh 0))
                    (stepc (air-ais-const-i32 sh step)))
               (declare (type u32 cur header latch skip cnt0 idx0 one zero stepc))
               (setf (aref (rsr-loop-entry-depth rs) d) depth
                     (aref (rsr-loop-exit-any rs) d) 0)
               (air-ais-set-block sh cur)
               (if (= code 7)
                   (air-ais-br sh header)
                   (air-ais-condbr sh (rsx-air-fp-cond rs insn) header skip))
               (air-ais-set-block sh header)
               (let* ((cnt (air-ais-phi sh +air-aty-i32+ cnt0 cur cnt0 latch))
                      (idx (air-ais-phi sh +air-aty-i32+ idx0 cur idx0 latch))
                      (off (* d 128)))
                 (declare (type u32 cnt idx off))
                 (setf (aref (rsr-loop-index rs) d) idx)
                 (rsx-air-fp-mark-writes rs d next end)
                 (dotimes (i 128)
                   (when (= (aref (rsr-loop-wrote-r rs) (+ off i)) 1)
                     (let* ((v (aref (rsr-r rs) i))
                            (p (air-ais-phi sh +air-aty-v4f32+ v cur v latch)))
                       (setf (aref (rsr-r rs) i) p
                             (aref (rsr-loop-phi-r rs) (+ off i)) p)))
                   (when (= (aref (rsr-loop-wrote-h rs) (+ off i)) 1)
                     (let* ((v (aref (rsr-h rs) i))
                            (p (air-ais-phi sh +air-aty-v4f32+ v cur v latch)))
                       (setf (aref (rsr-h rs) i) p
                             (aref (rsr-loop-phi-h rs) (+ off i)) p)))
                   (when (= (aref (rsr-loop-wrote-ccb rs) (+ off i)) 1)
                     (let* ((v (aref (rsr-ccb rs) i))
                            (p (air-ais-phi sh +air-aty-v4f32+ v cur v latch)))
                       (setf (aref (rsr-ccb rs) i) p
                             (aref (rsr-loop-phi-ccb rs) (+ off i)) p))))
                 (when (/= code 7)
                   (setf (aref (rsr-loop-exit-block rs) d) skip
                         (aref (rsr-loop-exit-any rs) d) 1)
                   (dotimes (i 128)
                     (when (= (aref (rsr-loop-wrote-r rs) (+ off i)) 1)
                       (setf (aref (rsr-loop-exit-r rs) (+ off i))
                             (air-ais-phi-v0 sh (aref (rsr-loop-phi-r rs) (+ off i)))))
                     (when (= (aref (rsr-loop-wrote-h rs) (+ off i)) 1)
                       (setf (aref (rsr-loop-exit-h rs) (+ off i))
                             (air-ais-phi-v0 sh (aref (rsr-loop-phi-h rs) (+ off i)))))
                     (when (= (aref (rsr-loop-wrote-ccb rs) (+ off i)) 1)
                       (setf (aref (rsr-loop-exit-ccb rs) (+ off i))
                             (air-ais-phi-v0 sh (aref (rsr-loop-phi-ccb rs) (+ off i)))))))
                 (setf (rsr-loops rs) (+ d 1))
                 (rsx-air-fp-range rs next end depth)
                 (setf (rsr-loops rs) d)
                 (when (= (rsr-closed rs) 1)
                   (air-ais-set-block sh latch)
                   (air-ais-unreachable sh)
                   (when (= (aref (rsr-loop-exit-any rs) d) 1)
                     (if (> (+ (air-ash-bb-n sh) 1) (air-max-bbs))
                         (progn (incf (rsr-failures rs)) (incf *rsx-air-fail-flow*))
                         (let ((after (air-ais-begin-block sh)))
                           (declare (type u32 after))
                           (if (= (air-ais-failed sh) 1)
                               (progn (incf (rsr-failures rs)) (incf *rsx-air-fail-flow*))
                               (let ((x (aref (rsr-loop-exit-block rs) d)))
                                 (declare (type u32 x))
                                 (air-ais-set-block sh x)
                                 (air-ais-br sh after)
                                 (air-ais-set-block sh after)
                                 (dotimes (i 128)
                                   (when (= (aref (rsr-loop-wrote-r rs) (+ off i)) 1)
                                     (setf (aref (rsr-r rs) i)
                                           (aref (rsr-loop-exit-r rs) (+ off i))))
                                   (when (= (aref (rsr-loop-wrote-h rs) (+ off i)) 1)
                                     (setf (aref (rsr-h rs) i)
                                           (aref (rsr-loop-exit-h rs) (+ off i))))
                                   (when (= (aref (rsr-loop-wrote-ccb rs) (+ off i)) 1)
                                     (setf (aref (rsr-ccb rs) i)
                                           (aref (rsr-loop-exit-ccb rs) (+ off i)))))
                                 (setf (rsr-closed rs) 0))))))
                   (return-from rsx-air-fp-loop end))
                 (air-ais-br sh latch)
                 (let ((after (air-ais-begin-block sh)))
                   (declare (type u32 after))
                   (when (= (air-ais-failed sh) 1)
                     (incf (rsr-failures rs))
                     (incf *rsx-air-fail-flow*)
                   (return-from rsx-air-fp-loop end))
                   (air-ais-set-block sh latch)
                   (let* ((n (air-ais-binop sh +air-aty-i32+ +air-binop-sub+ cnt one))
                          (j (air-ais-binop sh +air-aty-i32+ +air-binop-add+ idx stepc))
                          (more (air-ais-icmp sh +air-aty-i1+ +air-icmp-sgt+ n zero)))
                     (declare (type u32 n j more))
                     (air-ais-phi-set-v1 sh cnt n)
                     (air-ais-phi-set-v1 sh idx j)
                     (dotimes (i 128)
                       (when (= (aref (rsr-loop-wrote-r rs) (+ off i)) 1)
                         (air-ais-phi-set-v1 sh (aref (rsr-loop-phi-r rs) (+ off i))
                                                  (aref (rsr-r rs) i)))
                       (when (= (aref (rsr-loop-wrote-h rs) (+ off i)) 1)
                         (air-ais-phi-set-v1 sh (aref (rsr-loop-phi-h rs) (+ off i))
                                                  (aref (rsr-h rs) i)))
                       (when (= (aref (rsr-loop-wrote-ccb rs) (+ off i)) 1)
                         (air-ais-phi-set-v1 sh (aref (rsr-loop-phi-ccb rs) (+ off i))
                                                  (aref (rsr-ccb rs) i))))
                     (air-ais-condbr sh more header after))
                   (if (= (aref (rsr-loop-exit-any rs) d) 1)
                       (let ((x (aref (rsr-loop-exit-block rs) d)))
                         (declare (type u32 x))
                         (air-ais-set-block sh x)
                         (air-ais-br sh after)
                         (air-ais-set-block sh after)
                         (dotimes (i 128)
                           (when (= (aref (rsr-loop-wrote-r rs) (+ off i)) 1)
                             (let ((old (aref (rsr-loop-exit-r rs) (+ off i)))
                                   (body (aref (rsr-r rs) i)))
                               (when (/= old body)
                                 (setf (aref (rsr-r rs) i)
                                       (air-ais-phi sh +air-aty-v4f32+ old x body latch)))))
                           (when (= (aref (rsr-loop-wrote-h rs) (+ off i)) 1)
                             (let ((old (aref (rsr-loop-exit-h rs) (+ off i)))
                                   (body (aref (rsr-h rs) i)))
                               (when (/= old body)
                                 (setf (aref (rsr-h rs) i)
                                       (air-ais-phi sh +air-aty-v4f32+ old x body latch)))))
                           (when (= (aref (rsr-loop-wrote-ccb rs) (+ off i)) 1)
                             (let ((old (aref (rsr-loop-exit-ccb rs) (+ off i)))
                                   (body (aref (rsr-ccb rs) i)))
                               (when (/= old body)
                                 (setf (aref (rsr-ccb rs) i)
                                       (air-ais-phi sh +air-aty-v4f32+ old x body latch)))))))
                       (air-ais-set-block sh after)))
                 end))))))
      (defun rsx-air-fp-cal (rs insn next to depth)
        "inline a CAL at NEXT as a call context; returns the next slot or TO"
        (declare (type rsx-air-shade rs) (type (unsigned-byte 128) insn)
                 (type u32 next to depth))
        (let* ((sh (rsr-sh rs))
               (target (ash (ldb (byte 31 32) insn) -2))
               (code (ldb (byte 3 82) insn))
               (cd (rsr-call-depth rs))
               (length (rsr-length rs)))
          (declare (type u32 target cd length) (type u8 code))
          (cond
            ((= code 0) next)
            ((>= target length)
             (incf (rsr-failures rs))
             (incf *rsx-air-fail-flow*)
             to)
            ((>= cd 16)
             ;; the call stack is full: a call ends the invocation (FP-RUN's CAL)
             (if (= code 7)
                 (let ((cur (air-ash-cur-bb sh)) (x 0))
                   (declare (type u32 cur x))
                   (setq x (rsx-air-fp-ret-add rs cur 0))
                   (when (= x 0) (return-from rsx-air-fp-cal to))
                   (air-ais-set-block sh cur)
                   (air-ais-br sh x)
                   (setf (rsr-closed rs) 1)
                   to)
                 (progn
                   (when (> (+ (air-ash-bb-n sh) 2) (air-max-bbs))
                     (incf (rsr-failures rs))
                     (incf *rsx-air-fail-flow*)
                     (return-from rsx-air-fp-cal to))
                   (let* ((pred (rsx-air-fp-cond rs insn))
                          (cur (air-ash-cur-bb sh))
                          (end-bb (air-ais-begin-block sh))
                          (skip (air-ais-begin-block sh)))
                     (declare (type u32 pred cur end-bb skip))
                     (when (= (air-ais-failed sh) 1)
                       (incf (rsr-failures rs))
                       (incf *rsx-air-fail-flow*)
                       (return-from rsx-air-fp-cal to))
                     (air-ais-set-block sh cur)
                     (air-ais-condbr sh pred end-bb skip)
                     (air-ais-set-block sh end-bb)
                     (let ((x (rsx-air-fp-ret-add rs end-bb 0)))
                       (declare (type u32 x))
                       (when (= x 0) (return-from rsx-air-fp-cal to))
                       (air-ais-set-block sh end-bb)
                       (air-ais-br sh x))
                     (air-ais-set-block sh skip)
                     (setf (rsr-closed rs) 0)
                     next))))
            (t
             (let ((off (* cd 128)) (roff (* (+ cd 1) 128)))
                 (declare (type u32 off roff))
                 (dotimes (i 128)
                   (when (= (aref (rsr-func-wrote-r rs) i) 1)
                     (setf (aref (rsr-call-entry-r rs) (+ off i)) (aref (rsr-r rs) i)))
                   (when (= (aref (rsr-func-wrote-h rs) i) 1)
                     (setf (aref (rsr-call-entry-h rs) (+ off i)) (aref (rsr-h rs) i)))
                   (when (= (aref (rsr-func-wrote-ccb rs) i) 1)
                     (setf (aref (rsr-call-entry-ccb rs) (+ off i)) (aref (rsr-ccb rs) i))))
                 (setf (aref (rsr-ret-any rs) (+ cd 1)) 0
                       (aref (rsr-ret-block rs) (+ cd 1)) 0)
                 (let* ((cur (air-ash-cur-bb sh))
                        (pred (if (= code 7) 0 (rsx-air-fp-cond rs insn)))
                        (sub 0) (skip 0))
                   (declare (type u32 cur pred sub skip))
                   (when (> (+ (air-ash-bb-n sh) (if (= code 7) 1 2))
                            (air-max-bbs))
                     (incf (rsr-failures rs))
                     (incf *rsx-air-fail-flow*)
                     (return-from rsx-air-fp-cal to))
                   (setq sub (air-ais-begin-block sh))
                   (unless (= code 7) (setq skip (air-ais-begin-block sh)))
                   (when (= (air-ais-failed sh) 1)
                     (incf (rsr-failures rs))
                     (incf *rsx-air-fail-flow*)
                     (return-from rsx-air-fp-cal to))
                   (air-ais-set-block sh cur)
                   (if (= code 7)
                       (air-ais-br sh sub)
                       (air-ais-condbr sh pred sub skip))
                   (air-ais-set-block sh sub)
                   (setf (rsr-call-depth rs) (+ cd 1) (rsr-closed rs) 0)
                   (rsx-air-fp-range rs target length depth)
                   (setf (rsr-call-depth rs) cd)
                   (let ((sub-closed (rsr-closed rs)))
                     (declare (type u1 sub-closed))
                     (when (= sub-closed 0)
                       (let* ((c (air-ash-cur-bb sh))
                              (x (rsx-air-fp-ret-add rs c 0)))
                         (declare (type u32 c x))
                         (when (/= x 0)
                           (air-ais-set-block sh c)
                           (air-ais-br sh x))))
                     (let ((retp (if (= (aref (rsr-ret-any rs) (+ cd 1)) 1) 1 0))
                           (falsep (if (/= code 7) 1 0)))
                       (declare (type u1 retp falsep))
                       (cond
                         ((and (= retp 1) (= falsep 1))
                          (when (> (+ (air-ash-bb-n sh) 1) (air-max-bbs))
                            (incf (rsr-failures rs))
                            (incf *rsx-air-fail-flow*)
                            (return-from rsx-air-fp-cal to))
                          (let ((cont (air-ais-begin-block sh))
                                (rblk (aref (rsr-ret-block rs) (+ cd 1))))
                            (declare (type u32 cont rblk))
                            (when (= (air-ais-failed sh) 1)
                              (incf (rsr-failures rs))
                              (incf *rsx-air-fail-flow*)
                              (return-from rsx-air-fp-cal to))
                            (air-ais-set-block sh rblk)
                            (air-ais-br sh cont)
                            (air-ais-set-block sh skip)
                            (air-ais-br sh cont)
                            (air-ais-set-block sh cont)
                            (dotimes (i 128)
                              (when (= (aref (rsr-func-wrote-r rs) i) 1)
                                (let ((pre (aref (rsr-call-entry-r rs) (+ off i)))
                                      (ret (aref (rsr-ret-r rs) (+ roff i))))
                                  (setf (aref (rsr-r rs) i)
                                        (if (/= pre ret)
                                            (air-ais-phi sh +air-aty-v4f32+ pre skip ret rblk)
                                            pre))))
                              (when (= (aref (rsr-func-wrote-h rs) i) 1)
                                (let ((pre (aref (rsr-call-entry-h rs) (+ off i)))
                                      (ret (aref (rsr-ret-h rs) (+ roff i))))
                                  (setf (aref (rsr-h rs) i)
                                        (if (/= pre ret)
                                            (air-ais-phi sh +air-aty-v4f32+ pre skip ret rblk)
                                            pre))))
                              (when (= (aref (rsr-func-wrote-ccb rs) i) 1)
                                (let ((pre (aref (rsr-call-entry-ccb rs) (+ off i)))
                                      (ret (aref (rsr-ret-ccb rs) (+ roff i))))
                                  (setf (aref (rsr-ccb rs) i)
                                        (if (/= pre ret)
                                            (air-ais-phi sh +air-aty-v4f32+ pre skip ret rblk)
                                            pre)))))
                            (setf (rsr-closed rs) 0)
                            next))
                         ((= retp 1)
                          (let ((rblk (aref (rsr-ret-block rs) (+ cd 1))))
                            (declare (type u32 rblk))
                            (air-ais-set-block sh rblk)
                            (dotimes (i 128)
                              (when (= (aref (rsr-func-wrote-r rs) i) 1)
                                (setf (aref (rsr-r rs) i) (aref (rsr-ret-r rs) (+ roff i))))
                              (when (= (aref (rsr-func-wrote-h rs) i) 1)
                                (setf (aref (rsr-h rs) i) (aref (rsr-ret-h rs) (+ roff i))))
                              (when (= (aref (rsr-func-wrote-ccb rs) i) 1)
                                (setf (aref (rsr-ccb rs) i) (aref (rsr-ret-ccb rs) (+ roff i)))))
                            (setf (rsr-closed rs) 0)
                            next))
                         ((= falsep 1)
                          (air-ais-set-block sh skip)
                          (dotimes (i 128)
                            (when (= (aref (rsr-func-wrote-r rs) i) 1)
                              (setf (aref (rsr-r rs) i) (aref (rsr-call-entry-r rs) (+ off i))))
                            (when (= (aref (rsr-func-wrote-h rs) i) 1)
                              (setf (aref (rsr-h rs) i) (aref (rsr-call-entry-h rs) (+ off i))))
                            (when (= (aref (rsr-func-wrote-ccb rs) i) 1)
                              (setf (aref (rsr-ccb rs) i) (aref (rsr-call-entry-ccb rs) (+ off i)))))
                          (setf (rsr-closed rs) 0)
                          next)
                         (t
                          (setf (rsr-closed rs) 1)
                          to))))))))))

      (defun rsx-air-fp-kil (rs insn next to)
        "lower a KIL at NEXT; returns the next slot or TO when the walk stops"
        (declare (type rsx-air-shade rs) (type (unsigned-byte 128) insn) (type u32 next to))
        (let ((sh (rsr-sh rs)) (code (ldb (byte 3 82) insn)))
          (declare (type u8 code))
          (cond
            ((= code 0) next)
            ((= (rsr-compute-harness rs) 1)
             ;; the harness has no fragment discard: mark the kill in slot 63 and take the return
             ;; chain so the epilogue stores the register state at the kill point
             (cond
               ((= code 7)
                (when (> (+ (air-ash-bb-n sh) 2) (air-max-bbs))
                  (incf (rsr-failures rs))
                  (incf *rsx-air-fail-flow*)
                  (return-from rsx-air-fp-kil to))
                (let ((cur (air-ash-cur-bb sh)))
                  (declare (type u32 cur))
                  (air-ais-harness-kill sh)
                  (let ((x (rsx-air-fp-ret-add rs cur (rsr-call-depth rs))))
                    (declare (type u32 x))
                    (when (= x 0) (return-from rsx-air-fp-kil to))
                    (air-ais-set-block sh cur)
                    (air-ais-br sh x)
                    (setf (rsr-closed rs) 1)
                    to)))
               (t
                (when (> (+ (air-ash-bb-n sh) 4) (air-max-bbs))
                  (incf (rsr-failures rs))
                  (incf *rsx-air-fail-flow*)
                  (return-from rsx-air-fp-kil to))
                (let* ((pred (rsx-air-fp-cond rs insn))
                       (cur (air-ash-cur-bb sh))
                       (kill-bb (air-ais-begin-block sh))
                       (cont-bb (air-ais-begin-block sh)))
                  (declare (type u32 pred cur kill-bb cont-bb))
                  (air-ais-set-block sh kill-bb)
                  (air-ais-harness-kill sh)
                  (let ((x (rsx-air-fp-ret-add rs kill-bb (rsr-call-depth rs))))
                    (declare (type u32 x))
                    (when (= x 0) (return-from rsx-air-fp-kil to))
                    (air-ais-set-block sh kill-bb)
                    (air-ais-br sh x)
                    (air-ais-set-block sh cur)
                    (air-ais-condbr sh pred kill-bb cont-bb)
                    (air-ais-set-block sh cont-bb)))
                  next)))
            ((= code 7) (air-ais-kill sh) to)
            (t
             (when (> (+ (air-ash-bb-n sh) 2) (air-max-bbs))
               (incf (rsr-failures rs))
               (incf *rsx-air-fail-flow*)
               (return-from rsx-air-fp-kil to))
             (let* ((pred (rsx-air-fp-cond rs insn))
                    (cur (air-ash-cur-bb sh))
                    (kill-bb (air-ais-begin-block sh))
                    (cont-bb (air-ais-begin-block sh)))
               (declare (type u32 pred cur kill-bb cont-bb))
               (air-ais-set-block sh cur)
               (air-ais-condbr sh pred kill-bb cont-bb)
               (air-ais-set-block sh kill-bb)
               (air-ais-kill sh)
               (air-ais-br sh cont-bb)
               (air-ais-set-block sh cont-bb))
             next))))

      (defun rsx-air-fp-brk (rs insn next to depth)
        "lower a BRK at NEXT; returns the next slot or TO when the walk stops"
        (declare (type rsx-air-shade rs) (type (unsigned-byte 128) insn)
                 (type u32 next to depth))
        (let* ((sh (rsr-sh rs))
               (d (rsr-loops rs))
               (code (ldb (byte 3 82) insn)))
          (declare (type u32 d) (type u8 code))
          (cond
            ((= d 0) next)
            ((/= depth (aref (rsr-loop-entry-depth rs) (- d 1)))
             ;; a break inside an IFE arm needs the arm's own closed path first
             (incf (rsr-failures rs))
             (incf *rsx-air-fail-flow*)
             next)
            ((or (= code 0) (= code 7))
             (when (= code 7)
               (incf (rsr-failures rs))
               (incf *rsx-air-fail-flow*))
             next)
            (t
             (when (> (+ (air-ash-bb-n sh) 2) (air-max-bbs))
               (incf (rsr-failures rs))
               (incf *rsx-air-fail-flow*)
               (return-from rsx-air-fp-brk to))
             (let* ((cur (air-ash-cur-bb sh))
                    (pred (rsx-air-fp-cond rs insn))
                    (x (rsx-air-fp-exit-add rs (- d 1) cur)))
               (when (= x 0)
                 (return-from rsx-air-fp-brk to))
               (let ((cont (air-ais-begin-block sh)))
                 (declare (type u32 cont))
                 (air-ais-set-block sh cur)
                 (air-ais-condbr sh pred x cont)
                 (air-ais-set-block sh cont)
                 next))))))

      (defun rsx-air-fp-ret (rs insn next to)
        "lower a RET at NEXT; returns the next slot or TO when the function exits"
        (declare (type rsx-air-shade rs) (type (unsigned-byte 128) insn) (type u32 next to))
        (let* ((sh (rsr-sh rs)) (code (ldb (byte 3 82) insn)))
          (declare (type u8 code))
          (cond
            ((= code 0) next)
            (t
             (when (> (+ (air-ash-bb-n sh) (if (= code 7) 1 2))
                      (air-max-bbs))
               (incf (rsr-failures rs))
               (incf *rsx-air-fail-flow*)
               (return-from rsx-air-fp-ret to))
             (let* ((cur (air-ash-cur-bb sh))
                    (pred (if (= code 7) 0 (rsx-air-fp-cond rs insn)))
                    (x (rsx-air-fp-ret-add rs cur (rsr-call-depth rs))))
               (declare (type u32 cur pred x))
               (when (= x 0)
                 (return-from rsx-air-fp-ret to))
               (if (= code 7)
                   (progn
                     (air-ais-set-block sh cur)
                     (air-ais-br sh x)
                     (setf (rsr-closed rs) 1)
                     to)
                   (let ((cont (air-ais-begin-block sh)))
                     (declare (type u32 cont))
                     (air-ais-set-block sh cur)
                     (air-ais-condbr sh pred x cont)
                     (air-ais-set-block sh cont)
                     next)))))))

      (defun rsx-air-fp-ife (rs insn next depth)
        "lower an IFE at NEXT; returns the slot after its end"
        (declare (type rsx-air-shade rs) (type (unsigned-byte 128) insn)
                 (type u32 next depth))
        (let* ((end (max next (ash (ldb (byte 32 0) insn) -2)))
               (else (min end (ash (ldb (byte 31 32) insn) -2)))
               (code (ldb (byte 3 82) insn)))
          (declare (type u32 end else) (type u8 code))
          (cond
            ((<= end next) next)
            ((or (< else next) (>= depth 8))
             (incf (rsr-failures rs))
             (incf *rsx-air-fail-flow*)
             end)
            ((= code 7)
             (rsx-air-fp-range rs next else (+ depth 1))
             end)
            ((= code 0)
             (rsx-air-fp-range rs else end (+ depth 1))
             end)
            (t
             (let* ((sh (rsr-sh rs))
                    (pred (rsx-air-fp-cond rs insn))
                    (slot (+ depth (rsr-loops rs)))
                    (pre (air-ash-cur-bb sh))
                    (then-bb 0) (else-bb 0) (join-bb 0)
                    (then-closed 0) (else-closed 0))
               (declare (type u32 pred slot pre then-bb else-bb join-bb)
                        (type u1 then-closed else-closed))
               (when (> (+ (air-ash-bb-n sh) 3) (air-max-bbs))
                 (incf (rsr-failures rs))
                 (incf *rsx-air-fail-flow*)
                 (return-from rsx-air-fp-ife end))
               (rsx-air-fp-if-save rs slot)
               (setq then-bb (air-ais-begin-block sh)
                     else-bb (air-ais-begin-block sh)
                     join-bb (air-ais-begin-block sh))
               (air-ais-set-block sh pre)
               (air-ais-condbr sh pred then-bb else-bb)
               (air-ais-set-block sh then-bb)
               (setf (rsr-closed rs) 0)
             (rsx-air-fp-range rs next else (+ depth 1))
               (setf then-closed (rsr-closed rs))
               (let ((then-end (air-ash-cur-bb sh)))
                 (declare (type u32 then-end))
                 (when (= then-closed 0)
                   (air-ais-br sh join-bb)
                   (rsx-air-fp-if-save-then rs slot))
                 (rsx-air-fp-if-restore rs slot)
                 (setf (rsr-closed rs) 0)
                 (air-ais-set-block sh else-bb)
             (rsx-air-fp-range rs else end (+ depth 1))
                 (setf else-closed (rsr-closed rs))
                 (let ((else-end (air-ash-cur-bb sh)))
                   (declare (type u32 else-end))
                   (when (= else-closed 0) (air-ais-br sh join-bb))
                   (cond
                     ((and (= then-closed 1) (= else-closed 1))
                      (setf (rsr-closed rs) 1)
                      (return-from rsx-air-fp-ife end))
                     ((= then-closed 1)
                      (setf (rsr-closed rs) 0)
                      (air-ais-set-block sh join-bb))
                     ((= else-closed 1)
                      (setf (rsr-closed rs) 0)
                      (rsx-air-fp-if-use-then rs slot)
                      (air-ais-set-block sh join-bb))
                     (t
                      (setf (rsr-closed rs) 0)
                      (air-ais-set-block sh join-bb)
                      (let ((off (* slot 128)))
                        (declare (type u32 off))
                        (dotimes (k 128)
                          (let ((tv (aref (rsr-then-r rs) (+ off k)))
                                (ev (aref (rsr-r rs) k)))
                            (when (/= tv ev)
                              (setf (aref (rsr-r rs) k)
                                    (air-ais-phi sh +air-aty-v4f32+
                                                      tv then-end ev else-end))))
                          (let ((tv (aref (rsr-then-h rs) (+ off k)))
                                (ev (aref (rsr-h rs) k)))
                            (when (/= tv ev)
                              (setf (aref (rsr-h rs) k)
                                    (air-ais-phi sh +air-aty-v4f32+
                                                      tv then-end ev else-end))))
                          (let ((tv (aref (rsr-then-ccb rs) (+ off k)))
                                (ev (aref (rsr-ccb rs) k)))
                            (when (/= tv ev)
                              (setf (aref (rsr-ccb rs) k)
                                    (air-ais-phi sh +air-aty-v4f32+
                                                      tv then-end ev else-end)))))))))))
             end))))

      (defun rsx-air-fp-range (rs from to depth)
        "translate the fragment slots FROM up to TO, lowering IFE branches and LOOP or
         REP bodies and merging their register states with phis. DEPTH is the current
         IFE nesting, 0 at the top"
        (declare (type rsx-air-shade rs) (type u32 from to depth))
        (let ((s from) (address (rsr-address rs)) (length (rsr-length rs)))
          (declare (type u32 s))
          (loop do
            (when (or (>= s to) (>= s length) (= (rsr-closed rs) 1))
              (return-from rsx-air-fp-range (if (= (rsr-closed rs) 1) to s)))
            (setf (rsr-pc rs) s)
            (let* ((insn (isa.rsx:fp-fetch address s))
                   (c (isa.rsx:fp-has-constant insn))
                   (next (+ s 1 c))
                   (i (isa.rsx:fp-decode insn))
                   (kind (if (>= i 0) (rsx-air-fp-kind-of i) 0)))
              (declare (type u32 next))
              (cond
                ((= kind *rsx-air-k-kil*)
                 (setq s (rsx-air-fp-kil rs insn next to)))
                ((or (= kind *rsx-air-k-loop*) (= kind *rsx-air-k-rep*))
                 (setq s (rsx-air-fp-loop rs insn next (ash (ldb (byte 32 0) insn) -2) depth)))
                ((= kind *rsx-air-k-brk*)
                 (setq s (rsx-air-fp-brk rs insn next to depth)))
                ((= kind *rsx-air-k-cal*)
                 (setq s (rsx-air-fp-cal rs insn next to depth)))
                ((= kind *rsx-air-k-ret*)
                 (setq s (rsx-air-fp-ret rs insn next to)))
                ((= kind *rsx-air-k-ife*)
                 (setq s (rsx-air-fp-ife rs insn next depth)))
                (t
                 (progn
                   (rsx-air-fp-insn rs insn)
                   ;; an end bit inside an arm ends the program on the hardware, while this walker
                   ;; would join and continue after the branch, so refuse it until returns exist
                   (when (and (= (ldb (byte 1 96) insn) 1)
                              (or (> depth 0) (> (rsr-loops rs) 0) (< next to)))
                     (incf (rsr-failures rs))
                     (incf *rsx-air-fail-flow*))
                   (setq s next))))))
          ))

      (defun rsx-air-fp-epilogue (rs)
        "the fragment program's colour and depth outputs"
        (declare (type rsx-air-shade rs))
        (let* ((sh (rsr-sh rs)) (key (rsr-key rs)))
          (unless (logtest (rsk-shader-control key) #x40)
            (incf (rsr-failures rs))
            (incf *rsx-air-fail-flow*)
            (return-from rsx-air-fp-epilogue nil))
          (let ((n (min 4 (max 1 (rsk-targets key)))))
            (dotimes (i n)
              (rsx-air-output rs i (aref (rsr-r rs) (case i (0 0) (1 2) (2 3) (otherwise 4))))))
          (when (logtest (rsk-shader-control key) #x0E)
            (rsx-air-output rs 4 (air-ais-extractelt sh +air-aty-f32+
                                                           (aref (rsr-r rs) 1)
                                                           (air-ais-const-i32 sh 2))))
          nil))

      (defun rsx-air-fp-translate (rs address)
        "the fragment program at ADDRESS, under the key, as an AIR module -> its byte count"
        (declare (type rsx-air-shade rs) (type u32 address))
        (let* ((sh (rsr-sh rs)) (iface (air-ash-iface sh)) (key (rsr-key rs))
               (interp (if (= (rsk-flat key) 1) (gfx-code shade-interp flat) (gfx-code shade-interp smooth))))
          (setf (rsr-failures rs) 0 (rsr-address rs) address)
          (setq *rsx-air-fail-src* 0 *rsx-air-fail-write* 0 *rsx-air-fail-plan* 0 *rsx-air-fail-flow* 0)
          (shade-iface-reset iface (gfx-code shade-stage fragment))
          (shade-iface-input iface 0 (gfx-code shade-slot frag-coord) 0 0)
          (shade-iface-input iface 1 (gfx-code shade-slot varying) 1 interp)
          (shade-iface-input iface 2 (gfx-code shade-slot varying) 2 interp)
          (shade-iface-input iface 3 (gfx-code shade-slot varying) 5 0)
          (dotimes (i 8) (shade-iface-input iface (+ 4 i) (gfx-code shade-slot varying) (+ 7 i) 0))
          (shade-iface-input iface 12 (gfx-code shade-slot varying) 15 0)
          (shade-iface-input iface 13 (gfx-code shade-slot varying) 6 0)
          (shade-iface-input iface 15 (gfx-code shade-slot varying) 3 interp)
          (shade-iface-input iface 16 (gfx-code shade-slot varying) 4 interp)
          (dotimes (i 4) (shade-iface-output iface i (gfx-code shade-slot color) i))
          (shade-iface-output iface 4 (gfx-code shade-slot depth) 0)
          (rsx-air-fp-scan rs address)
          (setf (sif-in-used iface) (logior (rsr-in-used rs) 1))
          (let ((n (min 4 (max 1 (rsk-targets key)))))
            (setf (sif-out-used iface) (if (logtest (rsk-shader-control key) #x0E)
                                           (logior (1- (ash 1 n)) #x10)
                                           (1- (ash 1 n)))))
          (if (= (rsr-compute-harness rs) 1)
              (progn
                (when (/= (sif-sampler-used iface) 0)
                  (incf (rsr-failures rs))
                  (return-from rsx-air-fp-translate 0))
                (air-ais-begin-compute-harness sh)
                (setf (aref (sif-bank-size iface) 1) (+ +rsx-fp-params+ (rsr-const-count rs)))
                (air-ais-declare-banks sh iface))
              (progn
                (setf (aref (sif-bank-size iface) 1) (+ +rsx-fp-params+ (rsr-const-count rs)))
                (air-ais-begin-fragment sh iface)))
          (rsx-air-vp-init rs)
          (setf (aref (rsr-ret-any rs) 0) 0 (aref (rsr-ret-block rs) 0) 0
                (rsr-call-depth rs) 0 (rsr-closed rs) 0)
          (rsx-air-fp-range rs 0 (rsr-length rs) 0)
          (cond
            ((= (aref (rsr-ret-any rs) 0) 1)
             (if (> (+ (air-ash-bb-n sh) 1) (air-max-bbs))
                 (progn (incf (rsr-failures rs)) (incf *rsx-air-fail-flow*))
                 (let* ((cur (air-ash-cur-bb sh))
                        (x (air-ais-begin-block sh)))
                   (declare (type u32 cur x))
                   (if (= (air-ais-failed sh) 1)
                       (progn (incf (rsr-failures rs)) (incf *rsx-air-fail-flow*))
                       (if (= (rsr-closed rs) 1)
                           (progn
                             (air-ais-set-block sh (aref (rsr-ret-block rs) 0))
                             (air-ais-br sh x)
                             (air-ais-set-block sh x)
                             (dotimes (i 128)
                               (when (= (aref (rsr-func-wrote-r rs) i) 1)
                                 (setf (aref (rsr-r rs) i) (aref (rsr-ret-r rs) i)))
                               (when (= (aref (rsr-func-wrote-h rs) i) 1)
                                 (setf (aref (rsr-h rs) i) (aref (rsr-ret-h rs) i)))
                               (when (= (aref (rsr-func-wrote-ccb rs) i) 1)
                                 (setf (aref (rsr-ccb rs) i) (aref (rsr-ret-ccb rs) i)))))
                           (let ((prev (aref (rsr-ret-block rs) 0)))
                             (declare (type u32 prev))
                             (air-ais-set-block sh cur)
                             (air-ais-br sh x)
                             (air-ais-set-block sh prev)
                             (air-ais-br sh x)
                             (air-ais-set-block sh x)
                             (dotimes (i 128)
                               (when (= (aref (rsr-func-wrote-r rs) i) 1)
                                 (let ((new (aref (rsr-r rs) i)) (old (aref (rsr-ret-r rs) i)))
                                   (when (/= new old)
                                     (setf (aref (rsr-r rs) i)
                                           (air-ais-phi sh +air-aty-v4f32+ new cur old prev)))))
                               (when (= (aref (rsr-func-wrote-h rs) i) 1)
                                 (let ((new (aref (rsr-h rs) i)) (old (aref (rsr-ret-h rs) i)))
                                   (when (/= new old)
                                     (setf (aref (rsr-h rs) i)
                                           (air-ais-phi sh +air-aty-v4f32+ new cur old prev)))))
                               (when (= (aref (rsr-func-wrote-ccb rs) i) 1)
                                 (let ((new (aref (rsr-ccb rs) i)) (old (aref (rsr-ret-ccb rs) i)))
                                   (when (/= new old)
                                     (setf (aref (rsr-ccb rs) i)
                                           (air-ais-phi sh +air-aty-v4f32+ new cur old prev))))))))))))
            ((= (rsr-closed rs) 1)
             (incf (rsr-failures rs))
             (incf *rsx-air-fail-flow*)))
          (rsx-air-fp-epilogue rs)
          (setf (rsr-count rs) (air-ais-finish sh))
          (rsr-count rs))))

      (defun rsx-air-vp-window (rs pos)
        "POS through the viewport transform (A = c[513], B = c[514]): pos * A + w * B,
       the harness reads it as it is"
        (declare (type rsx-air-shade rs) (type u32 pos))
        (if (or (= (rsr-harness rs) 1) (= (rsr-compute-harness rs) 1))
            pos
            (let* ((sh (rsr-sh rs))
                   (bank (aref (air-ash-bank-handle sh) 0))
                   (a (air-ais-buffer-load sh bank +air-aty-v4f32+ +air-aty-ptr-v4f32-const+
                                                (air-ais-const-i32 sh (+ +rsx-vp-params+ 1)) 0))
                   (b (air-ais-buffer-load sh bank +air-aty-v4f32+ +air-aty-ptr-v4f32-const+
                                                (air-ais-const-i32 sh (+ +rsx-vp-params+ 2)) 0))
                   (w (air-ais-swizzle sh pos #b11111111)))
              (air-ais-fop sh +air-aty-v4f32+ +air-binop-add+
                                (air-ais-fop sh +air-aty-v4f32+ +air-binop-mul+ pos a)
                                (air-ais-fop sh +air-aty-v4f32+ +air-binop-mul+ w b)))))

      (defun rsx-air-vp-epilogue (rs)
        "o[] to the stage outputs: position and the fifteen varyings"
        (let* ((sh (rsr-sh rs)) (mask (rsk-output-mask (rsr-key rs)))
               (default (air-ais-const-v4f32 sh 0 0 0 #x3F800000)))
          (rsx-air-output rs 0 (rsx-air-vp-window rs (aref (rsr-o rs) 0)))
          (dotimes (k 15)
            (let* ((o (+ k 1)) (bit (case o (1 0) (2 1) (3 2) (4 3) (5 4) (6 13) (15 12) (otherwise (+ o 7)))))
              (rsx-air-output rs o (if (logbitp bit mask) (aref (rsr-o rs) o) default))))
          nil))

      (defun rsx-air-vp-translate (rs program start)
        "the vertex program of PROGRAM from slot START, under the key, as an AIR module -> its byte count"
        (declare (type rsx-air-shade rs) (type (simple-array (unsigned-byte 32) (2176)) program) (type u32 start))
        (let* ((sh (rsr-sh rs)) (iface (air-ash-iface sh)))
          (setf (rsr-failures rs) 0)
          ;; the interface is set up before the scan: the scan marks the sampler units in it
          (shade-iface-reset iface (gfx-code shade-stage vertex))
          (dotimes (i 16) (shade-iface-input iface i (gfx-code shade-slot attribute) i 0))
          (shade-iface-output iface 0 (gfx-code shade-slot position) 0)
          (dotimes (k 15) (shade-iface-output iface (+ k 1) (gfx-code shade-slot varying) (+ k 1)))
          (rsx-air-vp-scan rs program start)
          (setf (sif-in-used iface) (rsr-in-used rs) (sif-out-used iface) #xFFFF)
          (if (= (rsr-compute-harness rs) 1)
              (progn
                (when (/= (sif-sampler-used iface) 0)
                  (incf (rsr-failures rs))
                  (return-from rsx-air-vp-translate 0))
                (air-ais-begin-compute-harness sh)
                (setf (aref (sif-bank-size iface) 0) (+ +rsx-vp-params+ 4))
                (air-ais-declare-banks sh iface))
              (progn
                (setf (aref (sif-bank-size iface) 0) (+ +rsx-vp-params+ 4))
                (air-ais-begin-vertex sh iface)))
          (rsx-air-vp-init rs)
          (if (= (rsr-flow rs) 0)
              (let ((s (min start 543)))
                (loop
                  (let ((insn (isa.rsx:vp-word program s)))
                    (rsx-air-vp-insn rs insn)
                    (when (or (= (ldb (byte 1 0) insn) 1) (>= (+ s 1) 544)) (return)))
                  (setq s (+ s 1))))
              (rsx-air-vp-dispatcher rs program start))
          (rsx-air-vp-epilogue rs)
          (setf (rsr-count rs) (air-ais-finish sh))
          (rsr-count rs)))
    ))
