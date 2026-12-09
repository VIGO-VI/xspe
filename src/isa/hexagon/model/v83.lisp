;;;; v83.lisp - the Hexagon model v83: architecture version V83.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; What the version adds, as QEMU's tag_rev_info.c.inc gives it
;;;; [QEMUHEX]: the instructions whose :since is 83 in gen/insns.lisp and
;;;; gen/hvx.lisp. The HVX vector length of the model's default mode is
;;;; *(unverified)*: V60 to V65 default to 64 bytes and V66 and later to
;;;; 128, from memory (the V73 PRM [HEXV73PRM] does not give it; the HVX
;;;; manual not read).

(in-package :isa.hexagon)

(defhexmodel v83 83
  :doc "Hexagon V83: adds the return-buffer branches (*_rb), J2_trap2, S2_allocframe_rb, A2_nop_rb, and the vector single-precision F7_vsf*"
  :hvx 128)
