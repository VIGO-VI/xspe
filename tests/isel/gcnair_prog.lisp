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
                   ;; a copy's plan is a leaf at no cost: this test wants an operation, and the
                   ;; first instruction is an ALU step (the width oracle below), not a boolean compare
                   (and t2 (third t2) (> (third t2) 0) (consp (fourth t2))
                        (consp (first (fourth t2)))
                        (eq (third (first (fourth t2))) :u32))))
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

;; the wider MIMG sample forms ([AMDCI] 8.2.4): VADDR holds a bias before the coordinates and a
;; level after them. The emitted AIR call's operand 6 (the second i1) is true for an explicit
;; level and false otherwise, and operand 7 is the bias or level (a VGPR cast, val 1) or zero
;; (val 0). The derivative form image_sample_d stays refused by name.
(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun enc-mimg (op dmask vaddr vdata srsrc ssamp)
    "the two words of a MIMG instruction: OP, DMASK and the VGPR/SGPR numbers"
    (declare (type u32 op dmask vaddr vdata srsrc ssamp))
    (values (logior (ash 60 26) (ash op 18) (ash dmask 8))
            (logior vaddr (ash vdata 8) (ash srsrc 16) (ash ssamp 21))))
  (defun gcn-op-code (name)
    "the 7-bit opcode field of the GCN op NAME, or -1"
    (let ((o nil))
      (dolist (x (isa.gcn::gcn-op-list))
        (when (and (null o) (string= (symbol-name (isa.gcn::gcno-name x)) name)) (setq o x)))
      (if o (isa.gcn::gcno-opcode o) -1))))

