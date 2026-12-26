;;;; loadswf.lisp - render the first frame of a loaded SWF for an AVM2 Loader.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; A Loader loadBytes or load with SWF bytes parses the nested SWF into
;;;; guest memory, saves the root movie state, runs the existing first-frame
;;;; timeline placement and software rasterizer on the nested SWF, and wraps
;;;; the rendered pixels in a Bitmap under a display-object content wrapper.
;;;; The root dictionary, display lists, stage and framebuffer are then
;;;; restored.  Nested AVM2 and AVM1 scripts run on later frames through
;;;; isolated VMs, nested loader progress and open events are not dispatched,
;;;; and the loaded stage size is capped at 2048 pixels per side.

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
          (aref *hle-swf-sv-ch-h* i) (wrap 32 (aref *ch-h* i))))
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
          (aref *hle-swf-sv-mv-fresh* i) (wrap 32 (aref *mv-fresh* i))))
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
          (aref *ch-h* i) (wrap 16 (aref *hle-swf-sv-ch-h* i))))
  (dotimes (i 65536)
    (setf (aref *ch-slot* i) 0))
  (let ((n (wrap 32 *hle-swf-sv-ch-count*)))
    (declare (type u32 n))
    (dotimes (i n)
      (let ((id (wrap 32 (aref *hle-swf-sv-ch-id* i))))
        (declare (type u32 id))
        (when (< id 65536)
          (setf (aref *ch-slot* id) (wrap 16 (+ i 1)))))))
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
          (aref *mv-fresh* i) (wrap 8 (aref *hle-swf-sv-mv-fresh* i))))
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

