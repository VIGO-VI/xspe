;;;; loadswf.lisp - render the first frame of a loaded SWF for an AVM2 Loader.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; A Loader loadBytes or load with SWF bytes parses the nested SWF into
;;;; guest memory, saves the root movie state, runs the existing first-frame
;;;; timeline placement and software rasterizer on the nested SWF, and wraps
;;;; the rendered pixels in a Bitmap under a display-object content wrapper.
;;;; The root dictionary, display lists, stage and framebuffer are then
;;;; restored.  Nested scripts, later frames and nested Loader events are not
;;;; run, and the loaded stage size is capped at 2048 pixels per side.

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
        *hle-swf-sv-fmt-verbose* *fmt-verbose*)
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
        *fmt-verbose* *hle-swf-sv-fmt-verbose*)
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

(defun hle-avm2-loader-swf (cpu buf len)
  "render the first frame of the SWF in BUF/LEN into a Bitmap child of a display
   content object -> content object, or 0 when it cannot be parsed or displayed"
  (declare (type isa.avm2:avm2 cpu) (type u32 buf len))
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
      (let ((result 0))
        (declare (type u32 result))
        (when (and (= *fb-ok* 1) (> *fb-w* 0) (> *fb-h* 0)
                   (<= *fb-w* 2048) (<= *fb-h* 2048))
          (let ((lw (wrap 32 *fb-w*))
                (lh (wrap 32 *fb-h*)))
            (declare (type u32 lw lh))
            (mv-prime 0)
            (movie-render)
            (let ((px (wrap 32 *fb-ea*)))
              (declare (type u32 px))
              (when (/= px 0)
                ;; the shape framebuffer stores ARGB words big-endian, while
                ;; BitmapData pixels are little-endian ARGB bytes
                (let ((n (wrap 32 (* lw lh)))
                      (i 0))
                  (declare (type u32 n i))
                  (loop while (< i n) do
                    (let ((c (mem-read 32 (+ px (* i 4)))))
                      (declare (type u32 c))
                      (mem-write 32 (+ px (* i 4)) c :le))
                    (setq i (+ i 1))))
                (let ((bmp (hle-avm2-bitmap-from-pixels cpu lw lh px)))
                  (declare (type u32 bmp))
                  (when (/= bmp 0)
                    (let ((content (isa.avm2:avm2-make-obj cpu *hle-display-class* 8)))
                      (declare (type u32 content))
                      (when (/= content 0)
                        (hle-obj-set-int cpu content *hle-bw-str* lw)
                        (hle-obj-set-int cpu content *hle-bh-str* lh)
                        (hle-avm2-clip-link cpu content bmp)
                        (setq result content)))))))))
        (hle-swf-restore-root)
        result))))
