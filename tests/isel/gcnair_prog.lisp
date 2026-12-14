;;;; gcnair_prog.lisp - a straight-line GCN program becomes an AIR module (isel_gcnair_prog).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The first slice of the GCN program translator: three instructions whose plans exist are emitted
;;;; into a compute module from their operands, and one with no plan is refused by name. The words
;;;; are encoded here from the formats in src/isa/gcn (the assembler's two one-line forms), so the
;;;; test needs no machine and no device.

(in-package :isel)

(defun program (sh words n &optional (stage 0) (bank 0) (ety 0) (pty 0) (lanes 1))
  "GCN-AIR-PROGRAM's refusal count, with its counts beside it as the four it used to return"
  (let ((r (gcn-air-program sh words n stage bank ety pty lanes)))
    (values *gcnair-steps* r *gcnair-refused* *gcnair-outs*)))

;; the same plans at one lane, to compare the emitted type with gcnair-step's
(defvar *words* nil)
(define-air-emitter prog-step4 gcn-air-tilings (name kind cost ssa plan)
  :params (sh op sources) :source gcnair-source :lanes 4)

(defun prog-vop1 (op vdst src0)
  (declare (type u32 op vdst src0))
  (logior (ash #x3F 25) (ash vdst 17) (ash op 9) src0))

(defun prog-vop2 (op vdst src0 vsrc1)
  (declare (type u32 op vdst src0 vsrc1))
  (logior (ash 0 31) (ash vdst 17) (ash vsrc1 9) src0 (ash op 25)))

(let* ((sh (isa.air:make-air-shader))
       (words (make-array 6 :element-type 'u32 :initial-element 0))
       (covered nil)
       (refused nil))
  (declare (type (simple-array u32 (6)) words))
  (dolist (o (isa.gcn::gcn-op-list))
    (let ((name (isa.gcn::gcno-name o))
          (fmt (symbol-name (isa.gcn::gcno-format o))))
      (when (and (< (length covered) 3)
                 (or (string= fmt "VOP1") (string= fmt "VOP2"))
                 (let ((t2 (find name (gcn-air-tilings) :key #'first :test #'eq)))
                   ;; a copy's plan is a leaf at no cost: this test wants an operation
                   (and t2 (third t2) (> (third t2) 0) (consp (fourth t2)))))
        (if (string= fmt "VOP1")
            (setf (aref words (length covered)) (prog-vop1 (isa.gcn::gcno-opcode o) 1 256))
            (when (string= fmt "VOP2")
              (setf (aref words (length covered)) (prog-vop2 (isa.gcn::gcno-opcode o) 1 256 257))))
        (push name covered))))
  (let ((o (find-if (lambda (x)
                      (and (string= (symbol-name (isa.gcn::gcno-format x)) "VOP1")
                           (not (let ((t2 (find (isa.gcn::gcno-name x) (gcn-air-tilings)
                                                :key #'first :test #'eq)))
                                  (and t2 (third t2))))))
                    (isa.gcn::gcn-op-list))))
    (setq refused (isa.gcn::gcno-name o))
    (setf (aref words 3) (prog-vop1 (isa.gcn::gcno-opcode o) 2 256)))
  ;; an export: four components of mrt0. This slice does not describe the AIR interface, so it must be
  ;; refused by name, never emitted wrong
  (setf (aref words 4) (logior (ash #x3E 26) (ash 1 12) (ash 0 4) #xF)
        (aref words 5) (logior 0 (ash 1 8) (ash 2 16) (ash 3 24)))
  ;; a fragment entry: the interface declares colour 0, so the export has somewhere to go
  (let ((iface (make-shade-iface)))
    (declare (type shade-iface iface))
    (setf (sif-out-used iface) 1)
    (shade-iface-output iface 0 (gfx-code shade-slot color) 0)
    (isa.air::ais-begin-fragment sh iface))
  (setq *words* words)
  (multiple-value-bind (steps n names outs) (program sh words 6)
    (let ((len (isa.air::ais-finish sh)))
      (format t "covered ~d steps ~d refused ~d last ~d~%" (length covered) steps n names)
      (format t "outs ~d of ~d module ~d bytes failed ~d~%" outs (isa.air::ash-out-n sh) len (isa.air::ais-failed sh))
      ;; the export's RGBA instruction, wherever the fragment entry put it
      (let ((rgba 0))
        (declare (type u32 rgba))
        (dotimes (i (isa.air::ash-inst-n sh))
          (when (= (aref (isa.air::ash-inst-ty sh) i) isa.air::+aty-v4f32+)
            (setq rgba (+ rgba 1))))
        (format t "rgba instructions ~d (v4f32 ~d)~%" rgba isa.air::+aty-v4f32+)
        (unless (>= rgba 1)
          (error "the export built no RGBA instruction")))
      (unless (and (= steps 3) (= n 1) (= outs 1) (> names 0) (> len 0))
        (error "the program did not translate as expected")))))

;; the plane's width, read from the type field of the instruction the plan emitted, at four lanes and
;; at one: the option is proved by this field or it is not proved at all
(let* ((a (isa.air:make-air-shader))
       (b (isa.air:make-air-shader)))
  (isa.air::ais-begin-compute a)
  (isa.air::ais-begin-compute b)
  (program a *words* 6 0 0 0 0 4)
  (program b *words* 6)
  ;; the first instruction is an ALU step (the export is last), so this is the width oracle
  (let ((ta (aref (isa.air::ash-inst-ty a) 0))
        (tb (aref (isa.air::ash-inst-ty b) 0)))
    (format t "the first step's type at four lanes ~d, at one lane ~d (i32 ~d, v4i32 ~d)~%"
            ta tb isa.air::+aty-i32+ isa.air::+aty-v4i32+)
    (unless (and (= ta isa.air::+aty-v4i32+) (= tb isa.air::+aty-i32+))
      (error "the lane width did not reach the first step"))))


;; a vertex stage: pos0 is slot 0 of the interface, and the same export path writes it
(let* ((vsh (isa.air:make-air-shader))
       (vif (make-shade-iface))
       (vw (make-array 3 :element-type 'u32 :initial-element 0)))
  (declare (type (simple-array u32 (3)) vw))
  (setf (sif-out-used vif) 1)
  (shade-iface-output vif 0 (gfx-code shade-slot position) 0)
  (isa.air::ais-begin-vertex vsh vif)
  (setf (aref vw 0) (aref *words* 0)
        (aref vw 1) (logior (ash #x3E 26) (ash 1 12) (ash 12 4) #xF)
        (aref vw 2) (logior 0 (ash 1 8) (ash 2 16) (ash 3 24)))
  (multiple-value-bind (vs vn vnames vouts) (program vsh vw 3 1)
    (let ((len (isa.air::ais-finish vsh)) (rgba 0))
      (declare (type u32 rgba))
      (dotimes (i (isa.air::ash-inst-n vsh))
        (when (= (aref (isa.air::ash-inst-ty vsh) i) isa.air::+aty-v4f32+)
          (setq rgba (+ rgba 1))))
      (format t "vertex steps ~d refused ~d outs ~d rgba ~d module ~d~%"
              vs vn vouts rgba len)
      (unless (and (= vs 1) (= vn 0) (= vouts 1) (>= rgba 1) (> len 0))
        (error "the vertex export did not reach the module")))))

(eval-when (:compile-toplevel :load-toplevel :execute)
;; A MUBUF encoder from the ISA's own tables: the format marker and the opcode field come from the
;; format, and the decoder checks the result. The fields are positions in the 64-bit instruction, so
;; VADDR, SRSRC and SOFFSET are bits of the second word.
(defun enc-mubuf (op vaddr ssrc soffset offset)
  "the two words of a MUBUF instruction: OP, the VGPR holding the address, the V#'s SGPR, SOFFSET and
   the 12-bit OFFSET"
  (declare (type u32 op vaddr ssrc soffset offset))
  (let* ((f (isa.gcn::find-gcn-format 'MUBUF))
         (enc (isa.gcn::gcnf-encoding f))
         (of nil))
    (declare (type list enc of))
    (dolist (fld (isa.gcn::gcnf-fields f))
      (when (string= (symbol-name (first fld)) "OP") (setq of fld)))
    (values (logior (ash (third enc) (first enc)) (ash op (second of)) offset)
            (logior vaddr (ash ssrc 16) (ash soffset 24)))))

(let ((o nil))
  (dolist (x (isa.gcn::gcn-op-list))
    (when (and (null o) (string= (symbol-name (isa.gcn::gcno-name x)) "BUFFER_LOAD_DWORD"))
      (setq o x)))
  (multiple-value-bind (w0 w1) (enc-mubuf (isa.gcn::gcno-opcode o) 0 0 0 16)
    (let ((back (isa.gcn:gcn-decode w0 w1)))
      (format t "mubuf ~x ~x decodes to opcode ~d (wanted ~d)~%" w0 w1 back
              (isa.gcn::gcno-index o))
      (unless (= back (isa.gcn::gcno-index o))
        (error "the MUBUF encoder does not decode to the opcode it meant")))))
)


;; the vertex load: the pair binds a bank, the translator emits the load at (SOFFSET + offset) >> 2,
;; and without a bank or in the indexed form the instruction is refused by name
(let* ((msh (isa.air:make-air-shader))
       (mif (make-shade-iface))
       (mw (make-array 2 :element-type 'u32 :initial-element 0))
       (handle 0))
  (declare (type u32 handle) (type (simple-array u32 (2)) mw))
  (setf (sif-out-used mif) 1)
  (shade-iface-output mif 0 (gfx-code shade-slot position) 0)
  (isa.air::ais-begin-vertex msh mif)
  (setq handle (isa.air::ais-add-param msh isa.air::+ap-buf-const+ isa.air::+aty-ptr-i32-dev+ 0 0))
  (multiple-value-bind (w0 w1) (enc-mubuf 12 0 0 0 16)
    (setf (aref mw 0) w0 (aref mw 1) w1))
  (multiple-value-bind (st rf nm)
      (program msh mw 2 1 handle isa.air::+aty-i32+ isa.air::+aty-ptr-i32-dev+)
    (let ((op (aref (isa.air::ash-inst-op msh) (1- (isa.air::ash-inst-n msh)))))
      (format t "mubuf steps ~d refused ~d last op ~d (load ~d)~%"
              st rf op isa.air::+ai-load+)
      (unless (and (= st 1) (= rf 0) (= op isa.air::+ai-load+))
        (error "the buffer load did not reach the module"))))
  (let ((msh2 (isa.air:make-air-shader)))
    (isa.air::ais-begin-vertex msh2 mif)
    (multiple-value-bind (st rf nm) (program msh2 mw 2 1)
      (format t "mubuf without a bank ~d refused ~d why ~d~%" st rf nm)
      (unless (and (= st 0) (= rf 1) (= nm 3))
        (error "a buffer load without a bank was not refused")))))


;; the indexed form: bit 13 of the word sets IDXEN, and stride comes from V# dword 2 (bits 16..29)
(let* ((msh3 (isa.air:make-air-shader))
       (mif3 (make-shade-iface))
       (mw3 (make-array 2 :element-type 'u32 :initial-element 0)))
  (declare (type (simple-array u32 (2)) mw3))
  (setf (sif-out-used mif3) 1)
  (shade-iface-output mif3 0 (gfx-code shade-slot position) 0)
  (isa.air::ais-begin-vertex msh3 mif3)
  (let ((h3 (isa.air::ais-add-param msh3 isa.air::+ap-buf-const+ isa.air::+aty-ptr-i32-dev+ 0 0)))
    (declare (type u32 h3))
    (multiple-value-bind (w0 w1) (enc-mubuf 12 1 1 0 (logior 16 (ash 1 13)))
      (setf (aref mw3 0) w0 (aref mw3 1) w1))
    (multiple-value-bind (st rf nm)
        (program msh3 mw3 2 1 h3 isa.air::+aty-i32+ isa.air::+aty-ptr-i32-dev+)
      (format t "mubuf indexed steps ~d refused ~d~%" st rf)
      (unless (and (= st 1) (= rf 0))
        (error "the indexed buffer load was refused")))))

;; a MUBUF instruction that is not the dword load: its two-dword format holds loads and stores
;; alike, so the opcode is what tells them apart, and a store read as a load is a silent wrong result
(let* ((msh4 (isa.air:make-air-shader))
       (mif4 (make-shade-iface))
       (mw4 (make-array 2 :element-type 'u32 :initial-element 0))
       (h4 0))
  (declare (type (simple-array u32 (2)) mw4) (type u32 h4))
  (setf (sif-out-used mif4) 1)
  (shade-iface-output mif4 0 (gfx-code shade-slot position) 0)
  (isa.air::ais-begin-vertex msh4 mif4)
  (setq h4 (isa.air::ais-add-param msh4 isa.air::+ap-buf-const+ isa.air::+aty-ptr-i32-dev+ 0 0))
  (multiple-value-bind (w0 w1) (enc-mubuf 28 0 0 0 16)
    (setf (aref mw4 0) w0 (aref mw4 1) w1))
  (multiple-value-bind (st rf nm)
      (program msh4 mw4 2 1 h4 isa.air::+aty-i32+ isa.air::+aty-ptr-i32-dev+)
      (let ((op (aref (isa.air::ash-inst-op msh4) (1- (isa.air::ash-inst-n msh4)))))
        (format t "mubuf store steps ~d refused ~d last op ~d (store ~d)~%"
                st rf op isa.air::+ai-store+)
        (unless (and (= st 1) (= rf 0) (= op isa.air::+ai-store+))
          (error "the buffer store did not reach the module")))))

;; the user SGPRs: a source in the SGPR file is a constant carrying what the caller set, so a V#'s
;; words are the guest's and a buffer's address is real
(let* ((ush (isa.air:make-air-shader))
       (uif (make-shade-iface))
       (uw (make-array 1 :element-type 'u32 :initial-element 0))
       (o nil))
  (declare (type (simple-array u32 (1)) uw))
  (setf (aref isel::*gcnair-user* 2) #x1234 (aref isel::*gcnair-user* 3) #x5678)
  (setf (sif-out-used uif) 1)
  (shade-iface-output uif 0 (gfx-code shade-slot position) 0)
  (isa.air::ais-begin-vertex ush uif)
  (setq o (find-if (lambda (x) (string= (symbol-name (isa.gcn::gcno-format x)) "VOP2"))
                   (remove-if-not (lambda (x) (string= (symbol-name (isa.gcn::gcno-name x)) "V_ADD_I32"))
                                  (isa.gcn::gcn-op-list))))
  (setf (aref uw 0) (prog-vop2 (isa.gcn::gcno-opcode o) 0 2 3))
  (multiple-value-bind (ust urf uname)
      (program ush uw 1)
    (let* ((step (1- (isa.air::ash-inst-n ush)))
           (a0 (aref (isa.air::ash-inst-a0 ush) step))
           (a1 (aref (isa.air::ash-inst-a1 ush) step))
           (v0 (if (>= a0 100) (aref (isa.air::ash-const-w0 ush) (- a0 100)) -1))
           (v1 (if (>= a1 100) (aref (isa.air::ash-const-w0 ush) (- a1 100)) -1)))
      (declare (type u32 step a0 a1 v0 v1))
      (format t "user sgprs: steps ~d refused ~d operands #x~x #x~x~%" ust urf v0 v1)
      ;; VOP2's VSRC1 is a VGPR (3 here, so a zero constant): only SRC0 (SGPR 2) carries user data
      (unless (and (= ust 1) (= urf 0) (= v0 #x1234))
        (error "the user SGPRs did not reach the step"))))
)