;;;; audio.lisp - audio out's port state and pad speaker mix, and audio in: a microphone that is not there.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; libSceAudioOut's ports are services.lisp's (open, output, close); here what a game asks of a
;;;; port: its state and, for a pad speaker port, its mix level. The console here routes the main
;;;; output to stereo speakers (no headphones, no surround receiver): a main, BGM or voice port's
;;;; output is 1 (the main output) with at most 2 channels, a personal port has no output (it plays
;;;; only on headphones), a pad speaker port output 4 with 1 channel at volume 127, a vibration port
;;;; output 4 with 2 channels, an aux port the main output's; volume -1 (not reported) but for the
;;;; pad speaker; no reroute. As [KYTYPS5] src/libs/audio.cpp (AudioOutGetPortState) and
;;;; src/libs/audio_internal.h (GetPortOutput) answer for a stereo output; AudioOutPortState: output
;;;; u16 at 0, channel u8 at 2, volume s16 at 4, reroute counter u16 at 6, flag u64 at 8, 16
;;;; reserved bytes (32). A null state is INVALID_POINTER and the pad speaker's mix level (at most
;;;; 32768) is checked as [ANYPS5] core/libs/prx/libSceAudioOut/src/AudioOut.cpp has them
;;;; (sceAudioOutGetPortState, sceAudioOutSetMixLevelPadSpk); error codes [KYTYPS5] src/libs/errno.h.
;;;;
;;;; libSceAudioIn: the console has no microphone. A port opens (the games that use voice chat need
;;;; it to) as a silent device: its silent state is 1 (DEVICE_NONE), an input call returns a grain of
;;;; silence when the grain's time has passed since the last one, paced like a device. The checks of
;;;; an open (grain 128 or 256, 48 or 16 kHz, type 0..5, index 0, the format: param's low nibble 0..2
;;;; for mono, mono, stereo and bits 4..7 0 for s16 or 1 for float), handles 1..8 and the error codes
;;;; as [KYTYPS5] src/libs/audio.cpp (AudioIn, AudioInGetSilentState: DEVICE_NONE without a
;;;; recording device) and [ANYPS5] core/libs/prx/libSceAudioIn/Export.cpp (the same, a port with no
;;;; device sleeping out its grain and giving zeros) have them.

(in-package :sys.orbis)

;;; ---- audio out: port state, pad speaker mix ------------------------------------------------------

