;;;; gcnairt.lisp - GCN programs onto AIR: a straight-line program's steps, from the plans gcnair made.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; gcnair-plan writes a canonical plan: its leaves are the canonical operands. A program
;;;; translator needs the instruction's operands, so this file defines a second emitter over the
;;;; same plans with define-air-emitter's :source, whose form is a per-step SOURCES array. Nothing
;;;; is planned twice: the cover, the proofs and the plans are gcnair.lisp's.

(in-package :isel)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (export '(gcn-air-program gcnair-step gcnair-source))

  (defun gcnair-source (x)
    "a plan leaf as a form over the step's SOURCES array: an integer is itself, a register is the
     array's entry at the operand position the plan names"
    (if (integerp x) x `(aref sources ,(second x))))

  ;; the same plans as gcnair-plan, emitted from SOURCES instead of a LEAF closure
  (define-air-emitter gcnair-step gcn-air-tilings
    (name kind cost ssa plan) :params (sh op sources) :source gcnair-source :lanes 1)

  (defun gcn-air-export (sh vg lo vals stage)
    "the export whose first word is LO, its four component registers in VALS, in a stage (0 fragment,
     1 vertex): one invocation's RGBA written to the slot the export names. Colour target N is slot
     N in a fragment stage, mrtz is 8, and pos0 is slot 0 of a vertex stage. -> (values 1 slot), or
     (values 0 0) for a target this slice has no slot for"
    (declare (type isa.air:air-shader sh) (type (simple-array u32 (256)) vg)
             (type u32 lo vals stage))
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
                (let ((v (ldb (byte 8 (* 8 i)) vals)))
                  (declare (type u32 v))
                  (when (= (aref vg v) 0)
                    (setf (aref vg v) (isa.air::ais-const-i32 sh 0)))
                  (setq rgba (isa.air::ais-insertelt
                              sh isa.air::+aty-v4f32+ rgba
                              (isa.air::ais-cast sh isa.air::+aty-f32+
                                                 isa.air::+cast-bitcast+ (aref vg v))
                              (isa.air::ais-const-i32 sh i))))))
            (isa.air::ais-out sh slot rgba)
            (values 1 slot)))))

  (defun gcn-air-program (sh words n &optional (step #'gcnair-step) (stage 0) bank)
    "SH's module takes N words of a straight-line program: each instruction whose plan exists is
     emitted from its operands, the rest are named. -> (values steps refused names)"
    (declare (type isa.air:air-shader sh) (type (simple-array u32) words) (type u32 n)
           (type u32 stage))
    (let* ((vg (make-array 256 :element-type 'u32 :initial-element 0))
           (sg (make-array 128 :element-type 'u32 :initial-element 0))
           (src (make-array 4 :element-type 'u32 :initial-element 0))
           (steps 0) (outs 0) (refused nil))
      (declare (type (simple-array u32 (256)) vg) (type (simple-array u32 (128)) sg)
               (type (simple-array u32 (4)) src))
      (declare (type u32 outs))
      (let ((k 0))
        (loop while (< k n)
              do (let* ((lo (aref words k))
                        (fi (isa.gcn::gcn-format-of lo))
                        (fo (and (>= fi 0) (find fi (isa.gcn::gcn-format-list) :key #'isa.gcn::gcnf-index)))
                        (fname (and fo (isa.gcn::gcnf-name fo)))
                        (size (isa.gcn::gcn-insn-size lo)))
                   (declare (type u32 lo k size) (type s32 fi))
                   (cond
                     ((and fname (string= (symbol-name fname) "EXP") (= size 2))
                      (multiple-value-bind (ok slot) (gcn-air-export sh vg lo (aref words (+ k 1)) stage)
                        (declare (type u32 ok slot) (ignorable slot))
                        (if (= ok 1)
                            (setq outs (+ outs 1))
                            (push 'exp refused))))
                     ;; a buffer load: the vertex stage reads geometry through the V# its SRSRC
                     ;; names. The V# is four SGPRs at SRSRC*4, and its stride is bits 16..29 of the
                     ;; second. The address is (SOFFSET + offset [+ stride*VADDR]) >> 2, a dword
                     ;; index of the bank the pair bound
                     ((and fname (string= (symbol-name fname) "MUBUF") (= size 2))
                      (let* ((off (ldb (byte 12 0) lo))
                             (idxen (ldb (byte 1 13) lo))
                             (offen (ldb (byte 1 12) lo))
                             (hi (aref words (+ k 1)))
                             (ssrc (ldb (byte 5 16) hi))
                             (soff (ldb (byte 8 24) hi))
                             (vaddr (ldb (byte 8 0) hi))
                             (dst (ldb (byte 8 8) hi)))
                        (declare (type u32 off idxen offen hi ssrc soff vaddr dst))
                        (if (or (null bank) (= offen 1))
                            (push 'mubuf refused)
                            (multiple-value-bind (handle ety pty) (funcall bank ssrc)
                              (declare (type u32 handle ety pty))
                              (if (= handle 0)
                                  (push 'mubuf refused)
                                  (progn
                                    (when (= (aref sg soff) 0)
                                      (setf (aref sg soff) (isa.air::ais-const-i32 sh 0)))
                                    (when (= (aref sg (+ (* ssrc 4) 1)) 0)
                                      (setf (aref sg (+ (* ssrc 4) 1))
                                            (isa.air::ais-const-i32 sh 0)))
                                    (when (= (aref vg vaddr) 0)
                                      (setf (aref vg vaddr) (isa.air::ais-const-i32 sh 0)))
                                    (let* ((b (isa.air::ais-binop
                                               sh isa.air::+aty-i32+ isa.air::+binop-add+
                                               (aref sg soff) (isa.air::ais-const-i32 sh off)))
                                           (stride (isa.air::ais-binop
                                                    sh isa.air::+aty-i32+ isa.air::+binop-and+
                                                    (isa.air::ais-binop
                                                     sh isa.air::+aty-i32+ isa.air::+binop-lshr+
                                                     (aref sg (+ (* ssrc 4) 1))
                                                     (isa.air::ais-const-i32 sh 16))
                                                    (isa.air::ais-const-i32 sh #x3FFF)))
                                           (at (if (= idxen 1)
                                                   (isa.air::ais-binop
                                                    sh isa.air::+aty-i32+ isa.air::+binop-add+ b
                                                    (isa.air::ais-binop
                                                     sh isa.air::+aty-i32+ isa.air::+binop-mul+
                                                     stride (aref vg vaddr)))
                                                   b))
                                           (idx (isa.air::ais-binop
                                                 sh isa.air::+aty-i32+ isa.air::+binop-lshr+
                                                 at (isa.air::ais-const-i32 sh 2))))
                                      (declare (type u32 b stride at idx))
                                      (setf (aref vg dst)
                                            (isa.air::ais-buffer-load sh handle ety pty idx 0))
                                      (setq steps (+ steps 1)))))))))
                     ((or (null fo) (/= size 1))
                      (push (or fname 'unknown) refused))
                     (t
                      (let* ((op (find (isa.gcn:gcn-decode lo 0) (isa.gcn::gcn-op-list)
                                        :key #'isa.gcn::gcno-index))
                              (name (and op (isa.gcn::gcno-name op)))
                              (fmt (and op (gfmt-of (isa.gcn::gcno-format op))))
                              (dst (and op (gcn-dst-field fmt lo 0)))
                              (ok (and op name (< dst 255))))
                         (declare (type s32 dst))
                         (when ok
                           (dotimes (i 2)
                             (let ((kind (gcn-operand-kind
                                          (gcn-src-field +amd-gfx7+ fmt lo 0 0 i) 0 +amd-gfx7+ 0)))
                               (declare (type u64 kind))
                               (case (ldb (byte 32 32) kind)
                                 (0 (when (= (aref vg (ldb (byte 32 0) kind)) 0)
                                      (setf (aref vg (ldb (byte 32 0) kind))
                                            (isa.air::ais-const-i32 sh 0)))
                                    (setf (aref src i) (aref vg (ldb (byte 32 0) kind))))
                                 (1 (when (= (aref sg (ldb (byte 32 0) kind)) 0)
                                      (setf (aref sg (ldb (byte 32 0) kind))
                                            (isa.air::ais-const-i32 sh 0)))
                                    (setf (aref src i) (aref sg (ldb (byte 32 0) kind))))
                                 (2 (setf (aref src i)
                                          (isa.air::ais-const-i32 sh (ldb (byte 32 0) kind))))
                                 (otherwise (setq ok nil)))))
                           (when ok
                             (let ((r (funcall step sh name src)))
                               (declare (type u32 r))
                               (if (= r 0)
                                   (setq ok nil)
                                   (progn (setf (aref vg dst) r) (setq steps (+ steps 1)))))))
                         (unless ok (push (or name 'unknown) refused)))))
                   (incf k (max 1 size)))))
      (values steps (length refused) (nreverse refused) outs))))
