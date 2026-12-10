;;;; acm.lisp - libSceAcm: the audio compute module's contexts and batches, run as nothing.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The ACM runs batches of audio jobs (FFTs, panners, convolution
;;;; reverbs) the game writes into its own buffers. No job is computed: a
;;;; job's call checks its arguments, moves its batch on by its bytes and
;;;; moves the state it keeps (a reverb's history ring) on as the job would;
;;;; a batch started is complete at once, so a wait returns. The outputs a
;;;; job would write are left as they are (silence where the game cleared
;;;; them), as Ajm and Audiodec give silence. Facts from KytyPS5's
;;;; src/libs/acm.cpp [KYTYPS5] and AnyPS5's core/libs/prx/libSceAcm and
;;;; core/libs/SceTypes.hpp [ANYPS5]:
;;;;
;;;;   BatchInfo   {void *buffer, u64 offset #x8, u64 size #x10}
;;;;   BatchError  {u32 reserved[8]}                                  (32 bytes)
;;;;   ReverbInput {u32 block size, block count #x4, channels #x8, sample format #xC (0 wide),
;;;;                current block #x10, available blocks #x14, ReverbBuffer **history #x18,
;;;;                void **input channels #x20, u32 pending #x28}
;;;;   ReverbBuffer {void *samples, void *block metadata}
;;;;
;;;; Errors: BAD_CONTEXT #x81940002, BAD_POINTER #x81940006, BATCH_FULL
;;;; #x81940009. Context and batch ids count from 1. A convolution reverb on
;;;; a shared input (mode 1, block sizes 128..1024) takes a #x280-byte
;;;; descriptor from the batch's end and its words from its offset; the
;;;; words are 40 bytes of the reverb's own and an FFT of the input
;;;; channels before them, counted here as 8 bytes (16 for the FFT's
;;;; header and 24 a channel are [ANYPS5]'s; the reverb's per-channel
;;;; words are not counted: approximate). A batch error given is cleared
;;;; ([KYTYPS5]; [ANYPS5] refuses one).

(in-package :sys.ps5)

(defconstant +acm-error-bad-context+ #x81940002)
(defconstant +acm-error-bad-pointer+ #x81940006)
(defconstant +acm-error-batch-full+ #x81940009)
(defconstant +acm-contexts+ 16)
(declaim (type (simple-array u32 (16)) *acm-ctx*) (type u32 *acm-next-ctx* *acm-next-batch*))
(defparameter *acm-ctx* (make-array 16 :element-type 'u32 :initial-element 0))
(defparameter *acm-next-ctx* 1)
(defparameter *acm-next-batch* 1)

(defun acm-ctx-p (c)
  (declare (type u64 c))
  (let ((f nil)) (dotimes (i +acm-contexts+) (when (and (/= c 0) (= (aref *acm-ctx* i) c)) (setq f t))) f))

;; (*context)
(defhle "libSceAcm" "sceAcmContextCreate" :ret :i32 :args ((ctx :addr))
  (if (= ctx 0)
      +acm-error-bad-pointer+
      (let ((s +acm-contexts+))
        (dotimes (i +acm-contexts+) (when (and (= s +acm-contexts+) (= (aref *acm-ctx* i) 0)) (setq s i)))
        (if (= s +acm-contexts+)
            +acm-error-bad-context+                       ; full: *unverified*, no code known
            (let ((id *acm-next-ctx*))
              (setq *acm-next-ctx* (if (= id #xFFFFFFFF) 1 (+ id 1)))
              (setf (aref *acm-ctx* s) id)
              (mem-write 32 ctx id :le)
              0)))))

(defhle "libSceAcm" "sceAcmContextDestroy" :ret :i32 :args ((ctx :u32))
  (let ((c (wrap 32 ctx)))
    (if (not (acm-ctx-p c))
        +acm-error-bad-context+
        (progn (dotimes (i +acm-contexts+) (when (= (aref *acm-ctx* i) c) (setf (aref *acm-ctx* i) 0))) 0))))

;; (context count BatchInfo *infos[] error *batch): every batch is done when started
(defhle "libSceAcm" "sceAcmBatchStartBuffers" :ret :i32 :args ((ctx :u32) (n :u32) (infos :addr) (err :addr) (batch :addr))
  (cond ((or (and (= infos 0) (/= (wrap 32 n) 0)) (= batch 0)) +acm-error-bad-pointer+)
        ((not (acm-ctx-p (wrap 32 ctx))) +acm-error-bad-context+)
        (t (let ((bad nil))
             (dotimes (i (wrap 32 n))
               (let ((b (mem-read 64 (+ infos (* 8 i)) :le)))
                 (when (or (= b 0) (> (mem-read 64 (+ b 8) :le) (mem-read 64 (+ b 16) :le))) (setq bad t))))
             (if bad
                 +acm-error-bad-pointer+
                 (let ((id *acm-next-batch*))
                   (when (/= err 0) (dotimes (k 4) (mem-write 64 (+ err (* 8 k)) 0 :le)))
                   (setq *acm-next-batch* (if (= id #xFFFFFFFF) 1 (+ id 1)))
                   (mem-write 32 batch id :le)
                   0))))))

;; (context batch timeout)
(defhle "libSceAcm" "sceAcmBatchWait" :ret :i32 :args ((ctx :u32) (batch :u32) (timeout :u32))
  (if (acm-ctx-p (wrap 32 ctx)) 0 +acm-error-bad-context+))

;; (BatchInfo *batch, mode, ReverbInput *input, outputs count, filters[], gains, outputs[])
(defhle "libSceAcm" "sceAcm_ConvReverb_SharedInput" :ret :i32 :args ((batch :addr) (mode :u32) (in :addr) (nout :u32) (filters :addr) (gains :addr) (outputs :addr))
  (let ((outs (stack-arg 0)))
    (if (or (= batch 0) (/= (wrap 32 mode) 1) (= in 0) (= filters 0))
        +acm-error-bad-pointer+
        (let ((bs (mem-read 32 in :le)) (bc (mem-read 32 (+ in 4) :le)) (ch (mem-read 32 (+ in 8) :le))
              (fmt (mem-read 32 (+ in 12) :le)) (cur (mem-read 32 (+ in 16) :le)) (avail (mem-read 32 (+ in 20) :le))
              (off (mem-read 64 (+ batch 8) :le)) (size (mem-read 64 (+ batch 16) :le)))
          (cond ((and (/= bs 128) (/= bs 256) (/= bs 512) (/= bs 1024)) +acm-error-bad-pointer+)
                ((or (= bc 0) (= (mem-read 64 (+ in 24) :le) 0) (= (mem-read 64 (+ in 32) :le) 0)) +acm-error-bad-pointer+)
                ((and (/= avail 0) (/= cur 0) (> cur bc)) +acm-error-bad-pointer+)
                ((or (= ch 0) (> ch 256) (> fmt 1)) +acm-error-bad-pointer+)
                ((or (= (wrap 32 nout) 0) (= outs 0)) +acm-error-bad-pointer+)
                ((or (> off size) (< (- size off) (+ #x280 16 (* 24 ch) 8 40))) +acm-error-batch-full+)
                (t (mem-write 32 (+ in 16) (- (if (or (= avail 0) (= cur 0)) bc cur) 1) :le)
                   (mem-write 32 (+ in 20) (min (+ avail 1) bc) :le)
                   (mem-write 64 (+ batch 8) (+ off 16 (* 24 ch) 8 40) :le)
                   (mem-write 64 (+ batch 16) (- size #x280) :le)
                   0))))))
