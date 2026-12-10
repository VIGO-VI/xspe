;;;; aout2.lisp - libSceAudioOut2, the PS5's audio out: contexts, users and ports, paced as the device.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; A game makes a context (a queue of QUEUE-DEPTH grains of NUM-GRAINS samples at 48 kHz), a user,
;;;; and ports on the context; each grain it gives every port its PCM (sceAudioOut2PortSetAttributes,
;;;; attribute 0), reserves the grain (sceAudioOut2ContextAdvance) and commits it
;;;; (sceAudioOut2ContextPush). The device plays one grain each NUM-GRAINS / 48000 s: the queue
;;;; drains at that rate, a reservation into a full queue fails (NOT_READY), and a blocking push into
;;;; a full queue returns when a grain has played, which paces the game's mixer thread. The guest's
;;;; clock (kernel.lisp's instructions) is the device's: ticks of 1/6 us, one 48 kHz sample 125 of
;;;; them, as [KYTYPS5] counts them.
;;;;
;;;; Nothing is played yet: the samples a push commits are given to AO2-HOST-GRAIN, the one place
;;;; where they would go to the host (lib/hosts.lisp's host-audio-*), as services.lisp's audio out.
;;;;
;;;; Facts from [KYTYPS5] src/libs/libAudio2.cpp: the structures (AudioOut2ContextParam: max_ports,
;;;; max_object_ports, guarantee_object_ports, queue_depth, num_grains, flags, 10 reserved u32 = 64
;;;; bytes; AudioOut2PortParam: port_type u16 at 0, data_format u32 at 4, sampling_freq u32 at 8,
;;;; flags u32 at 12, the user handle u64 at 16; AudioOut2Attribute: id u32 at 0, value pointer at 8,
;;;; value size at 16, 24 bytes; AudioOut2Pcm: the data pointer), the error codes, the defaults a
;;;; reset writes (8 ports, depth 1, 256 grains) and a create uses for 0 (depth 4, 512 grains), the
;;;; capacity (32 channel ports, 512 object ports), the port handle (a serial above the context's
;;;; slot, 4 bits, above the port's slot, 10 bits), the data format (data type in bits 0..6: 0 float,
;;;; 1 s16; channels in bits 8..15, 0 meaning 2), an object port (type #x01xx), the attribute ids and
;;;; checks, the queue's model (Advance, Push, GetQueueLevel), the memory size a query answers
;;;; (#x10000 + depth * #x590: KytyPS5's own figure, *unverified* as the console's). A second
;;;; sceAudioOut2Initialize answers ALREADY_INITIALIZED (#x80268004) as [ANYPS5]
;;;; core/libs/prx/libSceAudioOut/src/AudioOut.cpp has it.

(in-package :sys.orbis)

(defconstant +ao2-error-invalid-param+ #x80268001)
(defconstant +ao2-error-out-of-resource+ #x80268002)
(defconstant +ao2-error-already-initialized+ #x80268004)
(defconstant +ao2-error-busy+ #x80268007)
(defconstant +ao2-error-not-ready+ #x80268008)
(defconstant +ao2-error-invalid-port+ #x80268009)
(defconstant +ao2-error-invalid-pointer+ #x8026800C)
(defconstant +ao2-error-port-full+ #x80268012)

(defconstant +ao2-contexts+ 16)            ; a context's slot: 4 bits of a port handle
(defconstant +ao2-channel-ports+ 32)
(defconstant +ao2-object-ports+ 512)
(defconstant +ao2-slots+ 544)              ; a context's port slots: channel ports, then object ports
(defconstant +ao2-users+ 16)
(defconstant +ao2-tick-per-sample+ 125)    ; ticks of 1/6 us in a 48 kHz sample

(defconstant +ao2-attr-pcm+ 0)
(defconstant +ao2-attr-gain+ 1)
(defconstant +ao2-attr-position+ 3)
(defconstant +ao2-attr-spread+ 4)
(defconstant +ao2-attr-ambisonics+ 8)

;;; the contexts by slot: the handle (0: free), the queue's depth and grain, the grains queued and
;;; reserved, the tick the queue was last drained to, the number of channel ports (object ports follow)
(declaim (type (simple-array u64 (16)) *ao2-ctx* *ao2-last*)
         (type (simple-array u32 (16)) *ao2-depth* *ao2-grain* *ao2-queued* *ao2-reserved* *ao2-chports*
               *ao2-objports*))
(defparameter *ao2-ctx* (make-array 16 :element-type 'u64 :initial-element 0))
(defparameter *ao2-last* (make-array 16 :element-type 'u64 :initial-element 0))
(defparameter *ao2-depth* (make-array 16 :element-type 'u32 :initial-element 0))
(defparameter *ao2-grain* (make-array 16 :element-type 'u32 :initial-element 0))
(defparameter *ao2-queued* (make-array 16 :element-type 'u32 :initial-element 0))
(defparameter *ao2-reserved* (make-array 16 :element-type 'u32 :initial-element 0))
(defparameter *ao2-chports* (make-array 16 :element-type 'u32 :initial-element 0))
(defparameter *ao2-objports* (make-array 16 :element-type 'u32 :initial-element 0))

;;; the ports by (context slot * 544 + port slot): the handle (0: free), its user, type, data format,
;;; the PCM of the grain being filled (0: none) and whether its attributes are locked until the next
;;; Advance (an object port's, once its PCM is set)
(declaim (type (simple-array u64 (8704)) *ao2-port* *ao2-puser* *ao2-pcm*)
         (type (simple-array u32 (8704)) *ao2-ptype* *ao2-pfmt* *ao2-plock*))
(defparameter *ao2-port* (make-array 8704 :element-type 'u64 :initial-element 0))
(defparameter *ao2-puser* (make-array 8704 :element-type 'u64 :initial-element 0))
(defparameter *ao2-pcm* (make-array 8704 :element-type 'u64 :initial-element 0))
(defparameter *ao2-ptype* (make-array 8704 :element-type 'u32 :initial-element 0))
(defparameter *ao2-pfmt* (make-array 8704 :element-type 'u32 :initial-element 0))
(defparameter *ao2-plock* (make-array 8704 :element-type 'u32 :initial-element 0))

(declaim (type (simple-array u64 (16)) *ao2-user*) (type u64 *ao2-next-ctx* *ao2-next-port* *ao2-next-user*)
         (type u32 *ao2-init*))
(defparameter *ao2-user* (make-array 16 :element-type 'u64 :initial-element 0))
(defparameter *ao2-next-ctx* 1)
(defparameter *ao2-next-port* 1)
(defparameter *ao2-next-user* 1)
(defparameter *ao2-init* 0)

(defun ao2-ticks () "the device's clock: the guest's, in ticks of 1/6 us" (floor (* *cpu-insns* 3) 800))

(defun ao2-find (ctx)
  "the slot of context handle CTX -> 0..15, 16 when none"
  (declare (type u64 ctx))
  (let ((s +ao2-contexts+))
    (dotimes (i +ao2-contexts+) (when (and (= s +ao2-contexts+) (/= ctx 0) (= (aref *ao2-ctx* i) ctx)) (setq s i)))
    s))

(defun ao2-port-index (port)
  "the index in the port tables of port handle PORT -> its index, #xFFFFFFFF when none"
  (declare (type u64 port))
  (let* ((cs (ldb (byte 4 10) port)) (ps (ldb (byte 10 0) port)) (i (+ (* cs +ao2-slots+) ps)))
    (if (and (/= port 0) (/= (aref *ao2-ctx* cs) 0) (< ps +ao2-slots+) (= (aref *ao2-port* i) port))
        i
        #xFFFFFFFF)))

(defun ao2-channels (fmt)
  "a data format's channel count: bits 8..15, 0 meaning 2, at most 16"
  (declare (type u64 fmt))
  (let ((c (ldb (byte 8 8) fmt))) (if (= c 0) 2 (min c 16))))

(defun ao2-object-p (type) (declare (type u64 type)) (= (logand type #xFF00) #x100))

(defun ao2-drain (s)
  "context slot S's queue as the device has played it by now: a grain each GRAIN * 125 ticks"
  (declare (type u32 s))
  (let ((now (ao2-ticks)) (q (aref *ao2-queued* s)) (last (aref *ao2-last* s))
        (g (* (aref *ao2-grain* s) +ao2-tick-per-sample+)))
    (declare (type u64 now q last g))
    (cond ((= q 0) (setf (aref *ao2-last* s) now))
          ((> now last)
           (let ((d (min q (floor (- now last) g))))
             (when (> d 0)
               (setf (aref *ao2-queued* s) (- q d)
                     (aref *ao2-last* s) (if (= q d) now (+ last (* d g))))))))
    nil))

(defun ao2-capacity-ok (params)
  (declare (type u64 params))
  (let ((maxp (mem-read 32 params :le)) (maxo (mem-read 32 (+ params 4) :le)) (guar (mem-read 32 (+ params 8) :le)))
    (and (<= maxp +ao2-channel-ports+) (<= maxo +ao2-object-ports+) (<= guar maxo))))

;; The hook where a grain's samples would go to the host: port I's PCM at EA, CHANNELS channels of
;; FMT's type (0 float, 1 s16), GRAIN samples. Mute for now (TODO: mix into lib/hosts.lisp's
;; host-audio-block, which takes big-endian f32 frames, so a conversion goes first)
(defun ao2-host-grain (i ea fmt grain)
  (declare (type u64 i ea fmt grain) (ignorable i ea fmt grain))
  nil)

(defun ao2-commit (s)
  "context slot S's ports' PCM for the grain committed: each given to the host, then spent"
  (declare (type u32 s))
  (dotimes (k +ao2-slots+)
    (let ((i (+ (* s +ao2-slots+) k)))
      (when (and (/= (aref *ao2-port* i) 0) (/= (aref *ao2-pcm* i) 0))
        (ao2-host-grain i (aref *ao2-pcm* i) (aref *ao2-pfmt* i) (aref *ao2-grain* s))
        (setf (aref *ao2-pcm* i) 0))))
  nil)

;;; ---- the library, users, contexts ---------------------------------------------------------------

(defhle "libSceAudioOut2" "sceAudioOut2Initialize" ()
  (if (= *ao2-init* 1) +ao2-error-already-initialized+ (progn (setq *ao2-init* 1) 0)))

(defhle "libSceAudioOut2" "sceAudioOut2UserCreate" (user-id out)
  (if (= out 0)
      +ao2-error-invalid-param+
      (let ((k +ao2-users+))
        (dotimes (i +ao2-users+) (when (and (= k +ao2-users+) (= (aref *ao2-user* i) 0)) (setq k i)))
        (if (= k +ao2-users+)
            +ao2-error-out-of-resource+
            (progn (setf (aref *ao2-user* k) *ao2-next-user*)
                   (mem-write 64 out *ao2-next-user* :le)
                   (setq *ao2-next-user* (wrap 64 (+ *ao2-next-user* 1)))
                   0)))))

(defhle "libSceAudioOut2" "sceAudioOut2UserDestroy" (handle)
  (let ((k +ao2-users+) (busy 0))
    (dotimes (i +ao2-users+) (when (and (/= handle 0) (= (aref *ao2-user* i) handle)) (setq k i)))
    (dotimes (i 8704) (when (and (/= (aref *ao2-port* i) 0) (= (aref *ao2-puser* i) handle)) (setq busy 1)))
    (cond ((= k +ao2-users+) +ao2-error-invalid-param+)
          ((= busy 1) +ao2-error-busy+)
          (t (setf (aref *ao2-user* k) 0) 0))))

(defhle "libSceAudioOut2" "sceAudioOut2ContextResetParam" (params)
  (if (= params 0)
      +ao2-error-invalid-pointer+
      (progn (dotimes (i 16) (mem-write 32 (+ params (* 4 i)) 0 :le))
             (mem-write 32 params 8 :le)              ; max_ports
             (mem-write 32 (+ params 12) 1 :le)       ; queue_depth
             (mem-write 32 (+ params 16) 256 :le)     ; num_grains
             0)))

(defhle "libSceAudioOut2" "sceAudioOut2ContextQueryMemory" (params out)
  (cond ((or (= params 0) (= out 0)) +ao2-error-invalid-pointer+)
        ((not (ao2-capacity-ok params)) +ao2-error-invalid-param+)
        (t (let ((depth (mem-read 32 (+ params 12) :le)))
             (mem-write 64 out (+ #x10000 (* (if (= depth 0) 4 depth) #x590)) :le)
             0))))

(defhle "libSceAudioOut2" "sceAudioOut2ContextCreate" (params buffer size out)
  (cond ((or (= params 0) (= out 0)) +ao2-error-invalid-pointer+)
        ((not (ao2-capacity-ok params)) +ao2-error-invalid-param+)
        (t (let ((s +ao2-contexts+))
             (dotimes (i +ao2-contexts+) (when (and (= s +ao2-contexts+) (= (aref *ao2-ctx* i) 0)) (setq s i)))
             (if (= s +ao2-contexts+)
                 +ao2-error-out-of-resource+
                 (let ((depth (mem-read 32 (+ params 12) :le)) (grain (mem-read 32 (+ params 16) :le)))
                   (setf (aref *ao2-ctx* s) *ao2-next-ctx*
                         (aref *ao2-depth* s) (if (= depth 0) 4 depth)
                         (aref *ao2-grain* s) (if (= grain 0) 512 grain)
                         (aref *ao2-queued* s) 0 (aref *ao2-reserved* s) 0 (aref *ao2-last* s) (ao2-ticks)
                         (aref *ao2-chports* s) (mem-read 32 params :le)
                         (aref *ao2-objports* s) (mem-read 32 (+ params 4) :le))
                   (dotimes (k +ao2-slots+) (setf (aref *ao2-port* (+ (* s +ao2-slots+) k)) 0))
                   (mem-write 64 out *ao2-next-ctx* :le)
                   (setq *ao2-next-ctx* (wrap 64 (+ *ao2-next-ctx* 1)))
                   0))))))

(defhle "libSceAudioOut2" "sceAudioOut2ContextDestroy" (ctx)
  (let ((s (ao2-find ctx)))
    (when (< s +ao2-contexts+)
      (dotimes (k +ao2-slots+) (setf (aref *ao2-port* (+ (* s +ao2-slots+) k)) 0))
      (setf (aref *ao2-ctx* s) 0))
    0))

;;; ---- the queue ----------------------------------------------------------------------------------

;; a grain reserved; a full queue (queued + reserved = depth) changes nothing. The ports' attributes
;; are free again for the new grain
(defhle "libSceAudioOut2" "sceAudioOut2ContextAdvance" (ctx)
  (let ((s (ao2-find ctx)))
    (if (= s +ao2-contexts+)
        +ao2-error-invalid-param+
        (progn
          (ao2-drain s)
          (if (>= (+ (aref *ao2-queued* s) (aref *ao2-reserved* s)) (aref *ao2-depth* s))
              +ao2-error-not-ready+
              (progn (setf (aref *ao2-reserved* s) (+ (aref *ao2-reserved* s) 1))
                     (dotimes (k +ao2-slots+) (setf (aref *ao2-plock* (+ (* s +ao2-slots+) k)) 0))
                     0))))))

;; the reserved grains committed with the ports' PCM (to the host); a blocking push (1) into a full
;; queue returns when the oldest grain has played: the thread sleeps that long, and the call made
;; again on its waking (thread.lisp) only spends the sleep
(defhle "libSceAudioOut2" "sceAudioOut2ContextPush" (ctx blocking)
  (let ((s (ao2-find ctx)) (b (wrap 32 blocking)))
    (cond ((= (thread-phase) 1) (thread-sleep 0))
          ((> b 1) +ao2-error-invalid-param+)
          ((= s +ao2-contexts+) +ao2-error-invalid-param+)
          (t (ao2-drain s)
             (when (> (aref *ao2-reserved* s) 0)
               (setf (aref *ao2-queued* s) (min (aref *ao2-depth* s) (+ (aref *ao2-queued* s) (aref *ao2-reserved* s)))
                     (aref *ao2-reserved* s) 0)
               (ao2-commit s))
             (if (and (= b 1) (>= (aref *ao2-queued* s) (aref *ao2-depth* s)))
                 (let* ((due (+ (aref *ao2-last* s) (* (aref *ao2-grain* s) +ao2-tick-per-sample+)))
                        (now (ao2-ticks)))
                   (declare (type u64 due now))
                   (if (> due now) (thread-sleep (floor (+ (- due now) 5) 6)) 0))
                 0)))))

(defhle "libSceAudioOut2" "sceAudioOut2ContextGetQueueLevel" (ctx level avail)
  (let ((s (ao2-find ctx)))
    (cond ((and (= level 0) (= avail 0)) +ao2-error-invalid-param+)
          ((= s +ao2-contexts+) +ao2-error-invalid-param+)
          (t (ao2-drain s)
             (let ((n (+ (aref *ao2-queued* s) (aref *ao2-reserved* s))) (d (aref *ao2-depth* s)))
               (when (/= level 0) (mem-write 32 level n :le))
               (when (/= avail 0) (mem-write 32 avail (- d n) :le))
               (if (< n d) 0 +ao2-error-not-ready+))))))

;;; ---- ports -------------------------------------------------------------------------------------

(defhle "libSceAudioOut2" "sceAudioOut2PortCreate" (ctx params out)
  (let ((s (ao2-find ctx)))
    (if (or (= params 0) (= out 0))
        +ao2-error-invalid-pointer+
        (let* ((type (mem-read 16 params :le)) (fmt (mem-read 32 (+ params 4) :le))
               (freq (mem-read 32 (+ params 8) :le)) (user (mem-read 64 (+ params 16) :le))
               (obj (ao2-object-p type)) (known 0))
          (dotimes (i +ao2-users+) (when (and (/= user 0) (= (aref *ao2-user* i) user)) (setq known 1)))
          (cond ((= s +ao2-contexts+) +ao2-error-invalid-param+)
                ;; an object port: type #x100, 48 kHz, one channel of float or s16
                ((and obj (or (/= type #x100) (/= freq 48000) (/= (ao2-channels fmt) 1) (> (logand fmt #x7F) 1)))
                 +ao2-error-invalid-param+)
                ((= known 0) +ao2-error-invalid-param+)
                (t (let* ((from (if obj (aref *ao2-chports* s) 0))
                          (to (if obj (+ (aref *ao2-chports* s) (aref *ao2-objports* s)) (aref *ao2-chports* s)))
                          (k +ao2-slots+))
                     (loop for j from from below to
                           do (when (and (= k +ao2-slots+) (= (aref *ao2-port* (+ (* s +ao2-slots+) j)) 0)) (setq k j)))
                     (if (= k +ao2-slots+)
                         +ao2-error-port-full+
                         (let ((h (logior (ash *ao2-next-port* 14) (ash s 10) k)) (i (+ (* s +ao2-slots+) k)))
                           (setq *ao2-next-port* (wrap 64 (+ *ao2-next-port* 1)))
                           (setf (aref *ao2-port* i) h (aref *ao2-puser* i) user (aref *ao2-ptype* i) type
                                 (aref *ao2-pfmt* i) fmt (aref *ao2-pcm* i) 0 (aref *ao2-plock* i) 0)
                           (mem-write 64 out h :le)
                           0)))))))))

(defhle "libSceAudioOut2" "sceAudioOut2PortDestroy" (port)
  (let ((i (ao2-port-index port)))
    (when (/= i #xFFFFFFFF) (setf (aref *ao2-port* i) 0 (aref *ao2-pcm* i) 0))
    0))

(defun ao2-gain-ok (value n)
  "N f32 gains at VALUE: each finite and not below 0"
  (declare (type u64 value n))
  (let ((ok t))
    (dotimes (c n)
      (let ((g (mem-read 32 (+ value (* 4 c)) :le)))
        (when (or (= (ldb (byte 8 23) g) #xFF) (and (logbitp 31 g) (/= (logand g #x7FFFFFFF) 0))) (setq ok nil))))
    ok))

(defun ao2-set-attributes (i attrs num)
  "port I's attributes from the NUM records at ATTRS -> 0 or the error; all checked before any is kept"
  (declare (type u64 i attrs num))
  (let ((seen 0) (err 0) (pcm-set 0) (pcm 0) (fmt (aref *ao2-pfmt* i)) (obj (ao2-object-p (aref *ao2-ptype* i))))
    (declare (type u64 seen err pcm-set pcm))
    (dotimes (n num)
      (let* ((a (+ attrs (* 24 n))) (id (mem-read 32 a :le)) (value (mem-read 64 (+ a 8) :le))
             (size (mem-read 64 (+ a 16) :le)))
        (when (and (= err 0)
                   (or (= id +ao2-attr-pcm+) (= id +ao2-attr-gain+) (= id +ao2-attr-position+)
                       (= id +ao2-attr-spread+) (= id +ao2-attr-ambisonics+)))
          (cond ((/= (logand seen (ash 1 id)) 0) (setq err +ao2-error-invalid-param+))
                (t (setq seen (logior seen (ash 1 id)))
                   ;; a locked port keeps its other attributes until the next Advance
                   (unless (and (/= id +ao2-attr-pcm+) (= (aref *ao2-plock* i) 1))
                     (cond ((and (/= id +ao2-attr-pcm+) (/= id +ao2-attr-gain+) (not obj))
                            (setq err +ao2-error-invalid-param+))
                           ((= value 0) (setq err +ao2-error-invalid-param+))
                           ((= id +ao2-attr-pcm+)
                            (if (< size 8)
                                (setq err +ao2-error-invalid-param+)
                                (setq pcm-set 1 pcm (mem-read 64 value :le))))
                           ((= id +ao2-attr-gain+)
                            (when (or (/= size (* 4 (ao2-channels fmt))) (not (ao2-gain-ok value (ao2-channels fmt))))
                              (setq err +ao2-error-invalid-param+))))))))))
    (when (and (= err 0) (= pcm-set 1))
      (setf (aref *ao2-pcm* i) (if (<= (logand fmt #x7F) 1) pcm 0)
            (aref *ao2-plock* i) (if obj 1 0)))
    err))

(defhle "libSceAudioOut2" "sceAudioOut2PortSetAttributes" (port attrs num)
  (let ((i (ao2-port-index port)) (n (wrap 32 num)))
    (cond ((and (/= n 0) (= attrs 0)) +ao2-error-invalid-param+)
          ((= i #xFFFFFFFF) +ao2-error-invalid-port+)
          (t (ao2-set-attributes i attrs n)))))

;; (port *state): AudioOut2PortState (64 bytes: output u16 at 0, channels u8 at 2, volume s16 at 4,
;; reroute counter u16 at 6, flags u32 at 8, reserved): the port's route on a stereo main output, as
;; audio.lisp's sceAudioOutGetPortState: by its type (0 main, 1 BGM, 2 voice: the main output, at
;; most 2 channels; 3 pad speaker: output 4, 1 channel, volume 127; 4 personal: none (headphones
;; only); 5 aux: the main output's 2; 6 vibration: output 4, 2 channels); an object port the main
;; output's channels; volume -1 elsewhere; no 3D audio, flags 0. An unknown port reads as a main
;; port, as [KYTYPS5] libAudio2.cpp AudioOut2PortGetState answers
(defhle "libSceAudioOut2" "sceAudioOut2PortGetState" (port state)
  (if (= state 0)
      +ao2-error-invalid-pointer+
      (let ((i (ao2-port-index port)) (output 1) (chans 2) (vol #xFFFF))
        (when (/= i #xFFFFFFFF)
          (let ((type (aref *ao2-ptype* i)) (ch (ao2-channels (aref *ao2-pfmt* i))))
            (unless (ao2-object-p type)
              (setq chans (min ch 2))
              (case (logand type #xFF)
                (3 (setq output 4 chans 1 vol 127))
                (4 (setq output 0 chans 0))
                (5 (setq chans 2))
                (6 (setq output 4 chans 2))))))
        (dotimes (k 8) (mem-write 64 (+ state (* 8 k)) 0 :le))
        (mem-write 16 state output :le)
        (mem-write 8 (+ state 2) chans)
        (mem-write 16 (+ state 4) vol :le)
        0)))
