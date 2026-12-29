;;;; main.lisp - Flash Player program entry: load an SWF file, run AVM1 or AVM2, report outcome.
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(defpackage :sys.flash.main
  (:use :cl :core :lib :sys.flash :run))

(in-package :sys.flash.main)

(define-machine-options "IMAGE: a Flash .swf file (AVM1 or AVM2, FWS or CWS)")

(defconstant +slice+ 4000000)          ; instructions that a script gets before a frame is shown
(declaim (type u64 *flash-insns* *flash-slices*))
(defparameter *flash-insns* 0)
(defparameter *flash-slices* 0)

(define-state :packages (:sys.flash :sys.flash.main))

(defun apply-options ()
  (setq *fmt-verbose* (min *opt-log* 3)))

(define-machine-counters :frames *flash-slices* :insns *flash-insns* :clock (floor *flash-insns* 1000)
                         :loaded ((apply-options)))

(defun machine-size ()
  "the stage's width in the low 16 bits and height in the high 16"
  (logior (logand *flash-stage-w* #xFFFF) (ash (logand *flash-stage-h* #xFFFF) 16)))

(defun present-frame ()
  "show the rendered picture through the presenter, if it is open"
  (when (= *fb-ok* 1)
    (let ((r (present:present-picture *fb-w* *fb-h*)))
      (declare (type u32 r))
      (when (>= *fmt-verbose* 1)
        (host-write-string "flash: picture ") (host-write-udec r)
        (host-write-string " ") (host-write-udec *fb-w*)
        (host-write-string "x") (host-write-udec *fb-h*)
        (host-newline))
      (when (= r 1)
        (dotimes (i (* *fb-w* *fb-h*))
          (let ((c (mem-read 32 (+ *fb-ea* (* i 4)))))
            (declare (type u32 c))
            ;; the picture wants R in the low byte, the buffer keeps #xAARRGGBB
            (present:present-picture-put i (logior (logand c #xFF00FF00)
                                                  (ash (logand c #xFF) 16)
                                                  (logand (ash c -16) #xFF)))))
        (present:present-show)))))

(defun machine-peek (address) (declare (type u32 address)) (mem-read 32 address))

(defun machine-boot ()
  (apply-options)
  (stage-reset)
  (let* ((p (stage-alloc 4096)) (n (host-arg *opt-image* p 4096)))
    (if (<= n 0)
        fmt-e-io
        (progn
          ;; keep the directory prefix of the SWF path for relative loads
          (let ((i 0) (d 0))
            (declare (type u32 i d))
            (loop while (< i (wrap 32 n)) do
              (let ((c (mem-read 8 (+ p i))))
                (declare (type u32 c))
                (when (or (= c 47) (= c 92)) (setq d (+ i 1))))
              (setq i (+ i 1)))
            (setq *rt-dir-ea* p *rt-dir-len* d))
          (let ((h (host-file-open p (wrap 32 n))))
          (if (< h 0)
              fmt-e-io
              (let ((size (host-file-size h)))
                (cond ((or (< size 0) (> size +rt-swf-room+)) (host-file-close h) fmt-e-space)
                      ((/= (host-file-read h 0 +rt-swf+ (wrap 32 size)) size) (host-file-close h) fmt-e-io)
                      (t (host-file-close h)
                         (if (and (= (rt-load (wrap 32 size)) 1) (= (rt-start) 1))
                             (progn (audio-start) fmt-ok)
                             (progn (rt-report) fmt-e-unsupported)))))))))))

(defun machine-run (until)
  (declare (type u64 until) (ignorable until))
  (input-frame)
  (let ((k (with-time-bucket (:cpu) (rt-slice +slice+))))
    (setq *flash-insns* (+ *flash-insns* k) *flash-slices* (+ *flash-slices* 1))
    (when (= *rt-vm* +vm-avm1+)
      (with-time-bucket-void (:draw)
        (movie-render-cached)
        (present-frame)))
    (when (= *rt-vm* +vm-avm2+)
      (with-time-bucket-void (:draw)
        (hle-avm2-render)
        (present-frame)))
    ;; a stopped timeline still has events, timers and input: only an error ends an AVM2 movie
    (cond ((or (rt-going-p) (and (= *rt-vm* +vm-avm2+) (= *rt-stop* +rt-ok+))) +run-go+)
          ((and (= *rt-vm* +vm-avm1+) (/= (isa.avm1:avm1-halt *rt-avm1*) isa.avm1:+halt-run+)) +run-exit+)
          (t (rt-report) +run-fault+))))

(defun machine-status ()
  (say 0 "ok frame " (udec *flash-slices*) " insns " (udec *flash-insns*)))

(defun machine-summary (real-us)
  (declare (type u64 real-us) (ignorable real-us))
  (say 1 "run: instructions " (udec *flash-insns*)))

(define-machine-entry)
