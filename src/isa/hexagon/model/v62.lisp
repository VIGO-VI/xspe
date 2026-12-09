;;;; v62.lisp - the Hexagon model v62: architecture version V62.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; What the version adds, as QEMU's tag_rev_info.c.inc gives it
;;;; [QEMUHEX]: the instructions whose :since is 62 in gen/insns.lisp and
;;;; gen/hvx.lisp. The HVX vector length of the model's default mode is
;;;; *(unverified)*: V60 to V65 default to 64 bytes and V66 and later to
;;;; 128, from memory (the V73 PRM [HEXV73PRM] does not give it; the HVX
;;;; manual not read).

(in-package :isa.hexagon)

(defhexmodel v62 62
  :doc "Hexagon V62: adds 91 HVX instructions and the scalar A6_vminub_RdP, M6_vabsdiff{b,ub}, S6_vsplatrbp, S6_vtrun{e,o}hb_ppp"
  :hvx 64)
