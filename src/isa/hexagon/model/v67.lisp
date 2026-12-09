;;;; v67.lisp - the Hexagon model v67: architecture version V67.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; What the version adds, as QEMU's tag_rev_info.c.inc gives it
;;;; [QEMUHEX]: the instructions whose :since is 67 in gen/insns.lisp and
;;;; gen/hvx.lisp. The HVX vector length of the model's default mode is
;;;; *(unverified)*: V60 to V65 default to 64 bytes and V66 and later to
;;;; 128, from memory (the V73 PRM [HEXV73PRM] does not give it; the HVX
;;;; manual not read).

(in-package :isa.hexagon)

(defhexmodel v67 67
  :doc "Hexagon V67: adds the scalar A7_clip, A7_vclip, A7_croundd_*, the double-precision helpers F2_dfmax, F2_dfmin, F2_dfmpyfix, F2_dfmpy{hh,lh,ll}, and the complex multiplies M7_*"
  :hvx 128)
