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
    (name kind cost ssa plan) :params (sh op sources) :source gcnair-source)

  (defun gcn-air-program (sh words n)
    "SH's module takes N words of a straight-line program: each instruction whose plan exists is
     emitted from its operands, the rest are named. -> (values steps refused names)"
    (declare (type isa.air:air-shader sh) (type (simple-array u32) words) (type u32 n))
    (let* ((vg (make-array 256 :element-type 'u32 :initial-element 0))
           (sg (make-array 128 :element-type 'u32 :initial-element 0))
           (src (make-array 4 :element-type 'u32 :initial-element 0))
           (steps 0) (refused nil))
      (declare (type (simple-array u32 (256)) vg) (type (simple-array u32 (128)) sg)
               (type (simple-array u32 (4)) src))
      (let ((k 0))
        (loop while (< k n)
              do (let* ((lo (aref words k))
                        (fi (isa.gcn::gcn-format-of lo))
                        (fo (and (>= fi 0) (find fi (isa.gcn::gcn-format-list) :key #'isa.gcn::gcnf-index)))
                        (fname (and fo (isa.gcn::gcnf-name fo)))
                        (size (isa.gcn::gcn-insn-size lo)))
                   (declare (type u32 lo k size) (type s32 fi))
                   (if (or (null fo) (/= size 1))
                       ;; a format this slice does not describe (EXP and every other 2-dword one): named
                       (push (or fname 'unknown) refused)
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
                                            (isa.air::ais-const-v4i32 sh 0 0 0 0)))
                                    (setf (aref src i) (aref vg (ldb (byte 32 0) kind))))
                                 (1 (when (= (aref sg (ldb (byte 32 0) kind)) 0)
                                      (setf (aref sg (ldb (byte 32 0) kind))
                                            (isa.air::ais-const-v4i32 sh 0 0 0 0)))
                                    (setf (aref src i) (aref sg (ldb (byte 32 0) kind))))
                                 (2 (setf (aref src i)
                                          (isa.air::ais-const-v4i32 sh (ldb (byte 32 0) kind)
                                                                   (ldb (byte 32 0) kind)
                                                                   (ldb (byte 32 0) kind)
                                                                   (ldb (byte 32 0) kind))))
                                 (otherwise (setq ok nil)))))
                           (when ok
                             (let ((r (gcnair-step sh name src)))
                               (declare (type u32 r))
                               (if (= r 0)
                                   (setq ok nil)
                                   (progn (setf (aref vg dst) r) (setq steps (+ steps 1)))))))
                         (unless ok (push (or name 'unknown) refused))))
                   (incf k (max 1 size)))))
      (values steps (length refused) (nreverse refused)))))
