;;;; sound.lisp - SWF sounds: read them and mix them for the machine's audio.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; DefineSound [SWF19] holds the format, rate, sample size and channel count
;;;; of a sound, then its samples. The mixer plays a few sounds at once and
;;;; writes signed 16-bit stereo frames into *SND-OUT*. The presenter has no
;;;; audio output yet, so a test reads the mixed buffer.

(in-package :sys.flash)

(defconstant +snd-max+ 32)
(defconstant +snd-out-rate+ 48000)    ; the host audio stream's rate (audio-put)
(defconstant +snd-mp3-stage+ 1048576) ; media-lisp staging limit
(defconstant +snd-cache-hdr+ 32)        ; decoded PCM block header bytes
(defconstant +snd-cache-kind-adpcm+ 1)
(defconstant +snd-cache-kind-mp3+ 2)
(defconstant +snd-cache-magic+ #x43445331)


(defparameter *snd-on* (make-array +snd-max+ :element-type '(unsigned-byte 8) :initial-element 0))
(defparameter *snd-ea* (make-array +snd-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *snd-n* (make-array +snd-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *snd-pos* (make-array +snd-max+ :element-type '(unsigned-byte 64) :initial-element 0))
(defparameter *snd-step* (make-array +snd-max+ :element-type '(unsigned-byte 64) :initial-element 65536))
(defparameter *snd-ch* (make-array +snd-max+ :element-type '(unsigned-byte 8) :initial-element 0))
(defparameter *snd-bits* (make-array +snd-max+ :element-type '(unsigned-byte 8) :initial-element 0))
(defparameter *snd-win* (make-array +snd-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *snd-wend* (make-array +snd-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *snd-loops* (make-array +snd-max+ :element-type '(unsigned-byte 32) :initial-element 1))
(defparameter *snd-ecount* (make-array +snd-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *snd-vol* (make-array +snd-max+ :element-type '(signed-byte 32) :initial-element 65536))
(defparameter *snd-pan* (make-array +snd-max+ :element-type '(signed-byte 32) :initial-element 0))
(defparameter *snd-tobj* (make-array +snd-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *snd-rate* (make-array +snd-max+ :element-type '(unsigned-byte 32) :initial-element 44100))
(defparameter *snd-owner* (make-array +snd-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *snd-done* (make-array +snd-max+ :element-type '(unsigned-byte 8) :initial-element 0))
(defparameter *snd-co* (make-array +snd-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *env-pos* (make-array (* +snd-max+ 8) :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *env-l* (make-array (* +snd-max+ 8) :element-type '(unsigned-byte 32) :initial-element 32768))
(defparameter *env-r* (make-array (* +snd-max+ 8) :element-type '(unsigned-byte 32) :initial-element 32768))
(defparameter *snd-out* (make-array 4096 :element-type '(signed-byte 16) :initial-element 0))

(defun snd-rate (code)
  "the samples a second of rate CODE (SWF19: 5.5, 11, 22 or 44 kHz)"
  (declare (type u32 code))
  (cond ((= code 0) 5512) ((= code 1) 11025) ((= code 2) 22050) (t 44100)))

(defun snd-clip (v)
  (declare (type s32 v))
  (if (> v 32767) 32767 (if (< v -32768) -32768 v)))

(defun snd-slot ()
  "a free mixer channel -> its number, or +SND-MAX+ if every channel is busy"
  (let ((c 0))
    (declare (type u32 c))
    (loop (when (>= c +snd-max+) (return +snd-max+))
          (when (= (aref *snd-on* c) 0) (return c))
          (setq c (+ c 1)))))

(defun snd-start (slot ea n ch bits rate)
  "play the samples at EA, N frames of CH channels and BITS, on SLOT at RATE -> channel number, or 0"
  (declare (type u32 slot ea n ch bits rate))
  (when (>= slot +snd-max+)
    (return-from snd-start 0))
  (setf (aref *snd-on* slot) 1
        (aref *snd-ea* slot) ea
        (aref *snd-n* slot) n
        (aref *snd-pos* slot) 0
        (aref *snd-step* slot) (wrap 64 (floor (* rate 65536) +snd-out-rate+))
        (aref *snd-ch* slot) ch
        (aref *snd-bits* slot) bits
        (aref *snd-win* slot) 0
        (aref *snd-wend* slot) n
        (aref *snd-loops* slot) 1
        (aref *snd-ecount* slot) 0
        (aref *snd-vol* slot) 65536
        (aref *snd-pan* slot) 0
        (aref *snd-tobj* slot) 0
        (aref *snd-rate* slot) rate
        (aref *snd-owner* slot) 0
        (aref *snd-done* slot) 0
        (aref *snd-co* slot) 0)
  (+ slot 1))

(defun snd-cache-store (blk key-ea key-len kind n ch rate)
  "write the decoding header of a cached PCM block"
  (declare (type u32 blk key-ea key-len kind n ch rate))
  (mem-write 32 (+ blk 0) key-ea :le)
  (mem-write 32 (+ blk 4) key-len :le)
  (mem-write 32 (+ blk 8) n :le)
  (mem-write 32 (+ blk 12) ch :le)
  (mem-write 32 (+ blk 16) rate :le)
  (mem-write 32 (+ blk 20) kind :le)
  (mem-write 32 (+ blk 24) +snd-cache-magic+ :le)
  (mem-write 32 (+ blk 28) 0 :le)
  1)

(defun snd-cache-lookup (s kind)
  "the cached PCM block of character slot S for KIND, or 0"
  (declare (type u32 s kind))
  (if (>= s +ch-max+)
      0
      (let ((blk (aref *ch-data* s)))
        (declare (type u32 blk))
        (if (or (= blk 0)
                (/= (le32 (+ blk 24)) +snd-cache-magic+)
                (/= (le32 (+ blk 20)) kind)
                (/= (le32 (+ blk 0)) (aref *ch-ea* s))
                (/= (le32 (+ blk 4)) (aref *ch-len* s)))
            0
            blk))))

(defun snd-cache-start (blk)
  "play the cached PCM block BLK on a free channel -> channel number, or 0"
  (declare (type u32 blk))
  (let ((n (le32 (+ blk 8)))
        (ch (le32 (+ blk 12)))
        (rate (le32 (+ blk 16))))
    (declare (type u32 n ch rate))
    (if (or (= n 0) (= ch 0) (> ch 2) (= rate 0))
        0
        (snd-start (snd-slot) (wrap 32 (+ blk +snd-cache-hdr+)) n ch 16 rate))))

(defun sound-decode-mp3 (key-ea key-len kind mp3-ea len cap)
  "decode the MP3 stream at MP3-EA into a PCM block of CAP bytes -> block, or 0"
  (declare (type u32 key-ea key-len kind mp3-ea len cap))
  (when (or (= len 0) (= cap 0))
    (return-from sound-decode-mp3 0))
  (let ((blk (rt-alloc (wrap 32 (+ +snd-cache-hdr+ cap)))))
    (declare (type u32 blk))
    (when (= blk 0) (return-from sound-decode-mp3 0))
    (let ((buf (wrap 32 (+ blk +snd-cache-hdr+)))
          (off 0))
      (declare (type u32 buf off))
      ;; skip a leading ID3v2 tag; the decoder starts at a frame sync
      (when (and (>= len 10)
                 (= (mem-read 8 mp3-ea) 73) (= (mem-read 8 (+ mp3-ea 1)) 68)
                 (= (mem-read 8 (+ mp3-ea 2)) 51))
        (let ((sz (+ 10 (logior (ash (logand (mem-read 8 (+ mp3-ea 6)) #x7F) 21)
                                (ash (logand (mem-read 8 (+ mp3-ea 7)) #x7F) 14)
                                (ash (logand (mem-read 8 (+ mp3-ea 8)) #x7F) 7)
                                (logand (mem-read 8 (+ mp3-ea 9)) #x7F)))))
          (declare (type u32 sz))
          (setq off (if (< sz len) sz len))))
      (when (>= off len) (return-from sound-decode-mp3 0))
      (let ((h (media-lisp-open media-mp3)))
        (declare (type s32 h))
        (when (< h 0) (return-from sound-decode-mp3 0))
        (let ((out 0) (ch 0) (rate 44100))
          (declare (type u32 out ch rate))
          ;; the decoder reads one frame at a time from the staging buffer; a frame
          ;; that does not fit is buffered (0) and retried with a larger window
          (loop
            (when (>= off len) (return))
            (let ((avail (- len off))
                  (n (if (> (- len off) 4096) 4096 (- len off)))
                  (done 0))
              (declare (type u32 avail n done))
              (loop while (= done 0) do
                (media-lisp-input h (+ mp3-ea off) n)
                (let ((r (media-lisp-decode h n)))
                  (declare (type s32 r))
                  (cond
                    ((= r 0)
                     (if (and (< n avail) (< n +snd-mp3-stage+))
                         (let ((n2 (* n 2)))
                           (declare (type u32 n2))
                           (setq n (if (> n2 avail) avail (if (> n2 +snd-mp3-stage+) +snd-mp3-stage+ n2))))
                         (setq done 2)))
                    ((< r 0) (setq done 2))
                    (t
                     (setq ch (media-lisp-channels h)
                           rate (aref *mp3-out-rate* h))
                     (when (> (* (+ out r) ch 2) cap)
                       (setq done 2))
                     (when (= done 0)
                       (dotimes (i r)
                         (dotimes (c ch)
                           (mem-write 16 (+ buf (* 2 (+ (* (+ out i) ch) c)))
                                      (logand (media-lisp-sample h c i) #xFFFF) :le)))
                       (setq out (+ out r)
                             off (+ off *mp3-frame-len*)
                             done 1))))))
              (when (= done 2) (return))))
          (media-lisp-close h)
          (if (or (= out 0) (= ch 0))
              0
              (progn
                (snd-cache-store blk key-ea key-len kind out ch rate)
                blk)))))))

(defun sound-play-mp3-bytes (mp3-ea len)
  "decode LEN bytes of raw MP3 at MP3-EA into a PCM channel -> the channel, or 0"
  (declare (type u32 mp3-ea len))
  (when (= len 0) (return-from sound-play-mp3-bytes 0))
  (let ((blk (sound-decode-mp3 0 0 0 mp3-ea len (wrap 32 (* len 16)))))
    (declare (type u32 blk))
    (if (= blk 0) 0 (snd-cache-start blk))))

(defun sound-play-mp3 (s ea)
  "decode the MP3 sound S at EA into a PCM channel -> the channel, or 0"
  (declare (type u32 s ea))
  (let ((blk (snd-cache-lookup s +snd-cache-kind-mp3+)))
    (declare (type u32 blk))
    (when (/= blk 0)
      (return-from sound-play-mp3 (snd-cache-start blk))))
  (let ((raw-len (aref *ch-len* s)))
    (declare (type u32 raw-len))
    (when (< raw-len 9) (return-from sound-play-mp3 0))
    (let* ((len (wrap 32 (- raw-len 9)))  ; past id, format, count, seek
           (cnt (le32 (+ ea 3)))
           (cap (if (> cnt 0) (wrap 32 (* cnt 4)) (wrap 32 (* len 16))))
           (nblk (sound-decode-mp3 ea raw-len +snd-cache-kind-mp3+ (+ ea 9) len cap)))
      (declare (type u32 len cnt cap nblk))
      (when (= nblk 0) (return-from sound-play-mp3 0))
      (setf (aref *ch-data* s) nblk)
      (snd-cache-start nblk))))

(defun sound-play (s)
  "start sound character S on a channel -> its number plus 1, or 0"
  (declare (type u32 s))
  (when (or (>= s +ch-max+) (/= (aref *ch-type* s) swf-tag-define-sound))
    (return-from sound-play 0))
  (let* ((ea (aref *ch-ea* s))
         (fmtb (mem-read 8 (+ ea 2)))
         (fmt (ash fmtb -4)))
    (declare (type u32 ea fmtb fmt))
    (cond ((= fmt 2) (sound-play-mp3 s ea))
          ((= fmt 1) (sound-play-adpcm s ea fmtb))
          ((= fmt 0)
           (let ((slot (snd-slot)))
             (declare (type u32 slot))
             (if (>= slot +snd-max+)
                 0
                 (snd-start slot (+ ea 7) (le32 (+ ea 3))
                            (if (/= (logand fmtb 1) 0) 2 1)
                            (if (/= (logand (ash fmtb -1) 1) 0) 16 8)
                            (snd-rate (logand (ash fmtb -2) 3))))))
          (t 0))))

(defun sound-bind-owner (slot obj)
  "record the guest AVM1 Sound object EA OBJ on mixer channel SLOT"
  (declare (type u32 slot obj))
  (when (< slot +snd-max+)
    (setf (aref *snd-owner* slot) obj))
  nil)

(defun sound-bind-transform (slot obj)
  "record the guest SoundTransform object EA OBJ on mixer channel SLOT"
  (declare (type u32 slot obj))
  (when (< slot +snd-max+)
    (setf (aref *snd-tobj* slot) obj))
  nil)

(defun sound-bind-channel-obj (slot obj)
  "record the AVM2 SoundChannel object EA OBJ on mixer channel SLOT"
  (declare (type u32 slot obj))
  (when (< slot +snd-max+)
    (setf (aref *snd-co* slot) obj))
  nil)

(defun sound-set-gain (slot vol pan)
  "set the mixer gain of SLOT: VOL 0..65536 is 0..1 and PAN -65536..65536 is left..right"
  (declare (type u32 slot) (type s32 vol pan))
  (when (< slot +snd-max+)
    (when (< vol 0) (setq vol 0))
    (when (> vol 65536) (setq vol 65536))
    (when (< pan -65536) (setq pan -65536))
    (when (> pan 65536) (setq pan 65536))
    (setf (aref *snd-vol* slot) vol
          (aref *snd-pan* slot) pan))
  nil)

(defun sound-window (slot in out loops)
  "set channel SLOT's play window and loop count (0 loops forever)"
  (declare (type u32 slot in out loops))
  (when (< slot +snd-max+)
    (setf (aref *snd-win* slot) in
          (aref *snd-wend* slot) (if (= out 0) (aref *snd-n* slot) out)
          (aref *snd-pos* slot) (wrap 64 (* in 65536))
          (aref *snd-loops* slot) (if (= loops 0) #xFFFFFFFF loops)))
  nil)

(defun sound-stop-all ()
  (dotimes (c +snd-max+)
    (setf (aref *snd-on* c) 0
          (aref *snd-done* c) 0
          (aref *snd-co* c) 0))
  nil)

(defun sound-start-tag (pay len)
  "a StartSound tag: a sound id, then SoundInfo"
  (declare (type u32 pay len))
  (when (< len 3) (return-from sound-start-tag nil))
  (let ((id (le16 pay))
        (info (mem-read 8 (+ pay 2)))
        (p (+ pay 3))
        (in 0) (out 0) (loops 1))
    (declare (type u32 id info p in out loops))
    ;; SoundInfo: InPoint, OutPoint, HasLoops, HasEnvelope, then the event
    (when (/= (logand info 1) 0) (setq in (le32 p) p (+ p 4)))
    (when (/= (logand info 2) 0) (setq out (le32 p) p (+ p 4)))
    (when (/= (logand info 4) 0) (setq loops (le16 p) p (+ p 2)))
    (let ((en 0) (npts 0))
      (declare (type u32 en npts))
      (when (/= (logand info 8) 0)
        (setq npts (mem-read 8 p) p (+ p 1))
        (when (> npts 8) (setq npts 8)))
    (if (= (logand (ash info -4) 3) 2)
        (sound-stop-all)
        (let ((s (dict-find id)))
          (declare (type u32 s))
          (when (< s #xFFFFFFFF)
            (let ((c (sound-play s)))
              (declare (type u32 c))
              (when (/= c 0)
                (sound-window (- c 1) in out loops)
                (setq en (- c 1))
                (setf (aref *snd-ecount* en) npts)
                (dotimes (i npts)
                  (setf (aref *env-pos* (+ (* en 8) i)) (le32 p)
                        (aref *env-l* (+ (* en 8) i)) (le16 (+ p 4))
                        (aref *env-r* (+ (* en 8) i)) (le16 (+ p 6)))
                  (setq p (+ p 8)))))))))
  nil))
(defun snd-gain (c frame side)
  "the envelope gain of channel C at source frame FRAME, side SIDE (32768 is 1.0)"
  (declare (type u32 c frame side))
  (let ((n (aref *snd-ecount* c)))
    (declare (type u32 n))
    (when (= n 0) (return-from snd-gain 32768))
    (let ((base (* c 8)))
      (declare (type u32 base))
      (let ((k 0) (k1 0))
        (declare (type u32 k k1))
        (loop (when (>= k (- n 1)) (return))
              (when (< frame (aref *env-pos* (+ base (+ k 1)))) (return))
              (setq k (+ k 1)))
        (setq k1 (if (>= (+ k 1) n) k (+ k 1)))
        (let ((p0 (aref *env-pos* (+ base k)))
              (p1 (aref *env-pos* (+ base k1)))
              (g0 (if (= side 0) (aref *env-l* (+ base k)) (aref *env-r* (+ base k))))
              (g1 (if (= side 0) (aref *env-l* (+ base k1)) (aref *env-r* (+ base k1)))))
          (declare (type u32 p0 p1 g0 g1))
          (if (or (<= frame p0) (<= p1 p0))
              g0
              (let ((o (- frame p0))
                    (d (- (sext 32 g1) (sext 32 g0)))
                    (f (- p1 p0)))
                (declare (type u32 o f) (type s32 d))
                (let ((g (+ (sext 32 g0) (floor (* d (wrap 32 o)) f))))
                  (declare (type s32 g))
                  (if (< g 0) 0 (if (> g 65535) 65535 (wrap 32 g)))))))))))
(defun snd-frame (c frame frac side)
  "the sample of channel C at source FRAME with FRAC (0..65535 of the next frame), SIDE 0 left or 1 right -> s32"
  (declare (type u32 c frame frac side))
  (let ((ea (aref *snd-ea* c))
        (nch (aref *snd-ch* c))
        (bits (aref *snd-bits* c))
        (wend (aref *snd-wend* c))
        (win (aref *snd-win* c))
        (lp (aref *snd-loops* c)))
    (declare (type u32 ea nch bits wend win lp))
    (let ((col (if (>= nch 2) side 0)))
      (declare (type u32 col))
      (let* ((fr1 (if (< (+ frame 1) wend) (+ frame 1)
                      (if (or (= lp #xFFFFFFFF) (> lp 1)) win frame)))
             (b0 (ash bits -3))
             (o0 (+ ea (* (+ (* frame nch) col) b0)))
             (o1 (+ ea (* (+ (* fr1 nch) col) b0)))
             (v0 (if (= bits 16) (sext 16 (le16 o0)) (sext 8 (mem-read 8 o0))))
             (v1 (if (= bits 16) (sext 16 (le16 o1)) (sext 8 (mem-read 8 o1))))
             (d (sext 64 (- v1 v0)))
             (smp (+ v0 (sext 32 (ash (+ (* d (sext 64 frac)) 32768) -16))))
             (g (s32of (snd-gain c frame side)))
             (vol (aref *snd-vol* c))
             (pan (aref *snd-pan* c)))
        (declare (type u32 fr1 b0 o0 o1) (type s32 v0 v1 smp g vol pan) (type s64 d))
        (let ((pg (if (= side 0)
                      (if (> pan 0) (- 65536 pan) 65536)
                      (if (< pan 0) (+ 65536 pan) 65536))))
          (declare (type s32 pg))
          (let ((s1 (ash (* smp g) -15)))
            (declare (type s32 s1))
            (let ((s2 (ash (* s1 vol) -16)))
              (declare (type s32 s2))
              (ash (* s2 pg) -16))))))))

;;; ---- the host's audio device (src/lib/audout.lisp): stereo frames at 48 kHz ----

(defconstant +audio-host-rate+ 48000)
(defconstant +audio-chunk+ 2048)        ; the most that the mixer does at once
(declaim (type u32 *audio-phase* *audio-rest*))
(defparameter *audio-on* 0)
(defparameter *audio-phase* 0)
(defparameter *audio-rest* 0)           ; part of a sample that the last movie frame left

(defun media-forget ()
  "forget the sounds and the clip masks: the VM start empties the heap they are in"
  (dotimes (i +snd-max+) (setf (aref *snd-on* i) 0))
  (dotimes (i +clip-max+) (setf (aref *clip-mask* i) 0))
  (setq *audio-on* 0 *audio-phase* 0 *audio-rest* 0)
  nil)

(defun audio-start ()
  "give the sound of each movie frame to the host from now on"
  (setq *audio-on* 1))

(defun audio-frame (fps)
  "the sound of one movie frame at FPS, 8.8 fixed point, whether or not the timeline plays"
  (declare (type u32 fps))
  (when (and (= *audio-on* 1) (> fps 0))
    (let* ((n (+ (* +snd-out-rate+ 256) *audio-rest*)) (left (floor n fps)))
      (declare (type u32 n left))
      (setq *audio-rest* (mod n fps))
      (loop while (> left 0) do
        (let ((k (min left +audio-chunk+)))
          (declare (type u32 k))
          (sound-submit k)
          (setq left (- left k))))))
  nil)

(defun sound-submit (frames)
  "mix FRAMES at the host stream's rate and hand them to the host's audio device -> frames"
  (declare (type u32 frames))
  (when (= *audio-on* 0) (return-from sound-submit 0))
  (when (> frames +audio-chunk+) (setq frames +audio-chunk+))
  (sound-mix frames)
  (dotimes (i frames)
    (audio-put (/ (float (aref *snd-out* (* i 2)) 1.0) 32768.0)
               (/ (float (aref *snd-out* (+ (* i 2) 1)) 1.0) 32768.0)))
  frames)

(defun sound-mix (frames)
  "mix FRAMES stereo frames of the playing sounds into *SND-OUT* -> frames"
  (declare (type u32 frames))
  (when (> frames 2048) (setq frames 2048))
  (dotimes (i frames)
    (let ((l 0) (r 0))
      (declare (type s32 l r))
      (dotimes (c +snd-max+)
        ;; a finished play loops or ends before this frame is mixed
        (when (= (aref *snd-on* c) 1)
          (loop
            (let ((fr (wrap 32 (ash (aref *snd-pos* c) -16)))
                  (end (aref *snd-wend* c)))
              (declare (type u32 fr end))
              (when (< fr end) (return))
              (let ((lp (aref *snd-loops* c)))
                (declare (type u32 lp))
                (if (or (= lp #xFFFFFFFF) (> lp 1))
                    (progn (when (/= lp #xFFFFFFFF)
                             (setf (aref *snd-loops* c) (- lp 1)))
                           ;; keep the fractional overshoot of the loop boundary
                           (setf (aref *snd-pos* c)
                                 (wrap 64 (+ (* (aref *snd-win* c) 65536)
                                             (- (aref *snd-pos* c) (* end 65536))))))
                                        (progn
                      (setf (aref *snd-on* c) 0
                            (aref *snd-pos* c) (ash (wrap 64 end) 16))
                      (when (or (/= (aref *snd-owner* c) 0)
                                (/= (aref *snd-co* c) 0))
                        (setf (aref *snd-done* c) 1))
                      (return)))))))
        (when (= (aref *snd-on* c) 1)
          (let ((fr (wrap 32 (ash (aref *snd-pos* c) -16)))
                (frac (wrap 32 (logand (aref *snd-pos* c) 65535))))
            (declare (type u32 fr frac))
            (setq l (+ l (snd-frame c fr frac 0))
                  r (+ r (snd-frame c fr frac 1)))
            (setf (aref *snd-pos* c)
                  (wrap 64 (+ (aref *snd-pos* c) (aref *snd-step* c)))))))
      (setf (aref *snd-out* (* i 2)) (snd-clip l)
            (aref *snd-out* (+ (* i 2) 1)) (snd-clip r))))
  frames)

;;; ---- the ADPCM bit stream ----------------------------------------------
;;; SWF ADPCM is a big-endian bit stream: a 2-bit sample size code, then
;;; blocks that start with a sample and a step index for every channel.

(defun abr-read (ea bp n)
  "N bits, most significant first, from EA at bit BP -> the value"
  (declare (type u32 ea bp n))
  (let ((v 0))
    (declare (type u32 v))
    (dotimes (i n)
      (let* ((q (+ bp i))
             (by (mem-read 8 (+ ea (ash q -3))))
             (bt (if (/= (logand (ash by (logand q 7)) #x80) 0) 1 0)))
        (declare (type u32 q by bt))
        (setq v (logior (ash v 1) bt))))
    v))

(defun abr-sread (ea bp n)
  "N bits as a signed value"
  (declare (type u32 ea bp n))
  (sext n (abr-read ea bp n)))

;;; ---- ADPCM samples -----------------------------------------------------
;;; A sample code is sign-magnitude, and the step index moves by a table
;;; entry per code.

(defparameter *adpcm-step* (make-array 89 :element-type '(unsigned-byte 16) :initial-contents
  '(7 8 9 10 11 12 13 14 16 17 19 21 23 25 28 31 34 37 41 45 50 55 60 66 73 80 88 97 107 118
    130 143 157 173 190 209 230 253 279 307 337 371 408 449 494 544 598 658 724 796 876 963
    1060 1166 1282 1411 1552 1707 1878 2066 2272 2499 2749 3024 3327 3660 4026 4428 4871 5358
    5894 6484 7132 7845 8630 9493 10442 11487 12635 13899 15289 16818 18500 20350 22385 24623
    27086 29794 32767)))

(defparameter *adpcm-idx* (make-array 30 :element-type '(signed-byte 16) :initial-contents
  '(-1 2
    -1 -1 2 4
    -1 -1 -1 -1 2 4 6 8
    -1 -1 -1 -1 -1 -1 -1 -1 1 2 4 6 8 10 13 16)))

(defparameter *adpcm-idxoff* (make-array 4 :element-type '(unsigned-byte 32) :initial-contents
  '(0 2 6 14)))

(defparameter *adpcm-smp* (make-array 2 :element-type '(signed-byte 32) :initial-element 0))
(defparameter *adpcm-st* (make-array 2 :element-type '(signed-byte 32) :initial-element 0))

(defun adpcm-delta (step mag bps)
  "the sample change of one ADPCM code: MAG the magnitude, BPS its bits"
  (declare (type s32 step mag) (type u32 bps))
  (let ((d (ash step (- 1 bps))))
    (declare (type s32 d))
    (dotimes (i (- bps 1))
      (when (/= (logand mag (ash 1 i)) 0)
        (setq d (+ d (ash step (- i (- bps 2)))))))
    d))

(defun adpcm-index (idx mag bps)
  "the next step index from IDX, MAG and BPS"
  (declare (type s32 idx mag) (type u32 bps))
  (let ((n (+ idx (aref *adpcm-idx* (+ (aref *adpcm-idxoff* (- bps 2)) mag)))))
    (declare (type s32 n))
    (if (< n 0) 0 (if (> n 88) 88 n))))

(defun adpcm-code (ea bit bps c)
  "decode channel C's BPS-bit code at EA, BIT: updates its sample and step -> the sample"
  (declare (type u32 ea bit bps c))
  (let ((d (abr-read ea bit bps)))
    (declare (type u32 d))
    (let ((step (aref *adpcm-step* (aref *adpcm-st* c)))
          (mag (logand d (1- (ash 1 (- bps 1)))))
          (smp (aref *adpcm-smp* c)))
      (declare (type s32 step mag smp))
      (let ((dd (adpcm-delta step mag bps)))
        (declare (type s32 dd))
        (setq smp (if (/= (logand d (ash 1 (- bps 1))) 0)
                      (if (< (- smp dd) -32768) -32768 (- smp dd))
                      (if (> (+ smp dd) 32767) 32767 (+ smp dd)))))
      (setf (aref *adpcm-smp* c) smp
            (aref *adpcm-st* c) (adpcm-index (aref *adpcm-st* c) mag bps))
      smp)))

(defun sound-play-adpcm (s ea fmtb)
  "decode the ADPCM sound S at EA into a PCM channel -> the channel, or 0"
  (declare (type u32 s ea fmtb))
  (let ((cached (snd-cache-lookup s +snd-cache-kind-adpcm+)))
    (declare (type u32 cached))
    (when (/= cached 0)
      (return-from sound-play-adpcm (snd-cache-start cached))))
  (let* ((n (le32 (+ ea 3)))
         (ch (if (/= (logand fmtb 1) 0) 2 1))
         (rate (snd-rate (logand (ash fmtb -2) 3)))
         (cap (wrap 32 (* n ch 2)))
         (blk (if (and (> n 0) (> cap 0))
                  (rt-alloc (wrap 32 (+ +snd-cache-hdr+ cap)))
                  0)))
    (declare (type u32 n ch rate cap blk))
    (when (or (= blk 0) (= n 0)) (return-from sound-play-adpcm 0))
    (let ((buf (wrap 32 (+ blk +snd-cache-hdr+)))
          (base (+ ea 7)) (bit 0) (bps 0))
      (declare (type u32 buf base bit bps))
      (setq bps (+ 2 (abr-read base bit 2)) bit (+ bit 2))
      (dotimes (i n)
        (when (= (mod i 4095) 0)
          (setf (aref *adpcm-smp* 0) (abr-sread base bit 16)) (setq bit (+ bit 16))
          (setf (aref *adpcm-st* 0) (abr-read base bit 6)) (setq bit (+ bit 6))
          (when (= ch 2)
            (setf (aref *adpcm-smp* 1) (abr-sread base bit 16)) (setq bit (+ bit 16))
            (setf (aref *adpcm-st* 1) (abr-read base bit 6)) (setq bit (+ bit 6)))
          (when (> (aref *adpcm-st* 0) 88) (setf (aref *adpcm-st* 0) 88))
          (when (> (aref *adpcm-st* 1) 88) (setf (aref *adpcm-st* 1) 88)))
        (mem-write 16 (+ buf (* 2 (+ (* i ch) 0)))
                   (logand (adpcm-code base bit bps 0) #xFFFF) :le)
        (setq bit (+ bit bps))
        (when (= ch 2)
          (mem-write 16 (+ buf (* 2 (+ (* i ch) 1)))
                     (logand (adpcm-code base bit bps 1) #xFFFF) :le)
          (setq bit (+ bit bps))))
      (snd-cache-store blk ea (aref *ch-len* s) +snd-cache-kind-adpcm+ n ch rate)
      (setf (aref *ch-data* s) blk)
      (snd-cache-start blk))))
