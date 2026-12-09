;;;; fill.lisp - the amdgpu presenter's fill (src/present/amframe.lisp) against the reference kernel: the node, the kernel, the jobs, the copy.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The reference kernel (src/isa/rdna/kmd.lisp) answers the ioctls; it does not run a dispatch, so what
;;;; is checked here is what the presenter gives the device: the render node it keeps (renderD128 a GPU of
;;;; GC 12.0.0, renderD129 the model's, gfx1036: family 149), its buffers, the fill kernel's words read back by
;;;; the decoder (rdna-decode), the indirect buffer of a job, the jobs of whole rows a fill is cut into,
;;;; and the rows written back to guest memory at their pitch. What the kernel writes on the device is
;;;; rdna_filldev's (tests.cmake), each value read back.

(in-package :present)

;; the machine's glue defines it (src/sys/ps3/presentam.lisp): here, a line
(defun present-pair-summary () (format t "the pair's summary~%"))

(setq isa.rdna::*amdgpu-ref-mode* :amdgpu isa.rdna::*amdgpu-ref-nodes* '((152 #x7590) (149 #x13C0)))
(present-open 64 64 2)
(format t "gpu ~D~%" (present-am-gpu))
;; the fill kernel, as the decoder reads it
(let ((i 0))
  (loop while (< i (am-kernel-len))
        do (let* ((lo (aref *am-kernel* i)) (hi (if (< (+ i 1) (am-kernel-len)) (aref *am-kernel* (+ i 1)) 0))
                  (n (rdna-insn-dwords lo hi)))
             (format t "~3D:" i)
             (dotimes (k n) (format t " ~8,'0X" (aref *am-kernel* (+ i k))))
             (format t "  ")
             (rdna-say-op (rdna-decode lo hi))
             (terpri)
             (setq i (+ i n)))))
;; a 5 x 3 fill at guest 1004h, rows 32 bytes apart: one job of 15 pixels (one group)
(setq isa.rdna::*amdgpu-ref-trace* nil)
(format t "5 x 3: ~D~%" (present-am-fill-guest #x1004 32 5 3 #x44332211))
(format t "the job's IB (~D dwords):~{ ~8,'0X~}~%" (rdna-ib-pos *am-ib*)
        (loop for k below (rdna-ib-pos *am-ib*) collect (host-amdgpu-map-read32 (aref (amdgpu-bo-map *am*) 0) (* 4 k))))
(format t "its arguments: target ~X, value ~8,'0X~%" (host-amdgpu-map-read64 (aref (amdgpu-bo-map *am*) 2) 0)
        (host-amdgpu-map-read32 (aref (amdgpu-bo-map *am*) 2) 8))
;; the reference does not run the kernel: the target's pixels are set here as the device's would be, and the
;; rows copied back at their pitch
(dotimes (k 15) (host-amdgpu-map-write32 (aref (amdgpu-bo-map *am*) 3) (* 4 k) #x44332211))
(format t "5 x 3 again: ~D~%" (present-am-fill-guest #x1004 32 5 3 #x44332211))
(dotimes (y 4)
  (format t "~4,'0X:~{ ~8,'0X~}~%" (+ #x1000 (* y 32))
          (loop for x below 7 collect (mem-read 32 (+ #x1000 (* y 32) (* 4 x)) :le))))
;; 7 x 5 with at most 16 pixels a job: jobs of two rows, two rows, one row
(setq *am-job-pixels* 16)
(let ((j *am-jobs*))
  (format t "7 x 5, 16 pixels a job: ~D, jobs ~D~%" (present-am-fill-guest #x2000 64 7 5 #xAABBCCDD) (- *am-jobs* j)))
;; a row longer than a job: refused, no job
(let ((j *am-jobs*))
  (format t "17 x 1, 16 pixels a job: ~D, jobs ~D~%" (present-am-fill-guest #x3000 68 17 1 1) (- *am-jobs* j)))
(present-am-status)
(present-close)
;; no node of the model's family: the GPU is off, a fill is refused
(setq isa.rdna::*amdgpu-ref-nodes* '((152 #x7590)) *am-job-pixels* +am-target-pixels+)
(present-open 64 64 2)
(format t "gpu ~D, fill ~D~%" (present-am-gpu) (present-am-fill-guest #x1004 32 5 3 1))
(present-close)
