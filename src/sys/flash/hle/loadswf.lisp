;;;; loadswf.lisp - a SWF with AVM1 code in an AVM2 Loader.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; loader.lisp gives such a SWF its place. This saves the root movie state, runs the
;;;; first-frame timeline placement and software rasterizer on the nested SWF, and wraps
;;;; the rendered pixels in a Bitmap under a display-object content wrapper.
;;;; The root dictionary, display lists, stage and framebuffer are then
;;;; restored.  The scripts run on later frames in an AVM1 machine of their own, and
;;;; the loaded stage size is capped at 2048 pixels per side.

(in-package :sys.flash)

(defparameter *hle-swf-save-dl*
  (make-array (* +mv-max+ +mv-dl-max+ +dl-size+)
              :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-sv-ch-id* (make-array +ch-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-sv-ch-type* (make-array +ch-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-sv-ch-ea* (make-array +ch-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-sv-ch-len* (make-array +ch-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-sv-ch-data* (make-array +ch-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-sv-ch-w* (make-array +ch-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-sv-ch-h* (make-array +ch-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-sv-ch-slot* (make-array (* +mv-dict-max+ 65536) :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-sv-ch-dict* (make-array +ch-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-sv-mv-dict* (make-array +mv-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-sv-mv-dict-own* (make-array +mv-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-sv-mv-pic* (make-array +mv-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-sv-mv-pic-w* (make-array +mv-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-sv-mv-pic-h* (make-array +mv-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-sv-ld-body* (make-array +mv-dict-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-sv-ld-raw-len* (make-array +mv-dict-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-sv-ld-blen* (make-array +mv-dict-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-sv-ld-ix* (make-array +mv-dict-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-sv-ld-frames* (make-array +mv-dict-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-sv-ld-ver* (make-array +mv-dict-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-sv-ld-fps* (make-array +mv-dict-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-sv-ld-bg* (make-array +mv-dict-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-sv-ld-has-bg* (make-array +mv-dict-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-sv-ld-jt-ea* (make-array +mv-dict-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-sv-ld-jt-len* (make-array +mv-dict-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-sv-mv-used* (make-array +mv-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-sv-mv-parent* (make-array +mv-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-sv-mv-depth* (make-array +mv-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-sv-mv-char* (make-array +mv-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-sv-mv-start* (make-array +mv-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-sv-mv-cursor* (make-array +mv-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-sv-mv-end* (make-array +mv-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-sv-mv-frame* (make-array +mv-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-sv-mv-total* (make-array +mv-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-sv-mv-playing* (make-array +mv-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-sv-mv-count* (make-array +mv-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-sv-mv-obj* (make-array +mv-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-sv-mv-fresh* (make-array +mv-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-sv-clip-end* (make-array +clip-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-sv-clip-mask* (make-array +clip-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-sv-swfix* (make-array 32 :element-type '(unsigned-byte 32) :initial-element 0))

(defparameter *hle-swf-sv-ch-count* 0)
(defparameter *hle-swf-sv-mv-overflow* 0)
(defparameter *hle-swf-sv-mv-insns* 0)
(defparameter *hle-swf-sv-stage-w* 0)
(defparameter *hle-swf-sv-stage-h* 0)
(defparameter *hle-swf-sv-bg* 0)
(defparameter *hle-swf-sv-fb-ea* 0)
(defparameter *hle-swf-sv-fb-w* 0)
(defparameter *hle-swf-sv-fb-h* 0)
(defparameter *hle-swf-sv-fb-ok* 0)
(defparameter *hle-swf-sv-mx-base* 0)
(defparameter *hle-swf-sv-mv-draw-mid* 0)
(defparameter *hle-swf-sv-clip-n* 0)
(defparameter *hle-swf-sv-clip-cur* 0)
(defparameter *hle-swf-sv-clip-mode* 0)
(defparameter *hle-swf-sv-clip-mask-ea* 0)
(defparameter *hle-swf-sv-fmt-verbose* 0)
(defparameter *hle-swf-sv-mv-fb* 1)
(defparameter *hle-swf-sv-audio* 0)

;; active nested SWF timelines, at most one per loaded content wrapper
(defparameter *hle-swf-n* 0)
(defparameter *hle-swf-active* (make-array +hle-swf-max+ :element-type '(unsigned-byte 8) :initial-element 0))
(defparameter *hle-swf-owner* (make-array +hle-swf-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-content* (make-array +hle-swf-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-bmp* (make-array +hle-swf-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-bd* (make-array +hle-swf-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-px* (make-array +hle-swf-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-ix* (make-array +hle-swf-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-w* (make-array +hle-swf-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-h* (make-array +hle-swf-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-total* (make-array +hle-swf-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-frame* (make-array +hle-swf-max+ :element-type '(unsigned-byte 32) :initial-element 0))

(defun hle-swf-save-root ()
  "save the root movie, dictionary, draw clipping and framebuffer state"
  (setq *hle-swf-sv-ch-count* *ch-count*
        *hle-swf-sv-mv-overflow* *mv-overflow*
        *hle-swf-sv-mv-insns* *mv-insns*
        *hle-swf-sv-stage-w* *flash-stage-w*
        *hle-swf-sv-stage-h* *flash-stage-h*
        *hle-swf-sv-bg* *flash-bg*
        *hle-swf-sv-fb-ea* *fb-ea*
        *hle-swf-sv-fb-w* *fb-w*
        *hle-swf-sv-fb-h* *fb-h*
        *hle-swf-sv-fb-ok* *fb-ok*
        *hle-swf-sv-mx-base* *mx-base*
        *hle-swf-sv-mv-draw-mid* *mv-draw-mid*
        *hle-swf-sv-clip-n* *clip-n*
        *hle-swf-sv-clip-cur* *clip-cur*
        *hle-swf-sv-clip-mode* *clip-mode*
        *hle-swf-sv-clip-mask-ea* *clip-mask-ea*
        *hle-swf-sv-fmt-verbose* *fmt-verbose*
        *hle-swf-sv-mv-fb* *mv-fb-alloc-p*
        *hle-swf-sv-audio* *audio-on*)
  (dotimes (i +ch-max+)
    (setf (aref *hle-swf-sv-ch-id* i) (wrap 32 (aref *ch-id* i))
          (aref *hle-swf-sv-ch-type* i) (wrap 32 (aref *ch-type* i))
          (aref *hle-swf-sv-ch-ea* i) (wrap 32 (aref *ch-ea* i))
          (aref *hle-swf-sv-ch-len* i) (wrap 32 (aref *ch-len* i))
          (aref *hle-swf-sv-ch-data* i) (wrap 32 (aref *ch-data* i))
          (aref *hle-swf-sv-ch-w* i) (wrap 32 (aref *ch-w* i))
          (aref *hle-swf-sv-ch-h* i) (wrap 32 (aref *ch-h* i))
          (aref *hle-swf-sv-ch-dict* i) (wrap 32 (aref *ch-dict* i))))
  (dotimes (i (* +mv-dict-max+ 65536))
    (setf (aref *hle-swf-sv-ch-slot* i) (wrap 32 (aref *ch-slot* i))))
  (dotimes (i +mv-dict-max+)
    (setf (aref *hle-swf-sv-ld-body* i) (wrap 32 (aref *ld-body* i))
          (aref *hle-swf-sv-ld-raw-len* i) (wrap 32 (aref *ld-raw-len* i))
          (aref *hle-swf-sv-ld-blen* i) (wrap 32 (aref *ld-blen* i))
          (aref *hle-swf-sv-ld-ix* i) (wrap 32 (aref *ld-ix* i))
          (aref *hle-swf-sv-ld-frames* i) (wrap 32 (aref *ld-frames* i))
          (aref *hle-swf-sv-ld-ver* i) (wrap 32 (aref *ld-ver* i))
          (aref *hle-swf-sv-ld-fps* i) (wrap 32 (aref *ld-fps* i))
          (aref *hle-swf-sv-ld-bg* i) (wrap 32 (aref *ld-bg* i))
          (aref *hle-swf-sv-ld-has-bg* i) (wrap 32 (aref *ld-has-bg* i))
          (aref *hle-swf-sv-ld-jt-ea* i) (wrap 32 (aref *ld-jt-ea* i))
          (aref *hle-swf-sv-ld-jt-len* i) (wrap 32 (aref *ld-jt-len* i))))
  (dotimes (i +mv-max+)
    (setf (aref *hle-swf-sv-mv-used* i) (wrap 32 (aref *mv-used* i))
          (aref *hle-swf-sv-mv-parent* i) (wrap 32 (aref *mv-parent* i))
          (aref *hle-swf-sv-mv-depth* i) (wrap 32 (aref *mv-depth* i))
          (aref *hle-swf-sv-mv-char* i) (wrap 32 (aref *mv-char* i))
          (aref *hle-swf-sv-mv-start* i) (wrap 32 (aref *mv-start* i))
          (aref *hle-swf-sv-mv-cursor* i) (wrap 32 (aref *mv-cursor* i))
          (aref *hle-swf-sv-mv-end* i) (wrap 32 (aref *mv-end* i))
          (aref *hle-swf-sv-mv-frame* i) (wrap 32 (aref *mv-frame* i))
          (aref *hle-swf-sv-mv-total* i) (wrap 32 (aref *mv-total* i))
          (aref *hle-swf-sv-mv-playing* i) (wrap 32 (aref *mv-playing* i))
          (aref *hle-swf-sv-mv-count* i) (wrap 32 (aref *mv-count* i))
          (aref *hle-swf-sv-mv-obj* i) (wrap 32 (aref *mv-obj* i))
          (aref *hle-swf-sv-mv-fresh* i) (wrap 32 (aref *mv-fresh* i))
          (aref *hle-swf-sv-mv-dict* i) (wrap 32 (aref *mv-dict* i))
          (aref *hle-swf-sv-mv-dict-own* i) (wrap 32 (aref *mv-dict-own* i))
          (aref *hle-swf-sv-mv-pic* i) (wrap 32 (aref *mv-pic* i))
          (aref *hle-swf-sv-mv-pic-w* i) (wrap 32 (aref *mv-pic-w* i))
          (aref *hle-swf-sv-mv-pic-h* i) (wrap 32 (aref *mv-pic-h* i))))
  (dotimes (i +clip-max+)
    (setf (aref *hle-swf-sv-clip-end* i) (wrap 32 (aref *clip-end* i))
          (aref *hle-swf-sv-clip-mask* i) (wrap 32 (aref *clip-mask* i))))
  (dotimes (i 26)
    (setf (aref *hle-swf-sv-swfix* i)
          (mem-read 32 (+ +rt-swfix+ (* i 4)))))
  (dotimes (i +mv-max+)
    (when (= (aref *hle-swf-sv-mv-used* i) 1)
      (let ((base (wrap 32 (* i +mv-dl-max+ +dl-size+)))
            (n (wrap 32 (aref *hle-swf-sv-mv-count* i))))
        (declare (type u32 base n))
        (let ((lim (wrap 32 (* n +dl-size+)))
              (j 0))
          (declare (type u32 lim j))
          (loop while (< j lim) do
            (setf (aref *hle-swf-save-dl* (+ base j))
                  (aref *dl* (+ base j)))
            (setq j (+ j 1)))))))
  nil)

(defun hle-swf-restore-root ()
  "restore the root movie, dictionary, draw clipping and framebuffer state"
  (dotimes (i +ch-max+)
    (setf (aref *ch-id* i) (wrap 16 (aref *hle-swf-sv-ch-id* i))
          (aref *ch-type* i) (wrap 16 (aref *hle-swf-sv-ch-type* i))
          (aref *ch-ea* i) (wrap 32 (aref *hle-swf-sv-ch-ea* i))
          (aref *ch-len* i) (wrap 32 (aref *hle-swf-sv-ch-len* i))
          (aref *ch-data* i) (wrap 32 (aref *hle-swf-sv-ch-data* i))
          (aref *ch-w* i) (wrap 16 (aref *hle-swf-sv-ch-w* i))
          (aref *ch-h* i) (wrap 16 (aref *hle-swf-sv-ch-h* i))
          (aref *ch-dict* i) (wrap 8 (aref *hle-swf-sv-ch-dict* i))))
  (dotimes (i (* +mv-dict-max+ 65536))
    (setf (aref *ch-slot* i) (wrap 16 (aref *hle-swf-sv-ch-slot* i))))
  (dotimes (i +mv-dict-max+)
    (setf (aref *ld-body* i) (wrap 32 (aref *hle-swf-sv-ld-body* i))
          (aref *ld-raw-len* i) (wrap 32 (aref *hle-swf-sv-ld-raw-len* i))
          (aref *ld-blen* i) (wrap 32 (aref *hle-swf-sv-ld-blen* i))
          (aref *ld-ix* i) (wrap 32 (aref *hle-swf-sv-ld-ix* i))
          (aref *ld-frames* i) (wrap 32 (aref *hle-swf-sv-ld-frames* i))
          (aref *ld-ver* i) (wrap 32 (aref *hle-swf-sv-ld-ver* i))
          (aref *ld-fps* i) (wrap 32 (aref *hle-swf-sv-ld-fps* i))
          (aref *ld-bg* i) (wrap 32 (aref *hle-swf-sv-ld-bg* i))
          (aref *ld-has-bg* i) (wrap 32 (aref *hle-swf-sv-ld-has-bg* i))
          (aref *ld-jt-ea* i) (wrap 32 (aref *hle-swf-sv-ld-jt-ea* i))
          (aref *ld-jt-len* i) (wrap 32 (aref *hle-swf-sv-ld-jt-len* i))))
  (dotimes (i +mv-max+)
    (setf (aref *mv-used* i) (wrap 8 (aref *hle-swf-sv-mv-used* i))
          (aref *mv-parent* i) (wrap 16 (aref *hle-swf-sv-mv-parent* i))
          (aref *mv-depth* i) (wrap 16 (aref *hle-swf-sv-mv-depth* i))
          (aref *mv-char* i) (wrap 16 (aref *hle-swf-sv-mv-char* i))
          (aref *mv-start* i) (wrap 32 (aref *hle-swf-sv-mv-start* i))
          (aref *mv-cursor* i) (wrap 32 (aref *hle-swf-sv-mv-cursor* i))
          (aref *mv-end* i) (wrap 32 (aref *hle-swf-sv-mv-end* i))
          (aref *mv-frame* i) (wrap 16 (aref *hle-swf-sv-mv-frame* i))
          (aref *mv-total* i) (wrap 16 (aref *hle-swf-sv-mv-total* i))
          (aref *mv-playing* i) (wrap 8 (aref *hle-swf-sv-mv-playing* i))
          (aref *mv-count* i) (wrap 16 (aref *hle-swf-sv-mv-count* i))
          (aref *mv-obj* i) (wrap 32 (aref *hle-swf-sv-mv-obj* i))
          (aref *mv-fresh* i) (wrap 8 (aref *hle-swf-sv-mv-fresh* i))
          (aref *mv-dict* i) (wrap 8 (aref *hle-swf-sv-mv-dict* i))
          (aref *mv-dict-own* i) (wrap 8 (aref *hle-swf-sv-mv-dict-own* i))
          (aref *mv-pic* i) (wrap 32 (aref *hle-swf-sv-mv-pic* i))
          (aref *mv-pic-w* i) (wrap 32 (aref *hle-swf-sv-mv-pic-w* i))
          (aref *mv-pic-h* i) (wrap 32 (aref *hle-swf-sv-mv-pic-h* i))))
  (dotimes (i +mv-max+)
    (when (= (aref *hle-swf-sv-mv-used* i) 1)
      (let ((base (wrap 32 (* i +mv-dl-max+ +dl-size+)))
            (n (wrap 32 (aref *hle-swf-sv-mv-count* i))))
        (declare (type u32 base n))
        (let ((lim (wrap 32 (* n +dl-size+)))
              (j 0))
          (declare (type u32 lim j))
          (loop while (< j lim) do
            (setf (aref *dl* (+ base j))
                  (aref *hle-swf-save-dl* (+ base j)))
            (setq j (+ j 1)))))))
  (dotimes (i +clip-max+)
    (setf (aref *clip-end* i) (wrap 16 (aref *hle-swf-sv-clip-end* i))
          (aref *clip-mask* i) (wrap 32 (aref *hle-swf-sv-clip-mask* i))))
  (video-forget-from *hle-swf-sv-ch-count*)
  (setq *ch-count* *hle-swf-sv-ch-count*
        *mv-overflow* *hle-swf-sv-mv-overflow*
        *mv-insns* *hle-swf-sv-mv-insns*
        *flash-stage-w* *hle-swf-sv-stage-w*
        *flash-stage-h* *hle-swf-sv-stage-h*
        *flash-bg* *hle-swf-sv-bg*
        *fb-ea* *hle-swf-sv-fb-ea*
        *fb-w* *hle-swf-sv-fb-w*
        *fb-h* *hle-swf-sv-fb-h*
        *fb-ok* *hle-swf-sv-fb-ok*
        *mx-base* *hle-swf-sv-mx-base*
        *mv-draw-mid* *hle-swf-sv-mv-draw-mid*
        *clip-n* *hle-swf-sv-clip-n*
        *clip-cur* *hle-swf-sv-clip-cur*
        *clip-mode* *hle-swf-sv-clip-mode*
        *clip-mask-ea* *hle-swf-sv-clip-mask-ea*
        *fmt-verbose* *hle-swf-sv-fmt-verbose*
        *mv-fb-alloc-p* *hle-swf-sv-mv-fb*
        *audio-on* *hle-swf-sv-audio*)
  nil)

(defun hle-swf-swfix-load (ix)
  "copy the parsed nested SWF header fields from IX into the root SWF index area"
  (declare (type u32 ix))
  (dotimes (i 26)
    (mem-write 32 (+ +rt-swfix+ (* i 4))
               (mem-read 32 (+ ix (* i 4)))))
  nil)

(defun hle-swf-swfix-restore ()
  "restore the root SWF index area saved before nested movie-reset"
  (dotimes (i 26)
    (mem-write 32 (+ +rt-swfix+ (* i 4))
               (aref *hle-swf-sv-swfix* i)))
  nil)

(defun hle-swf-pixel-le (px n)
  "convert N big-endian ARGB frame words at PX to little-endian BitmapData order"
  (declare (type u32 px n))
  (let ((i 0))
    (declare (type u32 i))
    (loop while (< i n) do
      (let ((c (mem-read 32 (+ px (* i 4)))))
        (declare (type u32 c))
        (mem-write 32 (+ px (* i 4)) c :le))
      (setq i (+ i 1))))
  nil)

;;; ---- isolated nested AVM2 VM ------------------------------------------

(defparameter *hle-swf-playing* (make-array +hle-swf-max+ :element-type '(unsigned-byte 8) :initial-element 1))
(defparameter *hle-swf-initdone* (make-array +hle-swf-max+ :element-type '(unsigned-byte 8) :initial-element 0))

(defun hle-swf-register (owner content bmp bd px ix w h total)
  "remember an active nested SWF timeline for CONTENT under OWNER -> slot, or 0"
  (declare (type u32 owner content bmp bd px ix w h total))
  (let ((slot +hle-swf-max+)
        (i 0))
    (declare (type u32 slot i))
    (loop while (< i *hle-swf-n*) do
      (when (and (= slot +hle-swf-max+)
                 (= (aref *hle-swf-active* i) 0))
        (setq slot i))
      (setq i (+ i 1)))
    (when (and (= slot +hle-swf-max+) (< *hle-swf-n* +hle-swf-max+))
      (setq slot *hle-swf-n*
            *hle-swf-n* (+ *hle-swf-n* 1)))
    (when (< slot +hle-swf-max+)
      (let ((avm1 (hle-swf-avm1-vm-alloc)))
        (declare (type u32 avm1))
        (setf (aref *hle-swf-active* slot) 1
              (aref *hle-swf-owner* slot) owner
              (aref *hle-swf-content* slot) content
              (aref *hle-swf-bmp* slot) bmp
              (aref *hle-swf-bd* slot) bd
              (aref *hle-swf-px* slot) px
              (aref *hle-swf-ix* slot) ix
              (aref *hle-swf-w* slot) w
              (aref *hle-swf-h* slot) h
              (aref *hle-swf-total* slot) (if (< total 1) 1 total)
              (aref *hle-swf-frame* slot) 1
              (aref *hle-swf-avm1-vm-slot* slot) (wrap 8 avm1)
              (aref *hle-swf-playing* slot) 1
              (aref *hle-swf-initdone* slot) 0)))
    slot))

(defun hle-swf-render-frame (cpu slot ix target w h px newframe)
  "render 1-based TARGET of nested SLOT into PX, running any nested VM scripts"
  (declare (type isa.avm2:avm2 cpu) (type u32 slot ix target w h px)
           (type u8 newframe))
  (hle-swf-save-root)
  (setq *mv-fb-alloc-p* 0 *fmt-verbose* 0 *audio-on* 0)
  (hle-swf-swfix-load ix)
  (movie-reset)
  (hle-swf-swfix-restore)
  (setq *fb-ea* px *fb-w* w *fb-h* h *fb-ok* 1)
  (let ((avm1 (wrap 32 (aref *hle-swf-avm1-vm-slot* slot))))
    (declare (type u32 avm1))
    (if (< avm1 +hle-swf-avm1-vm-max+)
        (hle-swf-avm1-render slot avm1 ix target newframe)
      (progn
        (mv-prime 0)
        (when (> target 1)
          (dotimes (i +mv-max+)
            (setf (aref *mv-fresh* i) 0))
          (let ((k 2))
            (declare (type u32 k))
            (loop while (<= k target) do
              (movie-step 0 0)
              (setq k (+ k 1)))))
        (movie-render))))
  (hle-swf-pixel-le px (wrap 32 (* w h)))
  (hle-swf-restore-root)
  nil)

(defun hle-avm2-loader-reset ()
  "forget all nested SWF timelines for a fresh AVM2 movie"
  (setq *hle-swf-n* 0)
  (dotimes (i +hle-swf-avm1-vm-max+)
    (setf (aref *hle-swf-avm1-used* i) 0))
  (dotimes (i +hle-swf-max+)
    (setf (aref *hle-swf-avm1-vm-slot* i) +hle-swf-avm1-vm-max+))
  nil)

(defun hle-avm2-loader-tick ()
  "advance every active nested SWF timeline and queue its enterFrame event"
  (when (or (/= *rt-vm* +vm-avm2+) (= *hle-swf-n* 0))
    (return-from hle-avm2-loader-tick 0))
  (let ((cpu *rt-avm2*)
        (evk 0)
        (fired 0)
        (i 0))
    (declare (type isa.avm2:avm2 cpu) (type u32 evk fired i))
    (loop while (< i *hle-swf-n*) do
      (when (= (aref *hle-swf-active* i) 1)
        (let ((owner (aref *hle-swf-owner* i))
              (content (aref *hle-swf-content* i)))
          (declare (type u32 owner content))
          (let ((live (if (and (/= owner 0) (/= content 0))
                          (if (= (hle-obj-ref owner *hle-content-str*) content)
                              1 0)
                          0)))
            (declare (type u32 live))
            (if (= live 1)
                (let ((avm1 (wrap 32 (aref *hle-swf-avm1-vm-slot* i)))
                      (target 0)
                      (newframe 0))
                  (declare (type u32 avm1 target) (type u8 newframe))
                  (if (< avm1 +hle-swf-avm1-vm-max+)
                      (cond ((= (aref *hle-swf-initdone* i) 0)
                             (setq target 1 newframe 1))
                            ((= (aref *hle-swf-playing* i) 1)
                             (let* ((total (aref *hle-swf-total* i))
                                    (next (wrap 32 (+ 1 (aref *hle-swf-frame* i)))))
                               (declare (type u32 total next))
                               (when (> next total) (setq next 1))
                               (setq target next newframe 1)))
                            (t (setq target (aref *hle-swf-frame* i)
                                     newframe 0)))
                      (let* ((total (aref *hle-swf-total* i))
                             (next (wrap 32 (+ 1 (aref *hle-swf-frame* i)))))
                        (declare (type u32 total next))
                        (when (> next total) (setq next 1))
                        (setf (aref *hle-swf-frame* i) next)
                        (setq target next newframe 1)))
                  (hle-swf-render-frame cpu i (aref *hle-swf-ix* i) target
                                        (aref *hle-swf-w* i)
                                        (aref *hle-swf-h* i)
                                        (aref *hle-swf-px* i) newframe)
                  (when (= fired 0)
                    (when (= evk 0)
                      (setq evk (isa.avm2:avm2-make-str-lit cpu "enterFrame")))
                    (when (/= evk 0)
                      (let ((sp (isa.avm2:avm2-sp cpu)))
                        (declare (type u16 sp))
                        (when (= (hle-avm2-event-fire cpu content evk sp) 1)
                          (setq fired 1))))))
                (setf (aref *hle-swf-active* i) 0)))))
      (setq i (+ i 1)))
    fired))

(defun hle-avm2-loader-avm1 (cpu owner ix)
  "render the first frame of the AVM1 SWF of the index IX into a Bitmap child of a display
   content object under Loader OWNER -> content object, or 0"
  (declare (type isa.avm2:avm2 cpu) (type u32 owner ix))
  (hle-swf-save-root)
  ;; movie-reset allocates a fresh loaded framebuffer only when the nested
  ;; stage has a non-zero size, so clear the saved fb flags first
  (setq *fb-ok* 0 *fb-ea* 0 *fb-w* 0 *fb-h* 0 *fmt-verbose* 0)
  (hle-swf-swfix-load ix)
  (movie-reset)
  (hle-swf-swfix-restore)
  (let ((result 0)
        (lw 0) (lh 0) (px 0) (bmp 0) (bd 0) (total 1) (rendered 0))
    (declare (type u32 result lw lh px bmp bd total) (type u8 rendered))
    (when (and (= *fb-ok* 1) (> *fb-w* 0) (> *fb-h* 0)
               (<= *fb-w* 2048) (<= *fb-h* 2048))
      (mv-prime 0)
      (movie-render)
      (setq lw (wrap 32 *fb-w*)
            lh (wrap 32 *fb-h*)
            px (wrap 32 *fb-ea*)
            total (wrap 32 (mem-read 32 (+ ix swf-ix-frames))))
      (when (= total 0) (setq total 1))
      (when (/= px 0)
        ;; the shape framebuffer stores ARGB words big-endian, while
        ;; BitmapData pixels are little-endian ARGB bytes
        (hle-swf-pixel-le px (wrap 32 (* lw lh)))
        (setq bmp (hle-avm2-bitmap-from-pixels cpu lw lh px))
        (when (/= bmp 0)
          (setq bd (hle-obj-ref bmp *hle-bmpdata-str*)
                rendered 1))))
    (hle-swf-restore-root)
    (when (and (= rendered 1) (/= bmp 0))
      (let ((content (isa.avm2:avm2-make-obj cpu *hle-display-class* 8)))
        (declare (type u32 content))
        (when (/= content 0)
          (hle-obj-set-int cpu content *hle-bw-str* lw)
          (hle-obj-set-int cpu content *hle-bh-str* lh)
          (hle-avm2-child-insert cpu content bmp #x7FFFFFFF)
          (hle-swf-register owner content bmp bd px ix lw lh total)
          (setq result content))))
    result))
