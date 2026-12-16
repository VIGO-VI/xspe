;;;; gcnairt.lisp - GCN programs onto AIR: a draw's steps, from the plans gcnair made.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; A PAIR's translator: a draw translates the guest's programs when it runs, so this is run-time
;;;; code in the static subset. Emitted code has no functions as values, no symbols, no run-time
;;;; sort or reverse, and no eval-when value, so every build-time number it needs is baked as a
;;;; literal by DEFINE-BUILD-CONSTANT, and a refusal is an integer. The plans and proofs stay
;;;; build-time (guest-gcn.lisp).

(in-package :isel)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (export '(gcn-air-program gcn-air-export gcnair-step gcnair-step4 gcnair-source
            +gcnfmt-exp+ +gcnfmt-mubuf+ +gcnfmt-mimg+ +gcnair-imgload+ +gcnair-imgstore+
            +gcnair-imgsample+ gcnair-sample-op-p *gcnair-user* *gcnair-refused*
            *gcnair-refused-at* *gcnair-steps* *gcnair-outs* *gcnair-used-tex*))

  (defun gcnair-source (x)
    "a plan leaf as a form over the step's SOURCES array: an integer is itself, a register is the
     array's entry at the operand position the plan names, and an unused slot is the zero source"
    (if (integerp x)
        x
        (let ((i (second x)))
          (if (integerp i) `(aref sources ,i) 0)))))

;; the format indices the translator switches on
(define-build-constant +gcnfmt-exp+ (isa.gcn::gcnf-index (isa.gcn::find-gcn-format 'EXP)))
(define-build-constant +gcnfmt-mubuf+ (isa.gcn::gcnf-index (isa.gcn::find-gcn-format 'MUBUF)))
(define-build-constant +gcnfmt-smrd+ (isa.gcn::gcnf-index (isa.gcn::find-gcn-format 'SMRD)))
(define-build-constant +gcnfmt-mimg+ (isa.gcn::gcnf-index (isa.gcn::find-gcn-format 'MIMG)))
(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun gcnair-op-index (name)
    "the index opcode NAME decodes to: GCN has no generic instruction list, so its own op list is
     searched, and -1 says the name is not there"
    (let ((o (find name (isa.gcn::gcn-op-list)
                   :key (lambda (x) (string-upcase (symbol-name (isa.gcn::gcno-name x))))
                   :test #'string=)))
      (if o (isa.gcn::gcno-index o) -1))))

;; the two buffer instructions this slice takes: their two-dword format holds loads and stores
;; alike, so the opcode is what tells them apart (a store read as a load is a silent wrong result)
(define-build-constant +gcnair-bufload+ (gcnair-op-index "BUFFER_LOAD_DWORD"))
(define-build-constant +gcnair-bufstore+ (gcnair-op-index "BUFFER_STORE_DWORD"))
;; S_LOAD_DWORD is the scalar constant-bank load this slice takes; the wider forms and the V#
;; buffer forms are refused by name
(define-build-constant +gcnair-smem-load+ (gcnair-op-index "S_LOAD_DWORD"))
;; IMAGE_LOAD is the MIMG operation this slice takes; stores and samples are refused by name
(define-build-constant +gcnair-imgload+ (gcnair-op-index "IMAGE_LOAD"))
(define-build-constant +gcnair-imgstore+ (gcnair-op-index "IMAGE_STORE"))
(define-build-constant +gcnair-imgsample+ (gcnair-op-index "IMAGE_SAMPLE"))
;; the wider MIMG sample forms [AMDCI] 8.2.4: clamp, explicit level, bias, bias-clamp, level zero.
;; The derivative (_d) and compare (_c) forms stay refused by name
(define-build-constant +gcnair-imgsample-cl+ (gcnair-op-index "IMAGE_SAMPLE_CL"))
(define-build-constant +gcnair-imgsample-l+ (gcnair-op-index "IMAGE_SAMPLE_L"))
(define-build-constant +gcnair-imgsample-b+ (gcnair-op-index "IMAGE_SAMPLE_B"))
(define-build-constant +gcnair-imgsample-b-cl+ (gcnair-op-index "IMAGE_SAMPLE_B_CL"))
(define-build-constant +gcnair-imgsample-lz+ (gcnair-op-index "IMAGE_SAMPLE_LZ"))
;; SOPK: the scalar immediate forms, whose source 0 is the SDST field
(define-build-constant +gcnfmt-sopk+ (isa.gcn::gcnf-index (isa.gcn::find-gcn-format 'SOPK)))
;; VOP3a: the two-dword vector form whose sources are fields of the second word
(define-build-constant +gcnfmt-vop3a+ (isa.gcn::gcnf-index (isa.gcn::find-gcn-format 'VOP3A)))
;; S_ENDPGM's opcode: the one instruction that ends a program and emits nothing
(define-build-constant +gcnair-endpgm+
  (let ((o (find "S_ENDPGM" (isa.gcn::gcn-op-list)
                 :key (lambda (x) (symbol-name (isa.gcn::gcno-name x))) :test #'string=)))
    (if o (isa.gcn::gcno-index o) -1)))

(defun gcnair-sample-op-p (op)
  "1 when OP is a MIMG sample form this translator takes: plain, clamp, level, bias, bias-clamp or
   level zero"
  (declare (type s32 op))
  (if (or (= op +gcnair-imgsample+) (= op +gcnair-imgsample-cl+) (= op +gcnair-imgsample-l+)
          (= op +gcnair-imgsample-b+) (= op +gcnair-imgsample-b-cl+) (= op +gcnair-imgsample-lz+))
      1 0))

;; the same plans as gcnair-plan, at one lane and at four, dispatched on the plan's position
(define-air-emitter gcnair-step gcn-air-tilings (name kind cost ssa plan)
  :params (sh k sources) :source gcnair-source :lanes 1 :kind k
  :coerce gcnair-cast :result-coerce gcnair-uncast)
(define-air-emitter gcnair-step4 gcn-air-tilings (name kind cost ssa plan)
  :params (sh k sources) :source gcnair-source :lanes 4 :kind k
  :coerce gcnair-cast :result-coerce gcnair-uncast)

;; Each tiled opcode's plan position and arithmetic family, as a CASE over the opcode index.
;; Emitted as code, not as a table filled at load time: emitted code runs its defuns, not the
;; top-level SETFs that would have filled an array, so a plain table reads as -1 everywhere.
(eval-when (:compile-toplevel :load-toplevel :execute)
  (defmacro define-plan-tables ()
    (let ((plans nil) (fmts nil) (vecs nil) (screads nil) (i 0))
      (dolist (e (gcn-air-tilings))
        (when (fourth e)
          (let ((sem nil) (any nil))
            (dolist (s (isa.gcn:gcn-sem-list))
              (when (string= (symbol-name (isa.gcn:gcns-name s))
                             (symbol-name (first e)))
                (setq sem s)))
            ;; an opcode name can have more than one encoding (VOP2 and VOP3a are both V_ADD_F32):
            ;; every encoding gets the same plan index
            (dolist (o (isa.gcn::gcn-op-list))
              (when (eq (isa.gcn::gcno-name o) (first e))
                (setq any t)
                (push `(,(isa.gcn::gcno-index o) ,i) plans)
                (push `(,(isa.gcn::gcno-index o) ,(gfmt-of (isa.gcn::gcno-format o))) fmts)
                (push `(,(isa.gcn::gcno-index o)
                        ,(let ((f (string (isa.gcn::gcno-format o))))
                           (cond ((and sem (gcn-air-scc-write-p sem)) 3)
                                 ((char= #\V (char f 0)) 1)
                                 ((or (string= f "SOP1") (string= f "SOP2")) 2)
                                 ((and sem (gcn-air-d-write-p sem)) 2)
                                 (t 0))))
                      vecs)
                (push `(,(isa.gcn::gcno-index o)
                        ,(if (and sem (gcn-air-scc-read-p (isa.gcn:gcns-body sem))) 1 0))
                      screads)))
            (when any (incf i)))))
      `(progn
         (defun gcnair-plan-of (op)
           (declare (type s32 op))
           (case op ,@(nreverse plans) (otherwise -1)))
         (defun gcnair-fmt-of (op)
           (declare (type s32 op))
           (case op ,@(nreverse fmts) (otherwise 255)))
         ;; 1: the instruction writes a VGPR (a VOP format), 2: it writes an SGPR (SOP1/SOP2
         ;; or a SOPK/SOPC with a D write), 3: it writes SCC (a scalar compare), 0: none
         (defun gcnair-reg-of (op)
           (declare (type s32 op))
           (case op ,@(nreverse vecs) (otherwise 0)))
         ;; 1: the plan reads SCC, which this translator has no source path for yet
         (defun gcnair-scc-read-of (op)
           (declare (type s32 op))
           (case op ,@(nreverse screads) (otherwise 0))))))
  (define-plan-tables))

(defparameter *gcnair-vg* (make-array 256 :element-type 'u32 :initial-element 0))
(defparameter *gcnair-sg* (make-array 128 :element-type 'u32 :initial-element 0))
(defvar *gcnair-scc* 0 "the AIR id of SCC, a 0 or 1 u32 the scalar compares write")
(declaim (type (simple-array u32 (16)) *gcnair-user*))
(defparameter *gcnair-user* (make-array 16 :element-type 'u32 :initial-element 0)
  "the user SGPRs (SPI_SHADER_USER_DATA_*_0..15) a caller sets before a program: a V#'s words are
   here, so a buffer load or store addresses the descriptor the guest gave")
(defparameter *gcnair-src* (make-array 4 :element-type 'u32 :initial-element 0))
(defvar *gcnair-refused* 0
  "why the last instruction was refused: 1 unknown format, 2 export target, 3 buffer, 4 a buffer
   instruction that is not a dword load, or one more than its opcode index, 5 an SMRD that is not
   an aligned s_load_dword, 6 no constant bank, 7 an SMRD base that is not the bound bank,
   8 an MIMG operation that is not image_load, image_store or a sample form (plain, cl, l, b,
   b_cl, lz), 9 no texture, 10 a T# base that is not the bound one, 11 no sampler, 12 an S# base
   that is not the bound one")
(defvar *gcnair-used-tex* 0 "1 when the last program read the texture parameter")
(defvar *gcnair-steps* 0 "the steps the last program emitted")
(defvar *gcnair-outs* 0 "the exports the last program emitted")
(defvar *gcnair-refused-at* 0 "the word index of the last refused instruction")

(defun gcnair-vgpr (sh i)
  "the AIR id of VGPR I, a zero constant the first time"
  (declare (type isa.air:air-shader sh) (type u32 i))
  (when (= (aref *gcnair-vg* i) 0)
    (setf (aref *gcnair-vg* i) (isa.air::ais-const-i32 sh 0)))
  (aref *gcnair-vg* i))

(defun gcnair-sgpr (sh i)
  "the AIR id of SGPR I, a zero constant the first time"
  (declare (type isa.air:air-shader sh) (type u32 i))
  (when (= (aref *gcnair-sg* i) 0)
    (setf (aref *gcnair-sg* i) (isa.air::ais-const-i32 sh 0)))
  (aref *gcnair-sg* i))

(defun gcn-air-refuse (why)
  (declare (type u32 why))
  (setq *gcnair-refused* why)
  1)

(defun gcn-air-export (sh lo vals stage)
  "the export whose first word is LO, its four component registers in VALS, in a stage (0 fragment,
   1 vertex): one invocation's RGBA written to the slot the export names. -> (values 1 slot), or
   (values 0 0) for a target this slice has no slot for"
  (declare (type isa.air:air-shader sh) (type u32 lo vals stage))
  (let* ((tgt (ldb (byte 6 4) lo))
         (en (ldb (byte 4 0) lo))
         (slot (cond ((and (= stage 0) (<= tgt 7)) tgt)
                     ((and (= stage 0) (= tgt 8)) 8)
                     ((and (= stage 1) (= tgt 12)) 0)
                     (t 255)))
         (rgba (isa.air::ais-undef sh isa.air::+aty-v4f32+)))
    (declare (type u32 tgt en slot rgba))
    (if (= slot 255)
        (values 0 0)
        (progn
          (dotimes (i 4)
            (when (logbitp i en)
              (setq rgba (isa.air::ais-insertelt
                          sh isa.air::+aty-v4f32+ rgba
                          (isa.air::ais-cast sh isa.air::+aty-f32+ isa.air::+cast-bitcast+
                                             (gcnair-vgpr sh (ldb (byte 8 (* 8 i)) vals)))
                          (isa.air::ais-const-i32 sh i)))))
          (isa.air::ais-out sh slot rgba)
          (values 1 slot)))))

(defun gcnair-buffer-index (sh lo hi)
  "the dword index MUBUF's words LO and HI address: (SOFFSET + OFFSET) of the V# the SGPRs hold,
   plus STRIDE * VADDR at the instruction's IDXEN"
  (declare (type isa.air:air-shader sh) (type u32 lo hi))
  (let* ((off (ldb (byte 12 0) lo))
         (idxen (ldb (byte 1 13) lo))
         (soff (ldb (byte 8 24) hi))
         (vaddr (ldb (byte 8 0) hi))
         (b (isa.air::ais-binop sh isa.air::+aty-i32+ isa.air::+binop-add+
                                (gcnair-sgpr sh soff) (isa.air::ais-const-i32 sh off)))
         (stride (isa.air::ais-binop
                  sh isa.air::+aty-i32+ isa.air::+binop-and+
                  (isa.air::ais-binop
                   sh isa.air::+aty-i32+ isa.air::+binop-lshr+
                   (gcnair-sgpr sh (+ (* 4 (ldb (byte 5 16) hi)) 1))
                   (isa.air::ais-const-i32 sh 16))
                  (isa.air::ais-const-i32 sh #x3FFF)))
         (at (if (= idxen 1)
                 (isa.air::ais-binop
                  sh isa.air::+aty-i32+ isa.air::+binop-add+ b
                  (isa.air::ais-binop sh isa.air::+aty-i32+ isa.air::+binop-mul+
                                      stride (gcnair-vgpr sh vaddr)))
                 b)))
    (declare (type u32 off idxen soff vaddr b stride at))
    (isa.air::ais-binop sh isa.air::+aty-i32+ isa.air::+binop-lshr+
                        at (isa.air::ais-const-i32 sh 2))))


(defun gcn-air-program (sh words n &optional (stage 0) (bank 0) (ety 0) (pty 0) (lanes 1)
                                      (cbank 0) (cbank-sbase 4) (tbank 0) (tbase 2)
                                      (tsample 0) (sbank 0) (ssamp-base 1) (vid 0))
  "SH's module takes N words of a straight-line program: each instruction whose plan exists is
   emitted from its operands, an export becomes the interface's output, a buffer load or store
   reads through BANK, a scalar constant load reads CBANK (the constant bank at the SGPR pair whose
   SBASE field is CBANK-SBASE), and the rest are refused with an integer in *GCNAIR-REFUSED*.
   VID, when set, is the vertex stage's VertexIndex builtin, and becomes v0 as the hardware makes
   it. -> its refusal count (0: every instruction covered), with the counts in *GCNAIR-STEPS* and
   *GCNAIR-OUTS* and the reason for the last refusal in *GCNAIR-REFUSED*: one value, because
   emitted code binds no multiple values"
  (declare (type isa.air:air-shader sh) (type (simple-array u32 (1024)) words)
           (type u32 n stage bank ety pty lanes cbank cbank-sbase tbank tbase tsample sbank
                 ssamp-base vid))
  (dotimes (i 256) (setf (aref *gcnair-vg* i) 0))
  (dotimes (i 128) (setf (aref *gcnair-sg* i) 0))
  (setq *gcnair-scc* (isa.air::ais-const-i32 sh 0))
  (when (/= vid 0) (setf (aref *gcnair-vg* 0) vid))
  (dotimes (i 16)
    (setf (aref *gcnair-sg* i) (isa.air::ais-const-i32 sh (aref *gcnair-user* i))))
  (setq *gcnair-refused* 0 *gcnair-used-tex* 0)
  (let ((k 0) (steps 0) (outs 0) (refused 0))
    (declare (type u32 k steps outs refused))
    (dotimes (pass n)
      (when (< k n)
        (let* ((lo (aref words k))
               (fi (isa.gcn::gcn-format-of lo))
               (size (isa.gcn::gcn-insn-size lo)))
          (declare (type u32 lo size) (type s32 fi))
          (cond
            ((and (= fi +gcnfmt-exp+) (= size 2))
             (multiple-value-bind (ok slot) (gcn-air-export sh lo (aref words (+ k 1)) stage)
               (declare (type u32 ok slot) (ignorable slot))
               (if (= ok 1)
                   (setq outs (+ outs 1))
                   (setq refused (+ refused (gcn-air-refuse 2))))))
            ((and (= fi +gcnfmt-mubuf+) (= size 2))
             (let* ((op (isa.gcn:gcn-decode lo 0))
                    (offen (ldb (byte 1 12) lo))
                    (hi (aref words (+ k 1)))
                    (field (ldb (byte 8 8) hi)))
               (declare (type s32 op) (type u32 offen hi field))
               (cond
                 ((and (/= op +gcnair-bufload+) (/= op +gcnair-bufstore+))
                  (setq refused (+ refused (gcn-air-refuse 4))))
                 ((or (= bank 0) (= offen 1))
                  (setq refused (+ refused (gcn-air-refuse 3))))
                 ;; a load's FIELD is the destination register, a store's the value's
                 ((= op +gcnair-bufload+)
                  (setf (aref *gcnair-vg* field)
                        (isa.air::ais-buffer-load sh bank ety pty
                                                  (gcnair-buffer-index sh lo hi) 0))
                  (setq steps (+ steps 1)))
                 (t
                  (isa.air::ais-buffer-store sh bank ety pty
                                             (gcnair-buffer-index sh lo hi)
                                             (gcnair-vgpr sh field) 0)
                  (setq steps (+ steps 1))))))
            ((= fi +gcnfmt-smrd+)
             (let* ((op (isa.gcn:gcn-decode lo 0))
                    (imm (ldb (byte 1 8) lo))
                    (sbase (ldb (byte 6 9) lo))
                    (sdst (ldb (byte 7 15) lo))
                    (off (ldb (byte 8 0) lo)))
               (declare (type u32 op imm sbase sdst off))
               (cond
                 ((or (/= size 1) (/= op +gcnair-smem-load+) (/= imm 0)
                      (/= (logand off 3) 0))
                  (setq refused (+ refused (gcn-air-refuse 5))))
                 ((= cbank 0)
                  (setq refused (+ refused (gcn-air-refuse 6))))
                 ((/= sbase cbank-sbase)
                  (setq refused (+ refused (gcn-air-refuse 7))))
                 (t
                  (setf (aref *gcnair-sg* sdst)
                        (isa.air::ais-buffer-load
                         sh cbank ety pty (isa.air::ais-const-i32 sh (ash off -2)) 0))
                  (setq steps (+ steps 1))))))
            ((= fi +gcnfmt-mimg+)
             (let* ((op (isa.gcn:gcn-decode lo 0))
                    (hi (aref words (+ k 1)))
                    (dmask (ldb (byte 4 8) lo))
                    (vaddr (ldb (byte 8 0) hi))
                    (vdata (ldb (byte 8 8) hi))
                    (srsrc (ldb (byte 5 16) hi))
                    (ssamp (ldb (byte 5 21) hi)))
               (declare (type u32 op hi dmask vaddr vdata srsrc ssamp))
               (cond
                 ((= (gcnair-sample-op-p op) 1)
                  (cond
                    ((= tsample 0) (setq refused (+ refused (gcn-air-refuse 9))))
                    ((= sbank 0) (setq refused (+ refused (gcn-air-refuse 11))))
                    ((/= srsrc tbase) (setq refused (+ refused (gcn-air-refuse 10))))
                    ((/= ssamp ssamp-base) (setq refused (+ refused (gcn-air-refuse 12))))
                    (t
                     ;; VADDR [AMDCI] 8.2.4: a bias comes before the coordinates, a level comes
                     ;; after them, and the plain and clamp forms hold the coordinates alone
                     (let* ((bias-p (if (or (= op +gcnair-imgsample-b+) (= op +gcnair-imgsample-b-cl+)) 1 0))
                            (lod-p (if (= op +gcnair-imgsample-l+) 1 0))
                            (lz-p (if (= op +gcnair-imgsample-lz+) 1 0))
                            (ix (if (= bias-p 1) (+ vaddr 1) vaddr))
                            (iy (if (= bias-p 1) (+ vaddr 2) (+ vaddr 1)))
                            (x (gcnair-vgpr sh ix))
                            (y (gcnair-vgpr sh iy))
                            (fx (isa.air::ais-cast sh isa.air::+aty-f32+ isa.air::+cast-bitcast+ x))
                            (fy (isa.air::ais-cast sh isa.air::+aty-f32+ isa.air::+cast-bitcast+ y))
                            (u0 (isa.air::ais-undef sh isa.air::+aty-v2f32+))
                            (c0 (isa.air::ais-insertelt sh isa.air::+aty-v2f32+ u0 fx
                                                        (isa.air::ais-const-i32 sh 0)))
                            (coord (isa.air::ais-insertelt sh isa.air::+aty-v2f32+ c0 fy
                                                           (isa.air::ais-const-i32 sh 1)))
                            (res 0))
                       (declare (type u32 bias-p lod-p lz-p ix iy x y fx fy u0 c0 coord res))
                       (cond
                         ((= bias-p 1)
                          (setq res (isa.air::ais-sample-bias
                                      sh tsample sbank coord
                                      (isa.air::ais-cast sh isa.air::+aty-f32+ isa.air::+cast-bitcast+
                                                         (gcnair-vgpr sh vaddr)))))
                         ((= lod-p 1)
                          (setq res (isa.air::ais-sample-lod
                                      sh tsample sbank coord
                                      (isa.air::ais-cast sh isa.air::+aty-f32+ isa.air::+cast-bitcast+
                                                         (gcnair-vgpr sh (+ vaddr 2))))))
                         ((= lz-p 1)
                          (setq res (isa.air::ais-sample-lod sh tsample sbank coord
                                                              (isa.air::ais-const-f32 sh 0))))
                         (t
                          (setq res (isa.air::ais-sample sh tsample sbank coord))))
                       (setq *gcnair-used-tex* 1)
                       (dotimes (i 4)
                         (when (logbitp i dmask)
                           (setf (aref *gcnair-vg* (+ vdata i))
                                 (isa.air::ais-cast
                                  sh isa.air::+aty-i32+ isa.air::+cast-bitcast+
                                  (isa.air::ais-extractelt sh isa.air::+aty-f32+ res
                                                           (isa.air::ais-const-i32 sh i))))))
                       (setq steps (+ steps 1))))))
                 ((or (= op +gcnair-imgload+) (= op +gcnair-imgstore+))
                  (cond
                    ((= tbank 0) (setq refused (+ refused (gcn-air-refuse 9))))
                    ((/= srsrc tbase) (setq refused (+ refused (gcn-air-refuse 10))))
                    (t
                     (let* ((x (gcnair-vgpr sh vaddr))
                            (y (gcnair-vgpr sh (+ vaddr 1)))
                            (undef2 (isa.air::ais-undef sh isa.air::+aty-v2i32+))
                            (h0 (isa.air::ais-insertelt sh isa.air::+aty-v2i32+ undef2 x
                                                        (isa.air::ais-const-i32 sh 0)))
                            (coord (isa.air::ais-insertelt sh isa.air::+aty-v2i32+ h0 y
                                                           (isa.air::ais-const-i32 sh 1))))
                       (declare (type u32 x y undef2 h0 coord))
                       (setq *gcnair-used-tex* 1)
                       (if (= op +gcnair-imgload+)
                           (let* ((zero (isa.air::ais-const-add sh isa.air::+ac-null+
                                                                 isa.air::+aty-v2i32+ 0 0 0 0))
                                  (samp (isa.air::ais-call sh isa.air::+ax-get-read-sampler+
                                                           isa.air::+aty-ptr-i8-const+ 0 0 0 0 0))
                                  (res (isa.air::ais-call sh isa.air::+ax-read-tex2d-u+
                                                          isa.air::+aty-struct-v4i32-i8+ 6
                                                          tbank samp coord zero
                                                          (isa.air::ais-const-i32 sh 0)
                                                          (isa.air::ais-const-i32 sh 3)))
                                  (vec (isa.air::ais-extractval sh isa.air::+aty-v4i32+ res 0)))
                             (declare (type u32 zero samp res vec))
                             (dotimes (i 4)
                               (when (logbitp i dmask)
                                 (setf (aref *gcnair-vg* (+ vdata i))
                                       (isa.air::ais-extractelt sh isa.air::+aty-i32+ vec
                                                                (isa.air::ais-const-i32 sh i))))))
                           (let* ((r0 (isa.air::ais-undef sh isa.air::+aty-v4i32+))
                                  (r1 (isa.air::ais-insertelt sh isa.air::+aty-v4i32+ r0
                                                              (gcnair-vgpr sh vdata)
                                                              (isa.air::ais-const-i32 sh 0)))
                                  (r2 (isa.air::ais-insertelt sh isa.air::+aty-v4i32+ r1
                                                              (gcnair-vgpr sh (+ vdata 1))
                                                              (isa.air::ais-const-i32 sh 1)))
                                  (r3 (isa.air::ais-insertelt sh isa.air::+aty-v4i32+ r2
                                                              (gcnair-vgpr sh (+ vdata 2))
                                                              (isa.air::ais-const-i32 sh 2)))
                                  (texel (isa.air::ais-insertelt sh isa.air::+aty-v4i32+ r3
                                                                 (gcnair-vgpr sh (+ vdata 3))
                                                                 (isa.air::ais-const-i32 sh 3))))
                             (declare (type u32 r0 r1 r2 r3 texel))
                             (isa.air::ais-call sh isa.air::+ax-write-tex2d-u+ isa.air::+aty-void+ 5
                                                tbank coord texel
                                                (isa.air::ais-const-i32 sh 0)
                                                (isa.air::ais-const-i32 sh 3))))
                       (setq steps (+ steps 1))))))
                 (t
                  (setq refused (+ refused (gcn-air-refuse 8)))))))
            ((and (= size 1) (/= fi +gcnfmt-exp+) (/= fi +gcnfmt-mubuf+)
                  (= (isa.gcn:gcn-decode lo 0) +gcnair-endpgm+))
             (setq k n))                ; S_ENDPGM ends the program: nothing to emit, nothing after
            ((and (= fi +gcnfmt-sopk+) (= size 1))
             (let* ((o (isa.gcn:gcn-decode lo 0))
                    (regfile (gcnair-reg-of o))
                    (plan (gcnair-plan-of o))
                    (scread (gcnair-scc-read-of o))
                    (sdst (ldb (byte 7 16) lo))
                    (simm (ldb (byte 16 0) lo))
                    (ok (and (>= plan 0) (= regfile 3) (= scread 0))))
               (declare (type s32 o plan) (type u32 regfile scread sdst simm))
               (when ok
                 (setf (aref *gcnair-src* 0) (gcnair-sgpr sh sdst)
                       (aref *gcnair-src* 1) (isa.air::ais-const-i32 sh simm))
                 (let ((r (gcnair-step sh plan *gcnair-src*)))
                   (declare (type u32 r))
                   (if (= r 0)
                       (setq ok nil)
                       (progn (setq *gcnair-scc* r)
                              (setq steps (+ steps 1))))))
               (unless ok
                 (setq *gcnair-refused-at* k)
                 (setq refused (+ refused (gcn-air-refuse
                                           (if (and (>= o 0) (< o 1024)) (+ 1 o) 1)))))))
            ((and (= fi +gcnfmt-vop3a+) (= size 2))
             (let* ((hi (aref words (+ k 1)))
                    (o (isa.gcn:gcn-decode lo hi))
                    (regfile (gcnair-reg-of o))
                    (fmt (gcnair-fmt-of o))
                    (plan (gcnair-plan-of o))
                    (scread (gcnair-scc-read-of o))
                    (ok (and (>= plan 0) (= regfile 1) (= scread 0)))
                    (dst (if ok (gcn-dst-field fmt lo hi) 255)))
               (declare (type u32 hi fmt dst scread) (type s32 o plan regfile))
               (when (and ok (>= dst 255)) (setq ok nil))
               (when ok
                 (dotimes (i 3)
                   (let ((kind (gcn-operand-kind
                                (gcn-src-field +amd-gfx7+ fmt lo hi 0 i) 0 +amd-gfx7+ 0)))
                     (declare (type u64 kind))
                     (case (ldb (byte 32 32) kind)
                       (0 (setf (aref *gcnair-src* i)
                                (gcnair-vgpr sh (ldb (byte 32 0) kind))))
                       (1 (setf (aref *gcnair-src* i)
                                (gcnair-sgpr sh (ldb (byte 32 0) kind))))
                       (2 (setf (aref *gcnair-src* i)
                                (isa.air::ais-const-i32 sh (ldb (byte 32 0) kind))))
                       (otherwise (setq ok nil)))))
                 (when ok
                   (let ((r (if (= lanes 1)
                                (gcnair-step sh plan *gcnair-src*)
                                (gcnair-step4 sh plan *gcnair-src*))))
                     (declare (type u32 r))
                     (if (= r 0)
                         (setq ok nil)
                         (progn (setf (aref *gcnair-vg* dst) r)
                                (setq steps (+ steps 1)))))))
               (unless ok
                 (setq *gcnair-refused-at* k)
                 (setq refused (+ refused (gcn-air-refuse
                                           (if (and (>= o 0) (< o 1024)) (+ 1 o) 1)))))))
            ((or (< fi 0) (/= size 1))
             (setq refused (+ refused (gcn-air-refuse 1))))
             (t
              (let* ((o (isa.gcn:gcn-decode lo 0))
                     (regfile (gcnair-reg-of o))
                     (fmt (gcnair-fmt-of o))
                     (plan (gcnair-plan-of o))
                     (scread (gcnair-scc-read-of o))
                     (ok (and (< fmt 255) (>= plan 0) (/= regfile 0) (= scread 0)))
                     (dst (if (= regfile 3) 0 (if ok (gcn-dst-field fmt lo 0) 255))))
                (declare (type s32 o fmt dst plan) (type u32 regfile scread))
                (when (and (/= regfile 3) (>= dst 255)) (setq ok nil))
               (when ok
                 (dotimes (i 2)
                   (let ((kind (gcn-operand-kind
                                (gcn-src-field +amd-gfx7+ fmt lo 0 0 i) 0 +amd-gfx7+ 0)))
                     (declare (type u64 kind))
                     (case (ldb (byte 32 32) kind)
                       (0 (setf (aref *gcnair-src* i)
                                (gcnair-vgpr sh (ldb (byte 32 0) kind))))
                       (1 (setf (aref *gcnair-src* i)
                                (gcnair-sgpr sh (ldb (byte 32 0) kind))))
                       (2 (setf (aref *gcnair-src* i)
                                (isa.air::ais-const-i32 sh (ldb (byte 32 0) kind))))
                       (otherwise (setq ok nil)))))
                 (when ok
                   (let ((r (if (= lanes 1)
                                (gcnair-step sh plan *gcnair-src*)
                                (gcnair-step4 sh plan *gcnair-src*))))
                     (declare (type u32 r))
                     (if (= r 0)
                         (setq ok nil)
                         (progn (if (= regfile 2)
                                    (setf (aref *gcnair-sg* dst) r)
                                    (if (= regfile 3)
                                        (setq *gcnair-scc* r)
                                        (setf (aref *gcnair-vg* dst) r)))
                                (setq steps (+ steps 1)))))))
               (unless ok
                 (setq *gcnair-refused-at* k)
                 (setq refused (+ refused (gcn-air-refuse
                                           (if (and (>= o 0) (< o 1024)) (+ 1 o) 1))))))))
          (setq k (+ k size)))))
    (setq *gcnair-steps* steps *gcnair-outs* outs)
    refused))
