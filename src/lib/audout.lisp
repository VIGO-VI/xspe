;;;; audout.lisp - the audio state's output: the host's ring, written in place, and AUDIO-PUT's stream over it.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The last stage of the audio state (src/core/audio.lisp; docs/audio.md).
;;;; The host chooses the output: its rate, its ring of stereo frames, their
;;;; sample format (s16le, s16be, s8 or u8: an 8-bit Sound Blaster's DMA
;;;; buffer is u8) and the ring's period (HOST-AUDIO-INFO). The mixer writes each frame
;;;; straight into the ring, where the host plays it from: no staging block
;;;; and no copy on the kit's side. At each period's end the mixer gives the
;;;; period to the host (HOST-AUDIO-COMMIT), which answers how far the device
;;;; has played. The ring is in memory the mixer addresses as guest memory: the
;;;; mixer offers one (HOST-AUDIO-OPEN), and a host whose device needs its own
;;;; (a DMA buffer below 16 MiB, the DOS resolute's Sound Blaster 16) answers
;;;; the address where it mapped that one instead. The ring starts on a page
;;;; (STAGE-ALLOC-PAGE), so a host can map its device's buffer over it in
;;;; place (the OSS host).
;;;;
;;;; A host whose device's buffers cannot be in guest memory (ASIO: the
;;;; driver allocates them, one block a channel, and nothing maps them
;;;; elsewhere) keeps the ring itself (HOST-AUDIO-INFO 7 is 1): the mixer then
;;;; allocates nothing and gives each frame, by its place in the ring, to
;;;; HOST-AUDIO-STORE, which the host writes in place in its device's format and
;;;; layout (non-interleaved: a buffer a channel), inline. HOST-AUDIO-COMMIT's
;;;; EA is then the period's first frame in the ring, and the ring's format
;;;; (HOST-AUDIO-INFO 5) and channels (3) are the host's own business.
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
;;;; Time: a host that is a real card (its DMA reads the ring: the Sound
;;;; Blaster 16) paces the machine (HOST-AUDIO-INFO 6 is 1): with the ring
;;;; full the mixer waits for the card (HOST-AUDIO-WAIT) and drops nothing. A
;;;; host behind an OS mixer answers 0: the machine keeps its own pace (the
;;;; run's), and a period that finds the ring full is dropped and counted.
;;;;
;;;; Reference: a ring of 1024 frames in periods of 256 at *REF-AOUT-RATE*
;;;; (48000), each period hashed as it is committed (*REF-AOUT-HASH*, FNV-1a of
;;;; its bytes; *REF-AOUT-FRAMES*), played at once; in the format
;;;; *REF-AOUT-FORMAT*. With *REF-AOUT-CARD* T it is a card that paces: a
;;;; period is played only when the mixer waits (one a wait, counted in
;;;; *REF-AOUT-WAITS*).

(in-package :lib)

(defvar *ref-aout-rate* 48000 "Reference only: the ring's rate the host answers (a test sets it)")
(defvar *ref-aout-interp* 0 "Reference only: the resampling rule the host asks for")
(defvar *ref-aout-native* 0 "Reference only: 1 answers the mixer's own rate (an OS mixer's lowering)")
(defvar *ref-aout-frames* 0 "Reference only: frames the host was given")
(defvar *ref-aout-commits* 0 "Reference only: periods the host was given")
(defvar *ref-aout-hash* 2166136261 "Reference only: FNV-1a (32 bits) of the frames' bytes, in order")
(defvar *ref-aout-opened* 0 "Reference only: the rate the mixer opened at")
(defvar *ref-aout-format* 0 "Reference only: the ring's sample format, a code of AUD-FORMAT (0 s16le)")
(defvar *ref-aout-card* nil "Reference only: T plays as a card that paces the machine: a period a HOST-AUDIO-WAIT")
(defvar *ref-aout-played* 0 "Reference only: with *REF-AOUT-CARD*, the frames played")
(defvar *ref-aout-waits* 0 "Reference only: the mixer's waits")
(defvar *ref-aout-keep* nil "Reference only: T keeps every s16 sample committed in *REF-AOUT-KEPT*")
(defvar *ref-aout-kept* nil "Reference only: the samples kept, the last first")
(defvar *ref-aout-store* nil "Reference only: T keeps the ring itself (HOST-AUDIO-INFO 7): frames by HOST-AUDIO-STORE")
(defvar *ref-aout-ring* (make-array 2048 :initial-element 0)
  "Reference only: with *REF-AOUT-STORE*, the ring's s16 samples, L R a frame")

;; WHAT: 0 the ring's rate (after HOST-AUDIO-OPEN), 1 the ring's frames, 2 a period's frames (the ring holds a
;; whole number of them), 3 the channels (2, or 1: a mono card's ring, each frame (L + R) / 2 floored), 4 the
;; resampling rule (a code of AUD-INTERP; 255: none asked, the
;; machine's own default, AOUT-RULE), 5 the ring's sample
;; format (a code of AUD-FORMAT: S16LE, S16BE, S8 or U8), 6 1 when the host paces the machine (a real card: the
;; mixer waits for it with the ring full), 0 when a period that finds the ring full is dropped; 7 1 when the ring is
;; the host's own, not in guest memory: each frame through HOST-AUDIO-STORE (5 and 3 then not asked)
(defhost host-audio-info ((what u32)) u32
  (case what
    (0 (if (and (= *ref-aout-native* 1) (> *ref-aout-opened* 0)) *ref-aout-opened* *ref-aout-rate*))
    (1 1024) (2 256) (3 2) (4 *ref-aout-interp*) (5 *ref-aout-format*) (6 (if *ref-aout-card* 1 0))
    (7 (if *ref-aout-store* 1 0)) (t 0)))

;; the mixer offers its ring at guest EA (HOST-AUDIO-INFO 1's frames) and says its own RATE (0: none) -> the
;; guest address of the ring the mixer writes (EA, or the host's own), 0 for no output. A host that keeps the ring
;; (HOST-AUDIO-INFO 7) is offered EA 0 and answers 1 for output
(defhost host-audio-open ((ea u32) (rate u32)) u32
  (setq *ref-aout-opened* rate)
  (if *ref-aout-store* 1 ea))

;; a host that keeps the ring (HOST-AUDIO-INFO 7): the stereo frame of s16 samples L R into the ring's frame I (0 to
;; HOST-AUDIO-INFO 1's frames less 1), in the device's format and layout. The host's resolute defines it inline: the
;; mixer's write into the device's buffer, no call and no copy. It stores nothing the description reads
(defhost host-audio-store ((i u32) (l s32) (r s32)) nil
  (setf (aref *ref-aout-ring* (* 2 i)) l (aref *ref-aout-ring* (+ (* 2 i) 1)) r)
  nil)
(storeless-hosts host-audio-store)

;; the FRAMES frames at guest EA, a period of the ring, are written; END counts the frames committed so far, these
;; included. From here the period is the host's (it plays it from the ring, or holds a reference to it) until the
;; host has played it -> the frames the host has given back (played, or dropped), in all
(defhost host-audio-commit ((ea u32) (frames u32) (end u64)) u64
  (let ((w (if (>= *ref-aout-format* 2) 1 2)))
    (setq *ref-aout-commits* (+ *ref-aout-commits* 1) *ref-aout-frames* (+ *ref-aout-frames* frames))
    (when *ref-aout-store*
      ;; the host's own ring: EA is the period's first frame; its samples hashed as s16le, as a ring of S16LE's
      (dotimes (i (* 2 frames))
        (let ((x (aref *ref-aout-ring* (+ (* 2 ea) i))))
          (dolist (b (list (ldb (byte 8 0) x) (ldb (byte 8 8) x)))
            (setq *ref-aout-hash* (ldb (byte 32 0) (* (logxor *ref-aout-hash* b) 16777619)))))
        (when *ref-aout-keep* (push (aref *ref-aout-ring* (+ (* 2 ea) i)) *ref-aout-kept*)))
      (setq w 0))
    (dotimes (i (* 2 w frames))
      (setq *ref-aout-hash* (ldb (byte 32 0) (* (logxor *ref-aout-hash* (mem-read 8 (+ ea i))) 16777619))))
    (when (and *ref-aout-keep* (> w 0))
      (dotimes (i (* 2 frames))
        (push (case *ref-aout-format*
                (0 (sext 16 (mem-read 16 (+ ea (* 2 i)) :le)))
                (1 (sext 16 (mem-read 16 (+ ea (* 2 i)) :be)))
                (2 (sext 8 (mem-read 8 (+ ea i))))
                (t (mem-read 8 (+ ea i))))
              *ref-aout-kept*))))
  (if *ref-aout-card* *ref-aout-played* end))

;; -> the frames the host has given back so far (the mixer asks when the ring looks full)
(defhost host-audio-played () u64
  (if *ref-aout-card* *ref-aout-played* *ref-aout-frames*))

;; a host that paces the machine (HOST-AUDIO-INFO 6): wait until the host has given back FRAMES frames in all ->
;; the frames given back. A card's resolute sleeps until its interrupt (the half the DMA finished); the reference
;; card plays a period a wait
(defhost host-audio-wait ((frames u64)) u64
  (setq *ref-aout-waits* (+ *ref-aout-waits* 1))
  (if *ref-aout-card*
      (progn (when (< *ref-aout-played* frames) (setq *ref-aout-played* (+ *ref-aout-played* 256)))
             *ref-aout-played*)
      *ref-aout-frames*))

;;; ---- a real sound chip -------------------------------------------------------------------------------

;; A host with a real chip that plays voices, not samples (an OPL at 388h, the PC speaker) takes register writes,
;; in step with the ring: each write carries the output frame it belongs to (AOUT-POS then), and the host makes
;; it when the device (or its clock) reaches that frame. Two users: a synth build's solver (synth.lisp, the
;; chip the build is for), and a machine's own OPL forwarded to the host's (src/dev/opl OPL-USE-HOST).
(defvar *ref-synth-chip* 0 "Reference only: the chip the reference host has (1 speaker, 2 OPL2, 3 OPL3; 0 none)")
(defvar *ref-synth-log* nil "Reference only: the writes, the last first, as (reg val frame)")
(defhost host-synth-open ((chip u32)) u32
  "1 when the host has a chip that plays CHIP (1 the PC speaker, 2 the YM3812, 3 the YMF262; an OPL3 plays an
   OPL2's writes too), its registers reset to 0 now; else 0"
  (if (or (= chip *ref-synth-chip*) (and (= chip 2) (= *ref-synth-chip* 3)))
      (progn (setq *ref-synth-log* nil) 1)
      0))
(defhost host-synth-write ((reg u32) (val u32) (frame u64)) nil
  "VAL into the chip's register REG (an OPL's bit 8 the second bank; the speaker's 0 the divisor, 1 the gate)
   when the device plays the output's frame FRAME"
  (push (list reg val frame) *ref-synth-log*)
  nil)
(defhost host-synth-pending () u32
  "the writes the host keeps that the device has not reached yet"
  0)
(storeless-hosts host-synth-write host-synth-pending)

;;; ---- the ring ---------------------------------------------------------------------------------------

;; Ownership: the period being filled is the mixer's; a committed period is the host's until the frames it has
;; given back (HOST-AUDIO-COMMIT's answer, HOST-AUDIO-PLAYED) pass it. The mixer starts a period only where the
;; host has given it back: else the ring is full (the machine runs ahead of the device). A host that paces (a
;; real card) is waited for (HOST-AUDIO-WAIT) until it gives the period back; with any other, that period's frames
;; are dropped, counted, and said once. So the mixer is at most the ring's frames ahead of the device: the latency,
;; in frames, is the ring's (HOST-AUDIO-INFO 1) plus the device's own buffer.
(declaim (type u32 *aout-ea* *aout-frames* *aout-period* *aout-rate* *aout-at* *aout-fill* *aout-skip*)
         (type u8 *aout-state* *aout-interp* *aout-format* *aout-width* *aout-pace* *aout-chans* *aout-store*)
         (type u64 *aout-committed* *aout-played* *aout-dropped*))
(defparameter *aout-state* 0)           ; 0 not opened, 1 open, 2 no output
(defparameter *aout-ea* 0)              ; the ring
(defparameter *aout-frames* 0)
(defparameter *aout-period* 0)
(defparameter *aout-rate* 0)            ; the ring's rate
(defparameter *aout-interp* 0)          ; the rule the host asks for
(defparameter *aout-format* 0)          ; the ring's sample format: a code of AUD-FORMAT
(defparameter *aout-width* 2)           ; its bytes a sample
(defparameter *aout-chans* 2)           ; its samples a frame: 2, or 1 (a mono card)
(defparameter *aout-pace* 0)            ; 1: the host paces the machine
(defparameter *aout-store* 0)           ; 1: the ring is the host's own: frames by HOST-AUDIO-STORE
(defparameter *aout-at* 0)              ; the current period's first frame in the ring
(defparameter *aout-fill* 0)            ; frames written into it
(defparameter *aout-skip* 0)            ; frames still to drop: the ring was full when the period started
(defparameter *aout-committed* 0)       ; frames given to the host
(defparameter *aout-played* 0)          ; frames the host gave back
(defparameter *aout-dropped* 0)         ; frames dropped with the ring full

(defun aout-start (rate)
  "the output opened, once, for a mixer whose own rate is RATE (0: none) -> 1 open, 0 no output"
  (when (= *aout-state* 0)
    (let* ((frames (host-audio-info 1)) (period (host-audio-info 2)) (store (host-audio-info 7))
           (ok (and (not (build-has :audio-none)) (> period 0) (>= frames period) (= (mod frames period) 0)))
           (ea (cond ((not ok) 0)
                     ((= store 1) (if (= (host-audio-open 0 rate) 0) 0 1))
                     (t (host-audio-open (stage-alloc-page (* 4 frames)) rate)))))
      (declare (type u32 frames period store ea))
      (if (= ea 0)
          (setq *aout-state* 2)
          (let ((fmt (if (= store 1) 0 (host-audio-info 5))))
            (declare (type u32 fmt))
            (when (> fmt (aud-code aud-format u8))
              (say 0 "audio: the host asked for a ring format the mixer does not write: s16le is written")
              (setq fmt 0))
            (setq *aout-state* 1 *aout-ea* ea *aout-frames* frames *aout-period* period
                  *aout-rate* (host-audio-info 0) *aout-interp* (host-audio-info 4) *aout-at* 0 *aout-fill* 0
                  *aout-format* fmt *aout-width* (if (>= fmt (aud-code aud-format s8)) 1 2)
                  *aout-chans* (if (and (= store 0) (= (host-audio-info 3) 1)) 1 2)
                  *aout-pace* (if (= (host-audio-info 6) 1) 1 0)
                  *aout-store* (if (= store 1) 1 0))
            (when (= store 1) (setq *aout-ea* 0))
            ;; a synth build: the chip it is for, else no output
            (build-case
             (:audio-synth
              (when (= (syn-start) 0)
                (say 0 "audio: the build plays on a chip (XSPE_AUDIO_HOST) that the host does not have: no audio")
                (setq *aout-state* 2))))))))
  (if (= *aout-state* 1) 1 0))

(defun aout-rate () "the ring's rate, once open" *aout-rate*)
(defun aout-interp () "the resampling rule the host asks for (255: none)" *aout-interp*)
(defun aout-rule (default)
  "the resampling rule to use: the host's, or the machine's DEFAULT when the host asks for none (HOLD for the
   machines whose output was HOLD before the audio state, LINEAR for the N64's AI)"
  (declare (type u8 default))
  (if (> *aout-interp* (aud-code aud-interp sinc)) default *aout-interp*))
(defun aout-dropped () "the frames dropped with the ring full" *aout-dropped*)

(defun aout-free ()
  "-> 1 when the period at *AOUT-AT* is the mixer's: the host gave it back (asked again when it seems not)"
  (if (<= (+ (- *aout-committed* *aout-played*) *aout-period*) *aout-frames*)
      1
      (progn (setq *aout-played* (host-audio-played))
             (if (<= (+ (- *aout-committed* *aout-played*) *aout-period*) *aout-frames*) 1 0))))

(defun aout-pos ()
  "the output's frames so far: those committed and those of the period being filled"
  (+ *aout-committed* *aout-fill*))

(defun aout-wait ()
  "a host that paces: wait for it until the period at *AOUT-AT* is the mixer's"
  (loop while (> (+ (- *aout-committed* *aout-played*) *aout-period*) *aout-frames*)
        do (setq *aout-played* (host-audio-wait (- (+ *aout-committed* *aout-period*) *aout-frames*)))))

(defun aout-sample (ea x)
  "the s16 sample X into the ring at EA, in the ring's format"
  (declare (type u32 ea) (type s32 x))
  (case *aout-format*
    (0 (mem-write 16 ea (logand x #xFFFF) :le))
    (1 (mem-write 16 ea (logand x #xFFFF) :be))
    (2 (mem-write 8 ea (logand (aud-s16-s8 x) #xFF)))
    (t (mem-write 8 ea (aud-s16-u8 x)))))

(defun aout-frame (l r)
  "a stereo frame of s16 samples L R into the ring, in place; at a period's end, the period to the host"
  (declare (type s32 l r))
  (when (= *aout-state* 1)
    (when (and (= *aout-fill* 0) (= *aout-skip* 0) (= (aout-free) 0) (= *aout-pace* 1))
      (aout-wait))
    (when (and (= *aout-fill* 0) (= *aout-skip* 0) (= *aout-pace* 0) (= (aout-free) 0))
      (when (= *aout-dropped* 0)
        (say 0 "audio: the ring was full (the machine ran ahead of the device): a period's frames dropped"))
      (setq *aout-skip* *aout-period*))
    (if (> *aout-skip* 0)
        (setq *aout-skip* (- *aout-skip* 1) *aout-dropped* (+ *aout-dropped* 1))
        (let ((ea (+ *aout-ea* (* *aout-chans* *aout-width* (+ *aout-at* *aout-fill*)))))
          (declare (type u32 ea) (ignorable ea))
          ;; a synth build plays no samples: the frame goes to the analysis (synth.lisp), the ring paces only
          (build-case
           (:audio-synth (syn-feed l r))
           (t (cond ((= *aout-store* 1) (host-audio-store (+ *aout-at* *aout-fill*) l r))
                    ((= *aout-chans* 1) (aout-sample ea (ash (+ l r) -1)))
                    (t (aout-sample ea l)
                       (aout-sample (+ ea *aout-width*) r)))))
          (setq *aout-fill* (+ *aout-fill* 1))
          (when (= *aout-fill* *aout-period*)
            (setq *aout-committed* (+ *aout-committed* *aout-period*))
            (setq *aout-played* (host-audio-commit (if (= *aout-store* 1)
                                                       *aout-at*
                                                       (+ *aout-ea* (* *aout-chans* *aout-width* *aout-at*)))
                                                   *aout-period* *aout-committed*))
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
    (when (= (aout-start 48000) 1) (aud-rs-set *put-rs* 48000 *aout-rate* (aout-rule 0))))
  (when (= *aout-state* 1)
    (aud-rs-feed (*put-rs* (aud-f32-s16 left) (aud-f32-s16 right) l r)
      (aout-frame l r)))
  nil)
