;;;; gcnair_prog.lisp - a straight-line GCN program becomes an AIR module (isel_gcnair_prog).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The first slice of the GCN program translator: three instructions whose plans exist are emitted
;;;; into a compute module from their operands, and one with no plan is refused by name. The words
;;;; are encoded here from the formats in src/isa/gcn (the assembler's two one-line forms), so the
;;;; test needs no machine and no device.

(in-package :isel)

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
                   (and t2 (third t2))))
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
  (isa.air::ais-begin-compute sh)
  (multiple-value-bind (steps n names) (gcn-air-program sh words 6)
    (let ((len (isa.air::ais-finish sh)))
      (format t "covered ~d steps ~d refused ~d named ~s~%" (length covered) steps n
              (mapcar (lambda (x) (string-downcase (symbol-name x))) names))
      (format t "module ~d bytes failed ~d~%" len (isa.air::ais-failed sh))
      ;; the width of what the translator emitted, read from the instruction itself
      (let ((ty (aref (isa.air::ash-inst-ty sh) (1- (isa.air::ash-inst-n sh)))))
        (format t "last step type ~d (i32 ~d v4i32 ~d v4f32 ~d)~%"
                ty isa.air::+aty-i32+ isa.air::+aty-v4i32+ isa.air::+aty-v4f32+))
      (unless (and (= steps 3) (= n 2) (member refused names :test #'eq)
                   (member 'isa.gcn::exp names :test #'eq) (> len 0))
        (error "the program did not translate as expected")))))
