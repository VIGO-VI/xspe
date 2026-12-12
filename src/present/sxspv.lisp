;;;; sxspv.lisp - SX's SPIR-V sink: each SX operation written as SPIR-V instructions.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; SX (sx.lisp) reads a shader's forms and forwards each operation to the sink
;;;; the build chose, through the SXB- protocol. This file is the SPIR-V sink,
;;;; the one a Vulkan host loads. SXB-BEGIN opens the module *PRESENT-SPV*
;;;; (shader.lisp), each SXB- operation writes its instructions and returns the
;;;; result id, and SXB-END closes the function. The other sink is sxgrv.lisp,
;;;; which builds the same forms as nodes of grv for a raw GPU host (i915,
;;;; Adreno, amdgpu). A build loads one sink, never both
;;;; (src/present/files.cmake).
;;;;
;;;; The module state below is SPIR-V ids: the types, the three bindings, the
;;;; entry's function, and the tables of the module being built. The widths and
;;;; the form language are the front end's (sx.lisp). 64-bit integers need a
;;;; device with shaderInt64 and 64-bit floats one with shaderFloat64: the
;;;; capability and the type are declared at their first use, so a shader
;;;; without them is the same module as before; asked of a device without it,
;;;; the module is left incomplete (said once) and gives no pipeline.
;;;;
;;;; The GLSL.std.450 import is made at its first use (Floor, FAbs, FMax, FMin,
;;;; FindILsb, FindUMsb, the integer SMin/UMin/SMax/UMax).

(in-package :present)

(declaim (type u32 *sx-void* *sx-i32* *sx-u32* *sx-bool* *sx-f32* *sx-v2i* *sx-v3u* *sx-v4u* *sx-v4f*
               *sx-p-param* *sx-params* *sx-mem-type* *sx-mem* *sx-mem-image* *sx-out-type* *sx-out*
               *sx-gid* *sx-i64* *sx-u64* *sx-up* *sx-p-texel* *sx-said*
               *sx-f64* *sx-glsl* *sx-main-fn-ty* *sx-p-fn-i32* *sx-p-fn-u32* *sx-p-fn-bool*
               *sx-p-priv-i32* *sx-p-priv-u32* *sx-terminated* *sx-if-top* *sx-loop-top* *sx-arr-n*))
(defparameter *sx-void* 0)
(defparameter *sx-i32* 0)
(defparameter *sx-u32* 0)
(defparameter *sx-bool* 0)
(defparameter *sx-f32* 0)
(defparameter *sx-v2i* 0)
(defparameter *sx-v3u* 0)
(defparameter *sx-v4u* 0)
(defparameter *sx-v4f* 0)
(defparameter *sx-p-param* 0)       ; pointer to an i32 of the parameters
(defparameter *sx-params* 0)        ; the parameters: binding 1
(defparameter *sx-mem-type* 0)      ; the rasterizer's memory, binding 0: R16ui or R32ui
(defparameter *sx-mem* 0)
(defparameter *sx-mem-image* 0)     ; loaded in the function
(defparameter *sx-out-type* 0)      ; the output picture, binding 2: Rgba8
(defparameter *sx-out* 0)           ; loaded where a pixel is written, so only the shader that
                                    ; shows reads binding 2, which is set once that picture exists
(defparameter *sx-gid* 0)           ; GlobalInvocationId
;; made at their first use in a module (0 until then): the 64-bit types, the upload chunk (binding 3),
;; a pointer to a texel of the memory (atomics)
(defparameter *sx-i64* 0)
(defparameter *sx-u64* 0)
(defparameter *sx-up* 0)
(defparameter *sx-p-texel* 0)
(defparameter *sx-f64* 0)
(defparameter *sx-glsl* 0)          ; the GLSL.std.450 import
(defparameter *sx-said* 0)          ; 1 once SXB-INCOMPLETE said why a module was not built
(defparameter *sx-main-fn-ty* 0)
(defparameter *sx-p-fn-i32* 0)
(defparameter *sx-p-fn-u32* 0)
(defparameter *sx-p-fn-bool* 0)
(defparameter *sx-p-priv-i32* 0)
(defparameter *sx-p-priv-u32* 0)
(defparameter *sx-terminated* 0)
(defparameter *sx-if-top* 0)
(defparameter *sx-loop-top* 0)
(defparameter *sx-arr-n* 0)

;;; ---- the build's driver: which instructions it may not take --------------------------------

(defun sxb-srem-banned-p ()
  "t when the build's driver bans the signed-remainder instruction (a constant of the build)"
  (and (driver-banned :spirv "OpSRem") t))

(defmacro sx-op-banned-p (name)
  "t if SPIR-V instruction NAME is banned by the build's driver table, a compile-time constant"
  (and (driver-banned :spirv name) t))

;;; ---- the module's constants ------------------------------------------------------------------

