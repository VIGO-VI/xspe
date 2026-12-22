;;;; rsxairgpu.lisp - AIR as the host of the RSX shader tests rsxval.lisp and rsxgpu.lisp (isel_rsxair_val, isel_rsxair_gpu).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The five names those files use, over grvair.lisp. rsxspvh.lisp gives the same names over grvspv.lisp, so both
;;;; hosts get the same programs and the same references (VP-RUN, FP-RUN). isel_rsxair_val gives each module to
;;;; tests/isa/air/val.cmake; isel_rsxair_gpu runs the kernels with airgpurun.m. Neither loads a game's program.

(in-package :isel)

(defvar *rsxh-iface* (make-shade-iface))
(defvar *rsxh-harness* 0)
(defparameter *rsxh-unit* "bytes" "what RSXH-COMPILE counts")

(defun rsxh-begin (harness)
  "before a program's graph: HARNESS 1 the differential tests' kernel, 0 the stage a draw uses"
  (setq *rsxh-harness* harness))

(defun rsxh-compile (frag)
  "the graph as a library, FRAG 1 the fragment program's -> its bytes, 0 when it is refused"
  (declare (ignore frag))               ; the interface names the stage
  (if (= *rsxh-harness* 1) (grvair-compile-harness *rsxh-iface*) (grvair-compile-iface *rsxh-iface*)))

(defun rsxh-write (name n)
  (declare (ignore n))
  (gpu-air-write-module name *ga-sh*))

(defun rsxh-why () (format nil "grvair=~D kind=~D" *grvair-why* *grvair-why-kind*))

(defun rsxh-modules (names)
  "val.cmake's list of modules: NAMES, (name . vp or fp) each"
  (file-out-text "modules" (format nil "~:{~A=~A~%~}"
                                   (mapcar (lambda (m) (list (car m) (if (string= (cdr m) "vp") "vs_main=vertex"
                                                                         "fs_main=fragment")))
                                           names))))
