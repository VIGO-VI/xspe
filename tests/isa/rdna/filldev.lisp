;;;; filldev.lisp - the amdgpu presenter's fill on the device, in steps of growing size, each timed and read back.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Not a ctest (it needs the device): the target rdna_filldev builds it, src/isa/rdna/README.md says how to
;;;; run it. Each step is run only when the one before it held its value: 5 x 3 pixels (one group), 512 x 512
;;;; (one job), 1280 x 720 (one job), 4096 x 2048 (two jobs of 1024 rows). Each step checks every pixel it
;;;; wrote and the pixel past the last.

(in-package :present)

(defhost host-time-usec ((clock u32)) u64 0)

(defun filldev-step (w h v)
  "a W x H fill at guest 10000h, rows 4 W bytes apart: 1 when every pixel holds V and the one past the last
   does not"
  (declare (type u32 w h v))
  (let ((t0 (host-time-usec 0)) (ok 0) (bad 0) (end (+ #x10000 (* 4 w h))))
    (declare (type u64 t0) (type u32 ok bad end))
    (mem-write 32 end 0 :le)
    (setq ok (present-am-fill-guest #x10000 (* 4 w) w h v))
    (let ((t1 (host-time-usec 0)))
      (declare (type u64 t1))
      (dotimes (i (* w h))
        (unless (= (mem-read 32 (+ #x10000 (* 4 i)) :le) v) (setq bad (+ bad 1))))
      (host-write-string "fill ") (host-write-udec w) (host-write-string " x ") (host-write-udec h)
      (host-write-string ": ") (host-write-udec ok)
      (host-write-string ", ") (host-write-udec (- t1 t0)) (host-write-string " us, wrong ")
      (host-write-udec bad) (host-write-string ", past ")
      (host-write-hex (mem-read 32 end :le) 8)
      (host-newline))
    (if (and (= ok 1) (= bad 0) (= (mem-read 32 end :le) 0)) 1 0)))

(define-entry main "main" ()
  (when (= (present-open 64 64 2) 0)
    (when (and (= (present-am-gpu) 1) (= (filldev-step 5 3 #x44332211) 1) (= (filldev-step 512 512 #x55667788) 1)
               (= (filldev-step 1280 720 #x99AABBCC) 1))
      (filldev-step 4096 2048 #x0F1E2D3C))
    (present-am-status)
    (amdgpu-close *am*)))
