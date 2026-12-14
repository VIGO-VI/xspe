;;;; gcnairt.lisp - GCN programs onto AIR: a draw's steps, from the plans gcnair made.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; A PAIR's translator, not a test's: a draw translates the guest's programs when it runs, so the
;;;; emitter and the translation are run-time code in the static subset. They use fixed register
;;;; files and count a refusal with the instruction that caused it, because a run-time body has no
;;;; conses. The plans and their proofs stay build-time (gcnair.lisp, eval-when).

(in-package :isel)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (export '(gcn-air-program gcn-air-export gcnair-step gcnair-source *gcnair-refused*))

  (defun gcnair-source (x)
    "a plan leaf as a form over the step's SOURCES array: an integer is itself, a register is the
     array's entry at the operand position the plan names"
    (if (integerp x) x `(aref sources ,(second x)))))

;; the same plans as gcnair-plan, emitted from SOURCES instead of a LEAF closure. Top level: a pair
;; calls this at run time
(define-air-emitter gcnair-step gcn-air-tilings (name kind cost ssa plan)
  :params (sh op sources) :source gcnair-source :lanes 1)

(defparameter *gcnair-vg* (make-array 256 :element-type 'u32 :initial-element 0))
(defparameter *gcnair-sg* (make-array 128 :element-type 'u32 :initial-element 0))
(defparameter *gcnair-src* (make-array 4 :element-type 'u32 :initial-element 0))
(defvar *gcnair-refused* nil "the last instruction this translator refused, by name")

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

(defun gcn-air-export (sh lo vals stage)
  "the export whose first word is LO, its four component registers in VALS, in a stage (0 fragment,
   1 vertex): one invocation's RGBA written to the slot the export names. Colour target N is slot N
   in a fragment stage, mrtz is 8, pos0 is slot 0 of a vertex stage. -> (values 1 slot), or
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

(defun gcn-air-refuse (name)
  (declare (ignore name))
  (setq *gcnair-refused* name)
  1)

(defun gcn-air-program (sh words n &optional (step #'gcnair-step) (stage 0) bank)
  "SH's module takes N words of a straight-line program: each instruction whose plan exists is
   emitted from its operands by STEP, an export becomes the interface's output, a buffer load reads
   through BANK, and the rest are refused. -> (values steps refused last-refused outs)"
  (declare (type isa.air:air-shader sh) (type (simple-array u32) words) (type u32 n stage))
  (dotimes (i 256) (setf (aref *gcnair-vg* i) 0))
  (dotimes (i 128) (setf (aref *gcnair-sg* i) 0))
  (setq *gcnair-refused* nil)
  (let ((k 0) (steps 0) (outs 0) (refused 0))
    (declare (type u32 k steps outs refused))
    (dotimes (pass n)
      (when (< k n)
        (let* ((lo (aref words k))
               (fi (isa.gcn::gcn-format-of lo))
               (fo (and (>= fi 0) (find fi (isa.gcn::gcn-format-list) :key #'isa.gcn::gcnf-index)))
               (fname (and fo (isa.gcn::gcnf-name fo)))
               (size (isa.gcn::gcn-insn-size lo)))
          (declare (type u32 lo size) (type s32 fi))
          (cond
            ((and fname (string= (symbol-name fname) "EXP") (= size 2))
             (multiple-value-bind (ok slot) (gcn-air-export sh lo (aref words (+ k 1)) stage)
               (declare (type u32 ok slot) (ignorable slot))
               (if (= ok 1)
                   (setq outs (+ outs 1))
                   (setq refused (+ refused (gcn-air-refuse 'exp))))))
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
                   (setq refused (+ refused (gcn-air-refuse 'mubuf)))
                   (multiple-value-bind (handle ety pty) (funcall bank ssrc)
                     (declare (type u32 handle ety pty))
                     (if (= handle 0)
                         (setq refused (+ refused (gcn-air-refuse 'mubuf)))
                         (let* ((b (isa.air::ais-binop
                                    sh isa.air::+aty-i32+ isa.air::+binop-add+
                                    (gcnair-sgpr sh soff) (isa.air::ais-const-i32 sh off)))
                                (stride (isa.air::ais-binop
                                         sh isa.air::+aty-i32+ isa.air::+binop-and+
                                         (isa.air::ais-binop
                                          sh isa.air::+aty-i32+ isa.air::+binop-lshr+
                                          (gcnair-sgpr sh (+ (* ssrc 4) 1)) (isa.air::ais-const-i32 sh 16))
                                         (isa.air::ais-const-i32 sh #x3FFF)))
                                (at (if (= idxen 1)
                                        (isa.air::ais-binop
                                         sh isa.air::+aty-i32+ isa.air::+binop-add+ b
                                         (isa.air::ais-binop
                                          sh isa.air::+aty-i32+ isa.air::+binop-mul+
                                          stride (gcnair-vgpr sh vaddr)))
                                        b))
                                (idx (isa.air::ais-binop
                                      sh isa.air::+aty-i32+ isa.air::+binop-lshr+
                                      at (isa.air::ais-const-i32 sh 2))))
                           (declare (type u32 b stride at idx))
                           (setf (aref *gcnair-vg* dst)
                                 (isa.air::ais-buffer-load sh handle ety pty idx 0))
                           (setq steps (+ steps 1))))))))
            ((or (null fo) (/= size 1))
             (setq refused (+ refused (gcn-air-refuse (or fname 'unknown)))))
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
                       (0 (setf (aref *gcnair-src* i)
                                (gcnair-vgpr sh (ldb (byte 32 0) kind))))
                       (1 (setf (aref *gcnair-src* i)
                                (gcnair-sgpr sh (ldb (byte 32 0) kind))))
                       (2 (setf (aref *gcnair-src* i)
                                (isa.air::ais-const-i32 sh (ldb (byte 32 0) kind))))
                       (otherwise (setq ok nil)))))
                 (when ok
                   (let ((r (funcall step sh name *gcnair-src*)))
                     (declare (type u32 r))
                     (if (= r 0)
                         (setq ok nil)
                         (progn (setf (aref *gcnair-vg* dst) r)
                                (setq steps (+ steps 1)))))))
               (unless ok
                 (setq refused (+ refused (gcn-air-refuse (or name 'unknown))))))))
          (setq k (+ k size)))))
    (values steps refused *gcnair-refused* outs)))