(defconstant +aout-error-invalid-pointer+ #x80260004)
(defconstant +aout-error-invalid-port-type+ #x8026000A)
(defconstant +aout-error-invalid-mixlevel+ #x80260014)
(defconstant +aout-port-padspk+ 4)

(defun aout-format-channels (f)
  "the channel count of an open's format F (services.lisp)"
  (declare (type u64 f))
  (cond ((or (= f 0) (= f 3)) 1) ((or (= f 1) (= f 4)) 2) (t 8)))

(defun aout-port-open-p (h)
  (declare (type u64 h))
  (and (>= h 1) (<= h 8) (/= (aref *aout-grain* h) 0)))

(defhle "libSceAudioOut" "sceAudioOutGetPortState" (handle state)
  (let ((h (wrap 32 handle)))
    (cond ((= state 0) +aout-error-invalid-pointer+)
          ((not (aout-port-open-p h)) +aout-error-invalid-port+)
          (t (let* ((type (aref *aout-type* h)) (ch (aout-format-channels (aref *aout-format* h)))
                    (output 1) (chans (min ch 2)) (vol #xFFFF))
               (case type
                 (3 (setq output 0 chans 0))                  ; personal: headphones only
                 (4 (setq output 4 chans 1 vol 127))          ; pad speaker
                 (10 (setq output 4 chans 2))                 ; vibration
                 (127 (setq chans 2)))                        ; aux: the main output's channels
               (dotimes (i 4) (mem-write 64 (+ state (* 8 i)) 0 :le))
               (mem-write 16 state output :le)
               (mem-write 8 (+ state 2) chans)
               (mem-write 16 (+ state 4) vol :le)
               0)))))

(defhle "libSceAudioOut" "sceAudioOutSetMixLevelPadSpk" (handle level)
  (let ((h (wrap 32 handle)))
    (cond ((not (aout-port-open-p h)) +aout-error-invalid-port+)
          ((> (wrap 32 level) 32768) +aout-error-invalid-mixlevel+)
          ((/= (aref *aout-type* h) +aout-port-padspk+) +aout-error-invalid-port-type+)
          (t 0))))

;;; ---- audio in: a silent device -----------------------------------------------------------------

(defconstant +ain-error-invalid-handle+ #x80260101)
(defconstant +ain-error-invalid-size+ #x80260102)
(defconstant +ain-error-invalid-freq+ #x80260103)
(defconstant +ain-error-invalid-type+ #x80260104)
(defconstant +ain-error-invalid-param+ #x80260106)
(defconstant +ain-error-port-full+ #x80260107)
(defconstant +ain-silent-state-device-none+ 1)

;;; ports by handle 1..8: the grain (samples, 0: closed), rate, bytes a frame, and when (guest us)
;;; the next grain is due (0: none read yet)
(declaim (type (simple-array u32 (9)) *ain-grain* *ain-rate* *ain-frame*) (type (simple-array u64 (9)) *ain-next*))
(defparameter *ain-grain* (make-array 9 :element-type 'u32 :initial-element 0))
(defparameter *ain-rate* (make-array 9 :element-type 'u32 :initial-element 0))
(defparameter *ain-frame* (make-array 9 :element-type 'u32 :initial-element 0))
(defparameter *ain-next* (make-array 9 :element-type 'u64 :initial-element 0))

(defun ain-open-p (h) (declare (type u64 h)) (and (>= h 1) (<= h 8) (/= (aref *ain-grain* h) 0)))

(defun ain-open (type index len freq p)
  "a port opened -> its handle, or the error"
  (declare (type u64 type index len freq p))
  (let ((h 0))
    (dotimes (k 8) (when (and (= h 0) (= (aref *ain-grain* (+ k 1)) 0)) (setq h (+ k 1))))
    (cond ((and (/= len 256) (/= len 128)) +ain-error-invalid-size+)
          ((and (/= freq 48000) (/= freq 16000)) +ain-error-invalid-freq+)
          ((> (wrap 32 type) 5) +ain-error-invalid-type+)
          ((/= (wrap 32 index) 0) +ain-error-invalid-param+)
          ((or (> (logand p #xF) 2) (and (/= (logand p #xF0) 0) (/= (logand p #xF0) #x10)))
           +ain-error-invalid-param+)
          ((= h 0) +ain-error-port-full+)
          (t (setf (aref *ain-grain* h) len (aref *ain-rate* h) freq (aref *ain-next* h) 0
                   (aref *ain-frame* h) (* (if (= (logand p #xF) 2) 2 1) (if (= (logand p #xF0) #x10) 4 2)))
             h))))
(defhle "libSceAudioIn" "sceAudioInOpen" (user type index len freq param)
  (ain-open type index (wrap 32 len) (wrap 32 freq) (wrap 32 param)))
;; the asynchronous port: 128 samples at 48 kHz only, then the same checks ([ANYPS5]
;; sceAudioInAsyncOpen); its input is paced the same
(defhle "libSceAudioIn" "sceAudioInAsyncOpen" (user type index len freq param)
  (cond ((/= (wrap 32 freq) 48000) +ain-error-invalid-freq+)
        ((/= (wrap 32 len) 128) +ain-error-invalid-size+)
        (t (ain-open type index 128 48000 (wrap 32 param)))))

(defhle "libSceAudioIn" "sceAudioInClose" (handle)
  (let ((h (wrap 32 handle)))
    (if (ain-open-p h) (progn (setf (aref *ain-grain* h) 0) 0) +ain-error-invalid-handle+)))

(defhle "libSceAudioIn" "sceAudioInGetSilentState" (handle)
  (if (ain-open-p (wrap 32 handle)) +ain-silent-state-device-none+ +ain-error-invalid-handle+))

(defun ain-fill (h dest)
  "a grain of silence at DEST -> the samples"
  (declare (type u64 h dest))
  (dotimes (i (* (aref *ain-grain* h) (aref *ain-frame* h))) (mem-write 8 (+ dest i) 0))
  (aref *ain-grain* h))

;; (handle dest): a grain of silence once its time has come (the thread sleeps until then); a null
;; DEST drops what was queued and restarts the pacing
(defhle "libSceAudioIn" "sceAudioInInput" (handle dest)
  (let ((h (wrap 32 handle)))
    (cond ((not (ain-open-p h)) +ain-error-invalid-handle+)
          ((= (thread-phase) 1) (thread-sleep 0) (ain-fill h dest))
          ((= dest 0) (setf (aref *ain-next* h) 0) 0)
          (t (let* ((now (guest-usec)) (wake (max now (aref *ain-next* h))))
               (setf (aref *ain-next* h) (+ wake (floor (* 1000000 (aref *ain-grain* h)) (aref *ain-rate* h))))
               (if (> wake now)
                   (progn (thread-sleep (- wake now))
                          ;; blocked: the call is made again when the thread wakes
                          (if (= (thread-phase) 1) 0 (ain-fill h dest)))
                   (ain-fill h dest)))))))
