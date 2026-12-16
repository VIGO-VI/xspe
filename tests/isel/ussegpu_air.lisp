;;;; ussegpu_air.lisp - the USSE AIR harness translation for isel_ussair_gpu.
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :isel)

(defun gpu-air-usse-translate (name words fragment)
  "translate WORDS (a list of u64) in the AIR compute harness and write NAME.metallib"
  (declare (type u32 fragment))
  (let ((sh (isa.air:make-air-shader)))
    (declare (type isa.air:air-shader sh))
    (isa.air::ais-begin-compute-harness sh)
    (setf *usseair-harness* 1)
    (let ((n (usseair-program sh #x10000 (length words) fragment 0)))
      (setf *usseair-harness* 0)
      (when (or (= n 0) (/= *usseair-refused* 0) (/= *usseair-why* 0))
        (error "~A: not translated: refused ~D why ~D at ~D"
               name *usseair-refused* *usseair-why* *usseair-refused-at*))
      (gpu-air-write-module name sh n))))
