;;;; exec.lisp - the AGX shader ISA as a guest: a SIMD group's 32 threads, their registers, and each instruction's meaning.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The state ([APPLEGPU] applegpu.py's corestate, [MESAAGX] AGX2.xml): each thread has 256 16-bit halves of
;;;; registers (r0 is halves 0 and 1; r0l, half 0, is the nesting counter of the control flow) and an
;;;; execution bit; the SIMD group shares 512 halves of uniform registers and the program counter. A thread
;;;; is live from its launch to the group's stop. An instruction runs in one of three ways (DEFAGXSEM):
;;;;   :lane  on each live thread whose execution bit is 1 (the ALU, memory)
;;;;   :live  on each live thread (the control flow: if, else, while, pop_exec set r0l, then the execution bit
;;;;          is r0l = 0, as applegpu's pseudocode says)
;;;;   :once  once for the group (jumps on the execution bits, wait, stop, barriers)
;;;; Its operands read and write through the tables (gen/isa.lisp): the case of the operand's encoding its bits
;;;; match, its size (16, 32 or 64 bits from the size32 and size64 modifiers or the case's size property), and
;;;; its extension (a set sx modifier, a clear zx modifier or a "signed" immediate sign-extends, else 0
;;;; extends). The bodies use (src N) (src-sext N) (src-bits N) (dst N V) (mod NAME) (imm NAME), and for an
;;;; operand of one case (opnd-val KEY N) (opnd-mod KEY N NAME), KEY :dests or :srcs.
;;;;
;;;; An alias (shl, shr, ...) is its base instruction with fixed parts: it runs the base's meaning on the base's
;;;; operands, unless it has its own (uniform_store, update_exec). An instruction with no meaning here, an
;;;; operand case or a modifier value the bodies do not give is refused: the group stops, and the first refusal
;;;; is kept (*AGX-REFUSAL*: its code, *AGX-REFUSAL-ARG*: the instruction's index or the value) and counted
;;;; (*AGX-REFUSALS*). (agx-insns-not-described) lists the instructions without a meaning.
;;;; UNVERIFIED: no run on Apple hardware; the meanings are applegpu's pseudocode where Mesa gives none.

(in-package :isa.agx)

(defisa agx :width 128 :endian :little :state agx
  :doc "Apple AGX (G13) shaders, from Mesa's AGX2.xml and applegpu's semantics")

(defconstant +agx-simd+ 32)

;;; one thread
(defstruct (agx (:conc-name agx-))
  (r (make-array 256 :element-type '(unsigned-byte 16) :initial-element 0)
   :type (simple-array (unsigned-byte 16) (256)))
  (live 0 :type (unsigned-byte 1))
  (exec 0 :type (unsigned-byte 1))
  ;; the special registers mfsr reads, by number (the "sr" enumeration); *AGX-SR-KNOWN* says which are given
  (srs (make-array 128 :element-type '(unsigned-byte 32) :initial-element 0)
   :type (simple-array (unsigned-byte 32) (128))))

(declaim (type (simple-array (unsigned-byte 16) (512)) *agx-uniforms*)
         (type (simple-array agx (32)) *agx-lanes*)
         (type (unsigned-byte 32) *agx-refusal* *agx-refusals* *agx-steps*)
         (type (unsigned-byte 64) *agx-refusal-arg*))
(defvar *agx-uniforms* (make-array 512 :element-type '(unsigned-byte 16) :initial-element 0))
(defvar *agx-lanes* (let ((v (make-array 32))) (dotimes (i 32 v) (setf (aref v i) (make-agx)))))
(defvar *agx-refusal* 0)
(defvar *agx-refusal-arg* 0)
(defvar *agx-refusals* 0)
(defvar *agx-steps* 0)
(defmacro agx-u (cpu) (declare (ignore cpu)) '*agx-uniforms*)

;;; the register files (docs/norm.md, topic 1): halves, as the encodings count them
(defregs agx
  (gpr :count 256 :width 16 :role :gpr :slot agx-r)
  (uniform :count 512 :width 16 :slot agx-u :uniform t))

;;; what is refused, by code
(defconstant +agx-refuse-insn+ 1)        ; an instruction with no meaning here: the arg is its index
(defconstant +agx-refuse-illegal+ 2)     ; no instruction matches: the arg is the pc
(defconstant +agx-refuse-operand+ 3)     ; an operand's bits match no case the bodies give
(defconstant +agx-refuse-sr+ 4)          ; a special register the launch does not give: the arg is its number
(defconstant +agx-refuse-saturate+ 5)    ; iadd's or imadd's saturation
(defconstant +agx-refuse-format+ 6)      ; a load's or store's format other than i8, i16, i32 or f16's bits
(defconstant +agx-refuse-short+ 7)       ; a load or store in its short form (no mask)
(defconstant +agx-refuse-cond+ 8)        ; a compare's condition 3
(defconstant +agx-refuse-steps+ 9)       ; the group ran past its step limit
(defconstant +agx-refuse-barrier+ 10)    ; a threadgroup barrier with more than one SIMD group a group
(defconstant +agx-refuse-imm-sx+ 11)     ; sx on an immediate (Mesa never sets it, nothing says what it does)
(defconstant +agx-refuse-shift+ 12)      ; a shift modifier past lsl 4

(defun agx-refuse (code arg)
  (declare (type (unsigned-byte 32) code) (type (unsigned-byte 64) arg))
  (when (= *agx-refusal* 0) (setq *agx-refusal* code *agx-refusal-arg* arg))
  (setq *agx-refusals* (wrap 32 (1+ *agx-refusals*))))

;;; ---- registers by halves

(defun agx-gpr-read (cpu idx n)
  "N halves (1, 2 or 4) from half IDX, the first the lowest"
  (declare (type agx cpu) (type (unsigned-byte 32) idx n))
  (with-isa (agx)
    (let ((v 0))
      (declare (type (unsigned-byte 64) v))
      (dotimes (k n v) (setq v (logior v (ash (the (unsigned-byte 64) (reg gpr (logand (+ idx k) 255))) (* 16 k))))))))

(defun agx-gpr-write (cpu idx n v)
  (declare (type agx cpu) (type (unsigned-byte 32) idx n) (type (unsigned-byte 64) v))
  (with-isa (agx)
    (dotimes (k n) (set-reg gpr (logand (+ idx k) 255) (ldb (byte 16 (* 16 k)) v)))))

(defun agx-uni-read (cpu idx n)
  (declare (type agx cpu) (type (unsigned-byte 32) idx n) (ignorable cpu))
  (with-isa (agx)
    (let ((v 0))
      (declare (type (unsigned-byte 64) v))
      (dotimes (k n v) (setq v (logior v (ash (the (unsigned-byte 64) (reg uniform (logand (+ idx k) 511))) (* 16 k))))))))

(defun agx-uni-write (cpu idx n v)
  (declare (type agx cpu) (type (unsigned-byte 32) idx n) (type (unsigned-byte 64) v) (ignorable cpu))
  (with-isa (agx)
    (dotimes (k n) (set-reg uniform (logand (+ idx k) 511) (ldb (byte 16 (* 16 k)) v)))))

(defun agx-sext64 (v bits)
  "V's low BITS bits sign-extended to 64 bits"
  (declare (type (unsigned-byte 64) v) (type (unsigned-byte 32) bits))
  (if (>= bits 64) v (wrap 64 (sext bits (ldb (byte bits 0) v)))))

;;; ---- the special registers a launch gives (cdm.lisp fills them)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defparameter *agx-sr-given*
    '("threadgroup_in_grid_x" "threadgroup_in_grid_y" "threadgroup_in_grid_z"
      "threads_per_threadgroup_x" "threads_per_threadgroup_y" "threads_per_threadgroup_z"
      "dispatch_threads_per_threadgroup_x" "dispatch_threads_per_threadgroup_y" "dispatch_threads_per_threadgroup_z"
      "thread_in_threadgroup_x" "thread_in_threadgroup_y" "thread_in_threadgroup_z" "thread_index_in_threadgroup"
      "thread_index_in_simdgroup" "simdgroup_index_in_threadgroup" "thread_in_grid_x" "thread_in_grid_y"
      "thread_in_grid_z")
    "the special registers of a compute launch the guest gives each thread")
  (defun agx-sr-mask ()
    (reduce #'logior (mapcar (lambda (n) (ash 1 (agx-enum-value "sr" n))) *agx-sr-given*))))

(defmacro agx-sr-number (name) (agx-enum-value "sr" name))
(defmacro agx-sr-given-mask () (agx-sr-mask))

(defun agx-sr (cpu n)
  (declare (type agx cpu) (type (unsigned-byte 32) n))
  (if (logbitp (logand n 127) (agx-sr-given-mask))
      (aref (agx-srs cpu) (logand n 127))
      (progn (agx-refuse +agx-refuse-sr+ n) 0)))

;;; ---- a compare (the "icond" enumeration: bits 0-1 the test, bit 2 signed, bit 3 the inverse)

(defun agx-icmp (c a asz b bsz)
  "1 when A (ASZ bits) and B (BSZ bits) compare as condition C, else 0"
  (declare (type (unsigned-byte 32) c asz bsz) (type (unsigned-byte 64) a b))
  (let* ((signed (logbitp 2 c))
         (x (if signed (sext asz (ldb (byte asz 0) a)) (ldb (byte asz 0) a)))
         (y (if signed (sext bsz (ldb (byte bsz 0) b)) (ldb (byte bsz 0) b)))
         (op (logand c 3))
         (r (cond ((= op 0) (= x y)) ((= op 1) (< x y)) ((= op 2) (> x y))
                  (t (agx-refuse +agx-refuse-cond+ c) nil))))
    (if (logbitp 3 c) (if r 0 1) (if r 1 0))))

;;; ---- the meanings: a registry the executor's dispatch reads when the kit is built

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defvar *agx-sems* nil "((name kind body) ...)")

  (defun agx-sem (name) (find name *agx-sems* :key #'first :test #'string=))
  (defun agx-sem-names () (sort (mapcar #'first *agx-sems*) #'string<))

  (defun agx-alias-base (spec)
    "the instruction an alias specialises: the most specific non-alias whose fixed bits the alias's include"
    (destructuring-bind (amask . aval) (agx-prop spec :exact)
      (let ((best nil))
        (dolist (s (agx-insn-list) best)
          (unless (or (agx-prop s :alias) (eq s spec))
            (destructuring-bind (m . v) (agx-prop s :exact)
              (when (and (= (logand amask m) m) (= (logand aval m) v)
                         (equal (agx-prop s :lengths) (agx-prop spec :lengths))
                         (or (null best) (> (logcount m) (logcount (car (agx-prop best :exact))))))
                (setq best s))))))))

  (defun agx-exec-spec (spec)
    "the spec whose meaning and operands SPEC runs with, or nil"
    (cond ((agx-sem (first spec)) spec)
          ((agx-prop spec :alias)
           (let ((b (agx-alias-base spec))) (and b (agx-sem (first b)) b)))
          (t nil)))

  (defun agx-insns-not-described ()
    (loop for s in (agx-insn-list) unless (agx-exec-spec s) collect (first s)))

  ;; ---- an operand's forms

  (defun agx-case-kind (c)
    (let ((n (first (getf c :imm))))
      (cond ((string= n "reg") :reg) ((string= n "uniform") :uniform) ((string= n "imm") :imm)
            (t (error "AGX operand case of immediate ~S: no kind" n)))))

  (defun agx-case-mod (c name) (find name (getf c :mods) :key #'first :test #'string=))

  (defun agx-case-size-form (c o)
    (let ((ps (agx-size-of-props (getf c :props)))
          (m64 (agx-case-mod c "size64")) (m32 (agx-case-mod c "size32")))
      (let ((base (or ps (if (eq (agx-case-kind c) :imm) 16 16))))
        (when m32 (setq base `(if (= ,(agx-extract-form o (third m32)) 1) 32 ,base)))
        (when m64 (setq base `(if (= ,(agx-extract-form o (third m64)) 1) 64 ,base)))
        base)))

  (defun agx-case-index-form (c o)
    "the immediate of case C (the register's half, the uniform's half, the value), shifted"
    (let* ((imm (getf c :imm)) (f (agx-extract-form o (fourth imm))))
      (if (= (third imm) 0) f `(ash ,f ,(third imm)))))

  (defun agx-case-value-form (c o)
    "the case's value read zero-extended (64 bits)"
    (let ((idx (agx-case-index-form c o)) (size (agx-case-size-form c o)))
      (ecase (agx-case-kind c)
        (:reg `(agx-gpr-read cpu ,idx (floor ,size 16)))
        (:uniform `(agx-uni-read cpu ,idx (floor ,size 16)))
        (:imm idx))))

  (defun agx-case-sext-p-form (c o)
    "a form true when the case's value sign-extends"
    (let ((sx (agx-case-mod c "sx")) (zx (agx-case-mod c "zx")) (imm (getf c :imm)))
      (cond ((and sx (eq (agx-case-kind c) :imm))
             `(if (= ,(agx-extract-form o (third sx)) 1) (progn (agx-refuse +agx-refuse-imm-sx+ 0) nil) nil))
            (sx `(= ,(agx-extract-form o (third sx)) 1))
            (zx `(= ,(agx-extract-form o (third zx)) 0))
            ((string= (second imm) "signed") t)
            (t nil))))

  (defun agx-case-imm-bits (c) (agx-bits-width (fourth (getf c :imm))))

  (defun agx-operand-of (spec key n)
    (let ((o (nth n (agx-prop spec key))))
      (unless o (error "~A has no ~(~A~) ~D" (first spec) key n))
      o))

  (defun agx-operand-cond (spec key n w per-case)
    "a COND over operand N of KEY of SPEC (from word W): for each case its fixed bits, then (PER-CASE case o)"
    (destructuring-bind (enc bits &rest r) (agx-operand-of spec key n)
      (declare (ignore r))
      (let ((o (gensym "O")))
        `(let ((,o ,(agx-extract-form w bits)))
           (declare (ignorable ,o))
           (cond ,@(mapcar (lambda (c)
                             (destructuring-bind (mask . val) (getf c :exact)
                               `(,(if (= mask 0) t `(= (logand ,o ,mask) ,val)) ,(funcall per-case c o))))
                           (agx-encoding enc))
                 (t (agx-refuse +agx-refuse-operand+ ,(logior (ash n 8) (if (eq key :dests) 0 128))) 0))))))

  (defun agx-src-form (spec n w mode)
    (agx-operand-cond spec :srcs n w
      (lambda (c o)
        (ecase mode
          (:bits (agx-case-size-form c o))
          (:raw (agx-case-value-form c o))
          (:sext (let ((size (if (eq (agx-case-kind c) :imm) (agx-case-imm-bits c) (agx-case-size-form c o))))
                   `(agx-sext64 ,(agx-case-value-form c o) ,size)))
          (:value (let ((p (agx-case-sext-p-form c o))
                        (size (if (eq (agx-case-kind c) :imm) (agx-case-imm-bits c) (agx-case-size-form c o))))
                    (cond ((null p) (agx-case-value-form c o))
                          ((eq p t) `(agx-sext64 ,(agx-case-value-form c o) ,size))
                          (t (let ((v (gensym "V")))
                               `(let ((,v ,(agx-case-value-form c o)))
                                  (if ,p (agx-sext64 ,v ,size) ,v)))))))))))

  (defun agx-dst-form (spec n w value)
    (let ((v (gensym "V")))
      `(let ((,v ,value))
         (declare (type (unsigned-byte 64) ,v))
         ,(agx-operand-cond spec :dests n w
            (lambda (c o)
              (let ((idx (agx-case-index-form c o)) (size (agx-case-size-form c o)))
                (ecase (agx-case-kind c)
                  (:reg `(agx-gpr-write cpu ,idx (floor ,size 16) ,v))
                  (:uniform `(agx-uni-write cpu ,idx (floor ,size 16) ,v)))))))))

  (defun agx-named-form (spec key name w)
    (let ((p (find name (agx-prop spec key) :key #'first :test #'string=)))
      (unless p (error "~A has no ~(~A~) ~S" (first spec) key name))
      (if (eq key :imms)
          (let ((f (agx-extract-form w (fourth p))))
            (cond ((string= (second p) "signed") `(sext ,(agx-bits-width (fourth p)) ,f))
                  ((= (third p) 0) f)
                  (t `(ash ,f ,(third p)))))
          (agx-extract-form w (third p)))))

  (defun agx-one-case (spec key n)
    (let ((cs (agx-encoding (first (agx-operand-of spec key n)))))
      (unless (every (lambda (c) (equal (getf c :imm) (getf (first cs) :imm))) cs)
        (error "~A's ~(~A~) ~D has ~D cases of other immediates: OPND-VAL takes one" (first spec) key n (length cs)))
      (first cs)))

  (defun agx-sem-expand (form spec w)
    "FORM with the operand accessors of SPEC's word W put in"
    (cond ((atom form) form)
          ((eq (first form) 'quote) form)
          ((member (first form) '(src src-sext src-bits src-raw))
           (agx-src-form spec (second form) w (ecase (first form) (src :value) (src-sext :sext) (src-bits :bits) (src-raw :raw))))
          ((eq (first form) 'dst) (agx-dst-form spec (second form) w (agx-sem-expand (third form) spec w)))
          ((eq (first form) 'mod) (agx-named-form spec :mods (second form) w))
          ((eq (first form) 'imm) (agx-named-form spec :imms (second form) w))
          ((eq (first form) 'has-mod)
           (if (find (second form) (agx-prop spec :mods) :key #'first :test #'string=) t nil))
          ((eq (first form) 'opnd-val)
           (destructuring-bind (key n) (rest form)
             (let ((c (agx-one-case spec key n)) (o (gensym "O")))
               `(let ((,o ,(agx-extract-form w (second (agx-operand-of spec key n)))))
                  (declare (ignorable ,o))
                  ,(agx-case-index-form c o)))))
          ((eq (first form) 'opnd-mod)
           (destructuring-bind (key n name) (rest form)
             (let* ((c (agx-one-case spec key n)) (m (agx-case-mod c name)) (o (gensym "O")))
               (unless m (error "~A's ~(~A~) ~D has no modifier ~S" (first spec) key n name))
               `(let ((,o ,(agx-extract-form w (second (agx-operand-of spec key n)))))
                  ,(agx-extract-form o (third m))))))
          (t (mapcar (lambda (x) (agx-sem-expand x spec w)) form)))))

(defmacro defagxsem (name kind &body body)
  "the meaning of instruction NAME (gen/isa.lisp), run as KIND (:lane :live :once)"
  (agx-insn name)
  (unless (member kind '(:lane :live :once)) (error "DEFAGXSEM ~A: kind ~S" name kind))
  `(eval-when (:compile-toplevel :load-toplevel :execute)
     (setq *agx-sems* (cons '(,name ,kind ,body) (remove ,name *agx-sems* :key #'first :test #'string=)))
     ,name))

;;; ---- the meanings

(defun agx-shift-amount (s)
  "the shift modifier's left shift (the \"shift\" enumeration: 0 to lsl 4)"
  (declare (type (unsigned-byte 32) s))
  (if (> s 4) (progn (agx-refuse +agx-refuse-shift+ s) 0) s))

(defun agx-bitmask (m)
  "the bitfield instructions' mask of M bits, 0 for all 32"
  (declare (type (unsigned-byte 32) m))
  (if (= m 0) #xFFFFFFFF (1- (ash 1 m))))

(defun agx-shl64 (v s)
  (declare (type (unsigned-byte 64) v) (type (unsigned-byte 32) s))
  (if (>= s 64) 0 (wrap 64 (ash v s))))

(defun agx-shr64 (v s)
  (declare (type (unsigned-byte 64) v) (type (unsigned-byte 32) s))
  (if (>= s 64) 0 (ash v (- s))))

(defagxsem "mfsr" :lane (dst 0 (agx-sr cpu (mod "sr"))))
(defagxsem "ldimm16" :lane (dst 0 (imm "imm")))
(defagxsem "ldimm32" :lane (dst 0 (imm "imm")))

;; iadd: A + (B << shift); isub: A - (B << shift); imadd: A * B + (C << shift); imsub: A * B - (C << shift)
(defagxsem "iadd" :lane
  (when (= (mod "saturate") 1) (agx-refuse +agx-refuse-saturate+ 0))
  (dst 0 (wrap 64 (+ (src 0) (agx-shl64 (src 1) (agx-shift-amount (mod "shift")))))))
(defagxsem "isub" :lane
  (when (= (mod "saturate") 1) (agx-refuse +agx-refuse-saturate+ 0))
  (dst 0 (wrap 64 (- (src 0) (agx-shl64 (src 1) (agx-shift-amount (mod "shift")))))))
(defagxsem "imadd" :lane
  (when (= (mod "saturate") 1) (agx-refuse +agx-refuse-saturate+ 0))
  (dst 0 (wrap 64 (+ (wrap 64 (* (src 0) (src 1))) (agx-shl64 (src 2) (agx-shift-amount (mod "shift")))))))
(defagxsem "imsub" :lane
  (when (= (mod "saturate") 1) (agx-refuse +agx-refuse-saturate+ 0))
  (dst 0 (wrap 64 (- (wrap 64 (* (src 0) (src 1))) (agx-shl64 (src 2) (agx-shift-amount (mod "shift")))))))

;; the bitfield instructions on 32 bits, the shift (C & #x7F), the mask of "bitmask" bits (applegpu)
(defagxsem "bfi" :lane
  (let ((s (logand (src 2) #x7F)) (m (agx-bitmask (imm "bitmask"))))
    (dst 0 (logand #xFFFFFFFF (logior (logand (src 0) (lognot (agx-shl64 m s))) (agx-shl64 (logand (src 1) m) s))))))
(defagxsem "bfeil" :lane
  (let ((s (logand (src 2) #x7F)) (m (agx-bitmask (imm "bitmask"))))
    (dst 0 (logand #xFFFFFFFF (logior (logand (src 0) (lognot m)) (logand (agx-shr64 (src 1) s) m))))))
(defagxsem "extr" :lane
  (let ((s (logand (src 2) #x7F)) (m (agx-bitmask (imm "bitmask"))))
    (dst 0 (logand (agx-shr64 (logior (logand (src 0) #xFFFFFFFF) (ash (logand (src 1) #xFFFFFFFF) 32)) s) m))))
(defagxsem "asr" :lane
  (let ((s (logand (src 1) #x7F)))
    (dst 0 (wrap 64 (ash (sext 64 (src-sext 0)) (- (min s 63)))))))

;; the bit operations of two sources (the "binbitop" group) and one (the "unbitop" group)
(defagxsem "mov" :lane (dst 0 (src 0)))
(defagxsem "mov_a" :lane (dst 0 (src 0)))
(defagxsem "not" :lane (dst 0 (wrap 64 (lognot (src 0)))))
(defagxsem "not_a" :lane (dst 0 (wrap 64 (lognot (src 0)))))
(defagxsem "zero" :lane (dst 0 0))
(defagxsem "one" :lane (dst 0 #xFFFFFFFFFFFFFFFF))
(defagxsem "and" :lane (dst 0 (logand (src 0) (src 1))))
(defagxsem "or" :lane (dst 0 (logior (src 0) (src 1))))
(defagxsem "xor" :lane (dst 0 (logxor (src 0) (src 1))))
(defagxsem "nand" :lane (dst 0 (wrap 64 (lognot (logand (src 0) (src 1))))))
(defagxsem "nor" :lane (dst 0 (wrap 64 (lognot (logior (src 0) (src 1))))))
(defagxsem "xnor" :lane (dst 0 (wrap 64 (lognot (logxor (src 0) (src 1))))))
(defagxsem "andn1" :lane (dst 0 (logand (wrap 64 (lognot (src 0))) (src 1))))
(defagxsem "andn2" :lane (dst 0 (logand (src 0) (wrap 64 (lognot (src 1))))))
(defagxsem "orn1" :lane (dst 0 (logior (wrap 64 (lognot (src 0))) (src 1))))
(defagxsem "orn2" :lane (dst 0 (logior (src 0) (wrap 64 (lognot (src 1))))))

;; csel: C or D by the compare of A and B
(defagxsem "icsel" :lane
  (dst 0 (if (= (agx-icmp (mod "condition") (src-raw 0) (src-bits 0) (src-raw 1) (src-bits 1)) 1) (src 2) (src 3))))

;; the control flow on r0l ([APPLEGPU] applegpu.py: IfICmp, ElseICmp, WhileICmp, PopExec)
(defun agx-set-r0l (cpu v)
  (declare (type agx cpu) (type (unsigned-byte 32) v))
  (with-isa (agx)
    (set-reg gpr 0 (logand v #xFFFF))
    (setf (agx-exec cpu) (if (= (reg gpr 0) 0) 1 0))))

(defun agx-r0l (cpu)
  (declare (type agx cpu))
  (with-isa (agx) (reg gpr 0)))

(defagxsem "if_icmp" :live
  (let ((v (agx-r0l cpu)) (n (imm "nest")))
    (agx-set-r0l cpu (cond ((/= v 0) (+ v n))
                           ((= (agx-icmp (mod "cond") (src-raw 0) (src-bits 0) (src-raw 1) (src-bits 1)) 0) 1)
                           (t v)))))
(defagxsem "else_icmp" :live
  (let ((v (agx-r0l cpu)) (n (imm "nest")))
    (agx-set-r0l cpu (cond ((= v 0) n)
                           ((= v 1) (if (= (agx-icmp (mod "cond") (src-raw 0) (src-bits 0) (src-raw 1) (src-bits 1)) 1) 0 1))
                           (t v)))))
(defagxsem "while_icmp" :live
  (let ((v (agx-r0l cpu)) (n (imm "nest")))
    (agx-set-r0l cpu (if (< v n)
                         (if (= (agx-icmp (mod "cond") (src-raw 0) (src-bits 0) (src-raw 1) (src-bits 1)) 1) 0 n)
                         v))))
(defagxsem "pop_exec" :live
  (let ((v (agx-r0l cpu)) (n (imm "nest")))
    (agx-set-r0l cpu (if (> v n) (- v n) 0))))
(defagxsem "update_exec" :live (agx-set-r0l cpu (agx-r0l cpu)))

;; jumps on the group's execution bits: pc + offset (signed 32 bits, from this instruction)
(defagxsem "jmp_any" :once (when (agx-any-exec) (setq next (wrap 64 (+ pc (imm "offset"))))))
(defagxsem "jmp_none" :once (unless (agx-any-exec) (setq next (wrap 64 (+ pc (imm "offset"))))))

;; the scoreboard's wait: every load is done when it runs here
(defagxsem "wait" :once nil)
(defagxsem "stop" :once (agx-stop-all) (setq next 0))

;; the barriers: a group runs alone, its memory is coherent (cdm.lisp refuses a threadgroup of two SIMD groups
;; or more when the shader has a threadgroup barrier)
(defagxsem "barrier" :once (when (> *agx-simdgroups* 1) (agx-refuse +agx-refuse-barrier+ *agx-simdgroups*)))
(defagxsem "memory_barrier" :once nil)
(defagxsem "memory_barrier_2" :once nil)
(defagxsem "memory_barrier_3" :once nil)
(defagxsem "device_barrier_1" :once nil)
(defagxsem "device_barrier_2" :once nil)

;; device memory: the address is A + ((O << shift) + i) * the item's size, rounded down to it, for each i of the
;; mask; the values go to (come from) contiguous registers from R, 16 or 32 bits each (applegpu's
;; DeviceLoadInstructionDesc); a shift of 3 counts as 2
(defun agx-item-bytes (format)
  (declare (type (unsigned-byte 32) format))
  (cond ((= format 0) 1) ((= format 1) 2) ((= format 2) 4) ((= format 3) 2)
        (t (agx-refuse +agx-refuse-format+ format) 0)))

(defun agx-mem (cpu store base off shift format mask r size32)
  "a device load (STORE 0) or store (1) of thread CPU"
  (declare (type agx cpu) (type (unsigned-byte 64) base off) (type (unsigned-byte 32) store shift format mask r size32))
  (let* ((item (agx-item-bytes format)) (sh (if (= shift 3) 2 shift)) (halves (if (= size32 1) 2 1)) (k 0))
    (declare (type (unsigned-byte 32) item k))
    (cond ((= mask 0) (agx-refuse +agx-refuse-short+ 0))
          ((= item 0) nil)
          ((and (= item 4) (= size32 0)) (agx-refuse +agx-refuse-format+ format))
          (t (dotimes (i 4)
               (when (logbitp i mask)
                 (let ((a (logand (wrap 64 (+ base (wrap 64 (* (wrap 64 (+ (agx-shl64 off sh) i)) item))))
                                  (wrap 64 (lognot (- item 1))))))
                   (if (= store 1)
                       (agx-vm-write a item (agx-gpr-read cpu (+ r (* k halves)) halves))
                       (agx-gpr-write cpu (+ r (* k halves)) halves (agx-vm-read a item))))
                 (incf k)))))))

(defagxsem "load" :lane
  (agx-mem cpu 0 (src 0) (src 1) (mod "shift") (mod "format") (mod "mask") (opnd-val :dests 0)
           (opnd-mod :dests 0 "size32")))
(defagxsem "store" :lane
  (agx-mem cpu 1 (src 1) (src 2) (mod "shift") (mod "format") (mod "mask") (opnd-val :srcs 0)
           (opnd-mod :srcs 0 "size32")))

;; a register's halves to the uniform registers: as many halves as the mask has bits (Mesa's agx_pack.c: a
;; uniform store is 16-bit, its mask the halves)
(defagxsem "uniform_store" :lane
  (let ((n (logcount (logand (ash w -52) 15))) (u (opnd-val :dests 0)) (r (opnd-val :srcs 0)))
    (agx-uni-write cpu u n (agx-gpr-read cpu r n))))

;;; ---- the executor

(declaim (type (unsigned-byte 32) *agx-simdgroups*))
(defvar *agx-simdgroups* 1 "the SIMD groups of the threadgroup that runs (cdm.lisp)")

(defun agx-any-exec ()
  (let ((r nil))
    (dotimes (l +agx-simd+ r)
      (let ((cpu (aref *agx-lanes* l)))
        (when (and (= (agx-live cpu) 1) (= (agx-exec cpu) 1)) (setq r t))))))

(defun agx-stop-all ()
  (dotimes (l +agx-simd+) (setf (agx-live (aref *agx-lanes* l)) 0)))

(defun agx-fetch (pc)
  "the 16 bytes at PC, the longest instruction and more, as one little-endian integer"
  (declare (type (unsigned-byte 64) pc))
  (logior (agx-vm-read32u pc)
          (ash (the (unsigned-byte 128) (agx-vm-read32u (wrap 64 (+ pc 4)))) 32)
          (ash (the (unsigned-byte 128) (agx-vm-read32u (wrap 64 (+ pc 8)))) 64)
          (ash (the (unsigned-byte 128) (agx-vm-read32u (wrap 64 (+ pc 12)))) 96)))

(defmacro agx-dispatch (index w next)
  "run instruction INDEX of word W on the group: the next pc (NEXT unless a jump or stop says otherwise). The
   bodies read the word as W and the instruction's address as PC, the caller's variables"
  `(let ((next ,next))
     (declare (type (unsigned-byte 64) next))
     (case ,index
       ,@(loop for s in (agx-insn-list) for i from 0
               for es = (agx-exec-spec s)
               when es
                 collect (destructuring-bind (kind body) (rest (agx-sem (first es)))
                           (let ((b (agx-sem-expand `(progn ,@body) es w)))
                             `(,i ,(ecase kind
                                     (:once b)
                                     (:lane `(dotimes (l +agx-simd+)
                                               (let ((cpu (aref *agx-lanes* l)))
                                                 (when (and (= (agx-live cpu) 1) (= (agx-exec cpu) 1)) ,b))))
                                     (:live `(dotimes (l +agx-simd+)
                                               (let ((cpu (aref *agx-lanes* l)))
                                                 (when (= (agx-live cpu) 1) ,b)))))))))
       (t (agx-refuse +agx-refuse-insn+ ,index) (setq next 0)))
     next))

(defun agx-run-simdgroup (pc limit)
  "run the group's live threads (*AGX-LANES*) from PC until stop, a refusal or LIMIT instructions: 0 when they
   stopped, else the refusal's code"
  (declare (type (unsigned-byte 64) pc) (type (unsigned-byte 32) limit))
  (let ((steps 0) (done 0))
    (declare (type (unsigned-byte 32) steps))
    (loop while (and (= done 0) (/= pc 0) (= *agx-refusal* 0))
          do (if (>= steps limit)
                 (progn (agx-refuse +agx-refuse-steps+ pc) (setq done 1))
                 (let* ((w (agx-fetch pc)) (i (agx-decode-index w)))
                   (incf steps)
                   (if (< i 0)
                       (progn (agx-refuse +agx-refuse-illegal+ pc) (setq done 1))
                       (setq pc (agx-dispatch i w (wrap 64 (+ pc (agx-insn-length i w)))))))))
    (setq *agx-steps* (wrap 32 (+ *agx-steps* steps)))
    *agx-refusal*))
