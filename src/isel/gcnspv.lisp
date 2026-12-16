;;;; gcnspv.lisp - GCN's part of the AMD/SPIR-V pair: its families, fields and semantics as the shared translator reads them.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; GCN 2 (gfx7, src/isa/gcn, the PS4's shader ISA) as amdspv.lisp and
;;;; amdspvt.lisp read an instruction: its families as the shared ones
;;;; (GCN-AFMT), its literal, the fields that sit elsewhere in RDNA (SMRD,
;;;; VOP3's opcode and clamp, MTBUF's and the V#'s formats, the T#'s sizes),
;;;; and its semantics for the lane emitter and the walk (GCNSPV-SEM-OPS),
;;;; each from AMD's Sea Islands guide [AMDCI] chapter 13 ("Microcode
;;;; Formats") and 8.1-8.2 (the V# and T# words).

(in-package :isel)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (pushnew :gcn *amdspv-isas*))

;; SMRD [AMDCI] 13.4: OFFSET [7:0], IMM [8], SBASE [14:9] (an even SGPR / 2), SDST [21:15], OP [26:22]
(defmacro gcn-smem-op (lo) `(ldb (byte 5 22) ,lo))
(defmacro gcn-smem-base (lo) `(* 2 (ldb (byte 6 9) ,lo)))
(defmacro gcn-smem-dst (lo) `(ldb (byte 7 15) ,lo))
(defun gcn-smem-offset (lo literal sgpr)
  "the byte offset of the SMRD LO: IMM's dwords, the literal (OFFSET 255), or the SGPR OFFSET names"
  (declare (type u32 lo literal) (type (simple-array (unsigned-byte 32) (128)) sgpr))
  (if (= (ldb (byte 1 8) lo) 1) (* 4 (ldb (byte 8 0) lo))
      (if (= (ldb (byte 8 0) lo) 255) literal (aref sgpr (ldb (byte 8 0) lo)))))

;; VOP3a/b [AMDCI] 13.3.3: VDST [7:0], ABS [10:8] (VOP3b: SDST [14:8]), CLAMP [11], OP [25:17]
(defmacro gcn-vop3-op (lo) `(ldb (byte 9 17) ,lo))
(defmacro gcn-vop3-clamp (lo) `(ldb (byte 1 11) ,lo))

;; MTBUF [AMDCI] 13.6: OP [18:16], DFMT [22:19], NFMT [25:23]; the V#'s word 3 (8.1.5): NUM_FORMAT
;; [14:12], DATA_FORMAT [18:15]. A format as the translator keeps it: DFMT | NFMT << 4
(defmacro gcn-mtbuf-op (lo hi) (declare (ignore hi)) `(ldb (byte 3 16) ,lo))
(defmacro gcn-mtbuf-fmt (lo) `(logior (ldb (byte 4 19) ,lo) (ash (ldb (byte 3 23) ,lo) 4)))
(defmacro gcn-vsharp-fmt (v3) `(logior (ldb (byte 4 15) ,v3) (ash (ldb (byte 3 12) ,v3) 4)))

(defun gcn-tsharp-size (sgpr r i)
  "the T# in SGPRs R..R+7's level 0 size I (0 width, 1 height, 2 depth or slices, 3 levels) [AMDCI] 8.2.5:
   WIDTH word 2 [13:0], HEIGHT [27:14], LAST_LEVEL and BASE_LEVEL word 3 [19:16] [15:12], TYPE [31:28],
   DEPTH word 4 [12:0], BASE_ARRAY and LAST_ARRAY word 5 [12:0] [25:13]; each field the value less 1"
  (declare (type (simple-array (unsigned-byte 32) (128)) sgpr) (type u32 r i))
  (let ((t2 (aref sgpr (+ r 2))) (t3 (aref sgpr (+ r 3))) (t4 (aref sgpr (+ r 4))) (t5 (aref sgpr (+ r 5))))
    (declare (type u32 t2 t3 t4 t5))
    (let ((ty (ldb (byte 4 28) t3)))
      (case i
        (0 (+ 1 (ldb (byte 14 0) t2)))
        (1 (if (or (= ty 8) (= ty 12)) 1 (+ 1 (ldb (byte 14 14) t2))))
        (2 (cond ((= ty 10) (+ 1 (ldb (byte 13 0) t4)))
                 ((or (= ty 12) (= ty 13))
                  (+ 1 (- (ldb (byte 13 13) t5) (min (ldb (byte 13 13) t5) (ldb (byte 13 0) t5)))))
                 (t 1)))
        (otherwise (+ 1 (- (ldb (byte 4 16) t3) (min (ldb (byte 4 16) t3) (ldb (byte 4 12) t3)))))))))

;; the walk's evaluation of GCN's scalar opcodes (expanded in amdspvt.lisp: GW-SALU): generated 64-bit
;; bitwise opcodes run dword by dword (their bodies wrap at 32 bits), hand-written 64-bit ALU opcodes
;; run on whole 64-bit values, and non-ALU opcodes (PC, hwreg, fork, relative SGPR) are skipped
(defun gcn-decode* (lo hi) (declare (type u32 lo hi)) (isa.gcn:gcn-decode lo hi))
