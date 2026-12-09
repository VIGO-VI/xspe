;;;; presentam.lisp - the PS3's RSX events on an AMD GPU (XSPE_GPU=amdgpu), present.lisp's place in that build: clears on the GPU, flips shown.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The least pair of the RSX with the amdgpu that draws, as presenti9.lisp's with the i915: a clear of
;;;; colour target 0 is filled by the GPU (src/present/amframe.lisp: a wave32 kernel on the compute ring)
;;;; and written back to RSX local memory, where the target is; a flip shows its display buffer as the
;;;; machine holds it there, as a picture (as presentvd.lisp does on the Voodoo), so what the CPU writes is
;;;; shown too. Draws are not
;;;; run (no 3D pipeline yet): counted. What a clear asks that the pair does not do is refused and counted:
;;;; another target than 0, a partial colour mask, a format of other than 4 bytes a pixel, a target of
;;;; more than 4096 pixels a side. A depth clear is not done (no depth buffer is read back): counted.
;;;;
;;;; A colour target's pixel in memory (rsx-surf-a8r8g8b8 and its x8 forms, src/isa/rsx/format.lisp) is
;;;; the bytes A R G B, the a8b8g8r8 forms' A B G R, as presentvd.lisp reads the display buffer; the X
;;;; byte of an x8 form is written as the clear gives A.