(let ((forms (list (list "image_sample" (gcn-op-code "IMAGE_SAMPLE") 0 0)
                   (list "image_sample_cl" (gcn-op-code "IMAGE_SAMPLE_CL") 0 0)
                   (list "image_sample_l" (gcn-op-code "IMAGE_SAMPLE_L") 1 1)
                   (list "image_sample_b" (gcn-op-code "IMAGE_SAMPLE_B") 0 1)
                   (list "image_sample_b_cl" (gcn-op-code "IMAGE_SAMPLE_B_CL") 0 1)
                   (list "image_sample_lz" (gcn-op-code "IMAGE_SAMPLE_LZ") 1 0))))
  (declare (type list forms))
  (dolist (form forms)
    (let* ((name (first form))
           (op (second form))
           (want-bool (third form))
           (want-val (fourth form))
           (sh (isa.air:make-air-shader))
           (words (make-array 2 :element-type 'u32 :initial-element 0))
           (tparam 0) (sparam 0) (refused 0) (why 0) (found 0) (bool 0) (val 0) (valw 0))
      (declare (type u32 op tparam sparam refused why found bool val valw)
               (type (simple-array u32 (2)) words))
      (isa.air::ais-begin-compute sh)
      (setq tparam (isa.air::ais-add-param sh isa.air::+ap-tex2d-sample+ isa.air::+aty-ptr-i32-dev+ 0 0)
            sparam (isa.air::ais-add-param sh isa.air::+ap-sampler+ isa.air::+aty-ptr-i8-const+ 0 0))
      (multiple-value-bind (w0 w1) (enc-mimg op 1 4 6 2 1)
        (setf (aref words 0) w0 (aref words 1) w1))
      (setq refused (gcn-air-program sh words 2 2 0 0 0 1 0 4 0 2 tparam sparam 1)
            why *gcnair-refused*)
      (dotimes (i (isa.air::ash-inst-n sh))
        (when (and (= (aref (isa.air::ash-inst-op sh) i) isa.air::+ai-call+)
                   (= (aref (isa.air::ash-inst-sub sh) i) isa.air::+ax-sample2d-v4f32+))
          (setq found (+ found 1))
          (let ((a6 (aref (isa.air::ash-inst-a6 sh) i))
                (a7 (aref (isa.air::ash-inst-a7 sh) i)))
            (declare (type u32 a6 a7))
            (setq bool (if (and (>= a6 100) (< a6 1000))
                           (aref (isa.air::ash-const-w0 sh) (- a6 100))
                           -1))
            (if (and (>= a7 100) (< a7 1000))
                (setq val 0 valw (aref (isa.air::ash-const-w0 sh) (- a7 100)))
                (setq val 1 valw -1)))))
      (format t "~a: refused ~d why ~d calls ~d bool ~d val ~d word ~d~%"
              name refused why found bool val valw)
      (unless (and (= refused 0) (= why 0) (= found 1) (= bool want-bool) (= val want-val)
                   (if (= val 1) t (= valw 0)))
        (error "the sample form did not translate as expected")))))

;; a derivative sample form is refused by name (translator reason 8) and emits no call
(let* ((sh (isa.air:make-air-shader))
       (words (make-array 2 :element-type 'u32 :initial-element 0))
       (tparam 0) (sparam 0) (refused 0) (why 0) (calls 0))
  (declare (type u32 tparam sparam refused why calls) (type (simple-array u32 (2)) words))
  (isa.air::ais-begin-compute sh)
  (setq tparam (isa.air::ais-add-param sh isa.air::+ap-tex2d-sample+ isa.air::+aty-ptr-i32-dev+ 0 0)
        sparam (isa.air::ais-add-param sh isa.air::+ap-sampler+ isa.air::+aty-ptr-i8-const+ 0 0))
  (multiple-value-bind (w0 w1) (enc-mimg (gcn-op-code "IMAGE_SAMPLE_D") 1 4 6 2 1)
    (setf (aref words 0) w0 (aref words 1) w1))
  (setq refused (gcn-air-program sh words 2 2 0 0 0 1 0 4 0 2 tparam sparam 1)
        why *gcnair-refused*)
  (dotimes (i (isa.air::ash-inst-n sh))
    (when (= (aref (isa.air::ash-inst-op sh) i) isa.air::+ai-call+) (setq calls (+ calls 1))))
  (format t "image_sample_d: refused ~d why ~d calls ~d~%" refused why calls)
  (unless (and (= refused 1) (= why 8) (= calls 0))
    (error "the derivative sample form was not refused by name")))

;; a scalar ALU op writes its SGPR from the scalar plan: s_add_u32 s2, s0, s1, then a VOP
;; reads s2 and writes v0
(let* ((ssh (isa.air:make-air-shader))
       (sif (make-shade-iface))
       (sw (make-array 2 :element-type 'u32 :initial-element 0))
       (sop (gcn-op-code "S_ADD_U32"))
       (vop (gcn-op-code "V_ADD_I32")))
  (declare (type u32 sop vop) (type (simple-array u32 (2)) sw))
  (setf (sif-out-used sif) 1)
  (shade-iface-output sif 0 (gfx-code shade-slot position) 0)
  (isa.air::ais-begin-vertex ssh sif)
  (setf (aref isel::*gcnair-user* 0) #x1234
        (aref isel::*gcnair-user* 1) #x5678
        (aref isel::*gcnair-sg* 2) 0
        (aref isel::*gcnair-vg* 0) 0)
  ;; SOP2 encoding: bits 30..31 = 2, op at 23, sdst at 16, ssrc1 at 8, ssrc0 at 0
  (setf (aref sw 0) (logior (ash 2 30) (ash sop 23) (ash 2 16) (ash 1 8) 0)
        (aref sw 1) (prog-vop2 vop 0 2 0))
  (multiple-value-bind (ssteps sref swhy souts)
      (program ssh sw 2 1)
    (declare (ignore souts))
    (format t "scalar alu steps ~d refused ~d why ~d sg2 ~d~%"
            ssteps sref swhy (if (/= (aref isel::*gcnair-sg* 2) 0) 1 0))
    (unless (and (= ssteps 2) (= sref 0) (= swhy 0)
                 (/= (aref isel::*gcnair-sg* 2) 0))
      (error "the scalar ALU instruction did not write its SGPR"))))

;; a scalar compare writes SCC: s_cmpk_le_u32 s0, 5, then s_endpgm
(let* ((ssh (isa.air:make-air-shader))
       (sw (make-array 2 :element-type 'u32 :initial-element 0))
       (sop (gcn-op-code "S_CMPK_LE_U32")))
  (declare (type u32 sop) (type (simple-array u32 (2)) sw))
  (isa.air::ais-begin-compute ssh)
  ;; SOPK encoding: bits 28..31 = 11, op at 23, sdst at 16, the 16-bit immediate at 0
  (setf (aref sw 0) (logior (ash 11 28) (ash sop 23) (ash 0 16) 5)
        (aref sw 1) #xBF810000)
  (multiple-value-bind (steps refused why souts)
      (program ssh sw 2 2 0 0 0 1)
    (declare (ignore souts))
    (format t "s_cmpk_le_u32 steps ~d refused ~d why ~d~%" steps refused why)
    (unless (and (= steps 1) (= refused 0) (= why 0))
      (error "the scalar compare did not write SCC"))))

;; a covered plan that reads SCC has no source path yet: the consumer is refused, not emitted
;; with the wrong operand
(let* ((ssh (isa.air:make-air-shader))
       (sw (make-array 2 :element-type 'u32 :initial-element 0))
       (sop (gcn-op-code "S_CMOV_B32")))
  (declare (type u32 sop) (type (simple-array u32 (2)) sw))
  (isa.air::ais-begin-compute ssh)
  ;; SOP1 encoding: bits 23..31 = #x17D, sdst at 16, op at 8, ssrc0 at 0
  (setf (aref sw 0) (logior (ash #x17D 23) (ash 1 16) (ash sop 8) 0)
        (aref sw 1) #xBF810000)
  (multiple-value-bind (steps refused why)
      (program ssh sw 2 2 0 0 0 1)
    (format t "s_cmov_b32 steps ~d refused ~d why ~d~%" steps refused why)
    (unless (and (= steps 0) (= refused 1))
      (error "the SCC consumer was not refused"))))