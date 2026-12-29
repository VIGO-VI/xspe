;;;; video.lisp - SWF timeline video: DefineVideoStream characters and their VideoFrame tags.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; DefineVideoStream (tag 60) [SWF19]: CharacterID u16, NumFrames u16, Width u16, Height u16,
;;;; VideoFlags u8 (deblocking bits 1-3, smoothing bit 0), CodecID u8.
;;;; VideoFrame (tag 61): StreamID u16, FrameNum u16, then the codec's frame data.
;;;;
;;;; The ratio of the place that shows a stream is the frame number. The scan indexes each
;;;; VideoFrame by its stream's dictionary slot, so a decoder finds the frames of a stream
;;;; without a scan of its own. A codec without a decoder is named one time and draws nothing.

(in-package :sys.flash)

;;; CodecID values of DefineVideoStream [SWF19]
(defconstant +vid-codec-h263+ 2)       ; Sorenson H.263
(defconstant +vid-codec-screen+ 3)     ; Screen Video
(defconstant +vid-codec-vp6+ 4)        ; On2 VP6
(defconstant +vid-codec-vp6a+ 5)       ; On2 VP6 with alpha
(defconstant +vid-codec-screen2+ 6)    ; Screen Video V2
(defconstant +vid-codec-avc+ 7)        ; H.264, in FLV only

(defconstant +vf-max+ 32768)
(defparameter *vf-slot* (make-array +vf-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *vf-num* (make-array +vf-max+ :element-type '(unsigned-byte 16) :initial-element 0))
(defparameter *vf-ea* (make-array +vf-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *vf-len* (make-array +vf-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *vf-n* 0)
(defparameter *vf-full* 0)
;; bit N set once codec N was named as having no decoder
(defparameter *vid-named* 0)
(declaim (type u32 *vf-n* *vf-full* *vid-named*))

(defun video-reset ()
  "forget every indexed video frame"
  (setq *vf-n* 0 *vf-full* 0)
  nil)

(defun video-forget-from (count)
  "drop the indexed frames whose stream slot is COUNT or above (a nested load gave them back)"
  (declare (type u32 count))
  (loop while (and (> *vf-n* 0) (>= (aref *vf-slot* (- *vf-n* 1)) count))
        do (setq *vf-n* (- *vf-n* 1)))
  nil)

(defun video-index-frame (pay len)
  "index the VideoFrame tag at PAY (LEN bytes) under its stream's slot in the current dictionary"
  (declare (type u32 pay len))
  (when (< len 4) (return-from video-index-frame nil))
  (let ((s (dict-find (le16 pay))))
    (declare (type u32 s))
    (when (or (= s #xFFFFFFFF) (/= (aref *ch-type* s) swf-tag-define-video-stream))
      (return-from video-index-frame nil))
    (if (>= *vf-n* +vf-max+)
        (when (= *vf-full* 0)
          (setq *vf-full* 1)
          (mv-full "the video frames" +vf-max+))
        (let ((i *vf-n*))
          (declare (type u32 i))
          (setf (aref *vf-slot* i) s
                (aref *vf-num* i) (le16 (+ pay 2))
                (aref *vf-ea* i) (+ pay 4)
                (aref *vf-len* i) (- len 4))
          (setq *vf-n* (+ i 1)))))
  nil)

(defun video-frame-count (s)
  "the number of indexed VideoFrame tags of the stream in slot S"
  (declare (type u32 s))
  (let ((n 0))
    (declare (type u32 n))
    (dotimes (i *vf-n*)
      (when (= (aref *vf-slot* i) s) (setq n (+ n 1))))
    n))

(defun video-frame-find (s num)
  "the index of frame NUM of the stream in slot S, or #XFFFFFFFF"
  (declare (type u32 s num))
  (dotimes (i *vf-n*)
    (when (and (= (aref *vf-slot* i) s) (= (aref *vf-num* i) num))
      (return-from video-frame-find i)))
  #xFFFFFFFF)

(defun video-codec (s)
  "the CodecID of the DefineVideoStream in slot S, or 0"
  (declare (type u32 s))
  (if (< (aref *ch-len* s) 10) 0 (mem-read 8 (+ (aref *ch-ea* s) 9))))

(defun video-name-codec (codec)
  "write the name of video CODEC"
  (declare (type u32 codec))
  (host-write-string
   (cond ((= codec +vid-codec-h263+) "Sorenson H.263")
         ((= codec +vid-codec-screen+) "Screen Video")
         ((= codec +vid-codec-vp6+) "VP6")
         ((= codec +vid-codec-vp6a+) "VP6 with alpha")
         ((= codec +vid-codec-screen2+) "Screen Video V2")
         ((= codec +vid-codec-avc+) "H.264")
         (t "unknown"))))

(defun video-draw (s cx-base)
  "draw frame *MORPH-RATIO* of the video stream in slot S; a codec without a decoder is named one time"
  (declare (type u32 s cx-base) (ignore cx-base))
  (let ((codec (video-codec s)))
    (declare (type u32 codec))
    (when (and (< codec 32) (= (logand *vid-named* (ash 1 codec)) 0))
      (setq *vid-named* (logior *vid-named* (ash 1 codec)))
      (host-write-string "flash: video codec ") (host-write-udec codec)
      (host-write-string " (") (video-name-codec codec)
      (host-write-string ") has no decoder, stream of ")
      (host-write-udec (video-frame-count s))
      (host-write-string " frames not drawn")
      (host-newline)))
  nil)