(defconstant +hle-swf-vm-max+ 8)
(defconstant +hle-swf-vm-abc+ 8)
(defconstant +hle-swf-vm-scope+ 4096)
(defparameter *hle-swf-vm-used* (make-array +hle-swf-vm-max+ :element-type '(unsigned-byte 8) :initial-element 0))
(defparameter *hle-swf-vm-slot* (make-array +hle-swf-max+ :element-type '(unsigned-byte 8) :initial-element +hle-swf-vm-max+))
(defparameter *hle-swf-playing* (make-array +hle-swf-max+ :element-type '(unsigned-byte 8) :initial-element 1))
(defparameter *hle-swf-initdone* (make-array +hle-swf-max+ :element-type '(unsigned-byte 8) :initial-element 0))
(defparameter *hle-swf-vm-globals* (make-array +hle-swf-vm-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-vm-rec* (make-array +hle-swf-vm-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-vm-doc* (make-array +hle-swf-vm-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-vm-abcn* (make-array +hle-swf-vm-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-vm-abcix* (make-array (* +hle-swf-vm-max+ 1024) :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-vm-abcend* (make-array (* +hle-swf-vm-max+ 1024) :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-vm-abcea* (make-array (* +hle-swf-vm-max+ 1024) :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-vm-abclen* (make-array (* +hle-swf-vm-max+ 1024) :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-vm-clshash* (make-array (* +hle-swf-vm-max+ 1024) :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-vm-clsrec* (make-array (* +hle-swf-vm-max+ 1024) :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-vm-cthash* (make-array (* +hle-swf-vm-max+ 8192) :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-vm-ctrec* (make-array (* +hle-swf-vm-max+ 8192) :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-vm-ctstate* (make-array (* +hle-swf-vm-max+ 8192) :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-vm-ctkind* (make-array (* +hle-swf-vm-max+ 8192) :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-vm-ctmethod* (make-array (* +hle-swf-vm-max+ 8192) :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-vm-fsn* (make-array +hle-swf-vm-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-vm-fsobj* (make-array (* +hle-swf-vm-max+ 128) :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-vm-fsframe* (make-array (* +hle-swf-vm-max+ 128) :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-vm-fsfn* (make-array (* +hle-swf-vm-max+ 128) :element-type '(unsigned-byte 64) :initial-element 0))
(defparameter *hle-swf-vm-name-ea* 0)
(defparameter *hle-swf-vm-name-len* 0)

(defparameter *hle-swf-sv-abcix* (make-array 1024 :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-sv-abcend* (make-array 1024 :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-sv-abcea* (make-array 1024 :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-sv-abclen* (make-array 1024 :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-sv-clshash* (make-array 1024 :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-sv-clsrec* (make-array 1024 :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-sv-cthash* (make-array 8192 :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-sv-ctrec* (make-array 8192 :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-sv-ctstate* (make-array 8192 :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-sv-ctkind* (make-array 8192 :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-sv-ctmethod* (make-array 8192 :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-sv-fsobj* (make-array 128 :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-sv-fsframe* (make-array 128 :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-sv-fsfn* (make-array 128 :element-type '(unsigned-byte 64) :initial-element 0))
(defparameter *hle-swf-sv-scopes* (make-array +hle-swf-vm-scope+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-sv-rt* (make-array 20 :element-type '(unsigned-byte 32) :initial-element 0))

(defun hle-swf-rt-save ()
  "save the root AVM2 class, ABC, frame-script and event state"
  (dotimes (i 1024)
    (setf (aref *hle-swf-sv-abcix* i) (aref *rt-abcs* i)
          (aref *hle-swf-sv-abcend* i) (aref *rt-abc-end* i)
          (aref *hle-swf-sv-abcea* i) (aref *rt-abc-ea* i)
          (aref *hle-swf-sv-abclen* i) (aref *rt-abc-len* i)
          (aref *hle-swf-sv-clshash* i) (aref *rt-cls-name-hash* i)
          (aref *hle-swf-sv-clsrec* i) (aref *rt-cls-rec* i)))
  (dotimes (i 8192)
    (setf (aref *hle-swf-sv-cthash* i) (aref *rt-ctrait-hash* i)
          (aref *hle-swf-sv-ctrec* i) (aref *rt-ctrait-rec* i)
          (aref *hle-swf-sv-ctstate* i) (aref *rt-ctrait-state* i)
          (aref *hle-swf-sv-ctkind* i) (aref *rt-ctrait-kind* i)
          (aref *hle-swf-sv-ctmethod* i) (aref *rt-ctrait-method* i)))
  (dotimes (i 128)
    (setf (aref *hle-swf-sv-fsobj* i) (aref *hle-fs-obj* i)
          (aref *hle-swf-sv-fsframe* i) (aref *hle-fs-frame* i)
          (aref *hle-swf-sv-fsfn* i) (aref *hle-fs-fn* i)))
  (setf (aref *hle-swf-sv-rt* 0) (wrap 32 *rt-abc-count*)
        (aref *hle-swf-sv-rt* 1) (wrap 32 *rt-abc-cur*)
        (aref *hle-swf-sv-rt* 2) (wrap 32 *rt-abc-slice*)
        (aref *hle-swf-sv-rt* 3) (wrap 32 *rt-script-cur*)
        (aref *hle-swf-sv-rt* 4) (wrap 32 *rt-doc-done*)
        (aref *hle-swf-sv-rt* 5) (wrap 32 *hle-fs-n*)
        (aref *hle-swf-sv-rt* 6) (wrap 32 *rt-stop*)
        (aref *hle-swf-sv-rt* 7) (wrap 32 *rt-arg*)
        (aref *hle-swf-sv-rt* 8) (wrap 32 *rt-name-ea*)
        (aref *hle-swf-sv-rt* 9) (wrap 32 *rt-name-len*)
        (aref *hle-swf-sv-rt* 10) (wrap 32 *hle-pend-n*)
        (aref *hle-swf-sv-rt* 11) (wrap 32 *rt-find-tag*)
        (aref *hle-swf-sv-rt* 12) (wrap 32 *rt-find-val*))
  nil)

(defun hle-swf-rt-restore ()
  "restore the root AVM2 class, ABC, frame-script and event state"
  (dotimes (i 1024)
    (setf (aref *rt-abcs* i) (aref *hle-swf-sv-abcix* i)
          (aref *rt-abc-end* i) (aref *hle-swf-sv-abcend* i)
          (aref *rt-abc-ea* i) (aref *hle-swf-sv-abcea* i)
          (aref *rt-abc-len* i) (aref *hle-swf-sv-abclen* i)
          (aref *rt-cls-name-hash* i) (aref *hle-swf-sv-clshash* i)
          (aref *rt-cls-rec* i) (aref *hle-swf-sv-clsrec* i)))
  (dotimes (i 8192)
    (setf (aref *rt-ctrait-hash* i) (aref *hle-swf-sv-cthash* i)
          (aref *rt-ctrait-rec* i) (aref *hle-swf-sv-ctrec* i)
          (aref *rt-ctrait-state* i) (aref *hle-swf-sv-ctstate* i)
          (aref *rt-ctrait-kind* i) (aref *hle-swf-sv-ctkind* i)
          (aref *rt-ctrait-method* i) (aref *hle-swf-sv-ctmethod* i)))
  (dotimes (i 128)
    (setf (aref *hle-fs-obj* i) (aref *hle-swf-sv-fsobj* i)
          (aref *hle-fs-frame* i) (aref *hle-swf-sv-fsframe* i)
          (aref *hle-fs-fn* i) (aref *hle-swf-sv-fsfn* i)))
  (setq *rt-abc-count* (aref *hle-swf-sv-rt* 0)
        *rt-abc-cur* (aref *hle-swf-sv-rt* 1)
        *rt-abc-slice* (aref *hle-swf-sv-rt* 2)
        *rt-script-cur* (aref *hle-swf-sv-rt* 3)
        *rt-doc-done* (aref *hle-swf-sv-rt* 4)
        *hle-fs-n* (aref *hle-swf-sv-rt* 5)
        *rt-stop* (aref *hle-swf-sv-rt* 6)
        *rt-arg* (aref *hle-swf-sv-rt* 7)
        *rt-name-ea* (aref *hle-swf-sv-rt* 8)
        *rt-name-len* (aref *hle-swf-sv-rt* 9)
        *hle-pend-n* (aref *hle-swf-sv-rt* 10)
        *rt-find-tag* (wrap 8 (aref *hle-swf-sv-rt* 11))
        *rt-find-val* (wrap 64 (aref *hle-swf-sv-rt* 12)))
  nil)

(defun hle-swf-vm-zero-tables ()
  "clear the global AVM2 tables before loading a nested VM"
  (dotimes (i 1024)
    (setf (aref *rt-abcs* i) 0
          (aref *rt-abc-end* i) 0
          (aref *rt-abc-ea* i) 0
          (aref *rt-abc-len* i) 0
          (aref *rt-cls-name-hash* i) 0
          (aref *rt-cls-rec* i) 0))
  (dotimes (i 8192)
    (setf (aref *rt-ctrait-hash* i) 0
          (aref *rt-ctrait-rec* i) 0
          (aref *rt-ctrait-state* i) 0
          (aref *rt-ctrait-kind* i) 0
          (aref *rt-ctrait-method* i) 0))
  (dotimes (i 128)
    (setf (aref *hle-fs-obj* i) 0
          (aref *hle-fs-frame* i) 0
          (aref *hle-fs-fn* i) 0))
  (setq *rt-abc-count* 0 *rt-abc-cur* 0 *rt-abc-slice* 0
        *rt-script-cur* 0 *rt-doc-done* 0 *hle-fs-n* 0
        *hle-pend-n* 0)
  nil)

(defun hle-swf-vm-tables-load (vm)
  "copy the VM slot VM into the global AVM2 tables"
  (declare (type u32 vm))
  (dotimes (i 1024)
    (setf (aref *rt-abcs* i) (aref *hle-swf-vm-abcix* (+ (* vm 1024) i))
          (aref *rt-abc-end* i) (aref *hle-swf-vm-abcend* (+ (* vm 1024) i))
          (aref *rt-abc-ea* i) (aref *hle-swf-vm-abcea* (+ (* vm 1024) i))
          (aref *rt-abc-len* i) (aref *hle-swf-vm-abclen* (+ (* vm 1024) i))
          (aref *rt-cls-name-hash* i) (aref *hle-swf-vm-clshash* (+ (* vm 1024) i))
          (aref *rt-cls-rec* i) (aref *hle-swf-vm-clsrec* (+ (* vm 1024) i))))
  (dotimes (i 8192)
    (setf (aref *rt-ctrait-hash* i) (aref *hle-swf-vm-cthash* (+ (* vm 8192) i))
          (aref *rt-ctrait-rec* i) (aref *hle-swf-vm-ctrec* (+ (* vm 8192) i))
          (aref *rt-ctrait-state* i) (aref *hle-swf-vm-ctstate* (+ (* vm 8192) i))
          (aref *rt-ctrait-kind* i) (aref *hle-swf-vm-ctkind* (+ (* vm 8192) i))
          (aref *rt-ctrait-method* i) (aref *hle-swf-vm-ctmethod* (+ (* vm 8192) i))))
  (dotimes (i 128)
    (setf (aref *hle-fs-obj* i) (aref *hle-swf-vm-fsobj* (+ (* vm 128) i))
          (aref *hle-fs-frame* i) (aref *hle-swf-vm-fsframe* (+ (* vm 128) i))
          (aref *hle-fs-fn* i) (aref *hle-swf-vm-fsfn* (+ (* vm 128) i))))
  (setq *rt-abc-count* (aref *hle-swf-vm-abcn* vm)
        *rt-abc-cur* 0 *rt-abc-slice* 0 *rt-script-cur* 0
        *rt-doc-done* 1 *hle-fs-n* (aref *hle-swf-vm-fsn* vm)
        *hle-pend-n* 0)
  nil)

(defun hle-swf-vm-tables-store (vm)
  "copy the global AVM2 tables to VM slot VM"
  (declare (type u32 vm))
  (dotimes (i 1024)
    (setf (aref *hle-swf-vm-abcix* (+ (* vm 1024) i)) (aref *rt-abcs* i)
          (aref *hle-swf-vm-abcend* (+ (* vm 1024) i)) (aref *rt-abc-end* i)
          (aref *hle-swf-vm-abcea* (+ (* vm 1024) i)) (aref *rt-abc-ea* i)
          (aref *hle-swf-vm-abclen* (+ (* vm 1024) i)) (aref *rt-abc-len* i)
          (aref *hle-swf-vm-clshash* (+ (* vm 1024) i)) (aref *rt-cls-name-hash* i)
          (aref *hle-swf-vm-clsrec* (+ (* vm 1024) i)) (aref *rt-cls-rec* i)))
  (dotimes (i 8192)
    (setf (aref *hle-swf-vm-cthash* (+ (* vm 8192) i)) (aref *rt-ctrait-hash* i)
          (aref *hle-swf-vm-ctrec* (+ (* vm 8192) i)) (aref *rt-ctrait-rec* i)
          (aref *hle-swf-vm-ctstate* (+ (* vm 8192) i)) (aref *rt-ctrait-state* i)
          (aref *hle-swf-vm-ctkind* (+ (* vm 8192) i)) (aref *rt-ctrait-kind* i)
          (aref *hle-swf-vm-ctmethod* (+ (* vm 8192) i)) (aref *rt-ctrait-method* i)))
  (dotimes (i 128)
    (setf (aref *hle-swf-vm-fsobj* (+ (* vm 128) i)) (aref *hle-fs-obj* i)
          (aref *hle-swf-vm-fsframe* (+ (* vm 128) i)) (aref *hle-fs-frame* i)
          (aref *hle-swf-vm-fsfn* (+ (* vm 128) i)) (aref *hle-fs-fn* i)))
  (setf (aref *hle-swf-vm-abcn* vm) (wrap 32 *rt-abc-count*)
        (aref *hle-swf-vm-fsn* vm) (wrap 32 *hle-fs-n*))
  nil)

(defun hle-swf-vm-clone-globals (cpu)
  "copy the root builtin globals into a new object -> its EA, or 0"
  (declare (type isa.avm2:avm2 cpu))
  (let* ((old (isa.avm2:avm2-globals cpu))
         (ng 0))
    (declare (type u32 old ng))
    (with-isa (isa.avm2:avm2)
      (let* ((cnt (mem 32 (+ old isa.avm2:+avm2-obj-count+)))
             (ents (mem 32 (+ old isa.avm2:+avm2-obj-ents+))))
        (declare (type u32 cnt ents))
        (setq ng (isa.avm2:avm2-make-obj cpu 0 (wrap 32 (+ cnt 32))))
        (when (/= ng 0)
          (let ((nd (mem 32 (+ ng isa.avm2:+avm2-obj-ents+)))
                (i 0))
            (declare (type u32 nd i))
            (loop while (< i cnt) do
              (let ((off (* i isa.avm2:+avm2-ent-size+)))
                (declare (type u32 off))
                (set-mem 32 (+ nd off isa.avm2:+avm2-ent-key+)
                         (mem 32 (+ ents off isa.avm2:+avm2-ent-key+)))
                (set-mem 32 (+ nd off isa.avm2:+avm2-ent-tag+)
                         (mem 32 (+ ents off isa.avm2:+avm2-ent-tag+)))
                (set-mem 64 (+ nd off isa.avm2:+avm2-ent-val+)
                         (mem 64 (+ ents off isa.avm2:+avm2-ent-val+))))
              (setq i (+ i 1)))
            (set-mem 32 (+ ng isa.avm2:+avm2-obj-count+) cnt)))))
    ng))

(defun hle-swf-vm-scan-symbol (pay tlen)
  "scan one SymbolClass payload for character 0 -> 1 with the name pointers set"
  (declare (type u32 pay tlen))
  (if (< tlen 2)
      0
      (let ((cnt (wrap 32 (le16 pay)))
            (p (+ pay 2))
            (left (wrap 32 (- tlen 2)))
            (k 0)
            (found 0))
        (declare (type u32 cnt p left k) (type u8 found))
        (loop while (and (< k cnt) (>= left 2) (= found 0)) do
          (let ((cid (le16 p)))
            (declare (type u32 cid))
            (setq p (+ p 2) left (- left 2))
            (if (< left 1)
                (setq k cnt)
                (let ((nlen (wrap 32 (cstr-len p left))))
                  (declare (type u32 nlen))
                  (if (> nlen left)
                      (setq k cnt)
                      (progn
                        (when (= cid 0)
                          (setq *hle-swf-vm-name-ea* p
                                *hle-swf-vm-name-len* nlen
                                found 1))
                        (let ((skip (wrap 32 (+ nlen 1))))
                          (declare (type u32 skip))
                          (setq p (+ p skip) left (- left skip))))))))
          (setq k (+ k 1)))
        (wrap 8 found))))

(defun hle-swf-vm-doc-name (ix)
  "find the SymbolClass name of character 0 in parsed index IX -> 1 with *HLE-SWF-VM-NAME-*"
  (declare (type u32 ix))
  (setq *hle-swf-vm-name-ea* 0 *hle-swf-vm-name-len* 0)
  (let ((tags (mem-read 32 (+ ix swf-ix-tags)))
        (nt (mem-read 32 (+ ix swf-ix-ntags)))
        (i 0)
        (found 0))
    (declare (type u32 tags nt i) (type u8 found))
    (loop while (and (< i nt) (= found 0)) do
      (let ((tt (mem-read 32 (+ tags (* i swf-tag-size) swf-t-type))))
        (declare (type u32 tt))
        (when (or (= tt swf-tag-symbol-class) (= tt 56))
          (let ((pay (mem-read 32 (+ tags (* i swf-tag-size) swf-t-ea)))
                (tlen (mem-read 32 (+ tags (* i swf-tag-size) swf-t-len))))
            (declare (type u32 pay tlen))
            (setq found (wrap 8 (hle-swf-vm-scan-symbol pay tlen)))))
        (setq i (+ i 1))))
    found))

(defun hle-swf-vm-parse-abcs (cpu ix)
  "parse the DoABC blocks of parsed index IX into the global ABC tables -> count"
  (declare (type isa.avm2:avm2 cpu) (type u32 ix))
  (let ((tags (mem-read 32 (+ ix swf-ix-tags)))
        (nt (mem-read 32 (+ ix swf-ix-ntags)))
        (i 0)
        (u 0))
    (declare (type u32 tags nt i u))
    (loop while (and (< i nt) (< u +hle-swf-vm-abc+)) do
      (let ((tt (mem-read 32 (+ tags (* i swf-tag-size) swf-t-type))))
        (declare (type u32 tt))
        (when (or (= tt 72) (= tt 82))
          (let ((pay (mem-read 32 (+ tags (* i swf-tag-size) swf-t-ea)))
                (tlen (mem-read 32 (+ tags (* i swf-tag-size) swf-t-len)))
                (off 0))
            (declare (type u32 pay tlen off))
            (when (and (= tt 82) (>= tlen 5))
              (setq off (wrap 32 (+ 4 (cstr-len (+ pay 4) (- tlen 4)) 1))))
            (let ((aea (wrap 32 (+ pay off)))
                  (alen (wrap 32 (- tlen off))))
              (declare (type u32 aea alen))
              (when (> alen 0)
                (let* ((slice (wrap 32 (max abc-ix-size (+ 4096 (* 16 alen)))))
                       (ixm 0))
                  (declare (type u32 slice ixm))
                  (when (> slice 8388608) (setq slice 8388608))
                  (setq ixm (isa.avm2:avm2-alloc cpu slice))
                  (when (= ixm 0) (return-from hle-swf-vm-parse-abcs 0))
                  (let ((rc (lib:abc-parse aea alen ixm slice)))
                    (declare (type s32 rc))
                    (when (/= rc fmt-ok)
                      (return-from hle-swf-vm-parse-abcs 0)))
                  (setf (aref *rt-abcs* u) ixm
                        (aref *rt-abc-end* u) (+ ixm slice)
                        (aref *rt-abc-ea* u) aea
                        (aref *rt-abc-len* u) alen)
                  (setq u (+ u 1))))))))
      (setq i (+ i 1)))
    (setq *rt-abc-count* u)
    u))

(defun hle-swf-vm-resolve (cpu ea len)
  "resolve a class name with nested VM tables, trying the part after the last dot"
  (declare (type isa.avm2:avm2 cpu) (type u32 ea len))
  (let ((rec (avm2-class-by-name cpu ea len)))
    (declare (type u32 rec))
    (when (= rec 0)
      (let ((off 0) (i 0))
        (declare (type u32 off i))
        (loop while (< i len) do
          (when (= (mem-read 8 (+ ea i)) 46) (setq off (+ i 1)))
          (setq i (+ i 1)))
        (when (and (> off 0) (< off len))
          (setq rec (avm2-class-by-name cpu (+ ea off) (- len off))))))
    rec))

(defun hle-swf-vm-bind-doc (cpu doc owner)
  "bind a nested document object DOC to the host stage and Loader OWNER"
  (declare (type isa.avm2:avm2 cpu) (type u32 doc owner))
  (let ((kroot (isa.avm2:avm2-make-str-lit cpu "root"))
        (kstage (isa.avm2:avm2-make-str-lit cpu "stage"))
        (kparent (if (/= *hle-parent-str* 0) *hle-parent-str* 0))
        (kli (isa.avm2:avm2-make-str-lit cpu "loaderInfo"))
        (kname (isa.avm2:avm2-make-str-lit cpu "name"))
        (rname (isa.avm2:avm2-make-str-lit cpu "root1"))
        (mark (isa.avm2:avm2-make-str-lit cpu "__swfch"))
        (li (if (and (/= owner 0) (/= *hle-cli-str* 0))
                (hle-obj-ref owner *hle-cli-str*) 0)))
    (declare (type u32 kroot kstage kparent kli kname rname mark li))
    (when (and (/= kroot 0) (/= doc 0))
      (isa.avm2:avm2-obj-set cpu doc kroot isa.avm2:+t-obj+ (wrap 64 doc)))
    (when (and (/= kstage 0) (/= *hle-stage* 0))
      (isa.avm2:avm2-obj-set cpu doc kstage isa.avm2:+t-obj+ (wrap 64 *hle-stage*)))
    (when (and (/= kparent 0) (/= owner 0))
      (isa.avm2:avm2-obj-set cpu doc kparent isa.avm2:+t-obj+ (wrap 64 owner)))
    (when (and (/= kli 0) (/= li 0))
      (isa.avm2:avm2-obj-set cpu doc kli isa.avm2:+t-obj+ (wrap 64 li)))
    (when (and (/= kname 0) (/= rname 0))
      (isa.avm2:avm2-obj-set cpu doc kname isa.avm2:+t-str+ (wrap 64 rname)))
    (when (/= mark 0)
      (hle-obj-set-int cpu doc mark 1)))
  nil)

(defun hle-swf-vm-setup (cpu owner ix)
  "create an isolated AVM2 VM for the nested SWF at IX under OWNER -> VM index, or +HLE-SWF-VM-MAX+"
  (declare (type isa.avm2:avm2 cpu) (type u32 owner ix))
  (when (= (hle-swf-vm-doc-name ix) 0)
    (return-from hle-swf-vm-setup +hle-swf-vm-max+))
  (let ((name-ea *hle-swf-vm-name-ea*)
        (name-len *hle-swf-vm-name-len*)
        (vm +hle-swf-vm-max+))
    (declare (type u32 name-ea name-len vm))
    (let ((k 0))
      (declare (type u32 k))
      (loop while (and (< k +hle-swf-vm-max+) (= vm +hle-swf-vm-max+)) do
        (when (= (aref *hle-swf-vm-used* k) 0) (setq vm k))
        (setq k (+ k 1))))
    (when (= vm +hle-swf-vm-max+)
      (return-from hle-swf-vm-setup +hle-swf-vm-max+))
    (let ((oldg (isa.avm2:avm2-globals cpu))
          (oldabc (isa.avm2:avm2-abc cpu))
          (oldmth (isa.avm2:avm2-mth cpu))
          (ok 0))
      (declare (type u32 oldg oldabc oldmth ok))
      (hle-swf-rt-save)
      (dotimes (i +hle-swf-vm-scope+)
        (setf (aref *hle-swf-sv-scopes* i) (aref *rt-script-scopes* i)
              (aref *rt-script-scopes* i) 0))
      (let ((ng (hle-swf-vm-clone-globals cpu)))
        (declare (type u32 ng))
        (when (/= ng 0)
          (hle-swf-vm-zero-tables)
          (setf (isa.avm2:avm2-globals cpu) ng)
          (let ((na (hle-swf-vm-parse-abcs cpu ix)))
            (declare (type u32 na))
            (when (> na 0)
              (avm2-register-all cpu)
              (let ((rec (hle-swf-vm-resolve cpu name-ea name-len)))
                (declare (type u32 rec))
                (when (/= rec 0)
                  (let ((doc (avm2-make-instance cpu rec)))
                    (declare (type u32 doc))
                    (when (/= doc 0)
                      (hle-swf-vm-bind-doc cpu doc owner)
                      (hle-swf-vm-tables-store vm)
                      (setf (aref *hle-swf-vm-globals* vm) ng
                            (aref *hle-swf-vm-rec* vm) rec
                            (aref *hle-swf-vm-doc* vm) doc
                            (aref *hle-swf-vm-used* vm) 1)
                      (setq ok 1)))))))))
      (setf (isa.avm2:avm2-globals cpu) oldg
            (isa.avm2:avm2-abc cpu) oldabc
            (isa.avm2:avm2-mth cpu) oldmth)
      (dotimes (i +hle-swf-vm-scope+)
        (setf (aref *rt-script-scopes* i) (aref *hle-swf-sv-scopes* i)))
      (hle-swf-rt-restore)
      (if (= ok 1) vm +hle-swf-vm-max+))))

(defun hle-swf-vm-reset (cpu vm)
  "initialize the nested CPU registers for one entry"
  (declare (type isa.avm2:avm2 cpu) (type u32 vm))
  (setf (isa.avm2:avm2-lp cpu) 0
        (isa.avm2:avm2-fl cpu) 16
        (isa.avm2:avm2-sp cpu) (+ 16 isa.avm2:+link-slots+)
        (isa.avm2:avm2-sc cpu) 0
        (isa.avm2:avm2-depth cpu) 0
        (isa.avm2:avm2-pc cpu) 0
        (isa.avm2:avm2-npc cpu) 0
        (isa.avm2:avm2-cb cpu) 0
        (isa.avm2:avm2-cend cpu) 0
        (isa.avm2:avm2-abc cpu) (aref *hle-swf-vm-abcix* (+ (* vm +hle-swf-vm-abc+) 0))
        (isa.avm2:avm2-mth cpu) 0
        (isa.avm2:avm2-exc cpu) 0
        (isa.avm2:avm2-xarg cpu) 0
        (isa.avm2:avm2-xtag cpu) 0
        (isa.avm2:avm2-xval cpu) 0
        (isa.avm2:avm2-halt cpu) isa.avm2:+halt-return+)
  nil)

(defun hle-swf-vm-exec (cpu)
  "run the nested AVM2 frame until it returns -> 1, or 0 on error/budget"
  (declare (type isa.avm2:avm2 cpu))
  (let ((left 1000000))
    (declare (type u32 left))
    (loop
      (let ((h (isa.avm2:avm2-halt cpu)))
        (declare (type u8 h))
        (cond ((= h isa.avm2:+halt-return+) (return 1))
              ((= h isa.avm2:+halt-run+)
               (when (= left 0) (return 0))
               (let ((n (isa.avm2:avm2-run cpu (if (> left 50000) 50000 left))))
                 (declare (type u32 n))
                 (when (= n 0) (return 0))
                 (setq left (- left n))
                 (when (/= (isa.avm2:avm2-exc cpu) 0)
                   (rt-handle-avm2 cpu))
                 (when (/= *rt-stop* +rt-ok+) (return 0))))
              (t (return 0)))))))

(defun hle-swf-vm-run-frame (cpu vm slot frame newframe)
  "run constructor, frame scripts and enterFrame for nested VM VM at SLOT"
  (declare (type isa.avm2:avm2 cpu) (type u32 vm slot frame)
           (type u8 newframe))
  (let ((oldg (isa.avm2:avm2-globals cpu))
        (olp (isa.avm2:avm2-lp cpu))
        (ofl (isa.avm2:avm2-fl cpu))
        (osp (isa.avm2:avm2-sp cpu))
        (osc (isa.avm2:avm2-sc cpu))
        (odepth (isa.avm2:avm2-depth cpu))
        (opc (isa.avm2:avm2-pc cpu))
        (onpc (isa.avm2:avm2-npc cpu))
        (ocb (isa.avm2:avm2-cb cpu))
        (ocend (isa.avm2:avm2-cend cpu))
        (oabc (isa.avm2:avm2-abc cpu))
        (omth (isa.avm2:avm2-mth cpu))
        (oexc (isa.avm2:avm2-exc cpu))
        (oxarg (isa.avm2:avm2-xarg cpu))
        (oxtag (isa.avm2:avm2-xtag cpu))
        (oxval (isa.avm2:avm2-xval cpu))
        (ohalt (isa.avm2:avm2-halt cpu))
        (doc (aref *hle-swf-content* slot))
        (rec (aref *hle-swf-vm-rec* vm))
        (ok 1))
    (declare (type u32 oldg doc rec ok)
             (type u16 olp ofl osp osc odepth)
             (type u32 opc onpc ocb ocend oabc omth oxarg)
             (type u64 oxval)
             (type u8 oexc oxtag ohalt))
    (hle-swf-rt-save)
    (hle-swf-vm-tables-load vm)
    (setf (isa.avm2:avm2-globals cpu) (aref *hle-swf-vm-globals* vm))
    (setf (aref *mv-obj* 0) (if (/= doc 0) doc (aref *hle-swf-vm-doc* vm)))
    (when (and (= (aref *hle-swf-initdone* slot) 0)
               (/= doc 0) (/= rec 0))
      (hle-swf-vm-reset cpu vm)
      (if (= (avm2-start-iinit cpu rec doc) 1)
          (when (= (hle-swf-vm-exec cpu) 0) (setq ok 0))
          (setq ok 0)))
    (setf (aref *hle-swf-initdone* slot) 1)
    (when (and (= ok 1) (= newframe 1))
      (hle-swf-vm-reset cpu vm)
      (let ((frr (hle-avm2-frame-script cpu (wrap 16 frame))))
        (declare (type u32 frr))
        (when (= frr 1)
          (when (= (hle-swf-vm-exec cpu) 0) (setq ok 0)))))
    (when (and (= ok 1) (/= doc 0))
      (hle-swf-vm-reset cpu vm)
      (let ((evk (isa.avm2:avm2-make-str-lit cpu "enterFrame"))
            (sp (isa.avm2:avm2-sp cpu)))
        (declare (type u32 evk) (type u16 sp))
        (when (/= evk 0)
          (let ((er (hle-avm2-event-fire cpu doc evk sp)))
            (declare (type u32 er))
            (when (or (= er 1)
                      (= (isa.avm2:avm2-halt cpu) isa.avm2:+halt-run+))
              (when (= (hle-swf-vm-exec cpu) 0) (setq ok 0))
              (let ((more 1))
                (declare (type u32 more))
                (loop while (and (= more 1) (= ok 1)) do
                  (setq more (hle-avm2-pending-tick cpu))
                  (when (= more 1)
                    (when (= (hle-swf-vm-exec cpu) 0)
                      (setq ok 0 more 0))))))))))
    (setf (aref *hle-swf-playing* slot)
          (if (= (wrap 32 (aref *mv-playing* 0)) 1) 1 0))
    (let ((af (wrap 32 (aref *mv-frame* 0)))
          (total (aref *hle-swf-total* slot)))
      (declare (type u32 af total))
      (when (and (> af 0) (<= af total))
        (setf (aref *hle-swf-frame* slot) af)))
    (hle-swf-vm-tables-store vm)
    (setf (isa.avm2:avm2-globals cpu) oldg
          (isa.avm2:avm2-lp cpu) olp
          (isa.avm2:avm2-fl cpu) ofl
          (isa.avm2:avm2-sp cpu) osp
          (isa.avm2:avm2-sc cpu) osc
          (isa.avm2:avm2-depth cpu) odepth
          (isa.avm2:avm2-pc cpu) opc
          (isa.avm2:avm2-npc cpu) onpc
          (isa.avm2:avm2-cb cpu) ocb
          (isa.avm2:avm2-cend cpu) ocend
          (isa.avm2:avm2-abc cpu) oabc
          (isa.avm2:avm2-mth cpu) omth
          (isa.avm2:avm2-exc cpu) oexc
          (isa.avm2:avm2-xarg cpu) oxarg
          (isa.avm2:avm2-xtag cpu) oxtag
          (isa.avm2:avm2-xval cpu) oxval
          (isa.avm2:avm2-halt cpu) ohalt)
    (hle-swf-rt-restore)
    ok))

(defun hle-swf-register (owner content bmp bd px ix w h total vm)
  "remember an active nested SWF timeline for CONTENT under OWNER -> slot, or 0"
  (declare (type u32 owner content bmp bd px ix w h total vm))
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
      (let ((avm1 (if (= vm +hle-swf-vm-max+)
                      (if (= (hle-swf-avm1-swf-p ix) 1)
                          (hle-swf-avm1-vm-alloc)
                          +hle-swf-avm1-vm-max+)
                      +hle-swf-avm1-vm-max+)))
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
              (aref *hle-swf-vm-slot* slot) (wrap 8 vm)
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
        (let ((vm (wrap 32 (aref *hle-swf-vm-slot* slot))))
          (declare (type u32 vm))
          (when (< vm +hle-swf-vm-max+)
            (setf (aref *mv-obj* 0) (aref *hle-swf-content* slot))
            (hle-swf-vm-run-frame cpu vm slot target newframe)))
        (movie-render))))
  (hle-swf-pixel-le px (wrap 32 (* w h)))
  (hle-swf-restore-root)
  nil)

(defun hle-avm2-loader-reset ()
  "forget all nested SWF timelines for a fresh AVM2 movie"
  (setq *hle-swf-n* 0)
  (dotimes (i +hle-swf-vm-max+)
    (setf (aref *hle-swf-vm-used* i) 0))
  (dotimes (i +hle-swf-avm1-vm-max+)
    (setf (aref *hle-swf-avm1-used* i) 0))
  (dotimes (i +hle-swf-max+)
    (setf (aref *hle-swf-vm-slot* i) +hle-swf-vm-max+
          (aref *hle-swf-avm1-vm-slot* i) +hle-swf-avm1-vm-max+))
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
                (let ((vm (wrap 32 (aref *hle-swf-vm-slot* i)))
                      (avm1 (wrap 32 (aref *hle-swf-avm1-vm-slot* i)))
                      (target 0)
                      (newframe 0))
                  (declare (type u32 vm avm1 target) (type u8 newframe))
                  (if (or (< vm +hle-swf-vm-max+)
                          (< avm1 +hle-swf-avm1-vm-max+))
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
                  (when (and (= fired 0) (>= vm +hle-swf-vm-max+))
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

(defun hle-avm2-loader-swf (cpu owner buf len)
  "render the first frame of the SWF in BUF/LEN into a Bitmap child of a display
   content object under Loader OWNER -> content object, or 0"
  (declare (type isa.avm2:avm2 cpu) (type u32 owner buf len))
  (when (or (< len 8) (> len 16777216))
    (return-from hle-avm2-loader-swf 0))
  (let ((b0 (mem-read 8 buf))
        (b1 (mem-read 8 (+ buf 1)))
        (b2 (mem-read 8 (+ buf 2)))
        (flen (le32 (+ buf 4))))
    (declare (type u32 b0 b1 b2 flen))
    (when (or (/= b1 87) (/= b2 83)        ; W S
              (not (or (= b0 70) (= b0 67) (= b0 90))) ; F C Z
              (< flen 8) (> flen 33554432))
      (return-from hle-avm2-loader-swf 0))
    (let* ((ixroom (wrap 32 (+ swf-ix-size
                               (* swf-tag-size (+ 1 (floor len 4))))))
           (dst-room (if (or (= b0 67) (= b0 90))
                         (wrap 32 (if (> flen 8) (- flen 8) 1))
                         8))
           (ix (isa.avm2:avm2-alloc cpu ixroom))
           (dst (isa.avm2:avm2-alloc cpu dst-room)))
      (declare (type u32 ixroom dst-room ix dst))
      (when (or (= ix 0) (= dst 0))
        (return-from hle-avm2-loader-swf 0))
      (let ((rc (lib:swf-parse buf len dst dst-room ix ixroom)))
        (declare (type s32 rc))
        (when (/= rc fmt-ok)
          (return-from hle-avm2-loader-swf 0)))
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
          (let* ((vm (hle-swf-vm-setup cpu owner ix))
                 (content (if (< vm +hle-swf-vm-max+)
                              (aref *hle-swf-vm-doc* vm)
                              (isa.avm2:avm2-make-obj cpu *hle-display-class* 8))))
            (declare (type u32 vm content))
            (when (/= content 0)
              (hle-obj-set-int cpu content *hle-bw-str* lw)
              (hle-obj-set-int cpu content *hle-bh-str* lh)
              (hle-avm2-clip-link cpu content bmp)
              (hle-swf-register owner content bmp bd px ix lw lh total vm)
              (setq result content))))
        result))))
