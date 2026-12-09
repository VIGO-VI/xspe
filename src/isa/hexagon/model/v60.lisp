;;;; v60.lisp - the Hexagon model v60: architecture version V60.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; What the version adds, as QEMU's tag_rev_info.c.inc gives it
;;;; [QEMUHEX]: the instructions whose :since is 60 in gen/insns.lisp and
;;;; gen/hvx.lisp. The HVX vector length of the model's default mode is
;;;; *(unverified)*: V60 to V65 default to 64 bytes and V66 and later to
;;;; 128, from memory (the V73 PRM [HEXV73PRM] does not give it; the HVX
;;;; manual not read).

(in-package :isa.hexagon)

(defhexmodel v60 60
  :doc "Hexagon V60: adds the HVX vector unit (V6_*, 380 instructions in QEMU's table) and, in the scalar ISA, the predicted jumps J2_jump{t,f}pt and J2_jumpr{t,f}pt and the rotates S6_rol_i_*"
  :hvx 64)
