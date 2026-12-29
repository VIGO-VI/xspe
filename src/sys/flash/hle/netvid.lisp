;;;; netvid.lisp - AVM2 NetConnection, NetStream and Video HLE over LIB FLV demuxer.
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :sys.flash)

(defconstant +ns-max+ 4)
(defconstant +ns-ix-room+ 65536)

(defparameter *ns-obj* (make-array +ns-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *ns-vid-obj* (make-array +ns-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *ns-ea* (make-array +ns-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *ns-len* (make-array +ns-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *ns-ix* (make-array +ns-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *ns-cur* (make-array +ns-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *ns-ts* (make-array +ns-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *ns-dur* (make-array +ns-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *ns-w* (make-array +ns-max+ :element-type '(unsigned-byte 16) :initial-element 0))
(defparameter *ns-h* (make-array +ns-max+ :element-type '(unsigned-byte 16) :initial-element 0))
(defparameter *ns-acodec* (make-array +ns-max+ :element-type '(unsigned-byte 32) :initial-element #xFFFFFFFF))
(defparameter *ns-vcodec* (make-array +ns-max+ :element-type '(unsigned-byte 32) :initial-element #xFFFFFFFF))
(defparameter *ns-on* (make-array +ns-max+ :element-type '(unsigned-byte 8) :initial-element 0))
(defparameter *ns-paused* (make-array +ns-max+ :element-type '(unsigned-byte 8) :initial-element 0))
(defparameter *ns-conn* (make-array +ns-max+ :element-type '(unsigned-byte 8) :initial-element 0))
(defparameter *ns-remote-warned* 0)
(declaim (type u8 *ns-remote-warned*))

(defun hle-ns-find (o)
  "slot index of NetStream object O, or #XFFFFFFFF"
  (declare (type u32 o))
  (dotimes (i +ns-max+)
    (when (= (aref *ns-obj* i) o) (return-from hle-ns-find i)))
  #xFFFFFFFF)

(defun hle-ns-alloc (o)
  "existing or new slot index for NetStream object O, or #XFFFFFFFF"
  (declare (type u32 o))
  (let ((hit (hle-ns-find o)))
    (declare (type u32 hit))
    (when (/= hit #xFFFFFFFF) (return-from hle-ns-alloc hit)))
  (dotimes (i +ns-max+)
    (when (= (aref *ns-obj* i) 0)
      (setf (aref *ns-obj* i) o
            (aref *ns-on* i) 0
            (aref *ns-paused* i) 0
            (aref *ns-ea* i) 0
            (aref *ns-len* i) 0
            (aref *ns-ix* i) 0
            (aref *ns-cur* i) 0
            (aref *ns-ts* i) 0
            (aref *ns-dur* i) 0
            (aref *ns-w* i) 0
            (aref *ns-h* i) 0
            (aref *ns-acodec* i) #xFFFFFFFF
            (aref *ns-vcodec* i) #xFFFFFFFF
            (aref *ns-vid-obj* i) 0)
      (return-from hle-ns-alloc i)))
  #xFFFFFFFF)

(defun hle-ns-close (i)
  "stop and clear NetStream slot I"
  (declare (type u32 i))
  (when (< i +ns-max+)
    (setf (aref *ns-on* i) 0
          (aref *ns-paused* i) 0
          (aref *ns-ea* i) 0
          (aref *ns-len* i) 0
          (aref *ns-ix* i) 0
          (aref *ns-cur* i) 0
          (aref *ns-ts* i) 0
          (aref *ns-dur* i) 0
          (aref *ns-obj* i) 0
          (aref *ns-vid-obj* i) 0))
  nil)

(defun hle-ns-find-video (vo)
  "NetStream slot attached to Video object VO, or #XFFFFFFFF"
  (declare (type u32 vo))
  (dotimes (i +ns-max+)
    (when (= (aref *ns-vid-obj* i) vo) (return-from hle-ns-find-video i)))
  #xFFFFFFFF)

(defun hle-ns-play (cpu o url-val)
  "open and index a local FLV file for NetStream O -> 1 on success, 0 on refusal/failure"
  (declare (type isa.avm2:avm2 cpu) (type u32 o url-val))
  (let ((slot (hle-ns-alloc o)))
    (declare (type u32 slot))
    (when (= slot #xFFFFFFFF) (return-from hle-ns-play 0))
    (let ((buf (hle-url-read cpu url-val)))
      (declare (type u32 buf))
      (when (= buf 0) (return-from hle-ns-play 0))
      (let* ((flen *hle-url-read-len*)
             (ix (isa.avm2:avm2-alloc-bytes cpu +ns-ix-room+)))
        (declare (type u32 flen ix))
        (when (= ix 0) (return-from hle-ns-play 0))
        (let ((rc (flv-index buf flen ix +ns-ix-room+)))
          (declare (type s32 rc))
          (when (/= rc fmt-ok) (return-from hle-ns-play 0))
          (let ((dur (mem-read 32 (+ ix flv-ix-duration)))
                (ac (mem-read 32 (+ ix flv-ix-acodec)))
                (vc (mem-read 32 (+ ix flv-ix-vcodec))))
            (declare (type u32 dur ac vc))
            (setf (aref *ns-ea* slot) buf
                  (aref *ns-len* slot) flen
                  (aref *ns-ix* slot) ix
                  (aref *ns-cur* slot) 0
                  (aref *ns-ts* slot) 0
                  (aref *ns-dur* slot) dur
                  (aref *ns-acodec* slot) ac
                  (aref *ns-vcodec* slot) vc
                  (aref *ns-on* slot) 1
                  (aref *ns-paused* slot) 0)
            (when (and (/= vc #xFFFFFFFF) (/= vc +vid-codec-avc+)
                       (< vc 32) (= (logand *vid-named* (ash 1 vc)) 0))
              (setq *vid-named* (logior *vid-named* (ash 1 vc)))
              (host-write-string "flash: FLV video codec ") (host-write-udec vc)
              (host-write-string " (") (video-name-codec vc)
              (host-write-string ") has no decoder")
              (host-newline))
            1))))))

(defun hle-ns-seek (slot ms)
  "seek NetStream SLOT to the first tag at or after MS milliseconds"
  (declare (type u32 slot ms))
  (let* ((ix (aref *ns-ix* slot))
         (nt (if (= ix 0) 0 (mem-read 32 (+ ix flv-ix-ntags))))
         (i 0))
    (declare (type u32 ix nt i))
    (loop while (< i nt) do
      (let ((rec (flv-tag-at ix i)))
        (declare (type u32 rec))
        (when (and (/= rec 0) (>= (mem-read 32 (+ rec flv-r-ts)) ms))
          (setf (aref *ns-cur* slot) i
                (aref *ns-ts* slot) (mem-read 32 (+ rec flv-r-ts)))
          (return-from hle-ns-seek nil)))
      (setq i (+ i 1)))
    (setf (aref *ns-cur* slot) nt
          (aref *ns-ts* slot) (aref *ns-dur* slot)))
  nil)

(defun hle-netvid-call (cpu rtag rval name-ea name-len nargs retp)
  "handle AVM2 NetConnection, NetStream and Video method calls -> 1 if handled, 0 otherwise"
  (declare (type isa.avm2:avm2 cpu) (type u8 rtag) (type u64 rval)
           (type u32 name-ea name-len nargs retp))
  (when (/= rtag isa.avm2:+t-obj+) (return-from hle-netvid-call 0))
  (let* ((o (wrap 32 rval))
         (cls (hle-avm2-obj-cls o))
         (sp (isa.avm2:avm2-sp cpu))
         (base (wrap 16 (- sp nargs 1))))
    (declare (type u32 o cls) (type u16 sp base))
    ;; NetConnection
    (when (and (/= *hle-netconn-class* 0) (= cls *hle-netconn-class*))
      (cond
        ((and (>= nargs 1) (= name-len 7) (bytes= name-ea "connect"))
         (let* ((a1 (wrap 16 (+ base 1)))
                (at (aref (isa.avm2:avm2-tags cpu) a1)))
           (declare (type u16 a1) (type u8 at))
           (if (or (= at isa.avm2:+t-null+) (= at isa.avm2:+t-undef+))
               (setf (aref *ns-conn* 0) 1)
               (when (= *ns-remote-warned* 0)
                 (setq *ns-remote-warned* 1)
                 (host-write-string "flash: remote NetConnection.connect refused")
                 (host-newline))))
         (setf (isa.avm2:avm2-sp cpu) base)
         (when (/= retp 0) (avm2-push-rt cpu isa.avm2:+t-undef+ 0))
         (return-from hle-netvid-call 1))
        ((and (= nargs 0) (= name-len 5) (bytes= name-ea "close"))
         (setf (aref *ns-conn* 0) 0)
         (setf (isa.avm2:avm2-sp cpu) base)
         (when (/= retp 0) (avm2-push-rt cpu isa.avm2:+t-undef+ 0))
         (return-from hle-netvid-call 1))))
    ;; NetStream
    (when (and (/= *hle-netstream-class* 0) (= cls *hle-netstream-class*))
      (cond
        ((and (>= nargs 1) (= name-len 4) (bytes= name-ea "play"))
         (let* ((a1 (wrap 16 (+ base 1)))
                (at (aref (isa.avm2:avm2-tags cpu) a1))
                (av (aref (isa.avm2:avm2-vals cpu) a1)))
           (declare (type u16 a1) (type u8 at) (type u64 av))
           (when (= at isa.avm2:+t-str+)
             (hle-ns-play cpu o (wrap 32 av))))
         (setf (isa.avm2:avm2-sp cpu) base)
         (when (/= retp 0) (avm2-push-rt cpu isa.avm2:+t-undef+ 0))
         (return-from hle-netvid-call 1))
        ((and (= nargs 0) (= name-len 5) (bytes= name-ea "pause"))
         (let ((s (hle-ns-find o)))
           (declare (type u32 s))
           (when (/= s #xFFFFFFFF) (setf (aref *ns-paused* s) 1)))
         (setf (isa.avm2:avm2-sp cpu) base)
         (when (/= retp 0) (avm2-push-rt cpu isa.avm2:+t-undef+ 0))
         (return-from hle-netvid-call 1))
        ((and (= nargs 0) (= name-len 6) (bytes= name-ea "resume"))
         (let ((s (hle-ns-find o)))
           (declare (type u32 s))
           (when (/= s #xFFFFFFFF) (setf (aref *ns-paused* s) 0)))
         (setf (isa.avm2:avm2-sp cpu) base)
         (when (/= retp 0) (avm2-push-rt cpu isa.avm2:+t-undef+ 0))
         (return-from hle-netvid-call 1))
        ((and (= nargs 0) (= name-len 11) (bytes= name-ea "togglePause"))
         (let ((s (hle-ns-find o)))
           (declare (type u32 s))
           (when (/= s #xFFFFFFFF)
             (setf (aref *ns-paused* s) (logxor (aref *ns-paused* s) 1))))
         (setf (isa.avm2:avm2-sp cpu) base)
         (when (/= retp 0) (avm2-push-rt cpu isa.avm2:+t-undef+ 0))
         (return-from hle-netvid-call 1))
        ((and (>= nargs 1) (= name-len 4) (bytes= name-ea "seek"))
         (let ((s (hle-ns-find o)))
           (declare (type u32 s))
           (when (/= s #xFFFFFFFF)
             (let* ((a1 (wrap 16 (+ base 1)))
                    (sec (isa.avm2:avm2-to-f64 (aref (isa.avm2:avm2-tags cpu) a1)
                                              (aref (isa.avm2:avm2-vals cpu) a1)))
                    (msf (fmul :f64 :rne sec (fconst :f64 1000.0d0))))
               (declare (type u16 a1) (type u64 sec msf))
               (unless (or (fnan-p :f64 msf) (finf-p :f64 msf))
                 (let ((ms (fcvt-to-int :f64 :rtz (fmax :f64 (fconst :f64 0.0d0) msf) 0 2147483647)))
                   (declare (type s32 ms))
                   (hle-ns-seek s (wrap 32 ms)))))))
         (setf (isa.avm2:avm2-sp cpu) base)
         (when (/= retp 0) (avm2-push-rt cpu isa.avm2:+t-undef+ 0))
         (return-from hle-netvid-call 1))
        ((and (= nargs 0) (= name-len 5) (bytes= name-ea "close"))
         (let ((s (hle-ns-find o)))
           (declare (type u32 s))
           (when (/= s #xFFFFFFFF) (hle-ns-close s)))
         (setf (isa.avm2:avm2-sp cpu) base)
         (when (/= retp 0) (avm2-push-rt cpu isa.avm2:+t-undef+ 0))
         (return-from hle-netvid-call 1))))
    ;; Video
    (when (and (/= *hle-video-class* 0) (= cls *hle-video-class*))
      (cond
        ((and (>= nargs 1) (= name-len 15) (bytes= name-ea "attachNetStream"))
         (let* ((a1 (wrap 16 (+ base 1)))
                (at (aref (isa.avm2:avm2-tags cpu) a1))
                (av (aref (isa.avm2:avm2-vals cpu) a1)))
           (declare (type u16 a1) (type u8 at) (type u64 av))
           (when (= at isa.avm2:+t-obj+)
             (let ((s (hle-ns-alloc (wrap 32 av))))
               (declare (type u32 s))
               (when (/= s #xFFFFFFFF) (setf (aref *ns-vid-obj* s) o)))))
         (setf (isa.avm2:avm2-sp cpu) base)
         (when (/= retp 0) (avm2-push-rt cpu isa.avm2:+t-undef+ 0))
         (return-from hle-netvid-call 1))
        ((and (= nargs 0) (= name-len 5) (bytes= name-ea "clear"))
         (let ((s (hle-ns-find-video o)))
           (declare (type u32 s))
           (when (/= s #xFFFFFFFF) (setf (aref *ns-vid-obj* s) 0)))
         (setf (isa.avm2:avm2-sp cpu) base)
         (when (/= retp 0) (avm2-push-rt cpu isa.avm2:+t-undef+ 0))
         (return-from hle-netvid-call 1)))))
  0)

(defun hle-netvid-get (cpu rtag rval name-ea name-len)
  "handle AVM2 NetConnection, NetStream and Video property reads -> 1 if handled, 0 otherwise"
  (declare (type isa.avm2:avm2 cpu) (type u8 rtag) (type u64 rval)
           (type u32 name-ea name-len))
  (when (/= rtag isa.avm2:+t-obj+) (return-from hle-netvid-get 0))
  (let* ((o (wrap 32 rval))
         (cls (hle-avm2-obj-cls o)))
    (declare (type u32 o cls))
    (when (and (/= *hle-netconn-class* 0) (= cls *hle-netconn-class*)
               (= name-len 9) (bytes= name-ea "connected"))
      (hle-avm2-get-ret cpu isa.avm2:+t-bool+ (wrap 64 (aref *ns-conn* 0)))
      (return-from hle-netvid-get 1))
    (when (and (/= *hle-netstream-class* 0) (= cls *hle-netstream-class*))
      (let ((s (hle-ns-find o)))
        (declare (type u32 s))
        (cond
          ((and (= name-len 4) (bytes= name-ea "time"))
           (let ((ms (if (= s #xFFFFFFFF) 0 (aref *ns-ts* s))))
             (declare (type u32 ms))
             (hle-avm2-get-ret cpu isa.avm2:+t-num+
                               (fdiv :f64 :rne (int-to-f :f64 :rne ms) (fconst :f64 1000.0d0))))
           (return-from hle-netvid-get 1))
          ((or (and (= name-len 11) (bytes= name-ea "bytesLoaded"))
               (and (= name-len 10) (bytes= name-ea "bytesTotal")))
           (hle-avm2-get-ret cpu isa.avm2:+t-uint+
                             (if (= s #xFFFFFFFF) 0 (wrap 64 (aref *ns-len* s))))
           (return-from hle-netvid-get 1)))))
    (when (and (/= *hle-video-class* 0) (= cls *hle-video-class*))
      (let ((s (hle-ns-find-video o)))
        (declare (type u32 s))
        (cond
          ((and (= name-len 10) (bytes= name-ea "videoWidth"))
           (hle-avm2-get-ret cpu isa.avm2:+t-int+
                             (if (= s #xFFFFFFFF) 0 (wrap 64 (aref *ns-w* s))))
           (return-from hle-netvid-get 1))
          ((and (= name-len 11) (bytes= name-ea "videoHeight"))
           (hle-avm2-get-ret cpu isa.avm2:+t-int+
                             (if (= s #xFFFFFFFF) 0 (wrap 64 (aref *ns-h* s))))
           (return-from hle-netvid-get 1))))))
  0)
