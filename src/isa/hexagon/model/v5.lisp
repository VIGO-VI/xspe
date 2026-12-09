;;;; v5.lisp - the Hexagon model v5: architecture version V5.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; What the version adds, as QEMU's tag_rev_info.c.inc gives it
;;;; [QEMUHEX]: the instructions whose :since is 5 in gen/insns.lisp and
;;;; gen/hvx.lisp. The HVX vector length of the model's default mode is
;;;; *(unverified)*: V60 to V65 default to 64 bytes and V66 and later to
;;;; 128, from memory (the V73 PRM [HEXV73PRM] does not give it; the HVX
;;;; manual not read).

(in-package :isa.hexagon)

(defhexmodel v5 5
  :doc "Hexagon V5 (QDSP6 v5): the base of QEMU's table: the scalar ISA, its packets, duplexes, hardware loops, circular and bit-reversed addressing, the single- and double-precision floating point of V5"
  :hvx nil)
