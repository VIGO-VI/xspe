;;;; sxair.lisp - SX's Metal AIR sink: each SX operation written as AIR 2.9 instructions.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; SX (sx.lisp) reads a shader's forms and forwards each operation to the sink
;;;; the build chose, through the SXB- protocol. This file is the Metal AIR sink,
;;;; the one a Metal host loads. SXB-BEGIN opens the module *SX-AIR* (an
;;;; AIR-SHADER of src/isa/air/shade.lisp), each SXB- operation writes its
;;;; instructions and returns the result handle, and SXB-END closes the function
;;;; and packages the MTLB container. The other sinks are sxspv.lisp (SPIR-V, the
;;;; Vulkan host) and sxgrv.lisp (grv nodes, a raw GPU host). A build loads one
;;;; sink, never two (src/present/files.cmake).
;;;;
;;;; The module state below is AIR handles: the four parameters (the parameter
;;;; buffer, the memory texture, the output texture and the global id), the
;;;; module's constants, and the MTLB byte length the presenter reads after
;;;; SXB-END. The widths and the form language are the front end's (sx.lisp).
;;;;
;;;; The AIR builder does not export the functions and constants a sink needs,
;;;; so this file names them with the ISA.AIR internal prefix. [AIRSPEC] gives
;;;; the intrinsic names and the { <4 x i32>, i8 } return of a texture read.
;;;;
;;;; A function that the AIR builder cannot express leaves the module incomplete
;;;; through SXB-UNSUPPORTED, which says the name once and gives no pipeline. A
;;;; silent zero would be a wrong shader, which is worse than a refusal.

(in-package :present)

(declaim (type air-shader *sx-air*)
         (type u32 *sx-air-param* *sx-air-mem* *sx-air-out* *sx-air-gid* *sx-air-len* *sx-air-said*))
(defvar *sx-air* (make-air-shader) "the AIR module the presenter is building")
(defvar *sx-air-param* 0 "the parameter buffer's AIR parameter handle")
(defvar *sx-air-mem* 0 "the memory texture's AIR parameter handle")
(defvar *sx-air-out* 0 "the output texture's AIR parameter handle")
(defvar *sx-air-gid* 0 "the global id's AIR parameter handle")
(defvar *sx-air-len* 0 "the MTLB byte length of the module SXB-END finished")
(defvar *sx-air-said* 0 "1 once SXB-INCOMPLETE or SXB-UNSUPPORTED said why")

;;; ---- leaving a module incomplete -------------------------------------------------------------

(defun sxb-incomplete (why)
  "leave the AIR module incomplete (AIS-FINISH gives 0: no pipeline), saying WHY the first time"
  (declare (type u8 why))
  (setf (isa.air::ash-failed *sx-air*) 1)
  (when (= *sx-air-said* 0)
    (setq *sx-air-said* 1)
    (host-write-string "present: the AIR sink: ")
    (host-write-string
     (case why
       (0 "64-bit integers are not built")
       (1 "a shader has more ids than sx's width table holds (65536)")
       (2 "an atomic change of a texel has no AIR instruction in this builder")
       (3 "64-bit floats have no AIR type in this builder")
       (4 "an integer and a float are mixed with no conversion between them")
       (5 "an operation this AIR sink cannot build yet")
       (t "a shader is not built")))
    (host-newline))
  0)

(defun sxb-unsupported (name)
  "refuse NAME (a string): say it once, mark the module failed, and give 0"
  (declare (type string name))
  (setf (isa.air::ash-failed *sx-air*) 1)
  (when (= *sx-air-said* 0)
    (setq *sx-air-said* 1)
    (host-write-string "present: the AIR sink cannot build ")
    (host-write-string name)
    (host-write-string " yet: not built")
    (host-newline))
  (sxb-incomplete 5))

(defun sxb-reset ()
  "clear the module-scoped width, handle and length tables for the next module"
  (dotimes (i +sx-kinds+) (setf (aref *sx-kinds* i) 0))
  (setq *sx-air-param* 0 *sx-air-mem* 0 *sx-air-out* 0 *sx-air-gid* 0
        *sx-air-len* 0 *sx-air-said* 0)
  0)

;;; ---- the builder's type and constant helpers -------------------------------------------------

(defun sx-air-type (kind)
  "the AIR type of width KIND (0 i32, 1 i64, 2 bool, 3 f32, 4 refused, 5 u32 as i32)"
  (declare (type u8 kind))
  (case kind
    (1 isa.air::+aty-i64+)
    (2 isa.air::+aty-i1+)
    (3 isa.air::+aty-f32+)
    (4 (progn (sxb-unsupported "a 64-bit float type") isa.air::+aty-i32+))
    (t isa.air::+aty-i32+)))

