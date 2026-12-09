;;;; params.lisp - the QCS6490's aDSP: the facts main.lisp reads (src/sys/adsp/README.md).
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :sys.qdsp.main)

;; the hardware threads: six, as the cDSP's V68 (QEMU's qcs6490-cdsp); *unverified* for the aDSP
(defconstant +dsp-threads+ 6)
