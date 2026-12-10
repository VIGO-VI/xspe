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
                     (aref *ajm-frame-samples* s) (ash 1 pow))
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
                     (aref *ajm-sf-frames* s) 0 (aref *ajm-frame-samples* s) 0)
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

;; (info inst result result-size): the result, then the codec's info
(defhle "libSceAjm" "sceAjmBatchJobGetCodecInfo" (info inst result rsize)
  (if (= info 0)
      +ajm-error-invalid-parameter+
      (let ((s (ajm-find (wrap 32 inst))))
        (if (= s +ajm-instances+)
            (ajm-result result rsize +ajm-result-invalid-parameter+)
            (let ((ci (+ result 8)) (c (aref *ajm-codec* s)))
              (ajm-result result rsize 0)
              (when (/= result 0)
                (cond ((and (= c +ajm-codec-at9+) (>= rsize 24))
                       (mem-write 32 ci (aref *ajm-sf-size* s) :le)
                       (mem-write 32 (+ ci 4) (aref *ajm-sf-frames* s) :le)
                       (mem-write 32 (+ ci 8) (aref *ajm-sf-size* s) :le)
                       (mem-write 32 (+ ci 12) (aref *ajm-frame-samples* s) :le))
                      ((and (= c +ajm-codec-m4aac+) (>= rsize 16))
                       (mem-write 32 ci (ldb (byte 1 32) (aref *ajm-flags* s)) :le))))))
        (ajm-job info +ajm-run-job-size+))))

(defun ajm-decode (s in insize out outsize result)
  "instance S's decode of INSIZE bytes into OUTSIZE at OUT: silence; the result, stream and frames"
  (declare (type u32 s) (type u64 in insize out outsize result) (ignorable in))
  (let* ((fb (ajm-frame-bytes s))
         (n (if (= out 0) 0 (floor outsize fb)))
         (lim (ajm-limited-p s)))
    (declare (type u64 fb n))
    (when lim (setq n (min n (aref *ajm-cur-total* s))))
    (when lim (setf (aref *ajm-cur-total* s) (- (aref *ajm-cur-total* s) n)))
    (when (> n 0) (setf (aref *ajm-cur-skipped* s) (aref *ajm-cur-skip* s)))
    (when (> n 0) (ajm-zero out (* n fb)))
    (setf (aref *ajm-decoded* s) (+ (aref *ajm-decoded* s) n))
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
