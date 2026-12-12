;;;; sx.lisp - shader expressions: Lisp forms, built for the build's shader sink.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The presenter's compute shaders are integer arithmetic on 32-bit and
;;;; 64-bit signed values; SX writes such a form as the operations of the shader
;;;; the build makes, at expansion time. This file is the front end and names no
;;;; GPU: it reads the forms, widens them, and forwards each operation to the
;;;; build's sink through the SXB- protocol (SXB-BEGIN, SXB-BINOP, ...). The sink
;;;; is the build's choice (src/present/files.cmake), never made at run time:
;;;;   sxspv.lisp   SPIR-V, for the Vulkan host (the default)
;;;;   sxgrv.lisp   nodes of grv, for a raw GPU host (i915, Adreno, amdgpu)
;;;; A build holds one sink, never both.
;;;;
;;;;   (sx (+ (* a 3) (ash b -4)))        ; a, b: Lisp variables holding ids of i32 values
;;;;   (sx (if (< x 0) 0 x))              ; a select: both arms are computed
;;;;   (sx (let ((d (- x x0))) (* d d)))  ; a value named once
;;;;   (sx (ash (* (i64 a) (i64 b)) -32)) ; a 64-bit product's high word, still an i64
;;;;
;;;; Forms: integers (i32 constants), symbols (ids), + - * (two's complement),
;;;; logand logior logxor lognot, (ash x k) with a literal K (left, or right
;;;; arithmetic), (shl x n) (shr x n) (lsr x n) by an id, (truncate a b) and
;;;; (rem a b) (Lisp's: the quotient towards zero, the remainder of the
;;;; dividend's sign; B must not be 0), comparisons < <= > >= = /= (bool),
;;;; and or not, (if c a b), min max (clamp x lo hi), let, (param k) a word
;;;; of the dispatch's parameters (an id, or a keyword named by
;;;; DEFINE-SX-PARAMS), (up k) word K of the upload chunk the parameters lie
;;;; in (bulk data: RASTER.LISP's PRESENT-RASTER-BLOCK-DATA), (mem x y) a
;;;; texel of the rasterizer's memory (both wrapped to its size), and the
;;;; forms DEFINE-SX defines in these terms. A form whose head is none of
;;;; these is evaluated as Lisp: it must give an id.
;;;;
;;;; Widths: a value is an i32 or an i64, as the form that made it; an
;;;; operation on both widens the i32 (sign-extended) and gives an i64, so a
;;;; form computes what Lisp computes on the same integers as long as no value
;;;; leaves its width (an i32 product of two i32 wraps; widen first). (i64 x)
;;;; sign-extends (a literal: a 64-bit constant), (u64 x) zero-extends an i32,
;;;; (i32 x) keeps an i64's low 32 bits. The width of each id is kept while the
;;;; shader is built (SX-KIND), so ids made outside SX are i32. A sink that
;;;; needs a device capability for 64-bit values asks for it at the type's
;;;; first use, so a shader without them is the same module as before; asked of
;;;; a device without it, the sink leaves the module incomplete (said once) and
;;;; gives no pipeline.
;;;;
;;;; Floats, for the GPUs whose reference interpolates in floats (the GS
;;;; in an HLE build, docs/gfx.md): (f32 x) and (f64 x) convert an integer
;;;; (signed) or the other float, or are a constant of a literal; (bits-f32
;;;; x) takes an i32's bits as a float; f+ f- f* f/ (the wider float of the
;;;; two; +, - and * not contracted into fused multiply-adds, so each rounds
;;;; once as on the CPU; f/ is the sink's, 2.5 ULP), f< f<= f> f>= f= (bool),
;;;; (fmax a b), (fabs x), (ffloor x), and (floor-i32 x) (floor-i64 x): the
;;;; floor as an integer. An operation that mixes an integer and a float,
;;;; other than these conversions, leaves the module incomplete (said once).
;;;;
;;;; The memory's texels are 16 or 32 bits (*SX-MEM-BITS*: RASTER.LISP's
;;;; PRESENT-RASTER-MEMORY). In a 32-bit memory SX-MEM-AND and SX-MEM-OR
;;;; change a word atomically: two invocations that each own some of its bits
;;;; (the two 16-bit pixels of a GS word) write them without losing either.
;;;;
;;;; The sink implements the protocol below. SXB-BINOP, SXB-SHIFT, SXB-UNOP,
;;;; SXB-CMP and the float operations take a neutral operator (:add, :sub,
;;;; :mul, :and, :or, :xor, :sdiv, :srem, :shl, :shr, :lsr, :neg, :not, :lt,
;;;; :le, :gt, :ge, :eq, :ne, :fadd, :fsub, :fmul, :fdiv, :flt, :fle, :fgt,
;;;; :fge, :feq), never a GPU's own name. SXB-FMAX, SXB-FMIN, SXB-FABS and
;;;; SXB-FFLOOR take the neutral names :fmax, :fmin, :fabs and :floor.

(in-package :present)

(declaim (type u32 *sx-mem-w* *sx-mem-h* *sx-mem-bits*))
(defparameter *sx-mem-w* 1024)      ; the memory's size: powers of two
(defparameter *sx-mem-h* 512)
(defparameter *sx-mem-bits* 16)     ; its texels' bits: 16 or 32

;; the width of each id of the module being built: 0 i32, 1 i64, 2 bool, 3 f32, 4 f64 (ids past the
;; table: the module is left incomplete)
(defconstant +sx-kinds+ 65536)
(declaim (type (simple-array (unsigned-byte 8) (65536)) *sx-kinds*))
(defvar *sx-kinds* (make-array 65536 :element-type '(unsigned-byte 8) :initial-element 0))

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defvar *sx-param-names* nil "((keyword . word index) ...): DEFINE-SX-PARAMS")
  (defvar *sx-expanders* nil "((name lambda-list body) ...): DEFINE-SX")
  ;; operations of two integers: the narrower one widened, the result of the width of both
  (defparameter *sx-binary*
    '((+ . :add) (- . :sub) (* . :mul) (logand . :and) (logior . :or)
      (logxor . :xor) (truncate . :sdiv) (rem . :srem)))
  ;; shifts: the result of the shifted value's width, the count of any
  (defparameter *sx-shift*
    '((shl . :shl) (shr . :shr) (lsr . :lsr)))
  (defparameter *sx-compare*
    '((< . :lt) (<= . :le) (> . :gt) (>= . :ge) (= . :eq) (/= . :ne)))
  (defparameter *sx-float-binary* '((f+ . :fadd) (f- . :fsub) (f* . :fmul) (f/ . :fdiv)))
  (defparameter *sx-float-compare*
    '((f< . :flt) (f<= . :fle) (f> . :fgt) (f>= . :fge) (f= . :feq)))

  (defun sx-binop (op a b)
    "the form of OP (a neutral operator) on the ids of forms A and B, both at the wider of their widths;
     when the sink's build bans the signed remainder, emit a - (a / b) * b"
    (if (and (eq op :srem) (sxb-srem-banned-p))
        `(sx-rem-sdiv ,a ,b)
        (let ((x (gensym "A")) (y (gensym "B")) (k (gensym "K")))
          `(let* ((,x ,a) (,y ,b) (,k (sx-join ,x ,y)))
             (sxb-binop ,op ,k ,x ,y)))))

  (defun sx-shift (op a n)
    (let ((x (gensym "A")) (k (gensym "K")))
      `(let* ((,x ,a) (,k (sx-kind ,x)))
         (sxb-shift ,op ,k ,x ,n))))

  (defun sx-unop (op a)
    (let ((x (gensym "A")) (k (gensym "K")))
      `(let* ((,x ,a) (,k (sx-kind ,x)))
         (sxb-unop ,op ,k ,x))))

  (defun sx-compile (f)
    (cond
      ((integerp f) `(sx-const ,(if (>= f #x80000000) (- f #x100000000) f)))
      ((symbolp f) f)
      ((not (consp f)) (error "sx: ~S is not an expression" f))
      (t
       (let ((head (car f)) (args (cdr f)))
         (cond
           ((and (eq head '-) (null (cdr args))) (sx-unop :neg (sx-compile (car args))))
           ((assoc head *sx-binary*)
            (let ((op (cdr (assoc head *sx-binary*))))
              (reduce (lambda (acc x) (sx-binop op acc (sx-compile x))) (cdr args)
                      :initial-value (sx-compile (car args)))))
           ((assoc head *sx-shift*)
            (sx-shift (cdr (assoc head *sx-shift*)) (sx-compile (first args)) (sx-compile (second args))))
           ((eq head 'lognot) (sx-unop :not (sx-compile (car args))))
           ((eq head 'ash)
            (let ((k (second args)))
              (unless (integerp k) (error "sx: (ash x k) wants a literal k, not ~S" k))
              (cond ((= k 0) (sx-compile (car args)))
                    ((> k 0) (sx-shift :shl (sx-compile (car args)) `(sx-const ,k)))
                    (t (sx-shift :shr (sx-compile (car args)) `(sx-const ,(- k)))))))
           ((assoc head *sx-compare*)
            (let ((x (gensym "A")) (y (gensym "B")) (k (gensym "K")))
              `(let* ((,x ,(sx-compile (first args))) (,y ,(sx-compile (second args))) (,k (sx-join ,x ,y)))
                 (sxb-cmp ,(cdr (assoc head *sx-compare*)) ,k ,x ,y))))
           ((member head '(and or))
            (let ((op (if (eq head 'and) :and :or)))
              (reduce (lambda (acc x)
                        `(sxb-binop ,op 2 ,acc ,(sx-compile x)))
                      (cdr args) :initial-value (sx-compile (car args)))))
           ((eq head 'not) `(sxb-unop :not 2 ,(sx-compile (car args))))
           ((eq head 'if)
            (let ((c (gensym "C")) (x (gensym "A")) (y (gensym "B")) (k (gensym "K")))
              `(let* ((,c ,(sx-compile (first args))) (,x ,(sx-compile (second args))) (,y ,(sx-compile (third args)))
                      (,k (sx-join ,x ,y)))
                 (sxb-select ,k ,c ,x ,y))))
           ((member head '(min max))
            (let ((x (gensym "X")) (y (gensym "Y")) (k (gensym "K")) (a (gensym "A")) (b (gensym "B")))
              `(let* ((,x ,(sx-compile (first args))) (,y ,(sx-compile (second args))) (,k (sx-join ,x ,y))
                      (,a (sx-as ,k ,x)) (,b (sx-as ,k ,y)))
                 (sxb-select ,k (sxb-cmp ,(if (eq head 'min) :lt :gt) ,k ,a ,b) ,a ,b))))
           ((eq head 'clamp) (sx-compile `(max (min ,(first args) ,(third args)) ,(second args))))
           ((eq head 'let)
            `(let* ,(mapcar (lambda (b) (list (first b) (sx-compile (second b)))) (first args))
               ,@(butlast (cdr args))
               ,(sx-compile (car (last (cdr args))))))
           ((assoc head *sx-float-binary*)
            (let ((x (gensym "A")) (y (gensym "B")) (k (gensym "K")))
              `(let* ((,x ,(sx-compile (first args))) (,y ,(sx-compile (second args))) (,k (sx-fjoin ,x ,y)))
                 (sx-exact (sxb-fbinop ,(cdr (assoc head *sx-float-binary*)) ,k ,x ,y)
                           ,(if (eq head 'f/) 0 1)))))
           ((assoc head *sx-float-compare*)
            (let ((x (gensym "A")) (y (gensym "B")) (k (gensym "K")))
              `(let* ((,x ,(sx-compile (first args))) (,y ,(sx-compile (second args))) (,k (sx-fjoin ,x ,y)))
                 (sxb-fcmp ,(cdr (assoc head *sx-float-compare*)) ,k ,x ,y))))
           ((member head '(f32 f64))
            (if (or (integerp (first args)) (floatp (first args)))
                (if (eq head 'f32)
                    `(sx-constf (f32-bits (float ,(first args) 1.0)))
                    `(sx-constd (f64-bits (float ,(first args) 1.0d0))))
                `(sx-tofloat ,(if (eq head 'f32) 3 4) ,(sx-compile (first args)))))
           ((eq head 'bits-f32) `(sxb-bits-f32 ,(sx-compile (first args))))
           ((eq head 'fmax)
            (let ((x (gensym "A")) (y (gensym "B")) (k (gensym "K")))
              `(let* ((,x ,(sx-compile (first args))) (,y ,(sx-compile (second args))) (,k (sx-fjoin ,x ,y)))
                 (sxb-fmax ,k ,x ,y))))
           ((eq head 'fabs)
            (let ((x (gensym "A")) (k (gensym "K")))
              `(let* ((,x ,(sx-compile (first args))) (,k (sx-kind ,x)))
                 (sxb-fabs ,k ,x))))
           ((eq head 'ffloor)
            (let ((x (gensym "A")) (k (gensym "K")))
              `(let* ((,x ,(sx-compile (first args))) (,k (sx-kind ,x)))
                 (sxb-ffloor ,k ,x))))
           ((eq head 'floor-i32) `(sx-floor-int 0 ,(sx-compile (first args))))
           ((eq head 'floor-i64) `(sx-floor-int 1 ,(sx-compile (first args))))
           ((eq head 'i64)
            (if (integerp (first args))
                `(sx-const64 ,(ldb (byte 64 0) (first args)))
                `(sx-as 1 ,(sx-compile (first args)))))
           ((eq head 'u64) `(sx-zext ,(sx-compile (first args))))
           ((eq head 'i32) `(sx-as 0 ,(sx-compile (first args))))
           ((eq head 'param)
            (if (keywordp (first args))
                `(sx-param (sx-const ,(or (cdr (assoc (first args) *sx-param-names*))
                                          (error "sx: no parameter ~S" (first args)))))
                `(sx-param ,(sx-compile (first args)))))
           ((eq head 'up) `(sx-up ,(sx-compile (first args))))
           ((assoc head *sx-expanders*)
            (destructuring-bind (params body) (cdr (assoc head *sx-expanders*))
              (sx-compile (sublis (mapcar #'cons params args) body))))
           ((eq head 'mem) `(sx-mem-read ,(sx-compile (first args)) ,(sx-compile (second args))))
           (t f)))))))

;; (define-sx name (args) form): a form of SX written in SX, its arguments substituted (pure forms:
;; an argument used twice is computed twice; bind it with LET first)
(defmacro define-sx (name params form)
  `(eval-when (:compile-toplevel :load-toplevel :execute)
     (setq *sx-expanders* (cons '(,name ,params ,form) (remove ',name *sx-expanders* :key #'car)))
     ',name))

;; (define-sx-params :a :b ...): the parameter words' names, from word 0; (n :name) skips to N
(defmacro define-sx-params (&rest names)
  (let ((k 0) (out nil))
    (dolist (n names)
      (if (consp n)
          (progn (setq k (first n)) (push (cons (second n) k) out) (incf k))
          (progn (push (cons n k) out) (incf k))))
    `(eval-when (:compile-toplevel :load-toplevel :execute)
       (setq *sx-param-names* (append ',(nreverse out) *sx-param-names*))
       nil)))

(defmacro sx-param-index (name)
  "the word index of parameter NAME"
  (or (cdr (assoc name *sx-param-names*)) (error "no shader parameter ~S" name)))

(defmacro sx (form)
  "the operations for the integer expression FORM (see the header) -> its id"
  (sx-compile form))

;;; ---- widths ------------------------------------------------------------------------------------

(defun sx-incomplete (why)
  "leave the module incomplete, saying WHY the first time -> nil"
  (declare (type u8 why))
  (sxb-incomplete why))

(defun sx-note (id kind)
  "ID is of width KIND (0 i32, 1 i64, 2 bool) -> ID"
  (declare (type u32 id) (type u8 kind))
  (if (< id +sx-kinds+)
      (setf (aref *sx-kinds* id) kind)
      (sx-incomplete 1))
  id)

(defun sx-kind (id)
  "the width of ID: 0 i32 (any id SX did not make), 1 i64, 2 bool"
  (declare (type u32 id))
  (if (< id +sx-kinds+) (aref *sx-kinds* id) 0))

(defun sx-join (a b)
  "the width of an operation on ids A and B: bool when both are, i64 when either is, else i32; for two
   floats (a select) the wider float"
  (declare (type u32 a b))
  (let ((ka (sx-kind a)) (kb (sx-kind b)))
    (cond ((and (= ka 2) (= kb 2)) 2)
          ((and (>= ka 3) (>= kb 3)) (if (or (= ka 4) (= kb 4)) 4 3))
          ((or (= ka 1) (= kb 1)) 1)
          (t 0))))

(defun sx-float-p (id) (declare (type u32 id)) (>= (sx-kind id) 3))

(defun sx-fjoin (a b)
  "the width of a float operation on A and B: f64 when either is, else f32; an integer among them leaves the
   module incomplete"
  (declare (type u32 a b))
  (unless (and (sx-float-p a) (sx-float-p b))
    (sx-incomplete 4))
  (if (or (= (sx-kind a) 4) (= (sx-kind b) 4)) 4 3))

;;; ---- the public operations, forwarded to the build's sink ------------------------------------

(defun sx-const (v)
  "an i32 constant: one id a value in a module"
  (declare (type s32 v))
  (sxb-const 0 v))

(defun sx-uconst (v)
  "a u32 constant id for V (low 32 bits), noted with kind 5"
  (declare (type u32 v))
  (sxb-uconst v))

(defun sx-const64 (v)
  "an i64 constant of the 64 bits V"
  (declare (type u64 v))
  (sxb-const64 v))

(defun sx-constf (bits)
  "an f32 constant of the 32 bits BITS"
  (declare (type u32 bits))
  (sxb-constf bits))

(defun sx-constd (bits)
  "an f64 constant of the 64 bits BITS"
  (declare (type u64 bits))
  (sxb-constd bits))

(defun sx-type (kind)
  "the type id of width KIND (0 i32, 1 i64, 2 bool, 3 f32, 4 f64, 5 u32)"
  (declare (type u8 kind))
  (sxb-type kind))

(defun sx-as (kind id)
  "ID at width KIND (0 i32, 1 i64): an i32 sign-extended, an i64's low 32 bits; a bool as it is"
  (declare (type u8 kind) (type u32 id))
  (sxb-as kind id))

(defun sx-cast (kind id)
  "convert ID to KIND (0 i32 or 5 u32) when needed"
  (declare (type u8 kind) (type u32 id))
  (sxb-cast kind id))

(defun sx-tofloat (kind id)
  "ID as the float of width KIND (3 f32, 4 f64): an integer converted (signed), a float widened or narrowed"
  (declare (type u8 kind) (type u32 id))
  (sxb-tofloat kind id))

(defun sx-zext (id)
  "the i32 ID zero-extended to an i64 (an i64 as it is)"
  (declare (type u32 id))
  (sxb-zext id))

(defun sx-exact (id contract)
  "ID, marked exact unless CONTRACT is 0 (a float + - * that rounds once, as the CPU's)"
  (declare (type u32 id contract))
  (sxb-exact id contract))

(defun sx-rem-sdiv (a b)
  "signed remainder a - (a / b) * b at the wider width of A and B (when the sink bans its remainder)"
  (declare (type u32 a b))
  (sxb-rem-sdiv a b))

(defun sx-glsl1 (name x)
  "the neutral unary float operation NAME (:fabs, :floor) of the float X"
  (declare (type u32 x))
  (let ((k (sx-kind x)))
    (cond ((eq name :floor) (sxb-ffloor k x))
          (t (sxb-fabs k x)))))

(defun sx-glsl2 (name a b)
  "the neutral binary float operation NAME (:fmax, :fmin) of the floats A and B"
  (declare (type u32 a b))
  (let ((k (sx-fjoin a b)))
    (if (eq name :fmin) (sxb-fmin k a b) (sxb-fmax k a b))))

(defun sx-floor-int (wide x)
  "the floor of the float X as an i32 (WIDE 0) or an i64 (1)"
  (declare (type u8 wide) (type u32 x))
  (sxb-floor-int wide x))

(defun sx-glsl-i2 (inst kind a b)
  "the sink's extension instruction INST of the integers A and B at width KIND"
  (declare (type u32 inst a b) (type u8 kind))
  (sxb-glsl-i2 inst kind a b))

(defun sx-param (k)
  "word K (an i32 id) of the dispatch's parameters"
  (declare (type u32 k))
  (sxb-param k))

(defun sx-up (k)
  "word K (an i32 id) of the upload chunk the dispatch's parameters lie in, as an i32"
  (declare (type u32 k))
  (sxb-up k))

(defun sx-mem-read (x y)
  "the texel at (X, Y) of the memory, both wrapped to its size, as an i32 (its bits)"
  (declare (type u32 x y))
  (sxb-mem-read x y))

(defun sx-mem-write (x y v)
  "the texel V at (X, Y) of the memory (in range)"
  (declare (type u32 x y v))
  (sxb-mem-write x y v))

(defun sx-mem-and (x y v)
  "the word at (X, Y) of a 32-bit memory (in range) ANDed with V, atomically"
  (declare (type u32 x y v))
  (sxb-mem-and x y v))

(defun sx-mem-or (x y v)
  "the word at (X, Y) of a 32-bit memory (in range) ORed with V, atomically"
  (declare (type u32 x y v))
  (sxb-mem-or x y v))

(defun sx-out-write (x y r g b)
  "the output picture's pixel (X, Y): 8-bit channels R G B, opaque"
  (declare (type u32 x y r g b))
  (sxb-out-write x y r g b))

(defun sx-gid (k)
  "component K (0 x, 1 y) of the invocation's global id, as an i32"
  (declare (type u32 k))
  (sxb-gid k))

(defun sx-begin ()
  "a compute shader's module: types, the three bindings, the entry, its first block -> the function's id"
  (sxb-begin))

(defun sx-when-begin (cond)
  "the instructions that follow run only where COND (a bool id) holds, until SX-WHEN-END -> its merge label"
  (declare (type u32 cond))
  (sxb-when-begin cond))

(defun sx-when-end (merge)
  (declare (type u32 merge))
  (sxb-when-end merge))

(defun sx-end ()
  "the end of the shader's function"
  (sxb-end))

(defun sx-fn-ptr (kind)
  (declare (type u8 kind))
  (sxb-fn-ptr kind))

(defun sx-priv-ptr (kind)
  (declare (type u8 kind))
  (sxb-priv-ptr kind))

(defun sx-arr-type (kind len)
  (declare (type u8 kind) (type u32 len))
  (sxb-arr-type kind len))

(defun sx-arr-ptr (kind len)
  (declare (type u8 kind) (type u32 len))
  (sxb-arr-ptr kind len))

(defun sx-alloca (kind)
  (declare (type u8 kind))
  (sxb-alloca kind))

(defun sx-private (kind)
  "a variable of width KIND (0 i32, 5 u32) at the module's scope, Private (one an invocation), so a value
   stored in a branch is read after its merge -> its id"
  (declare (type u8 kind))
  (sxb-private kind))

(defun sx-load (kind ptr)
  (declare (type u8 kind) (type u32 ptr))
  (sxb-load kind ptr))

(defun sx-store (ptr kind val)
  (declare (type u32 ptr val) (type u8 kind))
  (sxb-store ptr kind val))

(defun sx-priv-zero (kind len)
  (declare (type u8 kind) (type u32 len))
  (sxb-priv-zero kind len))

(defun sx-aref (arr kind idx)
  (declare (type u32 arr idx) (type u8 kind))
  (sxb-aref arr kind idx))

(defun sx-aset (arr kind idx v)
  (declare (type u32 arr idx v) (type u8 kind))
  (sxb-aset arr kind idx v))

(defun sx-ctl-if (cond)
  (declare (type u32 cond))
  (sxb-ctl-if cond))

(defun sx-ctl-else ()
  (sxb-ctl-else))

(defun sx-ctl-end ()
  (sxb-ctl-end))

(defun sx-loop-enter ()
  (sxb-loop-enter))

(defun sx-loop-cond (test)
  (declare (type u32 test))
  (sxb-loop-cond test))

(defun sx-loop-cont ()
  (sxb-loop-cont))

(defun sx-loop-exit ()
  (sxb-loop-exit))

(defun sx-loop-break ()
  (sxb-loop-break))

(defun sx-ret-val (kind val)
  (declare (type u8 kind) (type u32 val))
  (sxb-ret-val kind val))

(defun sx-ret-void ()
  (sxb-ret-void))

(defun sx-udiv (a b)
  (declare (type u32 a b))
  (sxb-udiv a b))

(defun sx-umod (a b)
  (declare (type u32 a b))
  (sxb-umod a b))

(defun sx-bitcount (a)
  (declare (type u32 a))
  (sxb-bitcount a))

(defun sx-ctz (w a)
  (declare (type u32 w a))
  (sxb-ctz w a))

(defun sx-intlen (a)
  (declare (type u32 a))
  (sxb-intlen a))

(defun sx-sext (w a)
  (declare (type u32 w a))
  (sxb-sext w a))

(defun sx-ash-var (v kind sh)
  "shift V (of KIND 0 s32 or 5 u32) by signed 32-bit SH (left if >= 0, right if < 0)"
  (declare (type u32 v sh) (type u8 kind))
  (sxb-ash-var v kind sh))

(defun sx-unorm-to-f32 (u)
  "convert 16-bit UNORM integer U to IEEE 754 binary32 bits (u32)"
  (declare (type u32 u))
  (sxb-unorm-to-f32 u))

(defun sx-snorm-to-f32 (u)
  "convert 16-bit two's complement SNORM integer U to clamped [-1.0, 1.0] binary32 bits (u32)"
  (declare (type u32 u))
  (sxb-snorm-to-f32 u))

(defun sx-reset-tables ()
  "clear module-scoped constant, width, type, control-flow, and codec-function tables"
  (sxb-reset))
