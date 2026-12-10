;;;; avplay.lisp - libSceAvPlayer: a movie player that decodes nothing, so a game's movie ends at once.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; There is no video decoding here (TODO: a media host, XSPE_MEDIA_HOST). A player is made, takes
;;;; its source (the file is accepted, not read) and reports two streams, a video and an audio one, of
;;;; no length; started, it plays a stream that has already ended: sceAvPlayerIsActive is false, and
;;;; no video or audio frame ever comes. A game that waits for its movie to end goes on at once.
;;;; The game's event callback gets the state changes the player makes (ready on the source, play on
;;;; a start, pause, stop), called as the library's own thread would call it, here from the call.
;;;;
;;;; The player's handle is a block of the kernel's range: a magic u32 at 0 ("AVPL"), the state u32
;;;; at 4 (0 no source, 1 ready, 2 playing (ended), 3 stopped), the event object u64 at 8 and
;;;; callback u64 at 16, auto start u32 at 24, looping at 28, the A/V sync mode at 32, paused at 36,
;;;; the enabled streams (bits) at 40, the warning a callback is given (s32) at 48.
;;;;
;;;; Facts from [KYTYPS5] src/libs/avPlayer.cpp: the structures (SceAvPlayerInitDataEx: this size
;;;; at 0, the memory allocator (object, allocate, deallocate, allocate texture, deallocate texture)
;;;; at 8, the file replacement at 48, the event replacement (object, callback) at 88, the default
;;;; language at 104, the debug level at 112, auto start u8 at 116; SceAvPlayerSourceDetails: the
;;;; URI's name pointer at 0 and length u32 at 8, the source type u32 at 80 (0 unknown, 1 MP4,
;;;; 2 WebM, 8 HLS); SceAvPlayerStreamInfoEx (104 bytes): this size u64 at 0, the type u32 at 8 (1
;;;; video, 2 audio), the details at 16 (video: width, height u32, aspect ratio f32, language code,
;;;; 4 reserved, the crop offsets left, right, top, bottom, pitch u32 at 36, luma and chroma bit depth
;;;; u8 at 40 and 41, full range at 42, the frame rate f64 at 48, colour primaries and transfer
;;;; characteristics u32 at 56 and 60; audio: channel count u16 at 0, sample rate u32 at 4, size u32
;;;; at 8, language code at 12), the duration u64 at 96), the events (stop 1, ready 2, play 3, pause
;;;; 4, warning #x20), the error codes, the checks of each call and what it answers before and after
;;;; a source, auto start when there is no event callback, a jump's JUMP_COMPLETE warning.
;;;; The streams' details (1920x1080 at 30 frames a second, 8-bit, 16:9; stereo 48 kHz) are this
;;;; file's choice, the movie being unread: *unverified* for any game's file.

(in-package :sys.orbis)

(defconstant +avp-error-invalid-params+ #x806A0001)
(defconstant +avp-error-operation-failed+ #x806A0002)
(defconstant +avp-error-not-supported+ #x806A0004)
(defconstant +avp-warning-jump-complete+ #x806A00A3)
(defconstant +avp-magic+ #x4C505641)             ; "AVPL"
(defconstant +avp-size+ 64)
(defconstant +avp-event-stop+ 1)
(defconstant +avp-event-ready+ 2)
(defconstant +avp-event-play+ 3)
(defconstant +avp-event-pause+ 4)
(defconstant +avp-event-warning+ #x20)
(defconstant +avp-no-source+ 0)
(defconstant +avp-ready+ 1)
(defconstant +avp-playing+ 2)
(defconstant +avp-stopped+ 3)
(defconstant +avp-streams+ 2)                    ; 0 video, 1 audio
(defconstant +avp-audio-stream+ 1)

(defun avp-valid-p (h) (declare (type u64 h)) (and (/= h 0) (= (mem-read 32 h :le) +avp-magic+)))
(defun avp-state (h) (declare (type u64 h)) (mem-read 32 (+ h 4) :le))
(defun avp-source-p (h) (declare (type u64 h)) (and (avp-valid-p h) (/= (avp-state h) +avp-no-source+)))

(defun avp-event (h id data)
  "the game's event callback, if any, given (object, event ID, source 0, DATA)"
  (declare (type u64 h id data))
  (let ((cb (mem-read 64 (+ h 16) :le)))
    (when (/= cb 0)
      (setf (gpr 1) data)
      (guest-call cb (mem-read 64 (+ h 8) :le) id 0)))
  nil)

(defun avp-start (h)
  (declare (type u64 h))
  (mem-write 32 (+ h 4) +avp-playing+ :le)
  (mem-write 32 (+ h 36) 0 :le)
  (avp-event h +avp-event-play+ 0)
  (say 1 "avplayer: no video decoding, the movie ends at once")
  0)

(defhle "libSceAvPlayer" "sceAvPlayerInitEx" :ret :i32 :args ((init :addr) (out :addr))
  (cond ((or (= init 0) (= out 0)) +avp-error-invalid-params+)
        ((or (= (mem-read 64 (+ init 16) :le) 0) (= (mem-read 64 (+ init 24) :le) 0)
             (= (mem-read 64 (+ init 32) :le) 0) (= (mem-read 64 (+ init 40) :le) 0))
         (mem-write 64 out 0 :le)
         +avp-error-invalid-params+)
        (t (let ((h (kmem-alloc +avp-size+ 16)) (cb (mem-read 64 (+ init 96) :le)))
             (dotimes (i 8) (mem-write 64 (+ h (* 8 i)) 0 :le))
             (mem-write 32 h +avp-magic+ :le)
             (mem-write 64 (+ h 8) (mem-read 64 (+ init 88) :le) :le)
             (mem-write 64 (+ h 16) cb :le)
             (mem-write 32 (+ h 24) (if (or (/= (mem-read 8 (+ init 116)) 0) (= cb 0)) 1 0) :le)
             (mem-write 64 out h :le)
             0))))

(defhle "libSceAvPlayer" "sceAvPlayerPostInit" :ret :i32 :args ((h :addr) (post :addr))
  (if (avp-valid-p h) 0 +avp-error-invalid-params+))

(defhle "libSceAvPlayer" "sceAvPlayerSetLogCallback" :ret :i32 :args ((callback :addr) (user :addr)) 0)

(defhle "libSceAvPlayer" "sceAvPlayerAddSourceEx" :ret :i32 :args ((h :addr) (uri-type :u32) (details :addr))
  (cond ((or (not (avp-valid-p h)) (/= (wrap 32 uri-type) 0) (= details 0)) +avp-error-invalid-params+)
        ((or (= (mem-read 64 details :le) 0) (= (mem-read 32 (+ details 8) :le) 0)) +avp-error-invalid-params+)
        ((let ((type (mem-read 32 (+ details 80) :le)))
           (not (or (= type 0) (= type 1) (= type 2) (= type 8))))
         +avp-error-invalid-params+)
        ((/= (avp-state h) +avp-no-source+) +avp-error-operation-failed+)
        (t (mem-write 32 (+ h 4) +avp-ready+ :le)
           (avp-event h +avp-event-ready+ 0)
           (if (= (mem-read 32 (+ h 24) :le) 1) (avp-start h) 0))))

(defhle "libSceAvPlayer" "sceAvPlayerStreamCount" :ret :i32 :args ((h :addr))
  (cond ((not (avp-valid-p h)) +avp-error-invalid-params+)
        ((= (avp-state h) +avp-no-source+) 0)
        (t +avp-streams+)))

(defhle "libSceAvPlayer" "sceAvPlayerGetStreamInfoEx" :ret :i32 :args ((h :addr) (id :u32) (info :addr))
  (cond ((or (not (avp-valid-p h)) (= info 0)) +avp-error-invalid-params+)
        ((= (avp-state h) +avp-no-source+) +avp-error-operation-failed+)
        (t (dotimes (i 13) (mem-write 64 (+ info (* 8 i)) 0 :le))
           (mem-write 64 info 104 :le)
           (case (wrap 32 id)
             (0 (mem-write 32 (+ info 8) 1 :le)
                (mem-write 32 (+ info 16) 1920 :le)
                (mem-write 32 (+ info 20) 1080 :le)
                (mem-write 32 (+ info 24) #x3FE38E39 :le)        ; 16/9
                (mem-write 32 (+ info 52) 1920 :le)              ; pitch
                (mem-write 8 (+ info 56) 8) (mem-write 8 (+ info 57) 8)
                (mem-write 64 (+ info 64) #x403E000000000000 :le) ; 30.0
                0)
             (1 (mem-write 32 (+ info 8) 2 :le)
                (mem-write 16 (+ info 16) 2 :le)
                (mem-write 32 (+ info 20) 48000 :le)
                0)
             (otherwise +avp-error-operation-failed+)))))

(defhle "libSceAvPlayer" "sceAvPlayerEnableStream" :ret :i32 :args ((h :addr) (id :u32))
  (cond ((not (avp-source-p h)) +avp-error-invalid-params+)
        ((= (avp-state h) +avp-playing+) +avp-error-operation-failed+)
        ((>= (wrap 32 id) +avp-streams+) +avp-error-operation-failed+)
        (t (mem-write 32 (+ h 40) (logior (mem-read 32 (+ h 40) :le) (ash 1 (wrap 32 id))) :le) 0)))

;; only the audio stream may be changed, to an audio stream: here the one there is
(defhle "libSceAvPlayer" "sceAvPlayerChangeStream" :ret :i32 :args ((h :addr) (old :u32) (new :u32))
  (cond ((not (avp-source-p h)) +avp-error-invalid-params+)
        ((or (/= (wrap 32 old) +avp-audio-stream+) (/= (wrap 32 new) +avp-audio-stream+)) +avp-error-operation-failed+)
        (t 0)))

(defhle "libSceAvPlayer" "sceAvPlayerStart" :ret :i32 :args ((h :addr))
  (if (avp-source-p h) (avp-start h) +avp-error-invalid-params+))

(defhle "libSceAvPlayer" "sceAvPlayerStop" :ret :i32 :args ((h :addr))
  (cond ((not (avp-source-p h)) +avp-error-invalid-params+)
        (t (when (= (avp-state h) +avp-playing+) (avp-event h +avp-event-stop+ 0))
           (mem-write 32 (+ h 4) +avp-stopped+ :le)
           0)))

(defhle "libSceAvPlayer" "sceAvPlayerPause" :ret :i32 :args ((h :addr))
  (cond ((not (avp-source-p h)) +avp-error-invalid-params+)
        ((/= (avp-state h) +avp-playing+) +avp-error-operation-failed+)
        (t (mem-write 32 (+ h 36) 1 :le) (avp-event h +avp-event-pause+ 0) 0)))

(defhle "libSceAvPlayer" "sceAvPlayerResume" :ret :i32 :args ((h :addr))
  (cond ((not (avp-source-p h)) +avp-error-invalid-params+)
        (t (mem-write 32 (+ h 36) 0 :le) (avp-event h +avp-event-play+ 0) 0)))

(defhle "libSceAvPlayer" "sceAvPlayerSetLooping" :ret :i32 :args ((h :addr) (loop :u8))
  (if (avp-source-p h) (progn (mem-write 32 (+ h 28) (if (= (wrap 8 loop) 0) 0 1) :le) 0) +avp-error-invalid-params+))

(defhle "libSceAvPlayer" "sceAvPlayerSetAvSyncMode" :ret :i32 :args ((h :addr) (mode :u32))
  (cond ((not (avp-valid-p h)) +avp-error-invalid-params+)
        ((> (wrap 32 mode) 1) +avp-error-not-supported+)
        (t (mem-write 32 (+ h 32) (wrap 32 mode) :le) 0)))

(defhle "libSceAvPlayer" "sceAvPlayerSetAvailableBandwidth" :ret :i32 :args ((h :addr) (start :u32) (lo :u32) (hi :u32))
  (let ((lo (wrap 32 lo)) (hi (wrap 32 hi)))
    (cond ((or (not (avp-valid-p h)) (and (/= lo 0) (/= hi 0) (> lo hi))) +avp-error-invalid-params+)
          ((avp-source-p h) +avp-error-operation-failed+)
          (t 0))))

;; no frame ever comes (a Bool: false)
(defhle "libSceAvPlayer" "sceAvPlayerGetVideoDataEx" :ret :u8 :args ((h :addr) (info :addr)) 0)
(defhle "libSceAvPlayer" "sceAvPlayerGetAudioData" :ret :u8 :args ((h :addr) (info :addr)) 0)

;; active while it has no source or is ready; a started player's stream has ended
(defhle "libSceAvPlayer" "sceAvPlayerIsActive" :ret :u8 :args ((h :addr))
  (if (and (avp-valid-p h) (<= (avp-state h) +avp-ready+)) 1 0))

(defhle "libSceAvPlayer" "sceAvPlayerJumpToTime" :ret :i32 :args ((h :addr) (ms :u64))
  (cond ((not (avp-source-p h)) +avp-error-invalid-params+)
        ((/= (avp-state h) +avp-playing+) +avp-error-operation-failed+)
        (t (mem-write 32 (+ h 48) +avp-warning-jump-complete+ :le)
           (avp-event h +avp-event-warning+ (+ h 48))
           0)))

(defhle "libSceAvPlayer" "sceAvPlayerClose" :ret :i32 :args ((h :addr))
  (if (avp-valid-p h)
      (progn (mem-write 32 h 0 :le) (kmem-free h +avp-size+ 0) 0)
      +avp-error-invalid-params+))
