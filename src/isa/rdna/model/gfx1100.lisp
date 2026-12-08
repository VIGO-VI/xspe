;;;; gfx1100.lisp - the RDNA model gfx1100: RDNA 3 (gfx11), as AMD's machine-readable specification describes it.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; RDNA 3's encodings and opcodes are gfx10's mechanism with another table
;;;; (gen/fmt-rdna3.lisp, gen/rdna3.lisp, from amdgpu_isa_rdna3.xml of
;;;; [AMDMRISA] by tools/gcngen): no SDWA and no VINTRP; VINTERP, LDSDIR and
;;;; VOPD (two instructions in one word) are new; VOP3 and VOP3P take a DPP
;;;; dword (formats.lisp); NULL is operand 124 and M0 125 (state.lisp). :gfx 11
;;;; says so to the shared files. AMD's gfx1100 is Navi 31 (the Radeon RX
;;;; 7900) [LLVMAMDGPU]; nothing here is Navi 31's own but the name, and the
;;;; features are what the table holds: the BVH image instructions, the dot
;;;; products, WMMA, VOPD. The Xclipse models (xclipse920.lisp ...) take the
;;;; same table: Samsung's shader core is gfx11 (README.md, "Samsung Xclipse").
;;;; No RDNA 3 semantics are read yet (gen/sem-rdna3.lisp does not exist).

(in-package :isa.rdna)

(defmodel gfx1100 :family rdna :isa rdna
  :doc "RDNA 3 (gfx11): AMD's machine-readable specification"
  :gfx 11
  :features (:bvh :dot :wmma :vopd)
  :opcodes :rdna3)
