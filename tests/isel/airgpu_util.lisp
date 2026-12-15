;;;; airgpu_util.lisp - shared helpers of the AIR GPU differential tests (isel_rsxair_gpu, isel_ussair_gpu).
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :isel)

(defun gpu-air-failed-p (rs)
  "1 when the AIR module of RS did not finish"
  (if (= (isa.air::ais-failed (rsr-sh rs)) 0) 0 1))

(defun gpu-air-write-module (name sh n)
  "the MTLB bytes of SH, N of them, to *RSXGPU-DIR*/NAME.metallib"
  (declare (type isa.air:air-shader sh) (type u32 n))
  (with-open-file (f (format nil "~A/~A.metallib" *rsxgpu-dir* name) :direction :output
                                                                    :element-type '(unsigned-byte 8) :if-exists :supersede)
    (let ((buf (isa.air::air-mtlb-bytes (isa.air::ash-mtlb sh))))
      (dotimes (i n) (write-byte (aref buf i) f)))))