(defpackage :sys.ps3.present
  (:use :cl :core :lib :isa.rsx)
  (:export #:ps3-present-status #:ps3-present-forget-uploads #:ps3-trace-until))

(in-package :sys.ps3.present)

(declaim (type u32 *am-flips* *am-shown* *am-draws* *am-clears* *am-r-target* *am-r-mask* *am-r-format*
               *am-r-size* *am-depth* *am-r-gpu*))
(defvar *am-flips* 0 "flips seen while the presenter is open")
(defvar *am-shown* 0 "flips shown as a picture")
(defvar *am-draws* 0 "RSX draws, not run")
(defvar *am-clears* 0 "colour clears filled by the GPU")
(defvar *am-r-target* 0 "clears refused: another colour target than 0, or none")
(defvar *am-r-mask* 0 "clears refused: a partial colour mask")
(defvar *am-r-format* 0 "clears refused: a format of other than 4 bytes a pixel")
(defvar *am-r-size* 0 "clears refused: a target or rectangle too large")
(defvar *am-depth* 0 "depth clears not done")
(defvar *am-r-gpu* 0 "clears not done: no GPU, or it failed")

(defun am-byte (f)
  "a clear colour channel in 0..1 as a byte"
  (declare (type f32 f))
  (min 255 (max 0 (floor (+ (* 255.0 f) 0.5)))))

(defun am-clear (rsx)
  "the clear in RSX's state: colour target 0 filled on the GPU over the clear's rectangle"
  (declare (type rsx rsx))
  (let* ((gfx (rsx-gfx rsx)) (aspects (gs clear aspects)) (colour (logand aspects 1)))
    (declare (type u8 aspects colour))
    (when (= (ldb (byte 1 1) aspects) 1) (setq *am-depth* (wrap 32 (+ *am-depth* 1))))
    (when (= colour 0) (return-from am-clear nil))
    (when (= (logand (gs clear write-mask) 15) 0) (return-from am-clear nil))
    (let* ((addr (wrap 32 (gs attachment 0 address))) (format (gs color-target 0 format))
           (tw (+ (max 0 (gs pass x)) (gs pass width))) (th (+ (max 0 (gs pass y)) (gs pass height)))
           (pitch (gs attachment 0 pitch))
           (x0 (max 0 (gs clear x))) (y0 (max 0 (gs clear y)))
           (x1 (min tw (max 0 (+ (gs clear x) (gs clear width))))) (y1 (min th (max 0 (+ (gs clear y) (gs clear height)))))
           (argb (or (= format (texfmt-code rsx-surf-a8r8g8b8)) (= format (texfmt-code rsx-surf-x8r8g8b8-z))
                     (= format (texfmt-code rsx-surf-x8r8g8b8-o))))
           (abgr (or (= format (texfmt-code rsx-surf-a8b8g8r8)) (= format (texfmt-code rsx-surf-x8b8g8r8-z))
                     (= format (texfmt-code rsx-surf-x8b8g8r8-o)))))
      (declare (type u32 addr format tw th pitch) (type s32 x0 y0 x1 y1))
      (cond ((or (/= (gs clear attachment) 0) (= addr 0)) (setq *am-r-target* (wrap 32 (+ *am-r-target* 1))))
            ((/= (logand (gs clear write-mask) 15) 15) (setq *am-r-mask* (wrap 32 (+ *am-r-mask* 1))))
            ((not (or argb abgr)) (setq *am-r-format* (wrap 32 (+ *am-r-format* 1))))
            ((or (> tw 4096) (> th 4096)) (setq *am-r-size* (wrap 32 (+ *am-r-size* 1))))
            ((or (>= x0 x1) (>= y0 y1)) nil)
            (t
             (when (= pitch 0) (setq pitch (* 4 tw)))
             (let* ((a (am-byte (gs clear a))) (r (am-byte (gs clear r))) (g (am-byte (gs clear g)))
                    (b (am-byte (gs clear b)))
                    ;; the four bytes in memory order, the first the value's low byte
                    (v (if argb
                           (logior a (ash r 8) (ash g 16) (ash b 24))
                           (logior a (ash b 8) (ash g 16) (ash r 24)))))
               (declare (type u32 a r g b v))
               (if (= (present:present-am-fill-guest (wrap 32 (+ addr (* y0 pitch) (* x0 4))) pitch (- x1 x0) (- y1 y0) v) 1)
                   (setq *am-clears* (wrap 32 (+ *am-clears* 1)))
                   (setq *am-r-gpu* (wrap 32 (+ *am-r-gpu* 1)))))))))
  nil)

;; The display buffers' pixels: video out's format 0, X8R8G8B8 (vidout.lisp), the bytes X R G B in memory, as the
;; clears above write them. As a DRM format: DRM_FORMAT_BGRX8888, 'B' 'X' '2' '4', "[31:0] B:G:R:x little endian"
;; [DRMFOURCC]
(defconstant +display-fourcc+ #x34325842)

(defun am-show-display (rsx)
  "the display buffer of the last flip shown: in place where the screen can (the window samples RSX local memory,
   which the machine declares its display memory: no copy), else as a picture; nothing for a buffer not
   registered"
  (declare (type rsx rsx))
  (let* ((b (ldb (byte 3 0) (rsx-flip-buffer rsx)))
         (w (aref (rsx-display-width rsx) b)) (h (aref (rsx-display-height rsx) b))
         (pitch (aref (rsx-display-pitch rsx) b))
         (base (wrap 32 (+ (rsx-local-base rsx) (aref (rsx-display-offset rsx) b)))))
    (declare (type u32 b w h pitch base))
    (when (or (= w 0) (= h 0) (>= b (max 1 (rsx-display-count rsx))))
      (return-from am-show-display nil))
    (when (= pitch 0) (setq pitch (* 4 w)))
    (when (= (present:present-show-guest base w h pitch +display-fourcc+ b) 1)
      (setq *am-shown* (wrap 32 (+ *am-shown* 1)))
      (return-from am-show-display nil))
    (when (= (present:present-picture w h) 1)
      (dotimes (y h)
        (let ((row (wrap 32 (+ base (* y pitch)))) (i (* y w)))
          (declare (type u32 row i))
          (dotimes (x w)
            (let ((v (mem-read 32 (wrap 32 (+ row (* x 4))))))
              (declare (type u32 v))
              (present:present-picture-put (+ i x)
                                           (logior #xFF000000 (ash (ldb (byte 8 0) v) 16)
                                                   (ash (ldb (byte 8 8) v) 8) (ldb (byte 8 16) v)))))))
      (present:present-show)
      (setq *am-shown* (wrap 32 (+ *am-shown* 1)))))
  nil)

(defun rsx-event (rsx kind)
  "the RSX's events while the presenter is open: clears to the GPU, draws counted, a flip's display buffer shown"
  (declare (type rsx rsx) (type u8 kind))
  (when (= (present:pr-open present:*present*) 1)
    (cond ((= kind +rsx-event-clear+) (am-clear rsx))
          ((= kind +rsx-event-draw+) (setq *am-draws* (wrap 32 (+ *am-draws* 1))))
          ((= kind +rsx-event-flip+)
           (setq *am-flips* (wrap 32 (+ *am-flips* 1)))
           ;; the frame's end: its clears, one submission, in guest memory before the display buffer is read
           (present:present-am-submit)
           (am-show-display rsx))))
  nil)

(defun am-say (name n)
  (declare (type u32 n))
  (host-write-string name) (host-write-udec n))

(defun ps3-present-status ()
  "the presenter's part of the control mode's status line"
  (say-on 0 " amdgpu flips " (udec *am-flips*) " shown " (udec *am-shown*) " clears " (udec *am-clears*)
          " draws " (udec *am-draws*)))

(defun present:present-pair-summary ()
  "the pair's counts by reason, when the presenter closes"
  (host-write-string "present: RSX on the amdgpu:")
  (am-say " flips " *am-flips*) (am-say ", shown " *am-shown*) (am-say ", clears on the GPU " *am-clears*)
  (am-say ", draws not run " *am-draws*) (am-say ", depth clears not done " *am-depth*)
  (host-newline)
  (host-write-string "present: clears refused:")
  (am-say " target " *am-r-target*) (am-say ", colour mask " *am-r-mask*) (am-say ", format " *am-r-format*)
  (am-say ", size " *am-r-size*) (am-say ", no GPU " *am-r-gpu*)
  (host-newline))

(defun ps3-present-forget-uploads ()
  "a state was loaded: nothing of guest memory is kept on the GPU"
  nil)

(defun ps3-trace-until (frames)
  "the control mode's trace N: no draws are traced on the amdgpu yet"
  (declare (type u64 frames) (ignore frames))
  nil)
