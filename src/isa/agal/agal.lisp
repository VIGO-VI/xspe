;;;; agal.lisp - AGAL: encodings, semantics on the shading machine, the assembler of the tests.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; A program is a head of 7 bytes and tokens of 24 bytes, little-endian [RUFFLE] (render/naga-agal/src:
;;;; types.rs for the fields, builder.rs for the operations):
;;;;   bits 0-31     the opcode
;;;;   bits 32-63    the destination: number 0-15, write mask 16-19 (x lowest), register type 24-27
;;;;   bits 64-127   source 1: number 0-15, offset 16-23, swizzle 24-31 (component k in bits 2k), type 32-35,
;;;;                 index type 40-43, index component 48-49, indirect 63
;;;;   bits 128-191  source 2, the same; or a sampler: number 0-15, LOD bias 16-23 (signed, eighths), type 32-35,
;;;;                 dimension 44-47, special 48-51 (4: the state of the context, not of the token),
;;;;                 wrap 52-55, mip 56-59, filter 60-63
;;;; Register types: 0 attribute, 1 constant, 2 temporary, 3 output, 4 varying, 5 sampler, 6 the depth.
;;;; An indirect source is constant (index register's component + offset), the number and the index type
;;;; naming the index register.
;;;;
;;;; On the shading machine (src/core/shade.lisp) an attribute or a varying that is read is the input of its
;;;; number. Output N is output N, varying N that is written output 1 + N, and the depth output 11.
;;;;
;;;; A result is written component by component. [RUFFLE] writes the first component where the mask has one
;;;; only, on the ground that all are the same then; for the swizzles that assemblers write they are.

(in-package :isa.agal)

(defisa agal :width 32 :word 192 :endian :little :state shade :doc "AGAL, the programs of Stage3D")

(defconstant +agal-head+ 7)             ; the bytes before the first token
(defconstant +agal-token+ 24)
(defconstant +agal-varying+ 1)          ; the output that varying 0 is
(defconstant +agal-depth+ 11)

(defun agal-register (sh type n)
  "register N of TYPE, as a source"
  (declare (type shade sh) (type u32 type n))
  (case type
    ((0 4) (shade-in sh (logand n 31)))
    (1 (if (< n 512) (shade-const sh n) 0))
    (2 (shade-temp sh (logand n 63)))
    (otherwise 0)))

(defun agal-src (sh s row)
  "the source S, swizzled. ROW counts registers up from it, for a matrix"
  (declare (type shade sh) (type u64 s) (type u32 row))
  (let ((n (ldb (byte 16 0) s)) (v 0))
    (declare (type u32 n) (type vec4 v))
    (if (= (ldb (byte 1 63) s) 1)
        (let ((i (vec4-ref (agal-register sh (ldb (byte 4 40) s) n) (ldb (byte 2 48) s))))
          (declare (type u32 i))
          (setq v (agal-register sh 1 (+ (wrap 32 (fcvt-to-int :f32 :rtz i 0 65535)) (ldb (byte 8 16) s) row))))
        (setq v (agal-register sh (ldb (byte 4 32) s) (+ n row))))
    (vec4-swizzle v (ldb (byte 8 24) s))))

(defun agal-dst (sh d v)
  "write V to the destination D"
  (declare (type shade sh) (type u32 d) (type vec4 v))
  (let ((n (ldb (byte 16 0) d)) (mask (ldb (byte 4 16) d)) (type (ldb (byte 4 24) d)))
    (declare (type u32 n mask type))
    (if (= type 2)
        (let ((n (logand n 63)))
          (declare (type u32 n))
          (shade-set-temp sh n (vec4-merge (shade-temp sh n) v mask)))
        (let ((n (case type (4 (+ +agal-varying+ (logand n 7))) (6 +agal-depth+) (otherwise (logand n 3)))))
          (declare (type u32 n))
          (shade-set-out sh n (vec4-merge (shade-out sh n) v mask)))))
  nil)

(defmacro defagal (name opcode doc &body body)
  "the operation NAME: S1, S2 and D are the operands' bits in BODY"
  `(definsn agal ,name ,(format nil "s2:64 s1:64 d:32 ~32,'0B" opcode) (:doc ,doc) ,@body))

(defmacro src1 () `(agal-src cpu s1 0))
(defmacro src2 () `(agal-src cpu s2 0))
(defmacro dst (v) `(agal-dst cpu d ,v))
(defmacro def1 (name opcode doc expr)
  "an operation on each component A of the source"
  `(defagal ,name ,opcode ,doc (dst (fmap (a) ,expr (src1)))))
(defmacro def2 (name opcode doc expr)
  "an operation on the components A and B of the two sources"
  `(defagal ,name ,opcode ,doc (dst (fmap (a b) ,expr (src1) (src2)))))

(def1 mov 0 "Move" a)
(def2 add 1 "A + B" (fadd :f32 :rne a b))
(def2 sub 2 "A - B" (fsub :f32 :rne a b))
(def2 mul 3 "A * B" (fmul :f32 :rne a b))
(def2 div 4 "A / B" (fdiv :f32 :rne a b))
(def1 rcp 5 "1 / A" (fdiv :f32 :rne (fconst :f32 1.0) a))
(def2 min2 6 "The smaller of A and B" (if (= (flt :f32 b a) 1) b a))
(def2 max2 7 "The larger of A and B" (if (= (flt :f32 a b) 1) b a))
(def1 frc 8 "A - floor(A)" (f32-fract a))
(def1 sqt 9 "The square root" (fsqrt :f32 :rne a))
(def1 rsq #xA "1 / sqrt(A)" (fdiv :f32 :rne (fconst :f32 1.0) (fsqrt :f32 :rne a)))
(def2 pow #xB "A to the power B" (fpow :f32 a b))
(def1 log2 #xC "The logarithm to the base 2" (flog2 :f32 a))
(def1 exp2 #xD "2 to the power A" (fexp2 :f32 a))
(defagal nrm #xE "A.xyz with the length 1"
  (let* ((v (src1)) (l (fsqrt :f32 :rne (vec4-dot 3 v v))))
    (declare (type vec4 v) (type u32 l))
    (dst (vec4-bits (fdiv :f32 :rne (vec4-ref v 0) l) (fdiv :f32 :rne (vec4-ref v 1) l)
                    (fdiv :f32 :rne (vec4-ref v 2) l) 0))))
(def1 sine #xF "The sine" (fsin :f32 a))
(def1 cosine #x10 "The cosine" (fcos :f32 a))
(defagal crs #x11 "The cross product of A.xyz and B.xyz"
  (let ((a (src1)) (b (src2)))
    (declare (type vec4 a b))
    (macrolet ((part (i j) `(fsub :f32 :rne (fmul :f32 :rne (vec4-ref a ,i) (vec4-ref b ,j))
                                  (fmul :f32 :rne (vec4-ref a ,j) (vec4-ref b ,i)))))
      (dst (vec4-bits (part 1 2) (part 2 0) (part 0 1) (fconst :f32 1.0))))))
(defagal dp3 #x12 "A.xyz . B.xyz" (dst (vec4-splat (vec4-dot 3 (src1) (src2)))))
(defagal dp4 #x13 "A . B" (dst (vec4-splat (vec4-dot 4 (src1) (src2)))))
(def1 abs2 #x14 "The magnitude" (fabs :f32 a))
(def1 neg #x15 "-A" (fneg :f32 a))
(def1 sat #x16 "A in the range from 0 to 1" (fsat a))

(defmacro agal-rows (rows n)
  "the products of source 1 with ROWS registers from source 2, on N components"
  `(let ((v (src1)))
     (declare (type vec4 v))
     (dst (vec4-bits ,@(loop for k below 4
                             collect (if (< k rows) `(vec4-dot ,n v (agal-src cpu s2 ,k)) 0))))))
(defagal m33 #x17 "A.xyz through a matrix of 3 rows of 3" (agal-rows 3 3))
(defagal m44 #x18 "A through a matrix of 4 rows of 4" (agal-rows 4 4))
(defagal m34 #x19 "A through a matrix of 3 rows of 4" (agal-rows 3 4))

(defagal ddx #x1A "How much A changes to the next pixel in x" (dst (shade-derivative cpu (src1) 0)))
(defagal ddy #x1B "How much A changes to the next pixel in y" (dst (shade-derivative cpu (src1) 1)))

;;; SH-IFS counts the open blocks whose code does not run; it is 0 while instructions run (AGAL-STEP).
(defmacro defif (name opcode doc expr)
  `(defagal ,name ,opcode ,doc
     (let ((x (src1)) (y (src2)) (all 1))
       (declare (type vec4 x y) (type u32 all))
       (dotimes (i 4)
         (let ((a (vec4-ref x i)) (b (vec4-ref y i)))
           (declare (type u32 a b))
           (when (/= ,expr 1) (setq all 0))))
       (when (= all 0) (setf (sh-ifs cpu) 1)))))
(defif ife #x1C "Run the block if each component of A is that of B" (feq :f32 a b))
(defif ine #x1D "Run the block if no component of A is that of B" (- 1 (feq :f32 a b)))
(defif ifg #x1E "Run the block if A > B in each component" (flt :f32 b a))
(defif ifl #x1F "Run the block if A < B in each component" (flt :f32 a b))
(defagal els #x20 "The block for the other case" (setf (sh-ifs cpu) 1))
(defagal eif #x21 "The end of the block")

(defagal kil #x27 "Drop the pixel if A < 0"
  (when (= (flt :f32 (vec4-ref (src1) 0) 0) 1) (setf (sh-killed cpu) 1)))

(defagal tex #x28 "The texture of the sampler at A"
  (let* ((c (src1)) (bias (sext 8 (ldb (byte 8 16) s2))))
    (declare (type vec4 c) (type s32 bias))
    (dst (shade-sample cpu (ldb (byte 4 0) s2)
                       (if (= (ldb (byte 4 44) s2) 1)
                           (gfx-code shade-dim dim-cube)
                           (gfx-code shade-dim dim-2d))
                       c (gfx-code shade-lod bias)
                       (fdiv :f32 :rne (int-to-f :f32 :rne bias) (fconst :f32 8.0))
                       (shade-derivative cpu c 0) (shade-derivative cpu c 1) 0))))

(def2 sge #x29 "1 where A >= B, or 0" (if (= (fle :f32 b a) 1) (fconst :f32 1.0) 0))
(def2 slt #x2A "1 where A < B, or 0" (if (= (flt :f32 a b) 1) (fconst :f32 1.0) 0))
(def2 seq #x2C "1 where A = B, or 0" (if (= (feq :f32 a b) 1) (fconst :f32 1.0) 0))
(def2 sne #x2D "0 where A = B, or 1" (if (= (feq :f32 a b) 1) 0 (fconst :f32 1.0)))

(define-executor agal-execute agal)

;;; ---- assembling (compile time: tests) ----------------------------------------------------------

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defparameter *agal-types* '((:a . 0) (:c . 1) (:t . 2) (:o . 3) (:v . 4) (:s . 5) (:d . 6)))

  (defun agal-swizzle (s)
    "\"xyzw\", where the last letter counts for those that are not there -> the field"
    (loop with v = 0 for k below 4
          do (setq v (logior v (ash (position (char s (min k (- (length s) 1))) "xyzw") (* 2 k))))
          finally (return v)))

  (defun agal-source (x)
    "(TYPE N [SWIZZLE]), (:at TYPE N COMPONENT OFFSET [SWIZZLE]) or (:s N option...) -> the 64 bits"
    (cond
      ((null x) 0)
      ((eq (first x) :at)
       (destructuring-bind (type n comp off &optional (swz "xyzw")) (rest x)
         (logior n (ash off 16) (ash (agal-swizzle swz) 24) (ash 1 32) (ash (cdr (assoc type *agal-types*)) 40)
                 (ash (position (char comp 0) "xyzw") 48) (ash 1 63))))
      ((eq (first x) :s)
       (destructuring-bind (n &key (dim 0) (special 0) (wrap 0) (mip 0) (filter 0) (bias 0)) (rest x)
         (logior n (ash (logand bias 255) 16) (ash 5 32) (ash dim 44) (ash special 48) (ash wrap 52) (ash mip 56)
                 (ash filter 60))))
      (t (logior (second x) (ash (agal-swizzle (or (third x) "xyzw")) 24)
                 (ash (cdr (assoc (first x) *agal-types*)) 32)))))

  (defun agal-dest (x)
    "(TYPE N [MASK]) -> the 32 bits"
    (if (null x)
        0
        (logior (second x) (ash (loop for c across (or (third x) "xyzw") sum (ash 1 (position c "xyzw"))) 16)
                (ash (cdr (assoc (first x) *agal-types*)) 24))))

  (defun agal-assemble (stage tokens &key (version 1))
    "the bytes of the program of STAGE, :VERTEX or :FRAGMENT, with TOKENS (NAME DEST SOURCE1 SOURCE2), where
     NAME can be the number of an opcode"
    (flet ((le (v n) (loop for i below n collect (ldb (byte 8 (* 8 i)) v))))
      (append (list #xA0) (le version 4) (list #xA1 (if (eq stage :vertex) 0 1))
              (loop for (name dest s1 s2) in tokens
                    append (le (if (integerp name)
                                   (logior name (ash (agal-dest dest) 32) (ash (agal-source s1) 64)
                                           (ash (agal-source s2) 128))
                                   (isa-encode 'agal name :d (agal-dest dest) :s1 (agal-source s1)
                                               :s2 (agal-source s2)))
                               +agal-token+))))))
