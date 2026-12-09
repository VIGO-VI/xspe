;;;; v68.lisp - the Hexagon model v68: architecture version V68.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; What the version adds, as QEMU's tag_rev_info.c.inc gives it
;;;; [QEMUHEX]: the instructions whose :since is 68 in gen/insns.lisp and
;;;; gen/hvx.lisp. The HVX vector length of the model's default mode is
;;;; *(unverified)*: V60 to V65 default to 64 bytes and V66 and later to
;;;; 128, from memory (the V73 PRM [HEXV73PRM] does not give it; the HVX
;;;; manual not read).

(in-package :isa.hexagon)

(defhexmodel v68 68
  :doc "Hexagon V68: adds 4 HVX instructions, the acquire and release loads and stores (L2_loadw_aq, L4_loadd_aq, S2_storew_rl_*, S4_stored_rl_*, R6_release_*) and the DMA instructions Y6_dm*"
  :hvx 128)
