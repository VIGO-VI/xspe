;;;; params.lisp - the QCS6490's cDSP: the facts main.lisp reads (src/sys/cdsp/README.md).
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :sys.qdsp.main)

;; the hardware threads: six, QEMU's qcs6490-cdsp ([QEMUHEX] hw/hexagon/qcs6490_cdsp.c)
(defconstant +dsp-threads+ 6)
