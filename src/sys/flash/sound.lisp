;;;; sound.lisp - SWF sounds: read them and mix them for the machine's audio.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; DefineSound [SWF19] holds the format, rate, sample size and channel count
;;;; of a sound, then its samples. The mixer plays a few sounds at once and
;;;; writes signed 16-bit stereo frames into *SND-OUT*. The presenter has no
;;;; audio output yet, so a test reads the mixed buffer.

(in-package :sys.flash)

(defconstant +snd-max+ 8)
(defconstant +snd-out-rate+ 44100)

(defparameter *snd-on* (make-array +snd-max+ :element-type '(unsigned-byte 8) :initial-element 0))
(defparameter *snd-ea* (make-array +snd-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *snd-n* (make-array +snd-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *snd-pos* (make-array +snd-max+ :element-type '(unsigned-byte 64) :initial-element 0))
(defparameter *snd-step* (make-array +snd-max+ :element-type '(unsigned-byte 64) :initial-element 65536))
(defparameter *snd-ch* (make-array +snd-max+ :element-type '(unsigned-byte 8) :initial-element 0))
(defparameter *snd-bits* (make-array +snd-max+ :element-type '(unsigned-byte 8) :initial-element 0))
(defparameter *snd-out* (make-array 4096 :element-type '(signed-byte 16) :initial-element 0))

(defun snd-rate (code)
  "the samples a second of rate CODE (SWF19: 5.5, 11, 22 or 44 kHz)"
  (declare (type u32 code))
  (cond ((= code 0) 5512) ((= code 1) 11025) ((= code 2) 22050) (t 44100)))

(defun snd-clip (v)
  (declare (type s32 v))
  (if (> v 32767) 32767 (if (< v -32768) -32768 v)))

(defun sound-play (s)
  "start sound character S on a channel -> the channel, or 0"
  (declare (type u32 s))
  (when (or (>= s +ch-max+) (/= (aref *ch-type* s) swf-tag-define-sound))
    (return-from sound-play 0))
  (let* ((ea (aref *ch-ea* s))
         (fmtb (mem-read 8 (+ ea 2)))
         (fmt (ash fmtb -4))
         (rate (snd-rate (logand (ash fmtb -2) 3)))
         (bits (if (/= (logand (ash fmtb -1) 1) 0) 16 8))
         (chans (if (/= (logand fmtb 1) 0) 2 1)))
    (declare (type u32 ea fmtb fmt rate bits chans))
    ;; only uncompressed PCM is mixed yet
    (when (/= fmt 0) (return-from sound-play 0))
    (let ((c 0) (slot +snd-max+))
      (declare (type u32 c slot))
      (loop (when (>= c +snd-max+) (return))
            (when (= (aref *snd-on* c) 0) (setq slot c) (return))
            (setq c (+ c 1)))
      (when (= slot +snd-max+) (setq slot 0)) ; steal the first channel
      (setf (aref *snd-on* slot) 1
            (aref *snd-ea* slot) (+ ea 7)
            (aref *snd-n* slot) (mem-read 32 (+ ea 3))
            (aref *snd-pos* slot) 0
            (aref *snd-step* slot) (wrap 64 (floor (* rate 65536) +snd-out-rate+))
            (aref *snd-ch* slot) chans
            (aref *snd-bits* slot) bits)
      slot)))

(defun sound-stop-all ()
  (dotimes (c +snd-max+) (setf (aref *snd-on* c) 0))
  nil)

(defun sound-start-tag (pay len)
  "a StartSound tag: a sound id, then SoundInfo"
  (declare (type u32 pay len))
  (when (< len 3) (return-from sound-start-tag nil))
  (let ((id (le16 pay))
        (info (mem-read 8 (+ pay 2))))
    (declare (type u32 id info))
    (if (/= (logand (ash info -7) 1) 0)   ; SyncStop
        (sound-stop-all)
        (let ((s (dict-find id)))
          (declare (type u32 s))
          (when (< s #xFFFFFFFF) (sound-play s)))))
  nil)

(defun snd-frame (c frame side)
  "the sample of channel C at FRAME, SIDE 0 left or 1 right -> s32"
  (declare (type u32 c frame side))
  (let ((ea (aref *snd-ea* c))
        (nch (aref *snd-ch* c))
        (bits (aref *snd-bits* c)))
    (declare (type u32 ea nch bits))
    (let ((col (if (>= nch 2) side 0)))
      (declare (type u32 col))
      (let ((o (+ ea (* (+ (* frame nch) col) (ash bits -3)))))
        (declare (type u32 o))
        (if (= bits 16) (sext 16 (le16 o)) (sext 8 (mem-read 8 o)))))))

(defun sound-mix (frames)
  "mix FRAMES stereo frames of the playing sounds into *SND-OUT* -> frames"
  (declare (type u32 frames))
  (when (> frames 2048) (setq frames 2048))
  (dotimes (i frames)
    (let ((l 0) (r 0))
      (declare (type s32 l r))
      (dotimes (c +snd-max+)
        (when (= (aref *snd-on* c) 1)
          (let ((fr (wrap 32 (ash (aref *snd-pos* c) -16))))
            (declare (type u32 fr))
            (if (>= fr (aref *snd-n* c))
                (setf (aref *snd-on* c) 0)
                (progn
                  (setq l (+ l (snd-frame c fr 0))
                        r (+ r (snd-frame c fr 1)))
                  (setf (aref *snd-pos* c)
                        (wrap 64 (+ (aref *snd-pos* c) (aref *snd-step* c)))))))))
      (setf (aref *snd-out* (* i 2)) (snd-clip l)
            (aref *snd-out* (+ (* i 2) 1)) (snd-clip r))))
  frames)
