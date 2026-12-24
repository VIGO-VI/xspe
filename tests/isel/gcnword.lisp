;;;; gcnword.lisp - a GCN ALU opcode as the lowering's tests run it: its encoding, and its operands in the registers
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; For gcngrv.lisp (the nodes folded), gcnlow.lisp (the same in C) and gcnair.lisp (the nodes on a Metal device),
;;;; which run the rows of tests/isa/gcn/vectors.lisp.

(in-package :isel)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun gt-words (f opcode simm)
    "the two dwords of format F's OPCODE: sources registers 0, 2 and 4 of the file, SDST 4 or VDST 6, carries to SGPR 20"
    (flet ((is (&rest names) (member f names :test #'string-equal)))
      (cond ((is "sop2") (values (logior (ash 2 30) (ash opcode 23) (ash 4 16) (ash 2 8)) 0))
            ((is "sop1") (values (logior (ash #x17D 23) (ash 4 16) (ash opcode 8)) 0))
            ((is "sopc") (values (logior (ash #x17E 23) (ash opcode 16) (ash 2 8)) 0))
            ((is "sopk") (values (logior (ash 11 28) (ash opcode 23) (ash 4 16) simm) 0))
            ((is "vop2") (values (logior (ash opcode 25) (ash 6 17) (ash 2 9) 256) 0))
            ((is "vop1") (values (logior (ash #x3F 25) (ash 6 17) (ash opcode 9) 256) 0))
            ((is "vopc") (values (logior (ash #x3E 25) (ash opcode 17) (ash 2 9) 256) 0))
            (t (values (logior (ash #x34 26) (ash opcode 17) (if (is "vop3b") (ash 20 8) 0) 6)
                       (logior 256 (ash 258 9) (ash 260 18))))))))

(defun gt-name (o) (string-downcase (symbol-name (isa.gcn:gcno-name o))))
(defun gt-scalar-p (o) (char-equal (char (symbol-name (isa.gcn:gcno-format o)) 0) #\s))

(defun gt-word-p (name)
  "is NAME's result a register of 32 bits?"
  (or (not (search "64" name)) (search "_i32_" name) (search "_u32_b64" name) (search "v_cmp" name)))

(defun gt-inexact-p (name in want)
  "is the row IN of NAME outside what the translator keeps: V_LDEXP_F32 of a subnormal or to one (AG-LDEXP)?"
  (and (string= name "v_ldexp_f32") (or (fsubnormal-p :f32 (first in)) (fsubnormal-p :f32 (first want)))))

(defun gt-lane (o in simm k pair)
  "opcode O's nodes in the current graph, of SIMM16 and literal K -> 0 when the translator has no lowering of it. IN is
   (s0 s1 s2 d vcc exec); (PAIR file n v) puts one of them in registers N and N + 1 of a file. SCC is the caller's"
  (destructuring-bind (s0 s1 s2 d vcc exec) in
    (let ((x (make-gcn-xl)))
      (multiple-value-bind (lo hi) (gt-words (symbol-name (isa.gcn:gcno-format o)) (isa.gcn:gcno-opcode o) simm)
        (setf (gx-lo x) lo (gx-hi x) hi (gx-fmt x) (gcn-afmt lo) (gx-literal x) k (gx-isa x) +amd-gfx7+))
      (loop for (n v) in `((0 ,s0) (2 ,s1) (4 ,d) (20 0) (106 ,vcc) (126 ,(if (search "saveexec" (gt-name o)) exec 1)))
            do (funcall pair *ag-sgpr* n v))
      (loop for (n v) in `((0 ,s0) (2 ,s1) (4 ,s2) (6 ,d)) do (funcall pair *ag-vgpr* n v))
      (gcngrv-lane x (isa.gcn:gcno-index o)))))

(defun gt-result (o)
  "where O's D is: the file, the first register, and whether it is 64 bits"
  (let ((wide (not (gt-word-p (gt-name o)))))
    (cond ((gt-scalar-p o) (values *ag-sgpr* 4 wide))
          ((string-equal (symbol-name (isa.gcn:gcno-format o)) "vopc") (values *ag-sgpr* 106 nil))
          (t (values *ag-vgpr* 6 wide)))))

(defun gt-carry (o) "the SGPR that holds O's VCC" (if (string-equal (symbol-name (isa.gcn:gcno-format o)) "vop3b") 20 106))

(defun gt-want (w i)
  "row I's value of an output's wants W: a list, or one integer of one-bit outputs"
  (cond ((null w) nil) ((listp w) (nth i w)) ((logbitp i w) 1) (t 0)))
