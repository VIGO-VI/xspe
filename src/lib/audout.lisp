;;;; audout.lisp - the audio state's output: the host's ring, written in place, and AUDIO-PUT's stream over it.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The last stage of the audio state (src/core/audio.lisp; docs/audio.md).
;;;; The host chooses the output: its rate, its ring of stereo s16le frames
;;;; and the ring's period (HOST-AUDIO-INFO). The mixer writes each frame
;;;; straight into the ring, where the host plays it from: no staging block
;;;; and no copy on the kit's side. At each period's end the mixer gives the
;;;; period to the host (HOST-AUDIO-COMMIT), which answers how far the device
;;;; has played. The ring is in memory the mixer addresses as guest memory: the
;;;; mixer offers one (HOST-AUDIO-OPEN), and a host whose device needs its own
;;;; (a DMA buffer below 16 MiB, the DOS resolute's Sound Blaster 16) answers
;;;; the address where it mapped that one instead.
;;;;
;;;; The order: the ring's size and period from HOST-AUDIO-INFO 1 and 2; the
;;;; ring allocated; HOST-AUDIO-OPEN with it and the mixer's own rate (the
;;;; state's clock: the PS1's 44100, AUDIO-PUT's 48000; 0 for a source with no
;;;; rate of its own, a held level), which answers the ring's address, 0 for no
;;;; output (the audio off: the mixer then makes nothing); then the ring's rate
;;;; (HOST-AUDIO-INFO 0) and the resampling rule the host asks for (4: a code of
;;;; AUD-INTERP). A host that mixes and resamples itself (an OS mixer: SDL 3's
;;;; streams, KIT_AUDIO_MIX=os) answers the mixer's own rate, so the mixer does
;;;; not resample, and the host's stream does it on the way to the device.
;;;;
;;;; Reference: a ring of 1024 frames in periods of 256 at *REF-AOUT-RATE*
;;;; (48000), each period hashed as it is committed (*REF-AOUT-HASH*, FNV-1a of
;;;; its bytes; *REF-AOUT-FRAMES*), played at once.

(in-package :lib)

(defvar *ref-aout-rate* 48000 "Reference only: the ring's rate the host answers (a test sets it)")
(defvar *ref-aout-interp* 0 "Reference only: the resampling rule the host asks for")
(defvar *ref-aout-native* 0 "Reference only: 1 answers the mixer's own rate (an OS mixer's lowering)")
(defvar *ref-aout-frames* 0 "Reference only: frames the host was given")
(defvar *ref-aout-commits* 0 "Reference only: periods the host was given")
(defvar *ref-aout-hash* 2166136261 "Reference only: FNV-1a (32 bits) of the frames' bytes, in order")
(defvar *ref-aout-opened* 0 "Reference only: the rate the mixer opened at")
(defvar *ref-aout-keep* nil "Reference only: T keeps every s16 sample committed in *REF-AOUT-KEPT*")
(defvar *ref-aout-kept* nil "Reference only: the samples kept, the last first")

;; WHAT: 0 the ring's rate (after HOST-AUDIO-OPEN), 1 the ring's frames, 2 a period's frames (the ring holds a
;; whole number of them), 3 the channels (2), 4 the resampling rule (a code of AUD-INTERP)
(defhost host-audio-info ((what u32)) u32
  (case what
    (0 (if (and (= *ref-aout-native* 1) (> *ref-aout-opened* 0)) *ref-aout-opened* *ref-aout-rate*))
    (1 1024) (2 256) (3 2) (4 *ref-aout-interp*) (t 0)))