(defun sx-air-const (v)
  "an i32 constant handle for the 32 bits of V"
  (declare (type u32 v))
  (isa.air::ais-const-i32 *sx-air* v))

(defun sx-air-binop (opc a b)
  "the i32 instruction of AIR opcode OPC on handles A and B"
  (declare (type u16 opc) (type u32 a b))
  (ais-binop *sx-air* isa.air::+aty-i32+ opc a b))

(defun sx-air-vec2 (x y)
  "a <2 x i32> value of the i32 handles X and Y"
  (declare (type u32 x y))
  (let* ((v0 (isa.air::ais-undef *sx-air* isa.air::+aty-v2i32+))
         (v1 (isa.air::ais-insertelt *sx-air* isa.air::+aty-v2i32+ v0 x (sx-air-const 0))))
    (declare (type u32 v0 v1))
    (isa.air::ais-insertelt *sx-air* isa.air::+aty-v2i32+ v1 y (sx-air-const 1))))

(defun sx-air-vec4 (x y z w)
  "a <4 x i32> value of the i32 handles X, Y, Z and W"
  (declare (type u32 x y z w))
  (let* ((v0 (isa.air::ais-undef *sx-air* isa.air::+aty-v4i32+))
         (v1 (isa.air::ais-insertelt *sx-air* isa.air::+aty-v4i32+ v0 x (sx-air-const 0)))
         (v2 (isa.air::ais-insertelt *sx-air* isa.air::+aty-v4i32+ v1 y (sx-air-const 1)))
         (v3 (isa.air::ais-insertelt *sx-air* isa.air::+aty-v4i32+ v2 z (sx-air-const 2))))
    (declare (type u32 v0 v1 v2 v3))
    (isa.air::ais-insertelt *sx-air* isa.air::+aty-v4i32+ v3 w (sx-air-const 3))))

;;; ---- constants and types ---------------------------------------------------------------------

(defun sxb-const (kind v)
  "an i32 constant of V (KIND 0), or a u32 one (KIND 5, the same i32 type)"
  (declare (type u8 kind) (type s32 v))
  (sx-note (isa.air::ais-const-i32 *sx-air* (wrap 32 v)) (if (= kind 5) 5 0)))

(defun sxb-uconst (v)
  "a u32 constant id for V (low 32 bits), noted with kind 5"
  (declare (type u32 v))
  (sx-note (isa.air::ais-const-i32 *sx-air* (wrap 32 v)) 5))

(defun sxb-const64 (v)
  "an i64 constant of the 64 bits V"
  (declare (type u64 v))
  (sx-note (isa.air::ais-const-add *sx-air* isa.air::+ac-i64+ isa.air::+aty-i64+
                                   (wrap 32 v) (wrap 32 (ash v -32)) 0 0)
           1))

(defun sxb-constf (bits)
  "an f32 constant of the 32 bits BITS"
  (declare (type u32 bits))
  (sx-note (isa.air::ais-const-f32 *sx-air* bits) 3))

(defun sxb-constd (bits)
  "refuse: the AIR builder has no 64-bit float type"
  (declare (type u64 bits))
  (sxb-unsupported "sxb-constd (an f64 constant)"))

(defun sxb-type (kind)
  "the AIR type id of width KIND (0 i32, 1 i64, 2 bool, 3 f32, 4 refused, 5 u32 as i32)"
  (declare (type u8 kind))
  (sx-air-type kind))

;;; ---- conversions -----------------------------------------------------------------------------

(defun sxb-as (kind id)
  "ID at width KIND (0 i32, 1 i64): an i32 sign-extended, an i64's low 32 bits; a bool as it is"
  (declare (type u8 kind) (type u32 id))
  (let ((k (sx-kind id)))
    (cond ((or (= k kind) (= k 2) (= kind 2)) id)
          ((or (>= k 3) (>= kind 3))
           (if (and (>= k 3) (>= kind 3))
               (sxb-tofloat kind id)
               (progn (sxb-incomplete 4) id)))
          ((= kind 1)
           (sx-note (ais-cast *sx-air* isa.air::+aty-i64+ isa.air::+cast-sext+ id) 1))
          (t (if (= k 1)
                 (sx-note (ais-cast *sx-air* isa.air::+aty-i32+ isa.air::+cast-trunc+ id) 0)
                 (sx-note id (if (= kind 5) 5 0)))))))

