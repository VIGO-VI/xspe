;;;; ussegpu_air.lisp - ussegpu.lisp's programs as AIR, for airgpurun.m (isel_ussair_gpu).
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :isel)

(defun case-module (name fragment)
  "the graph as NAME.metallib, a stage's in the harness mode"
  (declare (ignore fragment))
  (let ((n (grvair-compile-harness)))
    (when (= n 0) (error "~A: not lowered: grvair why ~D kind ~D" name *grvair-why* *grvair-why-kind*))
    (file-out-bytes (format nil "~A.metallib" name) (isa.air:air-shader-mtlb-bytes *ga-sh*) n)))