;; the mixer offers its ring at guest EA (HOST-AUDIO-INFO 1's frames) and says its own RATE (0: none) -> the
;; guest address of the ring the mixer writes (EA, or the host's own), 0 for no output
(defhost host-audio-open ((ea u32) (rate u32)) u32
  (setq *ref-aout-opened* rate)
  ea)

;; the FRAMES frames at guest EA, a period of the ring, are written; END counts the frames committed so far, these
;; included. From here the period is the host's (it plays it from the ring, or holds a reference to it) until the
;; host has played it -> the frames the host has given back (played, or dropped), in all
(defhost host-audio-commit ((ea u32) (frames u32) (end u64)) u64
  (setq *ref-aout-commits* (+ *ref-aout-commits* 1) *ref-aout-frames* (+ *ref-aout-frames* frames))
  (dotimes (i (* 4 frames))
    (setq *ref-aout-hash* (ldb (byte 32 0) (* (logxor *ref-aout-hash* (mem-read 8 (+ ea i))) 16777619))))
  (when *ref-aout-keep*
    (dotimes (i (* 2 frames))
      (push (sext 16 (mem-read 16 (+ ea (* 2 i)) :le)) *ref-aout-kept*)))
  end)

;; -> the frames the host has given back so far (the mixer asks when the ring looks full)
(defhost host-audio-played () u64
  *ref-aout-frames*)

;;; ---- the ring ---------------------------------------------------------------------------------------

;; Ownership: the period being filled is the mixer's; a committed period is the host's until the frames it has
;; given back (HOST-AUDIO-COMMIT's answer, HOST-AUDIO-PLAYED) pass it. The mixer starts a period only where the
;; host has given it back: else the ring is full (the machine runs ahead of the device), and that period's frames
;; are dropped, counted, and said once. So the mixer is at most the ring's frames ahead of the device: the latency,
;; in frames, is the ring's (HOST-AUDIO-INFO 1) plus the device's own buffer.
(declaim (type u32 *aout-ea* *aout-frames* *aout-period* *aout-rate* *aout-at* *aout-fill* *aout-skip*)
         (type u8 *aout-state* *aout-interp*) (type u64 *aout-committed* *aout-played* *aout-dropped*))
(defparameter *aout-state* 0)           ; 0 not opened, 1 open, 2 no output
(defparameter *aout-ea* 0)              ; the ring
(defparameter *aout-frames* 0)
(defparameter *aout-period* 0)
(defparameter *aout-rate* 0)            ; the ring's rate
(defparameter *aout-interp* 0)          ; the rule the host asks for
(defparameter *aout-at* 0)              ; the current period's first frame in the ring
(defparameter *aout-fill* 0)            ; frames written into it
(defparameter *aout-skip* 0)            ; frames still to drop: the ring was full when the period started
(defparameter *aout-committed* 0)       ; frames given to the host
(defparameter *aout-played* 0)          ; frames the host gave back
(defparameter *aout-dropped* 0)         ; frames dropped with the ring full

(defun aout-start (rate)
  "the output opened, once, for a mixer whose own rate is RATE (0: none) -> 1 open, 0 no output"
  (when (= *aout-state* 0)
    (let* ((frames (host-audio-info 1)) (period (host-audio-info 2))
           (ok (and (> period 0) (>= frames period) (= (mod frames period) 0)))
           (ea (if ok (host-audio-open (stage-alloc (* 4 frames)) rate) 0)))
      (declare (type u32 frames period ea))
      (if (= ea 0)
          (setq *aout-state* 2)
          (setq *aout-state* 1 *aout-ea* ea *aout-frames* frames *aout-period* period
                *aout-rate* (host-audio-info 0) *aout-interp* (host-audio-info 4) *aout-at* 0 *aout-fill* 0))))
  (if (= *aout-state* 1) 1 0))

(defun aout-rate () "the ring's rate, once open" *aout-rate*)
(defun aout-interp () "the resampling rule the host asks for" *aout-interp*)
(defun aout-dropped () "the frames dropped with the ring full" *aout-dropped*)

(defun aout-free ()
  "-> 1 when the period at *AOUT-AT* is the mixer's: the host gave it back (asked again when it seems not)"
  (if (<= (+ (- *aout-committed* *aout-played*) *aout-period*) *aout-frames*)
      1
      (progn (setq *aout-played* (host-audio-played))
             (if (<= (+ (- *aout-committed* *aout-played*) *aout-period*) *aout-frames*) 1 0))))

(defun aout-frame (l r)
  "a stereo frame of s16 samples L R into the ring, in place; at a period's end, the period to the host"
  (declare (type s32 l r))
  (when (= *aout-state* 1)
    (when (and (= *aout-fill* 0) (= *aout-skip* 0) (= (aout-free) 0))
      (when (= *aout-dropped* 0)
        (say 0 "audio: the ring was full (the machine ran ahead of the device): a period's frames dropped"))
      (setq *aout-skip* *aout-period*))
    (if (> *aout-skip* 0)
        (setq *aout-skip* (- *aout-skip* 1) *aout-dropped* (+ *aout-dropped* 1))
        (let ((ea (+ *aout-ea* (* 4 (+ *aout-at* *aout-fill*)))))
          (declare (type u32 ea))
          (mem-write 16 ea (logand l #xFFFF) :le)
          (mem-write 16 (+ ea 2) (logand r #xFFFF) :le)
          (setq *aout-fill* (+ *aout-fill* 1))
          (when (= *aout-fill* *aout-period*)
            (setq *aout-committed* (+ *aout-committed* *aout-period*))
            (setq *aout-played* (host-audio-commit (+ *aout-ea* (* 4 *aout-at*)) *aout-period* *aout-committed*))
            (setq *aout-fill* 0 *aout-at* (+ *aout-at* *aout-period*))
            (when (>= *aout-at* *aout-frames*) (setq *aout-at* 0))))))
  nil)

;;; ---- AUDIO-PUT: one 48 kHz stereo f32 stream ---------------------------------------------------------

;; (audio-put LEFT RIGHT): one 48 kHz stereo frame, each side an f32 of -1 to 1, as the machines without a state of
;; their own give it: to s16 by AUD-F32-S16, then to the ring's rate by the rule the host asks for
(defvar *put-rs* (make-aud-rs) "AUDIO-PUT's resampler")
(defun audio-put (left right)
  (declare (type single-float left right))
  (when (= *aout-state* 0)
    (when (= (aout-start 48000) 1) (aud-rs-set *put-rs* 48000 *aout-rate* *aout-interp*)))
  (when (= *aout-state* 1)
    (aud-rs-feed (*put-rs* (aud-f32-s16 left) (aud-f32-s16 right) l r)
      (aout-frame l r)))
  nil)
