;;;; v75.lisp - the Hexagon model v75: architecture version V75.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; What the version adds, as QEMU's tag_rev_info.c.inc gives it
;;;; [QEMUHEX]: the instructions whose :since is 75 in gen/insns.lisp and
;;;; gen/hvx.lisp. The HVX vector length of the model's default mode is
;;;; *(unverified)*: V60 to V65 default to 64 bytes and V66 and later to
;;;; 128, from memory (the V73 PRM [HEXV73PRM] does not give it; the HVX
;;;; manual not read).

(in-package :isa.hexagon)

(defhexmodel v75 75
  :doc "Hexagon V75: no instruction of QEMU's table is new"
  :hvx 128)