(defun sxb-tofloat (kind id)
  "ID as the float of width KIND (3 f32): an integer converted (signed), an f32 as it is"
  (declare (type u8 kind) (type u32 id))
  (let ((k (sx-kind id)))
    (cond ((= kind 4) (sxb-unsupported "sxb-tofloat (an f64 conversion)"))
          ((= k kind) id)
          ((>= k 3) (sxb-unsupported "sxb-tofloat (an f64 conversion)"))
          (t (sx-note (ais-cast *sx-air* isa.air::+aty-f32+ isa.air::+cast-sitofp+ id) 3)))))

(defun sxb-cast (kind id)
  "convert ID to KIND (0 i32 or 5 u32) when needed (both are AIR's i32)"
  (declare (type u8 kind) (type u32 id))
  (let ((k (sx-kind id)))
    (cond ((= k kind) id)
          ((or (= k 2) (= kind 2)) id)
          ((>= k 3) (progn (sxb-incomplete 4) id))
          ((= kind 1) (sx-note (ais-cast *sx-air* isa.air::+aty-i64+ isa.air::+cast-sext+ id) 1))
          ((= k 1) (sx-note (ais-cast *sx-air* isa.air::+aty-i32+ isa.air::+cast-trunc+ id) kind))
          (t (sx-note id kind)))))

(defun sxb-zext (id)
  "the i32 ID zero-extended to an i64 (an i64 as it is)"
  (declare (type u32 id))
  (if (= (sx-kind id) 1)
      id
      (sx-note (ais-cast *sx-air* isa.air::+aty-i64+ isa.air::+cast-zext+ id) 1)))

(defun sxb-bits-f32 (id)
  "the i32 ID's bits as an f32"
  (declare (type u32 id))
  (sx-note (ais-cast *sx-air* isa.air::+aty-f32+ isa.air::+cast-bitcast+ id) 3))

(defun sxb-exact (id contract)
  "ID, marked exact unless CONTRACT is 0: AIR is strict, so no FMF is added either way"
  (declare (type u32 id contract))
  id)

(defun sxb-fn-ptr (kind)
  "refuse: the AIR sink has no function pointer type yet"
  (declare (type u8 kind))
  (sxb-unsupported "sxb-fn-ptr"))

(defun sxb-priv-ptr (kind)
  "refuse: the AIR sink has no Private pointer type yet"
  (declare (type u8 kind))
  (sxb-unsupported "sxb-priv-ptr"))

(defun sxb-arr-type (kind len)
  "refuse: the AIR sink has no array type yet"
  (declare (type u8 kind) (type u32 len))
  (sxb-unsupported "sxb-arr-type"))

(defun sxb-arr-ptr (kind len)
  "refuse: the AIR sink has no array pointer type yet"
  (declare (type u8 kind) (type u32 len))
  (sxb-unsupported "sxb-arr-ptr"))

(defun sxb-alloca (kind)
  "refuse: the AIR sink has no local pointer variable yet"
  (declare (type u8 kind))
  (sxb-unsupported "sxb-alloca"))

(defun sxb-private (kind)
  "refuse: the AIR sink has no module-scoped Private variable yet"
  (declare (type u8 kind))
  (sxb-unsupported "sxb-private"))

(defun sxb-priv-zero (kind len)
  "refuse: the AIR sink has no Private array variable yet"
  (declare (type u8 kind) (type u32 len))
  (sxb-unsupported "sxb-priv-zero"))

(defun sxb-load (kind ptr)
  "the value of width KIND at pointer handle PTR (a pointer this sink cannot make yet)"
  (declare (type u8 kind) (type u32 ptr))
  (sx-note (isa.air::ais-load *sx-air* (sx-air-type kind) ptr 4) kind))

(defun sxb-store (ptr kind val)
  "store VAL of width KIND at pointer handle PTR (a pointer this sink cannot make yet)"
  (declare (type u32 ptr val) (type u8 kind))
  (isa.air::ais-store *sx-air* ptr (sxb-cast kind val) 4)
  0)

(defun sxb-aref (arr kind idx)
  "refuse: the AIR sink has no array load yet"
  (declare (type u32 arr idx) (type u8 kind))
  (sxb-unsupported "sxb-aref"))

(defun sxb-aset (arr kind idx v)
  "refuse: the AIR sink has no array store yet"
  (declare (type u32 arr idx v) (type u8 kind))
  (sxb-unsupported "sxb-aset"))

