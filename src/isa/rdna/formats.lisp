;;;; formats.lisp - what RDNA's generated families leave to the hand: EXP's instruction, the tails, the classifier.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The encoding families (DEFRDNAFMT) and the VOP3 forms of the one-dword
;;;; vector families (DEFRDNAVOP3) are gen/fmt-<table>.lisp's, generated from
;;;; AMD's machine-readable specification [AMDMRISA] by tools/gcngen --xml
;;;; and loaded before this file; README.md, "The families", says how they
;;;; are written (OP and OP-HI, FLAT's SEG as fixed bits, the :ext dwords)
;;;; and where the guides' field tables differ from them (errata R-1 to
;;;; R-3). RDNA 3's (gfx11) tails are below gfx10's: its VOP3 and VOP3P take
;;;; a DPP dword too, and VOPD a literal.

(in-package :isa.rdna)

;; EXP has no opcode field: it is one instruction ([RDNA2ISA] 12.17, "EXPORT Instructions"), which the
;; specification lists with no opcode either
(defrdnaenc exp exp 0)

;;; ---- what follows an instruction's own dwords --------------------------------------------------

;; A literal: "Any of the 32-bit microcode formats may use a 32-bit literal
;; constant, as well VOP3" (6.2), a source of 255; SOPK and SOPP may not
;; (12.2, 12.5), but S_SETREG_IMM32_B32 takes its data from one (12.2 opcode
;; 21), and V_FMAMK/FMAAK_F32/F16 take K from one (12.7 opcodes 44, 45, 55,
;; 56); RDNA 1's V_MADMK/MADAK_F32 too (gfx1013's table, when it is
;; generated). DPP and SDWA: "setting the SRC0 operand to ... DPP8 or DPP16"
;; (6.3), SDWA likewise (13.3.7). MIMG: NSA "Number of additional dwords of
;; instruction: 0 - 3" (8.2.2, Table 39).
(defrdnatail sop2 :literal (ssrc0 ssrc1) :section "12.1")
(defrdnatail sop1 :literal (ssrc0) :section "12.3")
(defrdnatail sopc :literal (ssrc0 ssrc1) :section "12.4")
(defrdnatail sopk :literal-ops (s_setreg_imm32_b32) :section "12.2")
(defrdnatail vop2 :literal (src0) :ext src0
  :literal-ops (v_fmamk_f32 v_fmaak_f32 v_fmamk_f16 v_fmaak_f16 v_madmk_f32 v_madak_f32) :section "12.7")
(defrdnatail vop1 :literal (src0) :ext src0 :section "12.8")
(defrdnatail vopc :literal (src0) :ext src0 :section "12.9")
(defrdnatail vop3a :literal (src0 src1 src2) :section "6.2")
(defrdnatail vop3p :literal (src0 src1 src2) :section "6.2")
(defrdnatail mimg :count nsa :section "8.2.2")

;; RDNA 3 (gfx11, a model's :gfx 11; no RDNA 3 guide is read): VOP3 and VOP3P
;; with SRC0 250 or 233/234 take a DPP16 or DPP8 dword after their two
;; ([AMDMRISA]'s amdgpu_isa_rdna3.xml: VOP3_VOP_DPP16, VOP3P_VOP_DPP8 ... are
;; 96 bits; llvm-mc -mcpu=gfx1100: v_add_f32_e64_dpp is 00 00 03 D5 FA 04 02
;; 00 01 E4 00 FF); VOPD takes a literal when SRCX0 or SRCY0 is 255 or either
;; half is V_DUAL_FMAAK_F32 or V_DUAL_FMAMK_F32 (VOPDXY_INST_LITERAL).
(defmacro rdna-gfx11-tails ()
  (when (= (rdna-gfx) 11)
    `(progn
       (defrdnatail vop3a :literal (src0 src1 src2) :ext src0 :section "VOP3_VOP_DPP16")
       (defrdnatail vop3p :literal (src0 src1 src2) :ext src0 :section "VOP3P_VOP_DPP16")
       (defrdnatail vopd :literal (srcx0 srcy0) :literal-ops (v_dual_fmaak_f32 v_dual_fmamk_f32) :op-fields (opx op)
         :section "VOPDXY_INST_LITERAL"))))
(rdna-gfx11-tails)

;;; ---- the classifier ----------------------------------------------------------------------------

;; (rdna-format-of dword) -> the family of a first dword, or -1;
;; (rdna-format-dwords index) -> its dwords before any literal, DPP/SDWA or
;; NSA dword (1 or 2), 0 for -1
(define-rdna-classifier rdna-format-of rdna-format-dwords)
