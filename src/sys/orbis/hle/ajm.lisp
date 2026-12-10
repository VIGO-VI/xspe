;;;; ajm.lisp - libSceAjm's instances and batches: jobs done at once, decodes giving silence.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; A game decodes compressed audio through the audio codec manager: it makes an instance of a codec
;;;; (sceAjmInstanceCreate) on the context (services.lisp's sceAjmInitialize: context 1), writes jobs
;;;; into a batch buffer (sceAjmBatchInitialize, sceAjmBatchJob*), starts the batch and waits for it.
;;;; There is no codec here (TODO: the codecs as data, CLAUDE.md "Do not write a codec by hand"):
;;;; every job is done when it is written, as [KYTYPS5] src/libs/ajm.cpp runs them, and its results
;;;; are in the caller's result structure when the batch is started; a wait finds it done. A decode
;;;; consumes all its input and gives silence: the whole output buffer, zeroed, in whole sample
;;;; frames, so the caller's loop (consumed, produced, samples so far) goes on as with a real stream.
;;;;
;;;; Layouts and numbers from [KYTYPS5] src/libs/ajm.cpp and src/libs/ajm/*.h:
;;;;   AjmBatchInfo (40 bytes): buffer at 0, offset at 8, size at 16, the last good job at 24 and its
;;;;     return address at 32. A job takes room in the buffer (zeroed): a control job (initialize,
;;;;     gapless) 48 bytes, a run job (decode, codec info) 64; no room: JOB_CREATION.
;;;;   AjmBatchError (32 bytes): error code s32 at 0, job address at 8, command offset u32 at 16,
;;;;     job return address at 24: zeroed, no error.
;;;;   the sideband result: result s32, internal result s32; then a decode's stream (size consumed s32,
;;;;     size produced s32, total decoded samples u64) and its frames (u32 count, u32 reserved);
;;;;     a codec info result: the result, then the codec's info: ATRAC9 (super frame size, frames in
;;;;     a super frame, next frame size, frame samples: u32 each), MP3 (header u32, crc, mode, mode
;;;;     extension, copyright, original, emphasis u8, 3 reserved u16: zero before a frame was
;;;;     decoded, and none is), M4AAC (HE-AAC: the instance's flag bit 32, reserved), Opus (frames per
;;;;     packet u32: 0 before a packet).
;;;;   AjmSidebandGaplessDecode: total samples u32, skip samples u16, skipped samples u16; a set keeps
;;;;     the total and skip and starts the current state from them on a reset or when it is empty; a
;;;;     total other than 0 and #xFFFFFFFF limits the samples decoded.
;;;;   an instance's flags: the channels in bits 0..6 (0 meaning 2), the sample encoding in 7..9
;;;;     (0 s16, 1 s32, 2 float); its handle the codec above bit 14 and a serial; the results'
;;;;     INVALID_PARAMETER bit 4; errors INVALID_CONTEXT #x80930002, INVALID_PARAMETER #x80930005,
;;;;     JOB_CREATION #x80930012.
;;;; An ATRAC9 instance's configuration (its initialize job's 4 bytes) gives its codec info: #xFE,
;;;; then MSB first a sample rate index (4 bits), a channel configuration index (3), a validation bit
;;;; (0), the frame's bytes - 1 (11), the super frame index (2: 1, 2, 4 or 8 frames); the frame's
;;;; samples 2^(6, 6, 7, 7, 7, 8, 8, 8, 6, 6, 7, 7, 7, 8, 8, 8) by the rate index. These fields are
;;;; LibAtrac9's ReadConfigData's as remembered, *unverified*: [KYTYPS5] calls that library and its
;;;; source is not in the checkout.

(in-package :sys.orbis)

(defconstant +ajm-error-invalid-context+ #x80930002)
(defconstant +ajm-error-invalid-parameter+ #x80930005)
(defconstant +ajm-error-job-creation+ #x80930012)
(defconstant +ajm-result-invalid-parameter+ 4)
(defconstant +ajm-control-job-size+ 48)
(defconstant +ajm-run-job-size+ 64)
(defconstant +ajm-codec-mp3+ 0)
(defconstant +ajm-codec-at9+ 1)
(defconstant +ajm-codec-m4aac+ 2)
(defconstant +ajm-codec-opus+ 24)
(defconstant +ajm-instances+ 128)

;;; instances by slot: the handle (0: free), codec, flags, samples decoded, the gapless state (the
;;; set total and skip; the current total, skip and skipped), an ATRAC9 configuration's super frame
;;; size, frames in it and frame samples (0: none)
(declaim (type (simple-array u32 (128)) *ajm-inst* *ajm-codec* *ajm-gl-total* *ajm-gl-skip* *ajm-cur-total*
               *ajm-cur-skip* *ajm-cur-skipped* *ajm-sf-size* *ajm-sf-frames* *ajm-frame-samples*)
         (type (simple-array u64 (128)) *ajm-flags* *ajm-decoded*)
         (type u32 *ajm-serial* *ajm-batch*))
(defparameter *ajm-inst* (make-array 128 :element-type 'u32 :initial-element 0))
(defparameter *ajm-codec* (make-array 128 :element-type 'u32 :initial-element 0))
(defparameter *ajm-gl-total* (make-array 128 :element-type 'u32 :initial-element 0))
(defparameter *ajm-gl-skip* (make-array 128 :element-type 'u32 :initial-element 0))
(defparameter *ajm-cur-total* (make-array 128 :element-type 'u32 :initial-element 0))
(defparameter *ajm-cur-skip* (make-array 128 :element-type 'u32 :initial-element 0))
(defparameter *ajm-cur-skipped* (make-array 128 :element-type 'u32 :initial-element 0))
(defparameter *ajm-sf-size* (make-array 128 :element-type 'u32 :initial-element 0))
(defparameter *ajm-sf-frames* (make-array 128 :element-type 'u32 :initial-element 0))
(defparameter *ajm-frame-samples* (make-array 128 :element-type 'u32 :initial-element 0))
(declaim (type (simple-array u32 (128)) *ajm-rate*))
(defparameter *ajm-rate* (make-array 128 :element-type 'u32 :initial-element 0))   ; 0: 48 kHz
(defparameter *ajm-flags* (make-array 128 :element-type 'u64 :initial-element 0))
(defparameter *ajm-decoded* (make-array 128 :element-type 'u64 :initial-element 0))
(defparameter *ajm-serial* 0)
(defparameter *ajm-batch* 0)

(defun ajm-find (inst)
  "the slot of instance handle INST -> its slot, 128 when none"
  (declare (type u64 inst))
  (let ((s +ajm-instances+))
    (dotimes (i +ajm-instances+) (when (and (= s +ajm-instances+) (/= inst 0) (= (aref *ajm-inst* i) inst)) (setq s i)))
    s))

(defun ajm-zero (p n)
  "N bytes at P zeroed"
  (declare (type u64 p n))
  (dotimes (i (floor n 8)) (mem-write 64 (+ p (* 8 i)) 0 :le))
  (dotimes (i (mod n 8)) (mem-write 8 (+ p (- n 1 i)) 0))
  nil)

(defun ajm-frame-bytes (s)
  "instance S's bytes in a sample frame: its channels times its encoding's bytes"
  (declare (type u32 s))
  (let* ((f (aref *ajm-flags* s)) (ch (ldb (byte 7 0) f)) (enc (ldb (byte 3 7) f)))
    (* (if (= ch 0) 2 ch) (if (or (= enc 1) (= enc 2)) 4 2))))

(defun ajm-result (r size result)
  "a sideband of SIZE bytes at R zeroed, then its result word RESULT (nothing when R is 0)"
  (declare (type u64 r size result))
  (when (/= r 0) (ajm-zero r size) (mem-write 32 r result :le))
  nil)

(defun ajm-job (info size)
  "SIZE bytes of the batch at INFO for a job, zeroed -> 0, or JOB_CREATION when it is full"
  (declare (type u64 info size))
  (let ((buf (mem-read 64 info :le)) (off (mem-read 64 (+ info 8) :le)) (end (mem-read 64 (+ info 16) :le)))
    (if (> (+ off size) end)
        +ajm-error-job-creation+
        (progn (ajm-zero (+ buf off) size)
               (mem-write 64 (+ info 24) (+ buf off) :le)
               (mem-write 64 (+ info 32) 0 :le)
               (mem-write 64 (+ info 8) (+ off size) :le)
               0))))

(defun ajm-gapless-reset (s)
  (declare (type u32 s))
  (setf (aref *ajm-cur-total* s) (aref *ajm-gl-total* s) (aref *ajm-cur-skip* s) (aref *ajm-gl-skip* s)
        (aref *ajm-cur-skipped* s) 0)
  nil)

(defun ajm-limited-p (s)
  (declare (type u32 s))
  (let ((t0 (aref *ajm-gl-total* s))) (and (/= t0 0) (/= t0 #xFFFFFFFF))))

(defun ajm-at9-rate (i)
  "an ATRAC9 sample rate index's rate (LibAtrac9's table as remembered, *unverified*)"
  (declare (type u64 i))
  (case i (0 11025) (1 12000) (2 16000) (3 22050) (4 24000) (5 32000) (6 44100) (7 48000) (8 44100)
    (9 48000) (10 64000) (11 88200) (12 96000) (13 128000) (14 176400) (otherwise 192000)))

;; an ATRAC9 configuration (4 bytes at P) -> 1 and the instance's codec info kept, 0 when invalid
(defun ajm-at9-config (s p)
  (declare (type u32 s) (type u64 p))
  (let* ((v (logior (ash (mem-read 8 (+ p 1)) 16) (ash (mem-read 8 (+ p 2)) 8) (mem-read 8 (+ p 3))))
         (rate (ldb (byte 4 20) v)) (chcfg (ldb (byte 3 17) v)) (fbytes (+ 1 (ldb (byte 11 5) v)))
         (sf (ldb (byte 2 3) v))
         (pow (if (< (mod rate 8) 2) 6 (if (< (mod rate 8) 5) 7 8))))
    (if (or (/= (mem-read 8 p) #xFE) (logbitp 16 v) (> chcfg 5))
        0
        (progn (setf (aref *ajm-sf-size* s) (ash fbytes sf) (aref *ajm-sf-frames* s) (ash 1 sf)
                     (aref *ajm-frame-samples* s) (ash 1 pow) (aref *ajm-rate* s) (ajm-at9-rate rate))
               1))))

;;; ---- instances ------------------------------------------------------------------------------------

(defhle "libSceAjm" "sceAjmInstanceCreate" (ctx codec flags out)
  (let ((s (ajm-find 0)) (c (wrap 32 codec)))
    (dotimes (i +ajm-instances+) (when (and (= s +ajm-instances+) (= (aref *ajm-inst* i) 0)) (setq s i)))
    (cond ((= out 0) +ajm-error-invalid-parameter+)
          ((/= (wrap 32 ctx) 1) +ajm-error-invalid-context+)
          ((= s +ajm-instances+) +ajm-error-invalid-parameter+)  ; *unverified*: the console's limit and code
          (t (setq *ajm-serial* (+ 1 (mod *ajm-serial* #x3FFF)))
             (let ((h (wrap 32 (logior (ash c 14) *ajm-serial*))))
               (setf (aref *ajm-inst* s) h (aref *ajm-codec* s) c (aref *ajm-flags* s) flags (aref *ajm-decoded* s) 0
                     (aref *ajm-gl-total* s) 0 (aref *ajm-gl-skip* s) 0 (aref *ajm-sf-size* s) 0
                     (aref *ajm-sf-frames* s) 0 (aref *ajm-frame-samples* s) 0 (aref *ajm-rate* s) 0)
               (ajm-gapless-reset s)
               (mem-write 32 out h :le)
               0)))))

(defhle "libSceAjm" "sceAjmInstanceDestroy" (ctx inst)
  (let ((s (ajm-find (wrap 32 inst))))
    (when (< s +ajm-instances+) (setf (aref *ajm-inst* s) 0))
    0))

;;; ---- batches ----------------------------------------------------------------------------------------

(defhle "libSceAjm" "sceAjmBatchInitialize" (buffer size info)
  (if (or (= buffer 0) (= info 0))
      +ajm-error-invalid-parameter+
      (progn (mem-write 64 info buffer :le) (mem-write 64 (+ info 8) 0 :le) (mem-write 64 (+ info 16) size :le)
             (mem-write 64 (+ info 24) 0 :le) (mem-write 64 (+ info 32) 0 :le)
             0)))

;; (ctx info priority *error *batch): the batch's jobs are done already; its id
(defhle "libSceAjm" "sceAjmBatchStart" (ctx info priority err out)
  (cond ((or (= info 0) (= out 0)) +ajm-error-invalid-parameter+)
        (t (when (/= err 0) (ajm-zero err 32))
           (setq *ajm-batch* (wrap 32 (+ *ajm-batch* 1)))
           (mem-write 32 out *ajm-batch* :le)
           0)))

(defhle "libSceAjm" "sceAjmBatchWait" (ctx batch timeout err)
  (when (/= err 0) (ajm-zero err 32))
  0)
(defhle "libSceAjm" "sceAjmBatchCancel" (ctx batch) 0)
(defhle "libSceAjm" "sceAjmBatchErrorDump" (info err)
  (when (/= err 0) (ajm-zero err 32))
  0)

;;; ---- jobs --------------------------------------------------------------------------------------------

;; (info inst params params-size result): the instance (re)initialized; its gapless state from the set
;; one; an ATRAC9 instance takes its configuration
(defhle "libSceAjm" "sceAjmBatchJobInitialize" (info inst params psize result)
  (if (= info 0)
      +ajm-error-invalid-parameter+
      (let ((s (ajm-find (wrap 32 inst))) (r 0))
        (if (= s +ajm-instances+)
            (setq r +ajm-result-invalid-parameter+)
            (progn (ajm-gapless-reset s)
                   (setf (aref *ajm-decoded* s) 0)
                   (when (= (aref *ajm-codec* s) +ajm-codec-at9+)
                     (when (or (= params 0) (< psize 4) (= (ajm-at9-config s params) 0))
                       (setq r +ajm-result-invalid-parameter+)))))
        (ajm-result result 8 r)
        (ajm-job info +ajm-control-job-size+))))

;; (info inst gapless reset result)
(defhle "libSceAjm" "sceAjmBatchJobSetGaplessDecode" (info inst gapless reset result)
  (if (= info 0)
      +ajm-error-invalid-parameter+
      (let ((s (ajm-find (wrap 32 inst))) (r 0))
        (if (or (= s +ajm-instances+) (= gapless 0))
            (setq r +ajm-result-invalid-parameter+)
            (progn (setf (aref *ajm-gl-total* s) (mem-read 32 gapless :le)
                         (aref *ajm-gl-skip* s) (mem-read 16 (+ gapless 4) :le))
                   (when (or (/= (wrap 32 reset) 0)
                             (and (= (aref *ajm-cur-total* s) 0) (= (aref *ajm-cur-skip* s) 0)
                                  (= (aref *ajm-cur-skipped* s) 0)))
                     (ajm-gapless-reset s))))
        (ajm-result result 8 r)
        (ajm-job info +ajm-control-job-size+))))

(defun ajm-codec-info-size (s)
  "the bytes of instance S's codec info: ATRAC9 16, MP3 16, M4AAC 8, Opus 4, others none"
  (declare (type u32 s))
  (case (aref *ajm-codec* s) (0 16) (1 16) (2 8) (24 4) (otherwise 0)))
(defun ajm-codec-info (s p)
  "instance S's codec info at P (zeroed by the caller)"
  (declare (type u32 s) (type u64 p))
  (case (aref *ajm-codec* s)
    (1 (mem-write 32 p (aref *ajm-sf-size* s) :le)
       (mem-write 32 (+ p 4) (aref *ajm-sf-frames* s) :le)
       (mem-write 32 (+ p 8) (aref *ajm-sf-size* s) :le)
       (mem-write 32 (+ p 12) (aref *ajm-frame-samples* s) :le))
    (2 (mem-write 32 p (ldb (byte 1 32) (aref *ajm-flags* s)) :le))
    (otherwise nil))
  nil)

;; (info inst result result-size): the result, then the codec's info
(defhle "libSceAjm" "sceAjmBatchJobGetCodecInfo" (info inst result rsize)
  (if (= info 0)
      +ajm-error-invalid-parameter+
      (let ((s (ajm-find (wrap 32 inst))))
        (if (= s +ajm-instances+)
            (ajm-result result rsize +ajm-result-invalid-parameter+)
            (progn (ajm-result result rsize 0)
                   (when (and (/= result 0) (>= rsize (+ 8 (ajm-codec-info-size s))))
                     (ajm-codec-info s (+ result 8)))))
        (ajm-job info +ajm-run-job-size+))))

(defun ajm-samples (s outsize)
  "instance S's samples a decode gives into OUTSIZE bytes (whole frames, within the gapless total),
   the gapless state and the count decoded moved on by them -> the samples"
  (declare (type u32 s) (type u64 outsize))
  (let* ((n (floor outsize (ajm-frame-bytes s))) (lim (ajm-limited-p s)))
    (declare (type u64 n))
    (when lim (setq n (min n (aref *ajm-cur-total* s))))
    (when lim (setf (aref *ajm-cur-total* s) (- (aref *ajm-cur-total* s) n)))
    (when (> n 0) (setf (aref *ajm-cur-skipped* s) (aref *ajm-cur-skip* s)))
    (setf (aref *ajm-decoded* s) (+ (aref *ajm-decoded* s) n))
    n))

(defun ajm-decode (s in insize out outsize result)
  "instance S's decode of INSIZE bytes into OUTSIZE at OUT: silence; the result, stream and frames"
  (declare (type u32 s) (type u64 in insize out outsize result) (ignorable in))
  (let* ((fb (ajm-frame-bytes s)) (n (if (= out 0) 0 (ajm-samples s outsize))))
    (declare (type u64 fb n))
    (when (> n 0) (ajm-zero out (* n fb)))
    (ajm-result result 32 0)
    (when (/= result 0)
      (mem-write 32 (+ result 8) (min insize #x7FFFFFFF) :le)
      (mem-write 32 (+ result 12) (* n fb) :le)
      (mem-write 64 (+ result 16) (aref *ajm-decoded* s) :le)
      (mem-write 32 (+ result 24) (if (or (> insize 0) (> n 0)) 1 0) :le))
    nil))

;; (info inst input input-size output output-size result): RESULT is the seventh argument
(defhle "libSceAjm" "sceAjmBatchJobDecode" (info inst in insize out outsize)
  (let ((result (stack-arg 0)) (s (ajm-find (wrap 32 inst))))
    (cond ((= info 0) +ajm-error-invalid-parameter+)
          (t (if (= s +ajm-instances+)
                 (ajm-result result 32 +ajm-result-invalid-parameter+)
                 (ajm-decode s in insize out outsize result))
             (ajm-job info +ajm-run-job-size+)))))

;;; ---- the general jobs: control and run, with sidebands chosen by flags -----------------------------
;;; A job's flags ([KYTYPS5] ajm.cpp): bit 11 the codec info, 12 several frames, 13 reset, 14
;;; initialize, 15 and 16 resample parameters (8 and 12 bytes of sideband input), 44 the resample
;;; info, 45 gapless decode (8 bytes of sideband input on a control), 46 the format, 47 the stream.
;;; The sideband output: the result, then, each when asked and when it fits, in this order: the codec
;;; info, the resample info (ratio f32, samples s32, 32 reserved bytes: 40), the gapless state (8),
;;; the format (channels, channel mask, sample rate, encoding, bit rate, reserved: 24), the stream
;;; (16), the frames (8). The format's channel masks by channels: 4, 3, 7, #x33, #x607, #x60F, #x70F,
;;; #x63F. There is no resampler: a ratio is taken, kept nowhere, and its info reads 1.0.

(defun ajm-channel-mask (c)
  (declare (type u64 c))
  (case c (1 4) (2 3) (3 7) (4 #x33) (5 #x607) (6 #x60F) (7 #x70F) (8 #x63F) (otherwise 0)))

(defun ajm-sideband (s flags out size consumed produced frames r)
  "instance S's sideband output of SIZE bytes at OUT for a job of FLAGS, result R"
  (declare (type u32 s) (type u64 flags out size consumed produced frames r))
  (when (/= out 0)
    (ajm-result out size r)
    (let ((at 8) (ch (ldb (byte 7 0) (aref *ajm-flags* s))))
      (declare (type u64 at))
      (when (= ch 0) (setq ch 2))
      (when (logbitp 11 flags)
        (let ((n (ajm-codec-info-size s)))
          (when (<= (+ at n) size) (ajm-codec-info s (+ out at)) (setq at (+ at n)))))
      (when (and (logbitp 44 flags) (<= (+ at 40) size))
        (mem-write 32 (+ out at) #x3F800000 :le)
        (setq at (+ at 40)))
      (when (and (logbitp 45 flags) (<= (+ at 8) size))
        (mem-write 32 (+ out at) (aref *ajm-cur-total* s) :le)
        (mem-write 16 (+ out at 4) (aref *ajm-cur-skip* s) :le)
        (mem-write 16 (+ out at 6) (aref *ajm-cur-skipped* s) :le)
        (setq at (+ at 8)))
      (when (and (logbitp 46 flags) (<= (+ at 24) size))
        (mem-write 32 (+ out at) ch :le)
        (mem-write 32 (+ out at 4) (ajm-channel-mask ch) :le)
        (mem-write 32 (+ out at 8) (if (= (aref *ajm-rate* s) 0) 48000 (aref *ajm-rate* s)) :le)
        (mem-write 32 (+ out at 12) (ldb (byte 3 7) (aref *ajm-flags* s)) :le)
        (setq at (+ at 24)))
      (when (and (logbitp 47 flags) (<= (+ at 16) size))
        (mem-write 32 (+ out at) (min consumed #x7FFFFFFF) :le)
        (mem-write 32 (+ out at 4) (min produced #x7FFFFFFF) :le)
        (mem-write 64 (+ out at 8) (aref *ajm-decoded* s) :le)
        (setq at (+ at 16)))
      (when (and (logbitp 12 flags) (<= (+ at 8) size))
        (mem-write 32 (+ out at) frames :le))))
  nil)

(defun ajm-control (s flags in insize)
  "a control job of FLAGS on instance S with INSIZE bytes of sideband input at IN -> its result"
  (declare (type u32 s) (type u64 flags in insize))
  (let ((r 0) (p in) (n insize))
    (declare (type u64 r p n))
    (when (logbitp 45 flags)
      (if (or (= p 0) (< n 8))
          (setq r +ajm-result-invalid-parameter+)
          (progn (setf (aref *ajm-gl-total* s) (mem-read 32 p :le) (aref *ajm-gl-skip* s) (mem-read 16 (+ p 4) :le))
                 (when (or (logbitp 13 flags)
                           (and (= (aref *ajm-cur-total* s) 0) (= (aref *ajm-cur-skip* s) 0)
                                (= (aref *ajm-cur-skipped* s) 0)))
                   (ajm-gapless-reset s))
                 (setq p (+ p 8) n (- n 8)))))
    (when (and (= r 0) (logbitp 15 flags))
      (if (or (= p 0) (< n 8) (not (logbitp 12 (aref *ajm-flags* s))))
          (setq r +ajm-result-invalid-parameter+)
          (setq p (+ p 8) n (- n 8))))
    (when (and (= r 0) (logbitp 16 flags))
      (if (or (= p 0) (< n 12) (not (logbitp 12 (aref *ajm-flags* s))))
          (setq r +ajm-result-invalid-parameter+)
          (setq p (+ p 12) n (- n 12))))
    (when (and (= r 0) (logbitp 13 flags))
      (ajm-gapless-reset s)
      (setf (aref *ajm-decoded* s) 0))
    (when (and (= r 0) (logbitp 14 flags))
      (ajm-gapless-reset s)
      (setf (aref *ajm-decoded* s) 0)
      (when (and (= (aref *ajm-codec* s) +ajm-codec-at9+) (or (= p 0) (< n 4) (= (ajm-at9-config s p) 0)))
        (setq r +ajm-result-invalid-parameter+)))
    r))

;; (info inst flags sideband-in in-size sideband-out out-size): OUT-SIZE the seventh argument
(defhle "libSceAjm" "sceAjmBatchJobControl" (info inst flags in insize out)
  (let ((outsize (stack-arg 0)) (s (ajm-find (wrap 32 inst))))
    (cond ((= info 0) +ajm-error-invalid-parameter+)
          (t (if (= s +ajm-instances+)
                 (ajm-result out outsize +ajm-result-invalid-parameter+)
                 (ajm-sideband s flags out outsize 0 0 0 (ajm-control s flags in insize)))
             (ajm-job info +ajm-control-job-size+)))))

;; (info inst flags in-buffers in-count out-buffers out-count sideband-out out-size): the last three
;; on the stack; a buffer (AjmBuffer) is its address and size, 16 bytes. A decode run over the
;; buffers: all the input consumed, the outputs filled with silence in order
(defhle "libSceAjm" "sceAjmBatchJobRunSplit" (info inst flags ins nin outs)
  (let ((nout (stack-arg 0)) (sb (stack-arg 1)) (sbsize (stack-arg 2)) (s (ajm-find (wrap 32 inst))))
    (cond ((= info 0) +ajm-error-invalid-parameter+)
          (t (if (= s +ajm-instances+)
                 (ajm-result sb sbsize +ajm-result-invalid-parameter+)
                 (let ((total-in 0) (total-out 0) (fb (ajm-frame-bytes s)))
                   (declare (type u64 total-in total-out fb))
                   (when (/= ins 0) (dotimes (i nin) (setq total-in (+ total-in (mem-read 64 (+ ins (* 16 i) 8) :le)))))
                   (when (/= outs 0) (dotimes (i nout) (setq total-out (+ total-out (mem-read 64 (+ outs (* 16 i) 8) :le)))))
                   (let* ((n (ajm-samples s total-out)) (left (* n fb)))
                     (declare (type u64 n left))
                     (when (/= outs 0)
                       (dotimes (i nout)
                         (let* ((a (mem-read 64 (+ outs (* 16 i)) :le)) (k (min left (mem-read 64 (+ outs (* 16 i) 8) :le))))
                           (when (/= a 0) (ajm-zero a k))
                           (setq left (- left k)))))
                     (ajm-sideband s flags sb sbsize total-in (* n fb) (if (or (> total-in 0) (> n 0)) 1 0) 0))))
             (ajm-job info (+ 32 (* 16 (+ nin nout))))))))

;; the error's text: a string of the library's own (a block of the kernel's range, made once),
;; whatever the error, as [KYTYPS5] answers "AJM"
(declaim (type u64 *ajm-strerror*))
(defparameter *ajm-strerror* 0)
(defhle "libSceAjm" "sceAjmStrError" (err)
  (when (= *ajm-strerror* 0)
    (setq *ajm-strerror* (kmem-alloc 16 16))
    (mem-write 32 *ajm-strerror* #x004D4A41 :le))      ; "AJM"
  *ajm-strerror*)