(defun sxb-sext (w a)
  "refuse: the codec lowering that sign-extends a narrow field is not built on AIR yet"
  (declare (type u32 w a))
  (sxb-unsupported "sxb-sext"))

;;; ---- integer and boolean operations ----------------------------------------------------------

(defun sxb-binop (op kind a b)
  "the AIR instruction of neutral OP (a keyword) on A and B, both at width KIND"
  (declare (type u8 kind) (type u32 a b))
  (if (= kind 1)
      (sxb-binop64 op kind a b)
      (let ((id (sxair-emit *sx-air* (sx-air-type kind) op kind
                            (sxb-as kind a) (sxb-as kind b))))
        (sx-note id kind))))

(defun sxb-shift (op kind a n)
  "the AIR shift of neutral OP (a keyword) of A by N, A at width KIND"
  (declare (type u8 kind) (type u32 a n))
  (if (= kind 1)
      (sxb-shift64 op kind a n)
      (let ((id (sxair-emit *sx-air* (sx-air-type kind) op kind
                            (sxb-as kind a) (sxb-as kind n))))
        (sx-note id kind))))

(defun sxb-unop (op kind a)
  "the AIR unary instruction of neutral OP (a keyword) on A, at width KIND"
  (declare (type u8 kind) (type u32 a))
  (let ((ty (sx-air-type kind)) (x (sxb-as kind a)))
    (cond
      ((eq op :neg)
       (sx-note (ais-binop *sx-air* ty isa.air::+binop-sub+
                           (cond ((= kind 1) (isa.air::ais-const-add
                                              *sx-air* isa.air::+ac-i64+ isa.air::+aty-i64+ 0 0 0 0))
                                 ((= kind 2) (isa.air::ais-const-i1 *sx-air* 0))
                                 (t (sx-air-const 0)))
                           x)
                kind))
      ((eq op :not)
       (sx-note (ais-binop *sx-air* ty isa.air::+binop-xor+ x
                           (cond ((= kind 1) (isa.air::ais-const-add
                                              *sx-air* isa.air::+ac-i64+ isa.air::+aty-i64+
                                              #xFFFFFFFF #xFFFFFFFF 0 0))
                                 ((= kind 2) (isa.air::ais-const-i1 *sx-air* 1))
                                 (t (sx-air-const #xFFFFFFFF))))
                kind))
      (t (sxb-unsupported "an unknown unary operation")))))

(defun sxb-cmp (op kind a b)
  "the AIR integer comparison of neutral OP (a keyword) on A and B at width KIND -> a bool id"
  (declare (type u8 kind) (type u32 a b))
  (if (= kind 5)
      (sxb-unsupported "sxair: an unsigned comparison has no guest kind yet")
      (if (= kind 1)
          (sxb-cmp64 op kind a b)
          (let ((id (sxair-emit *sx-air* (sx-air-type kind) op kind
                                (sxb-as kind a) (sxb-as kind b))))
            (sx-note id 2)))))

;;; ---- the 64-bit integer path ----------------------------------------------------------------
;;; The matcher has no 64-bit tiles yet [AIRSPEC]. The integer kind takes a
;;; named path, the same AIR operations at i64 that the sink always wrote,
;;; until the host tiles learn the width.

(defun sxb-binop64 (op kind a b)
  "the 64-bit binary operation on A and B at width KIND -> its id"
  (declare (type u8 kind) (type u32 a b))
  (let ((ty (sx-air-type kind)) (x (sxb-as kind a)) (y (sxb-as kind b)))
    (cond
      ((eq op :add) (sx-note (ais-binop *sx-air* ty isa.air::+binop-add+ x y) kind))
      ((eq op :sub) (sx-note (ais-binop *sx-air* ty isa.air::+binop-sub+ x y) kind))
      ((eq op :mul) (sx-note (ais-binop *sx-air* ty isa.air::+binop-mul+ x y) kind))
      ((eq op :and) (sx-note (ais-binop *sx-air* ty isa.air::+binop-and+ x y) kind))
      ((eq op :or) (sx-note (ais-binop *sx-air* ty isa.air::+binop-or+ x y) kind))
      ((eq op :xor) (sx-note (ais-binop *sx-air* ty isa.air::+binop-xor+ x y) kind))
      ((eq op :sdiv) (sx-note (ais-binop *sx-air* ty isa.air::+binop-sdiv+ x y) kind))
      ((eq op :srem) (sx-note (ais-binop *sx-air* ty isa.air::+binop-srem+ x y) kind))
      (t (sxb-unsupported "sxb-binop64: the operation has no 64-bit path")))))

(defun sxb-shift64 (op kind a n)
  "the 64-bit shift of A by N at width KIND -> its id"
  (declare (type u8 kind) (type u32 a n))
  (let ((ty (sx-air-type kind)) (x (sxb-as kind a)) (s (sxb-as kind n)))
    (cond
      ((eq op :shl) (sx-note (ais-binop *sx-air* ty isa.air::+binop-shl+ x s) kind))
      ((eq op :shr) (sx-note (ais-binop *sx-air* ty isa.air::+binop-ashr+ x s) kind))
      ((eq op :lsr) (sx-note (ais-binop *sx-air* ty isa.air::+binop-lshr+ x s) kind))
      (t (sxb-unsupported "sxb-shift64: the shift has no 64-bit path")))))

(defun sxb-cmp64 (op kind a b)
  "the 64-bit comparison on A and B at width KIND -> a bool id"
  (declare (type u8 kind) (type u32 a b))
  (let ((x (sxb-as kind a)) (y (sxb-as kind b)))
    (cond
      ((eq op :lt) (sx-note (ais-icmp *sx-air* isa.air::+aty-i1+ isa.air::+icmp-slt+ x y) 2))
      ((eq op :le) (sx-note (ais-icmp *sx-air* isa.air::+aty-i1+ isa.air::+icmp-sle+ x y) 2))
      ((eq op :gt) (sx-note (ais-icmp *sx-air* isa.air::+aty-i1+ isa.air::+icmp-sgt+ x y) 2))
      ((eq op :ge) (sx-note (ais-icmp *sx-air* isa.air::+aty-i1+ isa.air::+icmp-sge+ x y) 2))
      ((eq op :eq) (sx-note (ais-icmp *sx-air* isa.air::+aty-i1+ isa.air::+icmp-eq+ x y) 2))
      ((eq op :ne) (sx-note (ais-icmp *sx-air* isa.air::+aty-i1+ isa.air::+icmp-ne+ x y) 2))
      (t (sxb-unsupported "sxb-cmp64: the comparison has no 64-bit path")))))

(defun sxb-select (kind c a b)
  "C's select of A or B, both at width KIND"
  (declare (type u8 kind) (type u32 c a b))
  (sx-note (ais-select *sx-air* (sx-air-type kind) c (sxb-as kind a) (sxb-as kind b)) kind))

(defun sxb-srem-banned-p ()
  "t when the build's driver bans the AIR signed-remainder instruction"
  (and (driver-banned :air "srem") t))

(defun sxb-rem-sdiv (a b)
  "refuse: the codec lowering of a remainder through a division is not built on AIR yet"
  (declare (type u32 a b))
  (sxb-unsupported "sxb-rem-sdiv"))

(defun sxb-udiv (a b)
  "refuse: the codec lowering's unsigned division is not built on AIR yet"
  (declare (type u32 a b))
  (sxb-unsupported "sxb-udiv"))

(defun sxb-umod (a b)
  "refuse: the codec lowering's unsigned remainder is not built on AIR yet"
  (declare (type u32 a b))
  (sxb-unsupported "sxb-umod"))

(defun sxb-bitcount (a)
  "refuse: the codec lowering's population count is not built on AIR yet"
  (declare (type u32 a))
  (sxb-unsupported "sxb-bitcount"))

(defun sxb-ctz (w a)
  "refuse: the codec lowering's count of trailing zeros is not built on AIR yet"
  (declare (type u32 w a))
  (sxb-unsupported "sxb-ctz"))

(defun sxb-intlen (a)
  "refuse: the codec lowering's integer length is not built on AIR yet"
  (declare (type u32 a))
  (sxb-unsupported "sxb-intlen"))

(defun sxb-ash-var (v kind sh)
  "refuse: the codec lowering's variable shift needs a phi this sink does not build yet"
  (declare (type u32 v sh) (type u8 kind))
  (sxb-unsupported "sxb-ash-var"))

(defun sxb-glsl-i2 (inst kind a b)
  "refuse: the codec lowering's extension instructions are not built on AIR yet"
  (declare (type u32 inst a b) (type u8 kind))
  (sxb-unsupported "sxb-glsl-i2"))

(defun sxb-unorm-to-f32 (u)
  "refuse: the codec lowering's UNORM conversion is not built on AIR yet"
  (declare (type u32 u))
  (sxb-unsupported "sxb-unorm-to-f32"))

(defun sxb-snorm-to-f32 (u)
  "refuse: the codec lowering's SNORM conversion is not built on AIR yet"
  (declare (type u32 u))
  (sxb-unsupported "sxb-snorm-to-f32"))

;;; ---- float operations ------------------------------------------------------------------------

(defun sxb-fbinop (op kind a b)
  "the AIR float instruction of neutral OP (a keyword) on A and B, both at width KIND"
  (declare (type u8 kind) (type u32 a b))
  (if (= kind 4)
      (sxb-unsupported "sxb-fbinop (an f64 operation)")
      (let ((ty isa.air::+aty-f32+) (x (sxb-as kind a)) (y (sxb-as kind b)))
        (cond
          ((eq op :fadd) (sx-note (ais-fop *sx-air* ty isa.air::+binop-add+ x y) kind))
          ((eq op :fsub) (sx-note (ais-fop *sx-air* ty isa.air::+binop-sub+ x y) kind))
          ((eq op :fmul) (sx-note (ais-fop *sx-air* ty isa.air::+binop-mul+ x y) kind))
          ((eq op :fdiv) (sx-note (ais-fop *sx-air* ty isa.air::+binop-sdiv+ x y) kind))
          (t (sxb-unsupported "an unknown float operation"))))))

(defun sxb-fcmp (op kind a b)
  "the AIR float comparison of neutral OP (a keyword) on A and B at width KIND -> a bool id"
  (declare (type u8 kind) (type u32 a b))
  (if (= kind 4)
      (sxb-unsupported "sxb-fcmp (an f64 comparison)")
      (let ((x (sxb-as kind a)) (y (sxb-as kind b)))
        (cond
          ((eq op :flt) (sx-note (ais-fcmp *sx-air* isa.air::+aty-i1+ isa.air::+fcmp-olt+ x y) 2))
          ((eq op :fle) (sx-note (ais-fcmp *sx-air* isa.air::+aty-i1+ isa.air::+fcmp-ole+ x y) 2))
          ((eq op :fgt) (sx-note (ais-fcmp *sx-air* isa.air::+aty-i1+ isa.air::+fcmp-ogt+ x y) 2))
          ((eq op :fge) (sx-note (ais-fcmp *sx-air* isa.air::+aty-i1+ isa.air::+fcmp-oge+ x y) 2))
          ((eq op :feq) (sx-note (ais-fcmp *sx-air* isa.air::+aty-i1+ isa.air::+fcmp-oeq+ x y) 2))
          (t (sxb-unsupported "an unknown float comparison"))))))

(defun sxb-fabs (kind a)
  "the AIR air.fabs.f32 of the float A at width KIND"
  (declare (type u8 kind) (type u32 a))
  (if (= kind 4)
      (sxb-unsupported "sxb-fabs (an f64 operation)")
      (progn
        (unless (>= kind 3) (sxb-incomplete 4))
        (sx-note (isa.air::ais-call *sx-air* isa.air::+ax-fabs-f32+ isa.air::+aty-f32+
                                    1 (sxb-as kind a) 0 0 0)
                 3))))

(defun sxb-fmax (kind a b)
  "the AIR air.fmax.f32 of the floats A and B at width KIND"
  (declare (type u8 kind) (type u32 a b))
  (if (= kind 4)
      (sxb-unsupported "sxb-fmax (an f64 operation)")
      (progn
        (unless (>= kind 3) (sxb-incomplete 4))
        (sx-note (isa.air::ais-call *sx-air* isa.air::+ax-fmax-f32+ isa.air::+aty-f32+
                                    2 (sxb-as kind a) (sxb-as kind b) 0 0)
                 3))))

(defun sxb-fmin (kind a b)
  "the AIR air.fmin.f32 of the floats A and B at width KIND"
  (declare (type u8 kind) (type u32 a b))
  (if (= kind 4)
      (sxb-unsupported "sxb-fmin (an f64 operation)")
      (progn
        (unless (>= kind 3) (sxb-incomplete 4))
        (sx-note (isa.air::ais-call *sx-air* isa.air::+ax-fmin-f32+ isa.air::+aty-f32+
                                    2 (sxb-as kind a) (sxb-as kind b) 0 0)
                 3))))

(defun sxb-ffloor (kind a)
  "refuse: air.floor is in the schema but the AIR builder has no intrinsic id for it"
  (declare (type u8 kind) (type u32 a))
  (sxb-unsupported "sxb-ffloor (air.floor)"))

(defun sxb-floor-int (wide x)
  "refuse: the floor it needs is air.floor, which the AIR builder cannot emit"
  (declare (type u8 wide) (type u32 x))
  (sxb-unsupported "sxb-floor-int (air.floor)"))

;;; ---- the module's bindings and the invocation -------------------------------------------------

(defun sxb-param (k)
  "word K (an i32 id) of the dispatch's parameter buffer"
  (declare (type u32 k))
  (isa.air::ais-buffer-load *sx-air* *sx-air-param* isa.air::+aty-i32+
                            isa.air::+aty-ptr-i32-dev+ k 4))

(defun sxb-up (k)
  "word K (an i32 id) of the parameter buffer (the upload chunk and the block share it on Metal)"
  (declare (type u32 k))
  (isa.air::ais-buffer-load *sx-air* *sx-air-param* isa.air::+aty-i32+
                            isa.air::+aty-ptr-i32-dev+ k 4))

(defun sxb-gid (k)
  "component K (0 x, 1 y) of the invocation's <2 x i32> global id, as an i32"
  (declare (type u32 k))
  (if (< k 2)
      (sx-note (isa.air::ais-extractelt *sx-air* isa.air::+aty-i32+ *sx-air-gid*
                                        (sx-air-const k))
               0)
      (sxb-unsupported "sxb-gid (a component above 1)")))

(defun sxb-mem-read (x y)
  "the texel at (X, Y) of the memory, both wrapped to its size, as an i32 (its bits)"
  (declare (type u32 x y))
  (let* ((xx (sx-air-binop isa.air::+binop-and+ x (sx-air-const (- *sx-mem-w* 1))))
         (yy (sx-air-binop isa.air::+binop-and+ y (sx-air-const (- *sx-mem-h* 1))))
         (coord (sx-air-vec2 xx yy))
         (zero (sx-air-vec2 (sx-air-const 0) (sx-air-const 0)))
         (samp (isa.air::ais-call *sx-air* isa.air::+ax-get-read-sampler+
                                  isa.air::+aty-ptr-i8-const+ 0 0 0 0 0))
         ;; the read's six arguments: texture, sampler, coord, offset, lod, access
         (res (isa.air::ais-call *sx-air* isa.air::+ax-read-tex2d-u+
                                 isa.air::+aty-struct-v4i32-i8+ 6
                                 *sx-air-mem* samp coord zero
                                 (sx-air-const 0) (sx-air-const 3)))
         ;; a struct's element is extractvalue, not extractelement ([AIRSPEC]:
         ;; Apple emits "extractvalue { <4 x i32>, i8 } %r, 0").
         (vec (isa.air::ais-extractval *sx-air* isa.air::+aty-v4i32+ res 0))
         (elt (isa.air::ais-extractelt *sx-air* isa.air::+aty-i32+ vec (sx-air-const 0)))
         (val (ais-cast *sx-air* isa.air::+aty-i32+ isa.air::+cast-bitcast+ elt)))
    (declare (type u32 xx yy coord zero samp res vec elt val))
    (if (= *sx-mem-bits* 16)
        (sx-note (sx-air-binop isa.air::+binop-and+ val (sx-air-const #xFFFF)) 0)
        (sx-note val 0))))

(defun sxb-mem-write (x y v)
  "the texel V at (X, Y) of the memory (in range)"
  (declare (type u32 x y v))
  (let* ((val (if (= *sx-mem-bits* 16)
                  (sx-air-binop isa.air::+binop-and+ v (sx-air-const #xFFFF))
                  v))
         (coord (sx-air-vec2 x y))
         (texel (sx-air-vec4 val val val val)))
    (declare (type u32 val coord texel))
    ;; the write's five arguments: texture, coord, value, lod, access
    (isa.air::ais-call *sx-air* isa.air::+ax-write-tex2d-u+ isa.air::+aty-void+ 5
                       *sx-air-mem* coord texel (sx-air-const 0) (sx-air-const 3))
    nil))

(defun sxb-out-write (x y r g b)
  "the output picture's pixel (X, Y): 8-bit channels R G B, opaque"
  (declare (type u32 x y r g b))
  (let* ((coord (sx-air-vec2 x y))
         (texel (sx-air-vec4 r g b (sx-air-const 255))))
    (declare (type u32 coord texel))
    ;; the write's five arguments: texture, coord, value, lod, access
    (isa.air::ais-call *sx-air* isa.air::+ax-write-tex2d-u+ isa.air::+aty-void+ 5
                       *sx-air-out* coord texel (sx-air-const 0) (sx-air-const 3))
    nil))

(defun sxb-mem-and (x y v)
  "refuse: the AIR builder has no atomic AND of a texel"
  (declare (type u32 x y v))
  (sxb-unsupported "sxb-mem-and"))

(defun sxb-mem-or (x y v)
  "refuse: the AIR builder has no atomic OR of a texel"
  (declare (type u32 x y v))
  (sxb-unsupported "sxb-mem-or"))

;;; ---- the module: its head, its branches, its end ---------------------------------------------

(defun sxb-begin ()
  "a compute module: the four parameters, the entry, its first block"
  (sxb-reset)
  (ais-begin-compute *sx-air*)
  (setq *sx-air-param* (isa.air::ais-add-param *sx-air* isa.air::+ap-buf-dev-rw+
                                               isa.air::+aty-ptr-i32-dev+ 1 0)
        *sx-air-mem* (isa.air::ais-add-param *sx-air* isa.air::+ap-tex2d-rw+
                                             isa.air::+aty-ptr-i32-dev+ 0 0)
        *sx-air-out* (isa.air::ais-add-param *sx-air* isa.air::+ap-tex2d-rw+
                                             isa.air::+aty-ptr-i32-dev+ 2 0)
        *sx-air-gid* (isa.air::ais-add-param *sx-air* isa.air::+ap-tid+
                                             isa.air::+aty-v2i32+ 0 0))
  0)

(defun sxb-when-begin (cond)
  "the instructions that follow run only where COND (a bool id) holds, until SXB-WHEN-END -> its merge block"
  (declare (type u32 cond))
  (let* ((here (isa.air::ash-cur-bb *sx-air*))
         (then (isa.air::ais-begin-block *sx-air*))
         (merge (isa.air::ais-begin-block *sx-air*)))
    (declare (type u32 here then merge))
    (isa.air::ais-set-block *sx-air* here)
    (isa.air::ais-condbr *sx-air* cond then merge)
    (isa.air::ais-set-block *sx-air* then)
    merge))

(defun sxb-when-end (merge)
  "the end of a SXB-WHEN-BEGIN block: branch to its merge block and continue there"
  (declare (type u32 merge))
  (isa.air::ais-br *sx-air* merge)
  (isa.air::ais-set-block *sx-air* merge)
  0)

(defun sxb-end ()
  "the end of the shader's function: return, finish the MTLB container, keep its byte length"
  (isa.air::ais-ret *sx-air* 0)
  (setq *sx-air-len* (ais-finish *sx-air*))
  0)

(defun sxb-air-length ()
  "the MTLB byte length of the module SXB-END finished -> 0 when it did not build"
  *sx-air-len*)

(defun sxb-ret-void ()
  "return from a void function (the codec functions that would use it refuse before this)"
  (isa.air::ais-ret *sx-air* 0)
  0)

(defun sxb-ret-val (kind val)
  "refuse: the codec function returns that would use this are not built on AIR yet"
  (declare (type u8 kind) (type u32 val))
  (sxb-unsupported "sxb-ret-val"))

;;; ---- structured control flow the codecs use --------------------------------------------------

(defun sxb-ctl-if (cond)
  "refuse: the codec lowering's if/else blocks are not built on AIR yet"
  (declare (type u32 cond))
  (sxb-unsupported "sxb-ctl-if"))

(defun sxb-ctl-else ()
  "refuse: the codec lowering's if/else blocks are not built on AIR yet"
  (sxb-unsupported "sxb-ctl-else"))

(defun sxb-ctl-end ()
  "refuse: the codec lowering's if/else blocks are not built on AIR yet"
  (sxb-unsupported "sxb-ctl-end"))

(defun sxb-loop-enter ()
  "refuse: the codec lowering's loops are not built on AIR yet"
  (sxb-unsupported "sxb-loop-enter"))

(defun sxb-loop-cond (test)
  "refuse: the codec lowering's loops are not built on AIR yet"
  (declare (type u32 test))
  (sxb-unsupported "sxb-loop-cond"))

(defun sxb-loop-cont ()
  "refuse: the codec lowering's loops are not built on AIR yet"
  (sxb-unsupported "sxb-loop-cont"))

(defun sxb-loop-exit ()
  "refuse: the codec lowering's loops are not built on AIR yet"
  (sxb-unsupported "sxb-loop-exit"))

(defun sxb-loop-break ()
  "refuse: the codec lowering's loops are not built on AIR yet"
  (sxb-unsupported "sxb-loop-break"))