(defconstant +sx-consts+ 4096)
(declaim (type (simple-array (unsigned-byte 32) (4096)) *sx-cval* *sx-cid*))
(defvar *sx-cval* (make-array 4096 :element-type '(unsigned-byte 32) :initial-element 0))
(defvar *sx-cid* (make-array 4096 :element-type '(unsigned-byte 32) :initial-element 0)) ; 0: free

(defun sxb-const (kind v)
  "an i32 constant of V (KIND 0), or a u32 one (KIND 5): one id a value in a module (a table of the
   module's constants, open addressing), so a large shader's types section holds each value once"
  (declare (type u8 kind) (type s32 v))
  (if (= kind 5)
      (sxb-uconst (wrap 32 v))
      (let* ((u (wrap 32 v)) (i (logand (wrap 32 (* u #x9E3779B1)) (- +sx-consts+ 1))) (n 0))
        (declare (type u32 u i n))
        (loop
          (cond ((= (aref *sx-cid* i) 0)
                 (let ((id (isa.spirv:spv-op *present-spv* OpConstant *sx-i32* :new u)))
                   (setf (aref *sx-cval* i) u (aref *sx-cid* i) id)
                   (return id)))
                ((= (aref *sx-cval* i) u) (return (aref *sx-cid* i)))
                ((= n +sx-consts+)
                 ;; the table full: a constant of its own
                 (return (isa.spirv:spv-op *present-spv* OpConstant *sx-i32* :new u)))
                (t (setq i (logand (+ i 1) (- +sx-consts+ 1)) n (+ n 1))))))))

(declaim (type (simple-array (unsigned-byte 32) (4096)) *sx-ucval* *sx-ucid*))
(defvar *sx-ucval* (make-array 4096 :element-type '(unsigned-byte 32) :initial-element 0))
(defvar *sx-ucid* (make-array 4096 :element-type '(unsigned-byte 32) :initial-element 0))

(defun sxb-uconst (v)
  "a u32 constant id for V (low 32 bits), cached in *SX-UCID* and noted with kind 5"
  (declare (type u32 v))
  (let* ((u (wrap 32 v)) (i (logand (wrap 32 (* u #x9E3779B1)) (- +sx-consts+ 1))) (n 0))
    (declare (type u32 u i n))
    (loop
      (cond ((= (aref *sx-ucid* i) 0)
             (let ((id (sx-note (isa.spirv:spv-op *present-spv* OpConstant *sx-u32* :new u) 5)))
               (setf (aref *sx-ucval* i) u (aref *sx-ucid* i) id)
               (return id)))
            ((= (aref *sx-ucval* i) u) (return (aref *sx-ucid* i)))
            ((= n +sx-consts+)
             (return (sx-note (isa.spirv:spv-op *present-spv* OpConstant *sx-u32* :new u) 5)))
            (t (setq i (logand (+ i 1) (- +sx-consts+ 1)) n (+ n 1)))))))

(defun sxb-const64 (v)
  "an i64 constant of the 64 bits V"
  (declare (type u64 v))
  (sx-note (isa.spirv:spv-op *present-spv* OpConstant (sx-i64-type) :new (:u64 v)) 1))

(defun sxb-constf (bits)
  "an f32 constant of the 32 bits BITS"
  (declare (type u32 bits))
  (sx-note (isa.spirv:spv-op *present-spv* OpConstant *sx-f32* :new bits) 3))

(defun sxb-constd (bits)
  "an f64 constant of the 64 bits BITS"
  (declare (type u64 bits))
  (sx-note (isa.spirv:spv-op *present-spv* OpConstant (sx-f64-type) :new (:u64 bits)) 4))

;;; ---- leaving a module incomplete -------------------------------------------------------------

(defun sxb-incomplete (why)
  "leave the module incomplete (SPV-FINISH gives 0: no pipeline), saying WHY the first time"
  (declare (type u8 why))
  (setf (isa.spirv::spvm-overflow *present-spv*) 1)
  (when (= *sx-said* 0)
    (setq *sx-said* 1)
    (host-write-string
     (case why
       (0 "present: a shader asked for 64-bit integers, which this device does not take (no shaderInt64): not built")
       (1 "present: a shader has more ids than sx's width table holds (65536): not built")
       (2 "present: a shader changes words of a 16-bit memory atomically, which Vulkan does only on 32-bit texels: not built")
       (3 "present: a shader asked for 64-bit floats, which this device does not take (no shaderFloat64): not built")
       (t "present: a shader mixes an integer and a float with no conversion between them: not built")))
    (host-newline))
  nil)

(defun sxb-unsupported (name)
  "refuse NAME (a string): say it once, mark the module incomplete, and give 0"
  (declare (type string name))
  (setf (isa.spirv::spvm-overflow *present-spv*) 1)
  (when (= *sx-said* 0)
    (setq *sx-said* 1)
    (host-write-string "present: the SPIR-V sink cannot build ")
    (host-write-string name)
    (host-write-string ": not built")
    (host-newline))
  0)

;;; ---- types -----------------------------------------------------------------------------------

(defun sxb-i64-ok ()
  "1 when this device takes 64-bit integers (shaderInt64), else 0"
  (if (= (host-vkp-shader-int64) 0) 0 1))

(defun sxb-f64-ok ()
  "1 when this device takes 64-bit floats (shaderFloat64), else 0"
  (if (= (host-vkp-shader-float64) 0) 0 1))

(defun sx-i64-type ()
  "the i64 type, declared (with the Int64 capability) at its first use -> its id, 0 without shaderInt64"
  (when (= *sx-i64* 0)
    (if (= (sxb-i64-ok) 0)
        (sxb-incomplete 0)
        (let ((m *present-spv*))
          (isa.spirv:spv-op m OpCapability 'Int64)
          (setq *sx-i64* (isa.spirv:spv-op m OpTypeInt :new 64 1)
                *sx-u64* (isa.spirv:spv-op m OpTypeInt :new 64 0)))))
  *sx-i64*)

(defun sx-f64-type ()
  "the f64 type, declared (with the Float64 capability) at its first use -> its id, 0 without shaderFloat64"
  (when (= *sx-f64* 0)
    (if (= (sxb-f64-ok) 0)
        (sxb-incomplete 3)
        (progn (isa.spirv:spv-op *present-spv* OpCapability 'Float64)
               (setq *sx-f64* (isa.spirv:spv-op *present-spv* OpTypeFloat :new 64)))))
  *sx-f64*)

(defun sx-f32-type ()
  (when (= *sx-f32* 0)
    (setq *sx-f32* (isa.spirv:spv-op *present-spv* OpTypeFloat :new 32)))
  *sx-f32*)

(defun sxb-type (kind)
  "the type id of width KIND (0 i32, 1 i64, 2 bool, 3 f32, 4 f64, 5 u32)"
  (declare (type u8 kind))
  (case kind (1 (sx-i64-type)) (2 *sx-bool*) (3 *sx-f32*) (4 (sx-f64-type)) (5 *sx-u32*) (t *sx-i32*)))

(defun sxb-as (kind id)
  "ID at width KIND (0 i32, 1 i64): an i32 sign-extended, an i64's low 32 bits; a bool as it is"
  (declare (type u8 kind) (type u32 id))
  (let ((k (sx-kind id)))
    (cond ((or (= k kind) (= k 2) (= kind 2)) id)
          ((or (>= k 3) (>= kind 3))
           (if (and (>= k 3) (>= kind 3))
               (sxb-tofloat kind id)
               (progn (sxb-incomplete 4) id)))
          ((= kind 1) (sx-note (isa.spirv:spv-op *present-spv* OpSConvert (sx-i64-type) :new id) 1))
          (t (sx-note (isa.spirv:spv-op *present-spv* OpSConvert *sx-i32* :new id) 0)))))

(defun sxb-tofloat (kind id)
  "ID as the float of width KIND (3 f32, 4 f64): an integer converted (signed), a float widened or narrowed"
  (declare (type u8 kind) (type u32 id))
  (let ((k (sx-kind id)) (ty (if (= kind 4) (sx-f64-type) *sx-f32*)))
    (cond ((= k kind) id)
          ((>= k 3) (sx-note (isa.spirv:spv-op *present-spv* OpFConvert ty :new id) kind))
          (t (sx-note (isa.spirv:spv-op *present-spv* OpConvertSToF ty :new id) kind)))))

(defun sxb-cast (kind id)
  "convert ID to KIND (0 i32 or 5 u32) via OpBitcast when needed"
  (declare (type u8 kind) (type u32 id))
  (let ((k (sx-kind id)))
    (cond ((= k kind) id)
          ((or (= kind 2) (= k 2)) id)
          (t (sx-note (isa.spirv:spv-op *present-spv* OpBitcast (sxb-type kind) :new id) kind)))))

(defun sxb-zext (id)
  "the i32 ID zero-extended to an i64 (an i64 as it is)"
  (declare (type u32 id))
  (if (= (sx-kind id) 1)
      id
      (let ((t64 (sx-i64-type)))
        (sx-note (isa.spirv:spv-op *present-spv* OpBitcast t64 :new
                                   (isa.spirv:spv-op *present-spv* OpUConvert *sx-u64* :new
                                                     (isa.spirv:spv-op *present-spv* OpBitcast *sx-u32* :new id)))
                 1))))

(defun sxb-exact (id contract)
  "ID, decorated NoContraction unless CONTRACT is 0 (a float + - * that rounds once, as the CPU's)"
  (declare (type u32 id contract))
  (unless (= contract 0)
    (isa.spirv:spv-op *present-spv* OpDecorate id 'NoContraction))
  id)

;;; ---- integer operations ----------------------------------------------------------------------

(defun sxb-binop (op kind a b)
  "the instruction of neutral OP (a keyword) on A and B, both at width KIND -> its id"
  (declare (type u8 kind) (type u32 a b))
  (if (= kind 1)
      (sxb-binop64 op kind a b)
      (let ((id (sxspv-emit *present-spv* (sxb-type kind) op kind
                                  (sxb-as kind a) (sxb-as kind b))))
        (sx-note id kind))))

(defun sxb-shift (op kind a n)
  "the shift of neutral OP (a keyword) of A by N, A at width KIND -> its id"
  (declare (type u8 kind) (type u32 a n))
  (if (= kind 1)
      (sxb-shift64 op kind a n)
      (let ((id (sxspv-emit *present-spv* (sxb-type kind) op kind a n)))
        (sx-note id kind))))

(defun sxb-shift64 (op kind a n)
  "the 64-bit shift, a named path until the matcher has 64-bit tiles [SPVSEM]"
  (declare (type u8 kind) (type u32 a n))
  (cond
    ((eq op :shl)
     (sx-note (isa.spirv:spv-op *present-spv* OpShiftLeftLogical (sxb-type kind) :new a n) kind))
    ((eq op :shr)
     (sx-note (isa.spirv:spv-op *present-spv* OpShiftRightArithmetic (sxb-type kind) :new a n) kind))
    ((eq op :lsr)
     (sx-note (isa.spirv:spv-op *present-spv* OpShiftRightLogical (sxb-type kind) :new a n) kind))
    (t
     (sx-note (isa.spirv:spv-op *present-spv* OpShiftLeftLogical (sxb-type kind) :new a n) kind))))

(defun sxb-unop (op kind a)
  "the unary instruction of neutral OP (a keyword) on A, at width KIND -> its id"
  (declare (type u8 kind) (type u32 a))
  (if (= kind 1)
      (sxb-unop64 op kind a)
      (let ((id (sxspv-emit *present-spv* (sxb-type kind) op kind a 0)))
        (sx-note id kind))))

(defun sxb-cmp (op kind a b)
  "the comparison of neutral OP (a keyword) on A and B at width KIND -> a bool id"
  (declare (type u8 kind) (type u32 a b))
  (if (= kind 1)
      (sxb-cmp64 op kind a b)
      (let ((id (sxspv-emit *present-spv* (sxb-type kind) op kind
                                  (sxb-as kind a) (sxb-as kind b))))
        (sx-note id 2))))

;;; ---- the 64-bit integer path ----------------------------------------------------------------
;;; The matcher has no 64-bit tiles yet [SPVSEM]. The integer kind takes a
;;; named path, the same SPIR-V operations at i64 that the sink always wrote,
;;; until the host tiles learn the width.

(defun sxb-binop64 (op kind a b)
  "the 64-bit binary operation on A and B at width KIND -> its id"
  (declare (type u8 kind) (type u32 a b))
  (let ((ty (sxb-type kind)) (x (sxb-as kind a)) (y (sxb-as kind b)))
    (cond
      ((eq op :add) (sx-note (isa.spirv:spv-op *present-spv* OpIAdd ty :new x y) kind))
      ((eq op :sub) (sx-note (isa.spirv:spv-op *present-spv* OpISub ty :new x y) kind))
      ((eq op :mul) (sx-note (isa.spirv:spv-op *present-spv* OpIMul ty :new x y) kind))
      ((eq op :and) (sx-note (isa.spirv:spv-op *present-spv* OpBitwiseAnd ty :new x y) kind))
      ((eq op :or) (sx-note (isa.spirv:spv-op *present-spv* OpBitwiseOr ty :new x y) kind))
      ((eq op :xor) (sx-note (isa.spirv:spv-op *present-spv* OpBitwiseXor ty :new x y) kind))
      ((eq op :sdiv) (sx-note (isa.spirv:spv-op *present-spv* OpSDiv ty :new x y) kind))
      ((eq op :srem) (sx-note (isa.spirv:spv-op *present-spv* OpSRem ty :new x y) kind))
      (t (sxb-unsupported "sxb-binop64: the operation has no 64-bit path")))))

(defun sxb-unop64 (op kind a)
  "the 64-bit unary operation on A at width KIND -> its id"
  (declare (type u8 kind) (type u32 a))
  (let ((ty (sxb-type kind)))
    (cond
      ((eq op :neg) (sx-note (isa.spirv:spv-op *present-spv* OpSNegate ty :new a) kind))
      ((eq op :not) (sx-note (isa.spirv:spv-op *present-spv* OpNot ty :new a) kind))
      (t (sxb-unsupported "sxb-unop64: the operation has no 64-bit path")))))

(defun sxb-cmp64 (op kind a b)
  "the 64-bit comparison on A and B at width KIND -> a bool id"
  (declare (type u8 kind) (type u32 a b))
  (let ((ty *sx-bool*) (x (sxb-as kind a)) (y (sxb-as kind b)))
    (cond
      ((eq op :lt) (sx-note (isa.spirv:spv-op *present-spv* OpSLessThan ty :new x y) 2))
      ((eq op :le) (sx-note (isa.spirv:spv-op *present-spv* OpSLessThanEqual ty :new x y) 2))
      ((eq op :gt) (sx-note (isa.spirv:spv-op *present-spv* OpSGreaterThan ty :new x y) 2))
      ((eq op :ge) (sx-note (isa.spirv:spv-op *present-spv* OpSGreaterThanEqual ty :new x y) 2))
      ((eq op :eq) (sx-note (isa.spirv:spv-op *present-spv* OpIEqual ty :new x y) 2))
      ((eq op :ne) (sx-note (isa.spirv:spv-op *present-spv* OpINotEqual ty :new x y) 2))
      (t (sxb-unsupported "sxb-cmp64: the comparison has no 64-bit path")))))

(defun sxb-select (kind c a b)
  "C's select of A or B, both at width KIND -> its id"
  (declare (type u8 kind) (type u32 c a b))
  (sx-note (isa.spirv:spv-op *present-spv* OpSelect (sxb-type kind) :new c (sxb-as kind a) (sxb-as kind b)) kind))

(defun sxb-rem-sdiv (a b)
  "signed remainder a - OpSDiv(a, b) * b at the wider width of A and B (when OpSRem is banned)"
  (declare (type u32 a b))
  (let* ((k (sx-join a b)) (ty (sxb-type k))
         (sa (sxb-as k a)) (sb (sxb-as k b))
         (q (isa.spirv:spv-op *present-spv* OpSDiv ty :new sa sb))
         (p (isa.spirv:spv-op *present-spv* OpIMul ty :new q sb)))
    (sx-note (isa.spirv:spv-op *present-spv* OpISub ty :new sa p) k)))

;;; ---- float operations ------------------------------------------------------------------------

(defun sxb-fbinop (op kind a b)
  "the float instruction of neutral OP (a keyword) on A and B, both at width KIND -> its id"
  (declare (type u8 kind) (type u32 a b))
  (if (= kind 4)
      (sxb-fbinop64 op kind a b)
      (let ((id (sxspv-emit *present-spv* (sxb-type kind) op kind
                                  (sxb-as kind a) (sxb-as kind b))))
        (sx-note id kind))))

(defun sxb-fbinop64 (op kind a b)
  "the 64-bit float operation, a named path until the matcher has 64-bit tiles [SPVSEM]"
  (declare (type u8 kind) (type u32 a b))
  (cond
    ((eq op :fadd) (sx-note (isa.spirv:spv-op *present-spv* OpFAdd (sxb-type kind) :new (sxb-as kind a) (sxb-as kind b)) kind))
    ((eq op :fsub) (sx-note (isa.spirv:spv-op *present-spv* OpFSub (sxb-type kind) :new (sxb-as kind a) (sxb-as kind b)) kind))
    ((eq op :fmul) (sx-note (isa.spirv:spv-op *present-spv* OpFMul (sxb-type kind) :new (sxb-as kind a) (sxb-as kind b)) kind))
    ((eq op :fdiv) (sx-note (isa.spirv:spv-op *present-spv* OpFDiv (sxb-type kind) :new (sxb-as kind a) (sxb-as kind b)) kind))
    (t (sx-note (isa.spirv:spv-op *present-spv* OpFAdd (sxb-type kind) :new (sxb-as kind a) (sxb-as kind b)) kind))))

(defun sxb-fcmp (op kind a b)
  "the float comparison of neutral OP (a keyword) on A and B at width KIND -> a bool id"
  (declare (type u8 kind) (type u32 a b))
  (if (= kind 4)
      (sxb-fcmp64 op kind a b)
      (let ((id (sxspv-emit *present-spv* (sxb-type kind) op kind
                                  (sxb-as kind a) (sxb-as kind b))))
        (sx-note id 2))))

(defun sxb-fcmp64 (op kind a b)
  "the 64-bit float comparison, a named path until the matcher has 64-bit tiles [SPVSEM]"
  (declare (type u8 kind) (type u32 a b))
  (cond
    ((eq op :flt) (sx-note (isa.spirv:spv-op *present-spv* OpFOrdLessThan *sx-bool* :new (sxb-as kind a) (sxb-as kind b)) 2))
    ((eq op :fle) (sx-note (isa.spirv:spv-op *present-spv* OpFOrdLessThanEqual *sx-bool* :new (sxb-as kind a) (sxb-as kind b)) 2))
    ((eq op :fgt) (sx-note (isa.spirv:spv-op *present-spv* OpFOrdGreaterThan *sx-bool* :new (sxb-as kind a) (sxb-as kind b)) 2))
    ((eq op :fge) (sx-note (isa.spirv:spv-op *present-spv* OpFOrdGreaterThanEqual *sx-bool* :new (sxb-as kind a) (sxb-as kind b)) 2))
    ((eq op :feq) (sx-note (isa.spirv:spv-op *present-spv* OpFOrdEqual *sx-bool* :new (sxb-as kind a) (sxb-as kind b)) 2))
    (t (sx-note (isa.spirv:spv-op *present-spv* OpFOrdEqual *sx-bool* :new (sxb-as kind a) (sxb-as kind b)) 2))))

(defun sxb-glsl ()
  "the GLSL.std.450 import, made at its first use"
  (when (= *sx-glsl* 0)
    (setq *sx-glsl* (isa.spirv:spv-op *present-spv* OpExtInstImport :new "GLSL.std.450")))
  *sx-glsl*)

(defun sxb-fmax (kind a b)
  "the GLSL.std.450 FMax of the floats A and B at width KIND"
  (declare (type u8 kind) (type u32 a b))
  (sx-note (isa.spirv:spv-op *present-spv* OpExtInst (sxb-type kind) :new (sxb-glsl)
                             (isa.spirv::glsl-inst FMax) (sxb-as kind a) (sxb-as kind b))
           kind))

(defun sxb-fmin (kind a b)
  "the GLSL.std.450 FMin of the floats A and B at width KIND"
  (declare (type u8 kind) (type u32 a b))
  (sx-note (isa.spirv:spv-op *present-spv* OpExtInst (sxb-type kind) :new (sxb-glsl)
                             (isa.spirv::glsl-inst FMin) (sxb-as kind a) (sxb-as kind b))
           kind))

;;; ---- the intrinsic float sinks ---------------------------------------------------------------
;;; FABS, FMAX and FMIN are the GLSL and AIR intrinsics [GLSL450R17] [AIRSPEC],
;;; not the neutral binary arithmetic. They keep this named path until the guest
;;; describes them and the host tiles include the intrinsics.

(defun sxb-fabs (kind a)
  "the GLSL.std.450 FAbs of the float A at width KIND"
  (declare (type u8 kind) (type u32 a))
  (unless (>= kind 3) (sxb-incomplete 4))
  (sx-note (isa.spirv:spv-op *present-spv* OpExtInst (sxb-type kind) :new (sxb-glsl)
                             (isa.spirv::glsl-inst FAbs) a)
           kind))

(defun sxb-ffloor (kind a)
  "the GLSL.std.450 Floor of the float A at width KIND"
  (declare (type u8 kind) (type u32 a))
  (unless (>= kind 3) (sxb-incomplete 4))
  (sx-note (isa.spirv:spv-op *present-spv* OpExtInst (sxb-type kind) :new (sxb-glsl)
                             (isa.spirv::glsl-inst Floor) a)
           kind))

(defun sxb-floor-int (wide x)
  "the floor of the float X as an i32 (WIDE 0) or an i64 (1)"
  (declare (type u8 wide) (type u32 x))
  (let ((f (sxb-ffloor (sx-kind x) x)))
    (if (= wide 1)
        (sx-note (isa.spirv:spv-op *present-spv* OpConvertFToS (sx-i64-type) :new f) 1)
        (sx-note (isa.spirv:spv-op *present-spv* OpConvertFToS *sx-i32* :new f) 0))))

(defun sxb-bits-f32 (id)
  "the i32 ID's bits as an f32"
  (declare (type u32 id))
  (sx-note (isa.spirv:spv-op *present-spv* OpBitcast *sx-f32* :new id) 3))

(defun sxb-glsl-i2 (inst kind a b)
  "GLSL.std.450's INST of the integers A and B at width KIND"
  (declare (type u32 inst a b) (type u8 kind))
  (sx-note (isa.spirv:spv-op *present-spv* OpExtInst (sxb-type kind) :new (sxb-glsl) inst
                             (sxb-cast kind a) (sxb-cast kind b))
           kind))

;;; ---- the module's bindings and the invocation -------------------------------------------------

(defun sxb-up (k)
  "word K (an i32 id) of the upload chunk the dispatch's parameters lie in, as an i32"
  (declare (type u32 k))
  (when (= *sx-up* 0)
    (let* ((m *present-spv*)
           (rt (isa.spirv:spv-op m OpTypeRuntimeArray :new *sx-i32*))
           (st (isa.spirv:spv-op m OpTypeStruct :new rt))
           (pst (isa.spirv:spv-op m OpTypePointer :new 'Uniform st)))
      (setq *sx-up* (isa.spirv:spv-op-in m :types OpVariable pst :new 'Uniform))
      (isa.spirv:spv-op m OpDecorate rt 'ArrayStride 4)
      (isa.spirv:spv-op m OpMemberDecorate st 0 'Offset 0)
      (isa.spirv:spv-op m OpDecorate st 'BufferBlock)
      (isa.spirv:spv-op m OpDecorate *sx-up* 'NonWritable)
      (isa.spirv:spv-op m OpDecorate *sx-up* 'DescriptorSet 0)
      (isa.spirv:spv-op m OpDecorate *sx-up* 'Binding 3)))
  (isa.spirv:spv-op *present-spv* OpLoad *sx-i32* :new
                    (isa.spirv:spv-op *present-spv* OpAccessChain *sx-p-param* :new *sx-up* (sxb-const 0 0) k)))

(defun sxb-param (k)
  "word K (an i32 id) of the dispatch's parameters"
  (declare (type u32 k))
  (isa.spirv:spv-op *present-spv* OpLoad *sx-i32* :new
                    (isa.spirv:spv-op *present-spv* OpAccessChain *sx-p-param* :new *sx-params* (sxb-const 0 0) k)))

(defun sxb-mem-read (x y)
  "the texel at (X, Y) of the memory, both wrapped to its size, as an i32 (its bits)"
  (declare (type u32 x y))
  (let* ((xx (sx (logand x (sx-const (- *sx-mem-w* 1))))) (yy (sx (logand y (sx-const (- *sx-mem-h* 1)))))
         (c (isa.spirv:spv-op *present-spv* OpCompositeConstruct *sx-v2i* :new xx yy))
         (v (isa.spirv:spv-op *present-spv* OpImageRead *sx-v4u* :new *sx-mem-image* c)))
    (isa.spirv:spv-op *present-spv* OpBitcast *sx-i32* :new
                      (isa.spirv:spv-op *present-spv* OpCompositeExtract *sx-u32* :new v 0))))

(defun sxb-mem-write (x y v)
  "the texel V at (X, Y) of the memory (in range)"
  (declare (type u32 x y v))
  (let* ((c (isa.spirv:spv-op *present-spv* OpCompositeConstruct *sx-v2i* :new x y))
         (u (isa.spirv:spv-op *present-spv* OpBitcast *sx-u32* :new v))
         (texel (isa.spirv:spv-op *present-spv* OpCompositeConstruct *sx-v4u* :new u u u u)))
    (isa.spirv:spv-op *present-spv* OpImageWrite *sx-mem-image* c texel)
    nil))

(defun sx-texel-pointer (x y)
  "a pointer to the word at (X, Y) of a 32-bit memory (in range), for an atomic"
  (declare (type u32 x y))
  (let ((m *present-spv*))
    (when (= *sx-p-texel* 0)
      (setq *sx-p-texel* (isa.spirv:spv-op m OpTypePointer :new 'Image *sx-u32*)))
    (when (/= *sx-mem-bits* 32)
      (sxb-incomplete 2))
    (isa.spirv:spv-op m OpImageTexelPointer *sx-p-texel* :new *sx-mem*
                      (isa.spirv:spv-op m OpCompositeConstruct *sx-v2i* :new x y) (sxb-const 0 0))))

(defun sxb-mem-and (x y v)
  "the word at (X, Y) of a 32-bit memory (in range) ANDed with V, atomically"
  (declare (type u32 x y v))
  (let ((p (sx-texel-pointer x y)))
    ;; scope Device (1), semantics Relaxed (0): the dispatch's barrier orders it with what follows
    (isa.spirv:spv-op *present-spv* OpAtomicAnd *sx-u32* :new p (sxb-const 0 1) (sxb-const 0 0)
                      (isa.spirv:spv-op *present-spv* OpBitcast *sx-u32* :new v))
    nil))

(defun sxb-mem-or (x y v)
  "the word at (X, Y) of a 32-bit memory (in range) ORed with V, atomically"
  (declare (type u32 x y v))
  (let ((p (sx-texel-pointer x y)))
    (isa.spirv:spv-op *present-spv* OpAtomicOr *sx-u32* :new p (sxb-const 0 1) (sxb-const 0 0)
                      (isa.spirv:spv-op *present-spv* OpBitcast *sx-u32* :new v))
    nil))

(defun sxb-out-write (x y r g b)
  "the output picture's pixel (X, Y): 8-bit channels R G B, opaque"
  (declare (type u32 x y r g b))
  (let* ((c (isa.spirv:spv-op *present-spv* OpCompositeConstruct *sx-v2i* :new x y))
         (k (isa.spirv:spv-op *present-spv* OpConstant *sx-f32* :new (f32-bits (/ 1.0 255.0))))
         (one (isa.spirv:spv-op *present-spv* OpConstant *sx-f32* :new (f32-bits 1.0)))
         (fr (isa.spirv:spv-op *present-spv* OpFMul *sx-f32* :new
                               (isa.spirv:spv-op *present-spv* OpConvertSToF *sx-f32* :new r) k))
         (fg (isa.spirv:spv-op *present-spv* OpFMul *sx-f32* :new
                               (isa.spirv:spv-op *present-spv* OpConvertSToF *sx-f32* :new g) k))
         (fb (isa.spirv:spv-op *present-spv* OpFMul *sx-f32* :new
                               (isa.spirv:spv-op *present-spv* OpConvertSToF *sx-f32* :new b) k))
         (texel (isa.spirv:spv-op *present-spv* OpCompositeConstruct *sx-v4f* :new fr fg fb one)))
    (isa.spirv:spv-op *present-spv* OpImageWrite (isa.spirv:spv-op *present-spv* OpLoad *sx-out-type* :new *sx-out*)
                      c texel)
    nil))

(defun sxb-gid (k)
  "component K (0 x, 1 y) of the invocation's global id, as an i32"
  (declare (type u32 k))
  (isa.spirv:spv-op *present-spv* OpBitcast *sx-i32* :new
                    (isa.spirv:spv-op *present-spv* OpCompositeExtract *sx-u32* :new
                                      (isa.spirv:spv-op *present-spv* OpLoad *sx-v3u* :new *sx-gid*) k)))

;;; ---- the module: its head, its branches, its end ---------------------------------------------

(defun sxb-begin ()
  "a compute shader's module: types, the three bindings (binding 3, the upload chunk, at its first use),
   the entry, its first block -> the function's id (for SXB-END)"
  (let ((m *present-spv*))
    (present-spv-clear m)
    (sxb-reset)
    (isa.spirv:spv-op m OpCapability 'Shader)
    (isa.spirv:spv-op m OpCapability 'StorageImageExtendedFormats)
    (isa.spirv:spv-op m OpMemoryModel 'Logical 'GLSL450)
    (let ((main (isa.spirv::spv-id m)))
      (setq *sx-void* (isa.spirv:spv-op m OpTypeVoid :new)
            *sx-i32* (isa.spirv:spv-op m OpTypeInt :new 32 1)
            *sx-u32* (isa.spirv:spv-op m OpTypeInt :new 32 0)
            *sx-bool* (isa.spirv:spv-op m OpTypeBool :new)
            *sx-f32* (isa.spirv:spv-op m OpTypeFloat :new 32))
      (setq *sx-v2i* (isa.spirv:spv-op m OpTypeVector :new *sx-i32* 2)
            *sx-v3u* (isa.spirv:spv-op m OpTypeVector :new *sx-u32* 3)
            *sx-v4u* (isa.spirv:spv-op m OpTypeVector :new *sx-u32* 4)
            *sx-v4f* (isa.spirv:spv-op m OpTypeVector :new *sx-f32* 4))
      (let* ((fn (isa.spirv:spv-op m OpTypeFunction :new *sx-void*))
             (rt (isa.spirv:spv-op m OpTypeRuntimeArray :new *sx-i32*))
             (st (isa.spirv:spv-op m OpTypeStruct :new rt))
             (pst (isa.spirv:spv-op m OpTypePointer :new 'Uniform st))
             (pgid (isa.spirv:spv-op m OpTypePointer :new 'Input *sx-v3u*)))
        (setq *sx-p-param* (isa.spirv:spv-op m OpTypePointer :new 'Uniform *sx-i32*)
              *sx-mem-type* (if (= *sx-mem-bits* 32)
                                (isa.spirv:spv-op m OpTypeImage :new *sx-u32* (isa.spirv::spv-enum Dim "2D") 0 0 0 2 'R32ui)
                                (isa.spirv:spv-op m OpTypeImage :new *sx-u32* (isa.spirv::spv-enum Dim "2D") 0 0 0 2 'R16ui))
              *sx-out-type* (isa.spirv:spv-op m OpTypeImage :new *sx-f32* (isa.spirv::spv-enum Dim "2D") 0 0 0 2 'Rgba8))
        (let ((pmem (isa.spirv:spv-op m OpTypePointer :new 'UniformConstant *sx-mem-type*))
              (pout (isa.spirv:spv-op m OpTypePointer :new 'UniformConstant *sx-out-type*)))
          (setq *sx-params* (isa.spirv:spv-op-in m :types OpVariable pst :new 'Uniform)
                *sx-mem* (isa.spirv:spv-op-in m :types OpVariable pmem :new 'UniformConstant)
                *sx-out* (isa.spirv:spv-op-in m :types OpVariable pout :new 'UniformConstant)
                *sx-gid* (isa.spirv:spv-op-in m :types OpVariable pgid :new 'Input)))
        (isa.spirv:spv-op m OpDecorate rt 'ArrayStride 4)
        (isa.spirv:spv-op m OpMemberDecorate st 0 'Offset 0)
        (isa.spirv:spv-op m OpDecorate st 'BufferBlock)
        (isa.spirv:spv-op m OpDecorate *sx-mem* 'DescriptorSet 0)
        (isa.spirv:spv-op m OpDecorate *sx-mem* 'Binding 0)
        (isa.spirv:spv-op m OpDecorate *sx-params* 'DescriptorSet 0)
        (isa.spirv:spv-op m OpDecorate *sx-params* 'Binding 1)
        (isa.spirv:spv-op m OpDecorate *sx-out* 'DescriptorSet 0)
        (isa.spirv:spv-op m OpDecorate *sx-out* 'Binding 2)
        (isa.spirv:spv-op m OpDecorate *sx-gid* 'BuiltIn 'GlobalInvocationId)
        (isa.spirv:spv-op m OpEntryPoint 'GLCompute main "main" *sx-gid*)
        (isa.spirv:spv-op m OpExecutionMode main 'LocalSize 8 8 1)
        (isa.spirv:spv-op m OpFunction *sx-void* main 'None fn)
        (isa.spirv:spv-op m OpLabel :new)
        (setq *sx-mem-image* (isa.spirv:spv-op m OpLoad *sx-mem-type* :new *sx-mem*)))
      main)))

(defun sxb-when-begin (cond)
  "the instructions that follow run only where COND (a bool id) holds, until SXB-WHEN-END -> its merge label"
  (declare (type u32 cond))
  (let* ((m *present-spv*) (then (isa.spirv::spv-id m)) (merge (isa.spirv::spv-id m)))
    (isa.spirv:spv-op m OpSelectionMerge merge 'None)
    (isa.spirv:spv-op m OpBranchConditional cond then merge)
    (isa.spirv:spv-op m OpLabel then)
    merge))

(defun sxb-when-end (merge)
  (declare (type u32 merge))
  (isa.spirv:spv-op *present-spv* OpBranch merge)
  (isa.spirv:spv-op *present-spv* OpLabel merge)
  nil)

(defun sxb-end ()
  "the end of the shader's function"
  (isa.spirv:spv-op *present-spv* OpReturn)
  (isa.spirv:spv-op *present-spv* OpFunctionEnd)
  nil)

;;; ---- arrays, function and private pointers, loads and stores --------------------------------

(declaim (type (simple-array (unsigned-byte 32) (64)) *sx-if-else* *sx-if-merge* *sx-if-term*
               *sx-loop-hdr* *sx-loop-cond* *sx-loop-body* *sx-loop-cont* *sx-loop-merge*
               *sx-codec-fn-ids* *sx-codec-var-ids* *sx-arr-tys* *sx-arr-ptrs* *sx-arr-lens* *sx-arr-kinds*
               *sx-fty-ret* *sx-fty-n* *sx-fty-id*)
         (type (simple-array (unsigned-byte 32) (256)) *sx-ccomp-tmp*)
         (type (simple-array (unsigned-byte 32) (512)) *sx-fty-params*))
(defvar *sx-if-else* (make-array 64 :element-type '(unsigned-byte 32) :initial-element 0))
(defvar *sx-if-merge* (make-array 64 :element-type '(unsigned-byte 32) :initial-element 0))
(defvar *sx-if-term* (make-array 64 :element-type '(unsigned-byte 32) :initial-element 0))
(defvar *sx-loop-hdr* (make-array 64 :element-type '(unsigned-byte 32) :initial-element 0))
(defvar *sx-loop-cond* (make-array 64 :element-type '(unsigned-byte 32) :initial-element 0))
(defvar *sx-loop-body* (make-array 64 :element-type '(unsigned-byte 32) :initial-element 0))
(defvar *sx-loop-cont* (make-array 64 :element-type '(unsigned-byte 32) :initial-element 0))
(defvar *sx-loop-merge* (make-array 64 :element-type '(unsigned-byte 32) :initial-element 0))
(defvar *sx-codec-fn-ids* (make-array 64 :element-type '(unsigned-byte 32) :initial-element 0))
(defvar *sx-codec-var-ids* (make-array 64 :element-type '(unsigned-byte 32) :initial-element 0))
(defvar *sx-arr-tys* (make-array 64 :element-type '(unsigned-byte 32) :initial-element 0))
(defvar *sx-arr-ptrs* (make-array 64 :element-type '(unsigned-byte 32) :initial-element 0))
(defvar *sx-arr-lens* (make-array 64 :element-type '(unsigned-byte 32) :initial-element 0))
(defvar *sx-arr-kinds* (make-array 64 :element-type '(unsigned-byte 32) :initial-element 0))
(defvar *sx-fty-ret* (make-array 64 :element-type '(unsigned-byte 32) :initial-element 0))
(defvar *sx-fty-n* (make-array 64 :element-type '(unsigned-byte 32) :initial-element 0))
(defvar *sx-fty-id* (make-array 64 :element-type '(unsigned-byte 32) :initial-element 0))
(defvar *sx-fty-params* (make-array 512 :element-type '(unsigned-byte 32) :initial-element 0))
(defvar *sx-ccomp-tmp* (make-array 256 :element-type '(unsigned-byte 32) :initial-element 0))
(declaim (type u32 *sx-fty-cnt*))
(defparameter *sx-fty-cnt* 0)

(defun sxb-reset ()
  "clear module-scoped constant, width, type, control-flow, and codec-function tables"
  (dotimes (i +sx-kinds+) (setf (aref *sx-kinds* i) 0))
  (dotimes (i +sx-consts+)
    (setf (aref *sx-cid* i) 0 (aref *sx-ucid* i) 0))
  (dotimes (i 64)
    (setf (aref *sx-codec-fn-ids* i) 0 (aref *sx-codec-var-ids* i) 0))
  (setq *sx-i64* 0 *sx-u64* 0 *sx-up* 0 *sx-p-texel* 0 *sx-f32* 0 *sx-f64* 0 *sx-glsl* 0
        *sx-main-fn-ty* 0 *sx-p-fn-i32* 0 *sx-p-fn-u32* 0 *sx-p-fn-bool* 0
        *sx-p-priv-i32* 0 *sx-p-priv-u32* 0 *sx-terminated* 0 *sx-if-top* 0 *sx-loop-top* 0
        *sx-arr-n* 0 *sx-fty-cnt* 0)
  nil)

(defun sx-fn-type-find (rty n)
  "cached OpTypeFunction id for RTY and N params in *SX-FTY-TMP* -> id, or 0 if not yet emitted"
  (declare (type u32 rty n))
  (dotimes (i *sx-fty-cnt*)
    (when (and (= (aref *sx-fty-ret* i) rty) (= (aref *sx-fty-n* i) n))
      (let ((ok 1))
        (declare (type u32 ok))
        (dotimes (k n)
          (unless (= (aref *sx-fty-params* (+ (* i 8) k)) (aref *sx-ccomp-tmp* k))
            (setq ok 0)))
        (when (= ok 1)
          (return-from sx-fn-type-find (aref *sx-fty-id* i))))))
  (let* ((m *present-spv*)
         (tid (isa.spirv::spv-id m))
         (at (isa.spirv:spv-open m :types OpTypeFunction)))
    (declare (type u32 tid at))
    (isa.spirv::spv-put m :types tid)
    (isa.spirv::spv-put m :types rty)
    (dotimes (k n) (isa.spirv::spv-put m :types (aref *sx-ccomp-tmp* k)))
    (isa.spirv:spv-close m :types at)
    (let ((i *sx-fty-cnt*))
      (declare (type u32 i))
      (setf (aref *sx-fty-ret* i) rty (aref *sx-fty-n* i) n (aref *sx-fty-id* i) tid
            *sx-fty-cnt* (+ i 1))
      (dotimes (k n) (setf (aref *sx-fty-params* (+ (* i 8) k)) (aref *sx-ccomp-tmp* k))))
    tid))

(defun sxb-fn-ptr (kind)
  (declare (type u8 kind))
  (cond ((= kind 5)
         (when (= *sx-p-fn-u32* 0)
           (setq *sx-p-fn-u32* (isa.spirv:spv-op *present-spv* OpTypePointer :new 'Function *sx-u32*)))
         *sx-p-fn-u32*)
        ((= kind 2)
         (when (= *sx-p-fn-bool* 0)
           (setq *sx-p-fn-bool* (isa.spirv:spv-op *present-spv* OpTypePointer :new 'Function *sx-bool*)))
         *sx-p-fn-bool*)
        (t
         (when (= *sx-p-fn-i32* 0)
           (setq *sx-p-fn-i32* (isa.spirv:spv-op *present-spv* OpTypePointer :new 'Function *sx-i32*)))
         *sx-p-fn-i32*)))

(defun sxb-priv-ptr (kind)
  (declare (type u8 kind))
  (cond ((= kind 5)
         (when (= *sx-p-priv-u32* 0)
           (setq *sx-p-priv-u32* (isa.spirv:spv-op *present-spv* OpTypePointer :new 'Private *sx-u32*)))
         *sx-p-priv-u32*)
        (t
         (when (= *sx-p-priv-i32* 0)
           (setq *sx-p-priv-i32* (isa.spirv:spv-op *present-spv* OpTypePointer :new 'Private *sx-i32*)))
         *sx-p-priv-i32*)))

(defun sx-arr-ensure (kind len)
  "index in *SX-ARR-* for Private array type (KIND, LEN)"
  (declare (type u8 kind) (type u32 len))
  (dotimes (i *sx-arr-n*)
    (when (and (= (aref *sx-arr-kinds* i) kind) (= (aref *sx-arr-lens* i) len))
      (return-from sx-arr-ensure i)))
  (let* ((i *sx-arr-n*)
         (m *present-spv*)
         (arr-ty (isa.spirv:spv-op m OpTypeArray :new (sxb-type kind) (sxb-uconst len)))
         (ptr-ty (isa.spirv:spv-op m OpTypePointer :new 'Private arr-ty)))
    (declare (type u32 i arr-ty ptr-ty))
    (setf (aref *sx-arr-kinds* i) kind (aref *sx-arr-lens* i) len
          (aref *sx-arr-tys* i) arr-ty (aref *sx-arr-ptrs* i) ptr-ty
          *sx-arr-n* (+ i 1))
    i))

(defun sxb-arr-type (kind len)
  (declare (type u8 kind) (type u32 len))
  (aref *sx-arr-tys* (sx-arr-ensure kind len)))

(defun sxb-arr-ptr (kind len)
  (declare (type u8 kind) (type u32 len))
  (aref *sx-arr-ptrs* (sx-arr-ensure kind len)))

(defun sxb-alloca (kind)
  (declare (type u8 kind))
  (isa.spirv:spv-op-in *present-spv* :code OpVariable (sxb-fn-ptr kind) :new 'Function))

(defun sxb-private (kind)
  "a variable of width KIND (0 i32, 5 u32) at the module's scope, Private (one an invocation), so a value
   stored in a branch is read after its merge -> its id"
  (declare (type u8 kind))
  (isa.spirv:spv-op-in *present-spv* :types OpVariable (sxb-priv-ptr kind) :new 'Private))

(defun sxb-load (kind ptr)
  (declare (type u8 kind) (type u32 ptr))
  (sx-note (isa.spirv:spv-op *present-spv* OpLoad (sxb-type kind) :new ptr) kind))

(defun sxb-store (ptr kind val)
  (declare (type u32 ptr val) (type u8 kind))
  (isa.spirv:spv-op *present-spv* OpStore ptr (sxb-cast kind val))
  0)

(defun sxb-priv-zero (kind len)
  (declare (type u8 kind) (type u32 len))
  (let* ((m *present-spv*)
         (arr-ty (sxb-arr-type kind len))
         (ptr-ty (sxb-arr-ptr kind len))
         (null-id (isa.spirv:spv-op m OpConstantNull arr-ty :new)))
    (declare (type u32 arr-ty ptr-ty null-id))
    (isa.spirv:spv-op-in m :types OpVariable ptr-ty :new 'Private null-id)))

(defun sxb-aref (arr-var kind idx)
  (declare (type u32 arr-var idx) (type u8 kind))
  (let* ((m *present-spv*)
         (ptr (isa.spirv:spv-op m OpAccessChain (sxb-priv-ptr kind) :new arr-var (sxb-cast 5 idx))))
    (declare (type u32 ptr))
    (sx-note (isa.spirv:spv-op m OpLoad (sxb-type kind) :new ptr) kind)))

(defun sxb-aset (arr-var kind idx val)
  (declare (type u32 arr-var idx val) (type u8 kind))
  (let* ((m *present-spv*)
         (ptr (isa.spirv:spv-op m OpAccessChain (sxb-priv-ptr kind) :new arr-var (sxb-cast 5 idx))))
    (declare (type u32 ptr))
    (isa.spirv:spv-op m OpStore ptr (sxb-cast kind val))
    val))

;;; ---- structured control flow -----------------------------------------------------------------

(defun sxb-ctl-if (cond)
  (declare (type u32 cond))
  (let* ((m *present-spv*)
         (i *sx-if-top*)
         (then (isa.spirv::spv-id m))
         (else (isa.spirv::spv-id m))
         (merge (isa.spirv::spv-id m)))
    (declare (type u32 i then else merge))
    (setf (aref *sx-if-else* i) else (aref *sx-if-merge* i) merge (aref *sx-if-term* i) 0
          *sx-if-top* (+ i 1))
    (isa.spirv:spv-op m OpSelectionMerge merge 'None)
    (isa.spirv:spv-op m OpBranchConditional cond then else)
    (isa.spirv:spv-op m OpLabel then)
    (setq *sx-terminated* 0)))

(defun sxb-ctl-else ()
  (let* ((m *present-spv*)
         (i (- *sx-if-top* 1))
         (else (aref *sx-if-else* i))
         (merge (aref *sx-if-merge* i)))
    (declare (type u32 i else merge))
    (setf (aref *sx-if-term* i) *sx-terminated*)
    (when (= *sx-terminated* 0) (isa.spirv:spv-op m OpBranch merge))
    (isa.spirv:spv-op m OpLabel else)
    (setq *sx-terminated* 0)))

(defun sxb-ctl-end ()
  (let* ((m *present-spv*)
         (i (- *sx-if-top* 1))
         (merge (aref *sx-if-merge* i))
         (then-term (aref *sx-if-term* i))
         (else-term *sx-terminated*))
    (declare (type u32 i merge then-term else-term))
    (setq *sx-if-top* i)
    (when (= else-term 0) (isa.spirv:spv-op m OpBranch merge))
    (isa.spirv:spv-op m OpLabel merge)
    (cond ((and (= then-term 1) (= else-term 1))
           (isa.spirv:spv-op m OpUnreachable)
           (setq *sx-terminated* 1))
          (t (setq *sx-terminated* 0)))))

(defun sxb-loop-enter ()
  (let* ((m *present-spv*)
         (i *sx-loop-top*)
         (hdr (isa.spirv::spv-id m))
         (cond (isa.spirv::spv-id m))
         (body (isa.spirv::spv-id m))
         (cont (isa.spirv::spv-id m))
         (merge (isa.spirv::spv-id m)))
    (declare (type u32 i hdr cond body cont merge))
    (setf (aref *sx-loop-hdr* i) hdr (aref *sx-loop-cond* i) cond (aref *sx-loop-body* i) body
          (aref *sx-loop-cont* i) cont (aref *sx-loop-merge* i) merge *sx-loop-top* (+ i 1))
    (when (= *sx-terminated* 0) (isa.spirv:spv-op m OpBranch hdr))
    (isa.spirv:spv-op m OpLabel hdr)
    (isa.spirv:spv-op m OpLoopMerge merge cont 'None)
    (isa.spirv:spv-op m OpBranch cond)
    (isa.spirv:spv-op m OpLabel cond)
    (setq *sx-terminated* 0)))

(defun sxb-loop-cond (test)
  (declare (type u32 test))
  (let* ((m *present-spv*)
         (i (- *sx-loop-top* 1))
         (body (aref *sx-loop-body* i))
         (merge (aref *sx-loop-merge* i)))
    (declare (type u32 i body merge))
    (when (= *sx-terminated* 0) (isa.spirv:spv-op m OpBranchConditional test body merge))
    (isa.spirv:spv-op m OpLabel body)
    (setq *sx-terminated* 0)))

(defun sxb-loop-cont ()
  (let* ((m *present-spv*)
         (i (- *sx-loop-top* 1))
         (cont (aref *sx-loop-cont* i)))
    (declare (type u32 i cont))
    (when (= *sx-terminated* 0) (isa.spirv:spv-op m OpBranch cont))
    (isa.spirv:spv-op m OpLabel cont)
    (setq *sx-terminated* 0)))

(defun sxb-loop-exit ()
  (let* ((m *present-spv*)
         (i (- *sx-loop-top* 1))
         (hdr (aref *sx-loop-hdr* i))
         (merge (aref *sx-loop-merge* i)))
    (declare (type u32 i hdr merge))
    (setq *sx-loop-top* i)
    (when (= *sx-terminated* 0) (isa.spirv:spv-op m OpBranch hdr))
    (isa.spirv:spv-op m OpLabel merge)
    (setq *sx-terminated* 0)))

(defun sxb-loop-break ()
  (let ((i (- *sx-loop-top* 1)))
    (declare (type u32 i))
    (when (= *sx-terminated* 0)
      (isa.spirv:spv-op *present-spv* OpBranch (aref *sx-loop-merge* i))
      (setq *sx-terminated* 1)))
  0)

(defun sxb-ret-val (kind val)
  (declare (type u8 kind) (type u32 val))
  (when (= *sx-terminated* 0)
    (isa.spirv:spv-op *present-spv* OpReturnValue (sxb-cast kind val))
    (setq *sx-terminated* 1))
  0)

(defun sxb-ret-void ()
  (when (= *sx-terminated* 0)
    (isa.spirv:spv-op *present-spv* OpReturn)
    (setq *sx-terminated* 1))
  0)

;;; ---- unsigned and bit operations -------------------------------------------------------------

(defun sxb-udiv (a b)
  (declare (type u32 a b))
  (sx-note (isa.spirv:spv-op *present-spv* OpUDiv *sx-u32* :new (sxb-cast 5 a) (sxb-cast 5 b)) 5))

(defun sxb-umod (a b)
  (declare (type u32 a b))
  (sx-note (isa.spirv:spv-op *present-spv* OpUMod *sx-u32* :new (sxb-cast 5 a) (sxb-cast 5 b)) 5))

(defun sxb-bitcount (a)
  (declare (type u32 a))
  (sx-note (isa.spirv:spv-op *present-spv* OpBitCount *sx-u32* :new (sxb-cast 5 a)) 5))

(defun sxb-ctz (w a)
  (declare (type u32 w a))
  (let* ((m *present-spv*) (ua (sxb-cast 5 a))
         (v (isa.spirv:spv-op m OpExtInst *sx-u32* :new (sxb-glsl) (isa.spirv::glsl-inst FindILsb) ua))
         (z (isa.spirv:spv-op m OpIEqual *sx-bool* :new ua (sxb-uconst 0))))
    (declare (type u32 ua v z))
    (sx-note (isa.spirv:spv-op m OpSelect *sx-u32* :new z (sxb-uconst w) v) 5)))

(defun sxb-intlen (a)
  (declare (type u32 a))
  (let* ((m *present-spv*) (ua (sxb-cast 5 a))
         (msb (isa.spirv:spv-op m OpExtInst *sx-u32* :new (sxb-glsl) (isa.spirv::glsl-inst FindUMsb) ua))
         (v (isa.spirv:spv-op m OpIAdd *sx-u32* :new msb (sxb-uconst 1)))
         (z (isa.spirv:spv-op m OpIEqual *sx-bool* :new ua (sxb-uconst 0))))
    (declare (type u32 ua msb v z))
    (sx-note (isa.spirv:spv-op m OpSelect *sx-u32* :new z (sxb-uconst 0) v) 5)))

(defun sxb-sext (w a)
  (declare (type u32 w a))
  (let* ((m *present-spv*) (sh (sxb-uconst (- 32 w)))
         (sl (isa.spirv:spv-op m OpShiftLeftLogical *sx-i32* :new (sxb-cast 0 a) sh)))
    (declare (type u32 sh sl))
    (sx-note (isa.spirv:spv-op m OpShiftRightArithmetic *sx-i32* :new sl sh) 0)))

(defun sxb-ash-var (val kind shift)
  "shift VAL (of KIND 0 s32 or 5 u32) by signed 32-bit SHIFT (left if >= 0, right if < 0)"
  (declare (type u32 val shift) (type u8 kind))
  (let* ((m *present-spv*)
         (ty (sxb-type kind))
         (v (sxb-cast kind val))
         (s (sxb-cast 0 shift))
         (neg (isa.spirv:spv-op m OpSLessThan *sx-bool* :new s (sxb-const 0 0)))
         (bneg (isa.spirv::spv-id m))
         (bpos (isa.spirv::spv-id m))
         (merge (isa.spirv::spv-id m)))
    (declare (type u32 ty v s neg bneg bpos merge))
    (isa.spirv:spv-op m OpSelectionMerge merge 'None)
    (isa.spirv:spv-op m OpBranchConditional neg bneg bpos)
    (isa.spirv:spv-op m OpLabel bneg)
    (let* ((ns (isa.spirv:spv-op m OpSNegate *sx-i32* :new s))
           (rneg (if (= kind 0)
                     (isa.spirv:spv-op m OpShiftRightArithmetic ty :new v ns)
                     (isa.spirv:spv-op m OpShiftRightLogical ty :new v ns))))
      (declare (type u32 ns rneg))
      (isa.spirv:spv-op m OpBranch merge)
      (isa.spirv:spv-op m OpLabel bpos)
      (let ((rpos (isa.spirv:spv-op m OpShiftLeftLogical ty :new v s)))
        (declare (type u32 rpos))
        (isa.spirv:spv-op m OpBranch merge)
        (isa.spirv:spv-op m OpLabel merge)
        (sx-note (isa.spirv:spv-op m OpPhi ty :new rneg bneg rpos bpos) kind)))))

(defun sxb-unorm-to-f32 (u)
  "convert 16-bit UNORM integer U to IEEE 754 binary32 bits (u32)"
  (declare (type u32 u))
  (let* ((m *present-spv*) (f32t (sx-f32-type))
         (fu (isa.spirv:spv-op m OpConvertUToF f32t :new (sxb-cast 5 u)))
         (scale (isa.spirv:spv-op m OpConstant f32t :new (f32-bits 65535.0)))
         (fv (isa.spirv:spv-op m OpFDiv f32t :new fu scale)))
    (declare (type u32 f32t fu scale fv))
    (sx-note (isa.spirv:spv-op m OpBitcast *sx-u32* :new fv) 5)))

(defun sxb-snorm-to-f32 (u)
  "convert 16-bit two's complement SNORM integer U to clamped [-1.0, 1.0] binary32 bits (u32)"
  (declare (type u32 u))
  (let* ((m *present-spv*) (f32t (sx-f32-type))
         (fs (isa.spirv:spv-op m OpConvertSToF f32t :new (sxb-sext 16 u)))
         (scale (isa.spirv:spv-op m OpConstant f32t :new (f32-bits 32767.0)))
         (neg1 (isa.spirv:spv-op m OpConstant f32t :new (f32-bits -1.0)))
         (dv (isa.spirv:spv-op m OpFDiv f32t :new fs scale))
         (clamped (isa.spirv:spv-op m OpExtInst f32t :new (sxb-glsl) (isa.spirv::glsl-inst FMax) dv neg1)))
    (declare (type u32 f32t fs scale neg1 dv clamped))
    (sx-note (isa.spirv:spv-op m OpBitcast *sx-u32* :new clamped) 5)))

;;; ---- the codecs' lowering into SX -----------------------------------------------------------

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun sx-cd-lower (form kenv mutated allocas fn-ret-kind target-k val-needed
                      table-idx table-kinds fn-emitters fn-sigs fn-ret-kinds consts)
    "lower normalized AST FORM into static Lisp emitting SPIR-V calls"
    (labels ((emit (f tk vn kenv)
               (cond
                 ((integerp f)
                  (cond ((not vn) 0)
                        ((and tk (= tk 0)) `(sx-const ,f))
                        ((< f 0) `(sx-const ,f))
                        (t `(sx-uconst ,f))))
                 ((eq f t) (if vn `(isa.spirv:spv-op *present-spv* OpConstantTrue *sx-bool* :new) 0))
                 ((null f)
                  (cond ((not vn) 0)
                        ((eql tk 2) `(isa.spirv:spv-op *present-spv* OpConstantFalse *sx-bool* :new))
                        ((eql tk 0) `(sx-const 0))
                        (t `(sx-uconst 0))))
                 ((symbolp f)
                  (cond
                    ((assoc f consts) (if vn `(sx-uconst ,(second (assoc f consts))) 0))
                    ((assoc f table-idx) `(,(cdr (assoc f table-idx))))
                    ((assoc f kenv)
                     (let ((k (cdr (assoc f kenv))))
                       (if (member f mutated)
                           (if vn `(sx-load ,k ,f) 0)
                           (if (and vn tk (not (consp tk)) (not (equal k tk)))
                               `(sx-cast ,tk ,f)
                               (if vn f 0)))))
                    (t f)))
                 ((not (consp f)) 0)
                 (t
                  (let ((h (car f)) (a (cdr f)))
                    (case h
                      ((the)
                       (let ((k (sx-cd-kind-of-type (first a))))
                         (let ((v (emit (second a) k vn kenv)))
                           (if vn `(sx-cast ,k ,v) v))))
                      ((wrap)
                       (let ((n (first a)) (v (emit (second a) 5 vn kenv)))
                         (if (or (not vn) (>= n 32))
                             v
                             `(sx-note (isa.spirv:spv-op *present-spv* OpBitwiseAnd *sx-u32* :new
                                                         (sx-cast 5 ,v) (sx-uconst ,(- (ash 1 n) 1)))
                                       5))))
                      ((ldb)
                       (let* ((bs (first a)) (w (second bs)) (pos (third bs))
                              (vx (emit (second a) 5 vn kenv)))
                         (if (not vn)
                             0
                             (let* ((sh (cond ((integerp pos)
                                               (if (= pos 0)
                                                   `(sx-cast 5 ,vx)
                                                   `(sx-note (isa.spirv:spv-op *present-spv* OpShiftRightLogical
                                                                               *sx-u32* :new (sx-cast 5 ,vx)
                                                                               (sx-uconst ,pos))
                                                             5)))
                                              (t `(sx-note (isa.spirv:spv-op *present-spv* OpShiftRightLogical
                                                                             *sx-u32* :new (sx-cast 5 ,vx)
                                                                             (sx-cast 5 ,(emit pos 5 t kenv)))
                                                           5)))))
                               (if (< w 32)
                                   `(sx-note (isa.spirv:spv-op *present-spv* OpBitwiseAnd *sx-u32* :new
                                                               ,sh (sx-uconst ,(- (ash 1 w) 1)))
                                             5)
                                   sh)))))
                      ((sext) `(sx-sext ,(first a) ,(emit (second a) 0 t kenv)))
                      ((popcnt)
                       (let ((n (first a)) (vx (emit (second a) 5 t kenv)))
                         (let ((masked (if (< n 32)
                                           `(isa.spirv:spv-op *present-spv* OpBitwiseAnd *sx-u32* :new
                                                              (sx-cast 5 ,vx) (sx-uconst ,(- (ash 1 n) 1)))
                                           vx)))
                           `(sx-bitcount ,masked))))
                      ((ctz) `(sx-ctz ,(first a) ,(emit (second a) 5 t kenv)))
                      ((integer-length) `(sx-intlen ,(emit (first a) 5 t kenv)))
                      ((aref)
                       (let* ((arr-k (sx-cd-infer (first a) kenv table-kinds fn-ret-kinds consts))
                              (ek (second arr-k))
                              (arr-id (emit (first a) arr-k t kenv))
                              (idx-id (emit (second a) 5 t kenv)))
                         `(sx-aref ,arr-id ,ek ,idx-id)))
                      ((aset)
                       (let* ((arr-k (sx-cd-infer (first a) kenv table-kinds fn-ret-kinds consts))
                              (ek (second arr-k))
                              (arr-id (emit (first a) arr-k t kenv))
                              (idx-id (emit (second a) 5 t kenv))
                              (val-id (emit (third a) ek t kenv)))
                         `(sx-aset ,arr-id ,ek ,idx-id ,val-id)))
                      ((setq)
                       (let* ((sym (first a)) (k (cdr (assoc sym kenv)))
                              (val-id (emit (second a) k t kenv)))
                         (if vn
                             `(progn (sx-store ,sym ,k ,val-id) (sx-load ,k ,sym))
                             `(sx-store ,sym ,k ,val-id))))
                      ((let)
                       (let ((nkenv kenv) (binds nil) (stores nil))
                         (dolist (b (first a))
                           (let* ((sym (first b)) (init (second b)) (dk (third b))
                                  (k (if (eq dk :infer) (sx-cd-infer init kenv table-kinds fn-ret-kinds consts) dk))
                                  (rk (if (member k '(0 2 5)) k 5)))
                             (push (cons sym rk) nkenv)
                             (if (member sym mutated)
                                 (progn
                                   (push (cons sym rk) (car allocas))
                                   (push `(sx-store ,sym ,rk ,(emit init rk t kenv)) stores))
                                 (push `(,sym ,(emit init rk t kenv)) binds))))
                         (let ((body-code (emit (second a) tk vn nkenv)))
                           `(let* ,(nreverse binds)
                              ,@(nreverse stores)
                              ,body-code))))
                      ((progn)
                       (let ((steps (loop for sub on a
                                          for last-p = (null (cdr sub))
                                          for code = (emit (car sub) (if last-p tk nil) (and last-p vn) kenv)
                                          collect (cond ((eq sub a) code)
                                                        ((and last-p vn) `(if (= *sx-terminated* 0) ,code 0))
                                                        (t `(when (= *sx-terminated* 0) ,code))))))
                         `(progn ,@steps)))
                      ((return-from)
                       (if (eq fn-ret-kind :void)
                           `(progn ,(emit (second a) nil nil kenv) (sx-ret-void))
                           `(sx-ret-val ,fn-ret-kind ,(emit (second a) fn-ret-kind t kenv))))
                      ((return) `(sx-loop-break))
                      ((loop-while)
                       `(progn
                          (sx-loop-enter)
                          (sx-loop-cond ,(emit (first a) 2 t kenv))
                          ,(emit (second a) nil nil kenv)
                          (sx-loop-cont)
                          (sx-loop-exit)
                          0))
                      ((if)
                       (let* ((k-inf (sx-cd-infer f kenv table-kinds fn-ret-kinds consts))
                              (k-then (sx-cd-infer (second a) kenv table-kinds fn-ret-kinds consts))
                              (k-else (sx-cd-infer (third a) kenv table-kinds fn-ret-kinds consts))
                              (rk (cond ((member tk '(0 2 5)) tk)
                                        ((member k-inf '(0 2 5)) k-inf)
                                        (t 5)))
                              (need (and vn (not (eq k-inf :void)) (not (eq k-inf :term))))
                              (need-then (and need (not (eq k-then :term))))
                              (need-else (and need (not (eq k-else :term))))
                              (slot (when need
                                      (let ((g (gensym "IFV")))
                                        (push (cons g rk) (car allocas))
                                        g)))
                              (cond-code (emit (first a) 2 t kenv))
                              (then-code (emit (second a) (if need-then rk nil) need-then kenv))
                              (else-code (emit (third a) (if need-else rk nil) need-else kenv)))
                         (if need
                             `(progn
                                (sx-ctl-if ,cond-code)
                                ,(if need-then
                                     `(let ((tv ,then-code))
                                        (declare (type u32 tv))
                                        (when (= *sx-terminated* 0) (sx-store ,slot ,rk tv)))
                                     then-code)
                                (sx-ctl-else)
                                ,(if need-else
                                     `(let ((ev ,else-code))
                                        (declare (type u32 ev))
                                        (when (= *sx-terminated* 0) (sx-store ,slot ,rk ev)))
                                     else-code)
                                (sx-ctl-end)
                                (if (= *sx-terminated* 0) (sx-load ,rk ,slot) 0))
                             `(progn
                                (sx-ctl-if ,cond-code)
                                ,then-code
                                (sx-ctl-else)
                                ,else-code
                                (sx-ctl-end)
                                0))))
                      ((not) `(sx-note (isa.spirv:spv-op *present-spv* OpLogicalNot *sx-bool* :new
                                                         ,(emit (first a) 2 t kenv))
                                       2))
                      ((lognot)
                       (let ((k (or tk 5)))
                         `(sx-note (isa.spirv:spv-op *present-spv* OpNot (sx-type ,k) :new
                                                     (sx-cast ,k ,(emit (first a) k t kenv)))
                                   ,k)))
                      ((-)
                       (if (null (cdr a))
                           `(sx-note (isa.spirv:spv-op *present-spv* OpSNegate *sx-i32* :new
                                                       (sx-cast 0 ,(emit (first a) 0 t kenv)))
                                     0)
                           (let ((rk (if (or (eql tk 0) (eql (sx-cd-infer f kenv table-kinds fn-ret-kinds consts) 0)) 0 5)))
                             (reduce (lambda (acc x)
                                       `(sx-note (isa.spirv:spv-op *present-spv* OpISub (sx-type ,rk) :new
                                                                   (sx-cast ,rk ,acc) (sx-cast ,rk ,x))
                                                 ,rk))
                                     (mapcar (lambda (x) (emit x rk t kenv)) (cdr a))
                                     :initial-value (emit (first a) rk t kenv)))))
                      ((+ * logand logior logxor)
                       (let* ((op (ecase h (+ 'OpIAdd) (* 'OpIMul) (logand 'OpBitwiseAnd)
                                           (logior 'OpBitwiseOr) (logxor 'OpBitwiseXor)))
                              (rk (if (or (eql tk 0) (eql (sx-cd-infer f kenv table-kinds fn-ret-kinds consts) 0)) 0 5)))
                         (reduce (lambda (acc x)
                                   `(sx-note (isa.spirv:spv-op *present-spv* ,op (sx-type ,rk) :new
                                                               (sx-cast ,rk ,acc) (sx-cast ,rk ,x))
                                             ,rk))
                                 (mapcar (lambda (x) (emit x rk t kenv)) (cdr a))
                                 :initial-value (emit (first a) rk t kenv))))
                      ((ash)
                       (let* ((vk (let ((ik (sx-cd-infer (first a) kenv table-kinds fn-ret-kinds consts)))
                                    (if (eql ik 0) 0 5)))
                              (vx (emit (first a) vk t kenv))
                              (sh (second a)))
                         (if (integerp sh)
                             (cond ((= sh 0) vx)
                                   ((> sh 0) `(sx-note (isa.spirv:spv-op *present-spv* OpShiftLeftLogical
                                                                         (sx-type ,vk) :new (sx-cast ,vk ,vx)
                                                                         (sx-uconst ,sh))
                                                       ,vk))
                                   (t `(sx-note (isa.spirv:spv-op *present-spv*
                                                                  ,(if (= vk 0) 'OpShiftRightArithmetic 'OpShiftRightLogical)
                                                                  (sx-type ,vk) :new (sx-cast ,vk ,vx)
                                                                  (sx-uconst ,(- sh)))
                                                ,vk)))
                             `(sx-ash-var ,vx ,vk ,(emit sh 0 t kenv)))))
                      ((floor) `(sx-udiv ,(emit (first a) 5 t kenv) ,(emit (second a) 5 t kenv)))
                      ((mod) `(sx-umod ,(emit (first a) 5 t kenv) ,(emit (second a) 5 t kenv)))
                      ((min max)
                       (let* ((k0 (sx-cd-infer (first a) kenv table-kinds fn-ret-kinds consts))
                              (k1 (sx-cd-infer (second a) kenv table-kinds fn-ret-kinds consts))
                              (rk (if (or (eql k0 0) (eql k1 0) (eql tk 0)) 0 5))
                              (gi (if (eq h 'min) (if (= rk 0) 'SMin 'UMin) (if (= rk 0) 'SMax 'UMax))))
                         `(sx-glsl-i2 (isa.spirv::glsl-inst ,gi) ,rk
                                      ,(emit (first a) rk t kenv) ,(emit (second a) rk t kenv))))
                      ((< <= > >= = /=)
                       (let* ((k0 (sx-cd-infer (first a) kenv table-kinds fn-ret-kinds consts))
                              (k1 (sx-cd-infer (second a) kenv table-kinds fn-ret-kinds consts))
                              (ck (if (or (eql k0 0) (eql k1 0)) 0 5))
                              (op (ecase h
                                    (= 'OpIEqual) (/= 'OpINotEqual)
                                    (< (if (= ck 0) 'OpSLessThan 'OpULessThan))
                                    (<= (if (= ck 0) 'OpSLessThanEqual 'OpULessThanEqual))
                                    (> (if (= ck 0) 'OpSGreaterThan 'OpUGreaterThan))
                                    (>= (if (= ck 0) 'OpSGreaterThanEqual 'OpUGreaterThanEqual)))))
                         `(sx-note (isa.spirv:spv-op *present-spv* ,op *sx-bool* :new
                                                     (sx-cast ,ck ,(emit (first a) ck t kenv))
                                                     (sx-cast ,ck ,(emit (second a) ck t kenv)))
                                   2)))
                      ((eq)
                       (let ((k0 (sx-cd-infer (first a) kenv table-kinds fn-ret-kinds consts)))
                         (if (eql k0 2)
                             `(sx-note (isa.spirv:spv-op *present-spv* OpLogicalEqual *sx-bool* :new
                                                         ,(emit (first a) 2 t kenv) ,(emit (second a) 2 t kenv))
                                       2)
                             `(sx-note (isa.spirv:spv-op *present-spv* OpIEqual *sx-bool* :new
                                                         (sx-cast 5 ,(emit (first a) 5 t kenv))
                                                         (sx-cast 5 ,(emit (second a) 5 t kenv)))
                                       2))))
                      (t
                       (let ((sig (cdr (assoc h fn-sigs)))
                             (emitter (cdr (assoc h fn-emitters))))
                         (unless (and sig emitter) (error "sx-codec: unknown call ~S" h))
                         (let* ((rk (first sig)) (pks (second sig))
                                (arg-forms (mapcar (lambda (arg pk)
                                                     (let ((af (emit arg pk t kenv)))
                                                       (if (consp pk) af `(sx-cast ,pk ,af))))
                                                   a pks))
                                (arg-vars (mapcar (lambda (af) (declare (ignore af)) (gensym "A")) arg-forms)))
                           `(let ((fid (,emitter))
                                  ,@(mapcar #'list arg-vars arg-forms)
                                  (m *present-spv*)
                                  (rty ,(if (eq rk :void) '*sx-void* `(sx-type ,rk)))
                                  (res (isa.spirv::spv-id *present-spv*)))
                              (declare (type u32 fid rty res ,@arg-vars))
                              (let ((at (isa.spirv:spv-open m :code OpFunctionCall)))
                                (declare (type u32 at))
                                (isa.spirv::spv-put m :code rty)
                                (isa.spirv::spv-put m :code res)
                                (isa.spirv::spv-put m :code fid)
                                ,@(loop for av in arg-vars collect `(isa.spirv::spv-put m :code ,av))
                                (isa.spirv:spv-close m :code at))
                              ,(if (eq rk :void) 0 `(sx-note res ,rk))))))))))))
      (emit form target-k val-needed kenv)))

  (defvar *sx-codec-registry* nil "(consts table-idx fn-emitters fn-sigs) set by DEFINE-SX-CODECS"))

(defmacro define-sx-codecs ()
  "compile all *CODEC-CONSTS*, *CODEC-TABLES*, and *CODEC-FNS* into static SX SPIR-V emitters"
  (let* ((consts *codec-consts*)
         (tables (reverse *codec-tables*))
         (fns (reverse *codec-fns*))
         (table-syms (mapcar #'first tables))
         (fn-syms (mapcar #'first fns))
         (table-kinds nil)
         (table-idx nil)
         (fn-emitters nil)
         (fn-sigs nil)
         (fn-ret-kinds nil)
         (table-defs nil)
         (fn-defs nil))
    ;; Assign table indices and element kinds (u8 arrays stored as u32 to avoid Int8 capability)
    (loop for tbl in tables for idx from 0
          for name = (first tbl) for et = (second tbl) for len = (third tbl) for init = (fourth tbl)
          for ek = (sx-cd-kind-of-type et)
          for ename = (intern (format nil "SX-CODEC-TBL-~A" (symbol-name name)) :present)
          do (push (cons name (list ek len)) table-kinds)
             (push (cons name ename) table-idx)
             (push `(defun ,ename ()
                      (unless (= (aref *sx-codec-var-ids* ,idx) 0)
                        (return-from ,ename (aref *sx-codec-var-ids* ,idx)))
                      (let ((vid ,(if (integerp init)
                                      `(sx-priv-zero ,ek ,len)
                                      `(let* ((m *present-spv*)
                                              (arr-ty (sx-arr-type ,ek ,len))
                                              (ptr-ty (sx-arr-ptr ,ek ,len))
                                              (cid (isa.spirv::spv-id m)))
                                         (declare (type u32 arr-ty ptr-ty cid))
                                         ,@(loop for v in init for k from 0
                                                 collect `(setf (aref *sx-ccomp-tmp* ,k)
                                                                ,(if (= ek 5) `(sx-uconst ,v) `(sx-const ,v))))
                                         (let ((at (isa.spirv:spv-open m :types OpConstantComposite)))
                                           (declare (type u32 at))
                                           (isa.spirv::spv-put m :types arr-ty)
                                           (isa.spirv::spv-put m :types cid)
                                           (dotimes (k ,(length init))
                                             (isa.spirv::spv-put m :types (aref *sx-ccomp-tmp* k)))
                                           (isa.spirv:spv-close m :types at))
                                         (isa.spirv:spv-op-in m :types OpVariable ptr-ty :new 'Private cid)))))
                        (declare (type u32 vid))
                        (setf (aref *sx-codec-var-ids* ,idx) vid)
                        vid))
                   table-defs))
    ;; Compute parameter kinds and return kinds in definition order
    (dolist (fn fns)
      (let* ((name (first fn)) (params (second fn)) (decls (third fn)) (body (fourth fn))
             (pdecl (sx-cd-parse-decls decls))
             (pks (mapcar (lambda (p) (or (cdr (assoc p pdecl)) 5)) params))
             (kenv (mapcar #'cons params pks))
             (norm (sx-cd-alpha (sx-cd-seq body) nil consts))
             (rk (let ((k (sx-cd-infer norm kenv table-kinds fn-ret-kinds consts)))
                   (cond ((or (eq k :void) (eq k :term)) :void)
                         ((eql k 0) 0)
                         ((eql k 2) 2)
                         (t 5))))
             (ename (intern (format nil "SX-CODEC-FN-~A" (symbol-name name)) :present)))
        (push (cons name rk) fn-ret-kinds)
        (push (cons name ename) fn-emitters)
        (push (cons name (list rk pks)) fn-sigs)))
    (setq *sx-codec-registry* (list table-idx fn-emitters fn-sigs))
    ;; Emit each codec function as a standalone SPIR-V OpFunction builder
    (loop for fn in fns for fidx from 0
          for name = (first fn) for params = (second fn) for decls = (third fn) for body = (fourth fn)
          for sig = (cdr (assoc name fn-sigs))
          for rk = (first sig) for pks = (second sig)
          for p-syms = (loop for p in params collect (gensym (symbol-name p)))
          for p-env = (mapcar #'cons params p-syms)
          for norm = (sx-cd-alpha (sx-cd-seq body) p-env consts)
          for mutated = (sx-cd-find-mutated norm nil)
          for kenv = (mapcar #'cons p-syms pks)
          for extra-allocas = (list nil)
          for lowered = (sx-cd-lower norm kenv mutated extra-allocas rk rk (not (eq rk :void))
                                     table-idx table-kinds fn-emitters fn-sigs fn-ret-kinds consts)
          for ename = (cdr (assoc name fn-emitters))
          for pt-syms = (mapcar (lambda (ps) (declare (ignore ps)) (gensym "PT")) p-syms)
          for mut-params = (loop for ps in p-syms for pk in pks
                                 when (member ps mutated) collect (list ps pk (gensym (symbol-name ps))))
          do (multiple-value-bind (trefs frefs) (sx-cd-refs (sx-cd-seq body) fn-syms table-syms)
               (setq frefs (remove name frefs))
               (push `(defun ,ename ()
                        (unless (= (aref *sx-codec-fn-ids* ,fidx) 0)
                          (return-from ,ename (aref *sx-codec-fn-ids* ,fidx)))
                        ,@(mapcar (lambda (tr) `(,(cdr (assoc tr table-idx)))) trefs)
                        ,@(mapcar (lambda (fr) `(,(cdr (assoc fr fn-emitters)))) frefs)
                        (let* ((m *present-spv*)
                               (fid (isa.spirv::spv-id m))
                               (rty ,(if (eq rk :void) '*sx-void* `(sx-type ,rk)))
                               ,@(loop for pk in pks for pt in pt-syms
                                       collect `(,pt ,(if (consp pk)
                                                          `(sx-arr-ptr ,(second pk) ,(third pk))
                                                          `(sx-type ,pk))))
                               (fty (progn
                                      ,@(loop for pt in pt-syms for k from 0
                                              collect `(setf (aref *sx-ccomp-tmp* ,k) ,pt))
                                      (sx-fn-type-find rty ,(length pt-syms)))))
                          (declare (type u32 fid rty fty ,@pt-syms))
                          (isa.spirv:spv-op m OpFunction rty fid 'None fty)
                          (let (,@(loop for ps in p-syms for pt in pt-syms for pk in pks
                                        for mp = (assoc ps mut-params)
                                        collect `(,(if mp (third mp) ps)
                                                  (sx-note (isa.spirv:spv-op m OpFunctionParameter ,pt :new)
                                                           ,(if (consp pk) 5 pk)))))
                            (declare (type u32 ,@(loop for ps in p-syms for mp = (assoc ps mut-params)
                                                       collect (if mp (third mp) ps))))
                            (isa.spirv:spv-op m OpLabel :new)
                            (setq *sx-terminated* 0)
                            (let (,@(mapcar (lambda (al) `(,(car al) (sx-alloca ,(cdr al))))
                                            (nreverse (car extra-allocas)))
                                  ,@(mapcar (lambda (mp) `(,(first mp) (sx-alloca ,(second mp)))) mut-params))
                              ,@(when (or (car extra-allocas) mut-params)
                                  `((declare (type u32 ,@(mapcar #'car (car extra-allocas))
                                                   ,@(mapcar #'first mut-params)))))
                              ,@(mapcar (lambda (mp) `(sx-store ,(first mp) ,(second mp) ,(third mp))) mut-params)
                              ,(if (eq rk :void)
                                   `(progn ,lowered (when (= *sx-terminated* 0) (sx-ret-void)))
                                   `(let ((res ,lowered))
                                      (declare (type u32 res))
                                      (when (= *sx-terminated* 0) (sx-ret-val ,rk res))))
                              (isa.spirv:spv-op m OpFunctionEnd)))
                          (setf (aref *sx-codec-fn-ids* ,fidx) fid)
                          fid))
                     fn-defs)))
    `(progn ,@(nreverse table-defs) ,@(nreverse fn-defs))))

(defmacro sx-codec-prepare (fn-sym)
  "emit helper SPIR-V OpFunctions and Private tables needed by FN-SYM (call before DETILE-BEGIN-MAIN)"
  `(,(cdr (assoc fn-sym (second *sx-codec-registry*)))))

(defmacro sx-codec-table (tbl-sym)
  "SPIR-V Private variable id of codec table TBL-SYM (must already be prepared)"
  `(,(cdr (assoc tbl-sym (first *sx-codec-registry*)))))

(defmacro sx-codec-call (fn-sym &rest args)
  "emit OpFunctionCall to pre-emitted codec function FN-SYM with compiled SX argument ids"
  (let* ((emitter (cdr (assoc fn-sym (second *sx-codec-registry*))))
         (sig (cdr (assoc fn-sym (third *sx-codec-registry*))))
         (rk (first sig))
         (pks (second sig))
         (avars (mapcar (lambda (a) (declare (ignore a)) (gensym "CA")) args)))
    `(let ((fid (,emitter))
           ,@(mapcar (lambda (av a pk) `(,av (sx-cast ,pk ,a))) avars args pks)
           (m *present-spv*)
           (rty ,(if (eq rk :void) '*sx-void* `(sx-type ,rk)))
           (res (isa.spirv::spv-id *present-spv*)))
       (declare (type u32 fid rty res ,@avars))
       (let ((at (isa.spirv:spv-open m :code OpFunctionCall)))
         (declare (type u32 at))
         (isa.spirv::spv-put m :code rty)
         (isa.spirv::spv-put m :code res)
         (isa.spirv::spv-put m :code fid)
         ,@(mapcar (lambda (av) `(isa.spirv::spv-put m :code ,av)) avars)
         (isa.spirv:spv-close m :code at))
       ,(if (eq rk :void) 0 `(sx-note res ,rk)))))
