;;;; params.lisp - the QCS6490's aDSP: the facts main.lisp reads (src/sys/adsp/README.md).
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :sys.qdsp.main)

;; the hardware threads (unverified for the aDSP: one runs, the others wait for start())
(defconstant +dsp-threads+ 1)
