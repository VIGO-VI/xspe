;;;; main.lisp - Flash Player program entry: load an SWF file, run AVM1 or AVM2, report outcome.
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(defpackage :sys.flash.main
  (:use :cl :core :lib :sys.flash :run))

(in-package :sys.flash.main)

(defparameter *opt-vec2d-aa* 0)
(declaim (type u32 *opt-vec2d-aa*))
(define-machine-options "IMAGE: a Flash .swf file (AVM1 or AVM2, FWS or CWS)"
  (:word "--aa" *opt-vec2d-aa* "MODE" "2D vector MSAA mode: 4x (2x2) or off (1x1)" ("4x" "off")))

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

(defparameter *v2d-tried* 0)
(defparameter *v2d-why-seen* 0)
(defparameter *v2d-last-sig* 0)
(declaim (type u8 *v2d-tried* *v2d-why-seen*) (type u64 *v2d-last-sig*))

(defun sys.flash:v2d-edge (x0 y0 x1 y1)
  (declare (type s32 x0 y0 x1 y1))
  (present:present-vec2d-edge x0 y0 x1 y1))

(defun sys.flash:v2d-layer (start count color flags)
  (declare (type u32 start count color flags))
  (present:present-vec2d-layer start count color flags))

(defun sys.flash:v2d-grad-fill (a b c d e f focal nstops)
  (declare (type u32 a b c d e f focal nstops))
  (let ((fi (present:present-vec2d-grad-fill a b c d e f focal nstops)))
    (declare (type u32 fi))
    (when (/= fi #xFFFFFFFF)
      (dotimes (k nstops)
        (present:present-vec2d-grad-stop fi k (aref *v2d-gcol* k) (aref *v2d-grat* k))))
    fi))

(defun sys.flash:v2d-bmp-fill (a b c d e f pic bw bh flags)
  (declare (type u32 a b c d e f pic bw bh flags))
  (let* ((count (wrap 32 (* bw bh)))
         (toff (present:present-vec2d-tex-alloc count)))
    (declare (type u32 count toff))
    (when (= toff #xFFFFFFFF) (return-from sys.flash:v2d-bmp-fill #xFFFFFFFF))
    (dotimes (i count)
      (present:present-vec2d-tex-put (+ toff i) (mem-read 32 (+ pic (* i 4)))))
    (present:present-vec2d-bmp-fill a b c d e f toff bw bh flags)))

(defun sys.flash:v2d-mask-cmd (op)
  (declare (type u32 op))
  (present:present-vec2d-mask-cmd op))

(defun sys.flash:v2d-layer-fill (start count fill-val flags)
  (declare (type u32 start count fill-val flags))
  (present:present-vec2d-layer-fill start count fill-val flags))

(defun present-vec2d-frame ()
  "try rendering the current AVM1/AVM2 frame via the shared GPU vec2d path -> 1 if shown, 0 for CPU fallback"
  (when (= *fb-ok* 0) (return-from present-vec2d-frame 0))
  (when (= *v2d-tried* 0)
    (setq *v2d-tried* 1 *v2d-last-sig* 0)
    (let ((rc (present:present-vec2d-open)))
      (declare (type s32 rc))
      (when (>= *fmt-verbose* 1)
        (host-write-string "flash: vec2d open ") (host-write-dec rc) (host-newline))))
  (when (= (present:present-vec2d-ready-p) 0)
    (return-from present-vec2d-frame 0))
  (let ((sig (cond ((= *rt-vm* +vm-avm1+) (movie-render-sig))
                   ((= *rt-vm* +vm-avm2+) (hle-avm2-render-sig))
                   (t 0))))
    (declare (type u64 sig))
    (when (and (/= sig 0) (= sig *v2d-last-sig*))
      (when (= (present:present-vec2d-present-cached) 1)
        (return-from present-vec2d-frame 1)))
    (let ((aa (if (= *opt-vec2d-aa* 1) 1 2)))
      (declare (type u8 aa))
      (when (= (present:present-vec2d-begin *fb-w* *fb-h* (logior #xFF000000 *flash-bg*) aa) 0)
        (return-from present-vec2d-frame 0)))
    (let ((rec (cond ((= *rt-vm* +vm-avm1+) (movie-render-vec2d-record))
                     ((= *rt-vm* +vm-avm2+) (hle-avm2-render-vec2d-record))
                     (t 0))))
      (declare (type u32 rec))
      (when (and (= rec 0) (>= *fmt-verbose* 1) (/= *v2d-why* 0))
        (let ((bit (ash 1 (logand *v2d-why* 7))))
          (declare (type u8 bit))
          (when (= (logand *v2d-why-seen* bit) 0)
            (setq *v2d-why-seen* (logior *v2d-why-seen* bit))
            (host-write-string "flash: vec2d fallback why=") (host-write-udec *v2d-why*) (host-newline)))
        (setq *v2d-why* 0))
      (if (and (= rec 1) (= (present:present-vec2d-end) 1))
          (progn (setq *v2d-last-sig* sig) 1)
          (progn (setq *v2d-last-sig* 0) 0)))))

(defun present-frame ()
  "show the rendered picture through the presenter, if it is open"
  (when (= *fb-ok* 1)
    (let ((r (present:present-picture *fb-w* *fb-h*)))
      (declare (type u32 r))
      (when (>= *fmt-verbose* 2)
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
            (setq *rt-dir-ea* p *rt-dir-len* d *rt-swf-path-len* (wrap 32 n)))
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
        (when (= (present-vec2d-frame) 0)
          (movie-render-cached)
          (present-frame))))
    (when (= *rt-vm* +vm-avm2+)
      (with-time-bucket-void (:draw)
        (when (= (present-vec2d-frame) 0)
          (hle-avm2-render)
          (present-frame))))
    ;; a stopped timeline still has events, timers, buttons and input: only an error ends a movie
    (cond ((or (rt-going-p) (= *rt-stop* +rt-ok+)) +run-go+)
          (t (rt-report) +run-fault+))))

(defun machine-status ()
  (say 0 "ok frame " (udec *flash-slices*) " insns " (udec *flash-insns*)))

(defun machine-summary (real-us)
  (declare (type u64 real-us) (ignorable real-us))
  (say 1 "run: instructions " (udec *flash-insns*)))

(define-machine-entry)
