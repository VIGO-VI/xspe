;;;; rsxspvh.lisp - SPIR-V as the host of the RSX shader tests rsxval.lisp and rsxgpu.lisp.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The five names those files use, over grvspv.lisp. rsxairgpu.lisp gives the same names over grvair.lisp.

(in-package :isel)

(defvar *rsxh-iface* *gs-iface*)
(defparameter *rsxh-unit* "words" "what RSXH-COMPILE counts")

(defun rsxh-begin (harness)
  "before a program's graph: HARNESS 1 the differential tests' kernel, 0 the stage a draw uses"
  (setq *gs-use-iface* 1 *gs-harness* harness *gs-nan-preserve* harness *gs-denorm-preserve* 0 *gs-allow-fpow* 1))

(defun rsxh-compile (frag)
  "the graph as a module, FRAG 1 the fragment program's -> its words, 0 when it is refused"
  (let ((n (if (= frag 1) (grvspv-compile-fs) (grvspv-compile-vs))))
    (setq *gs-use-iface* 0 *gs-harness* 0)
    n))

(defun rsxh-write (name n)
  (file-out-words (format nil "~A.spv" name) (loop for i below n collect (aref *gs-words* i))))

(defun rsxh-why () (format nil "grvspv=~D kind=~D" *grvspv-why* *grvspv-why-kind*))

(defun rsxh-modules (names) "NAMES, (name . stage) each, were written: the script finds them by their suffix" names)
