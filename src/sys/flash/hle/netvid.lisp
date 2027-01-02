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
  (when (or (/= rtag isa.avm2:+t-obj+)
            (and (= *hle-netconn-class* 0) (= *hle-netstream-class* 0) (= *hle-video-class* 0)))
    (return-from hle-netvid-call 0))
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

;;; ---- Portable HTTP/1.0 GET client over LIB:NET-* -------------------------
;;;
;;; Honours --net (off, loop, lan, host) uniformly across desktop and console
;;; targets with zero OS-specific code inside src/sys/flash/.

(defparameter *http-tls-warned* 0)
(defparameter *http-remote-warned* 0)
(defparameter *http-body-len* 0)
(defparameter *http-hdr-skip* 0)
(declaim (type u8 *http-tls-warned* *http-remote-warned*) (type u32 *http-body-len* *http-hdr-skip*))

(defun hle-http-parse-port (ea len default-port)
  "parse decimal port at EA (LEN bytes), or DEFAULT-PORT if empty -> port or #XFFFFFFFF"
  (declare (type u32 ea len default-port))
  (when (= len 0) (return-from hle-http-parse-port default-port))
  (let ((val 0))
    (declare (type u32 val))
    (dotimes (i len)
      (let ((c (mem-read 8 (+ ea i))))
        (declare (type u8 c))
        (when (or (< c 48) (> c 57)) (return-from hle-http-parse-port #xFFFFFFFF))
        (setq val (+ (* val 10) (- c 48)))
        (when (> val 65535) (return-from hle-http-parse-port #xFFFFFFFF))))
    val))

(defun hle-http-parse-host (ea len port-default)
  "parse localhost[:port], [::1][:port] or IPv4[:port] into lib:net address -> domain (+net-inet+/+net-inet6+) or 0"
  (declare (type u32 ea len port-default))
  (when (= len 0) (return-from hle-http-parse-host 0))
  ;; IPv6 loopback [::1][:port]
  (when (and (>= len 5)
             (= (mem-read 8 ea) 91) (= (mem-read 8 (+ ea 1)) 58)
             (= (mem-read 8 (+ ea 2)) 58) (= (mem-read 8 (+ ea 3)) 49)
             (= (mem-read 8 (+ ea 4)) 93))
    (let ((port (cond ((= len 5) port-default)
                      ((and (> len 6) (= (mem-read 8 (+ ea 5)) 58))
                       (hle-http-parse-port (+ ea 6) (- len 6) port-default))
                      (t #xFFFFFFFF))))
      (declare (type u32 port))
      (when (= port #xFFFFFFFF) (return-from hle-http-parse-host 0))
      (net-addr-v6 0 1 (wrap 16 port) 0 0)
      (return-from hle-http-parse-host +net-inet6+)))
  ;; literal "localhost"[:port]
  (when (and (>= len 9) (bytes= ea "localhost")
             (or (= len 9) (= (mem-read 8 (+ ea 9)) 58)))
    (let ((port (if (= len 9) port-default
                    (hle-http-parse-port (+ ea 10) (- len 10) port-default))))
      (declare (type u32 port))
      (when (= port #xFFFFFFFF) (return-from hle-http-parse-host 0))
      (net-addr-v4 #x7F000001 (wrap 16 port))
      (return-from hle-http-parse-host +net-inet+)))
  ;; dotted IPv4[:port]
  (let ((i 0) (oct 0) (val 0) (digits 0) (ip 0) (port port-default) (in-port 0))
    (declare (type u32 i oct val digits ip port in-port))
    (loop while (< i len) do
      (let ((c (mem-read 8 (+ ea i))))
        (declare (type u8 c))
        (cond
          ((and (>= c 48) (<= c 57))
           (setq val (+ (* val 10) (- c 48)) digits (+ digits 1))
           (when (and (= in-port 0) (> val 255)) (return-from hle-http-parse-host 0))
           (when (and (= in-port 1) (> val 65535)) (return-from hle-http-parse-host 0)))
          ((and (= c 46) (= in-port 0) (> digits 0) (< oct 3))
           (setq ip (logior (ash ip 8) val) oct (+ oct 1) val 0 digits 0))
          ((and (= c 58) (= in-port 0) (= oct 3) (> digits 0))
           (setq ip (logior (ash ip 8) val) in-port 1 val 0 digits 0))
          (t (return-from hle-http-parse-host 0))))
      (setq i (+ i 1)))
    (when (= digits 0) (return-from hle-http-parse-host 0))
    (if (= in-port 0)
        (progn (when (/= oct 3) (return-from hle-http-parse-host 0))
               (setq ip (logior (ash ip 8) val)))
        (setq port val))
    (net-addr-v4 ip (wrap 16 port))
    +net-inet+))

(defun hle-http-find-body (ea len)
  "offset of HTTP body after CRLFCRLF in [EA, EA+LEN), or #XFFFFFFFF"
  (declare (type u32 ea len))
  (let ((i 0))
    (declare (type u32 i))
    (loop while (<= (+ i 4) len) do
      (when (and (= (mem-read 8 (+ ea i)) 13)
                 (= (mem-read 8 (+ ea (+ i 1))) 10)
                 (= (mem-read 8 (+ ea (+ i 2))) 13)
                 (= (mem-read 8 (+ ea (+ i 3))) 10))
        (return-from hle-http-find-body (+ i 4)))
      (setq i (+ i 1))))
  #xFFFFFFFF)

(defun hle-http-get (url-ea url-len dst dst-cap)
  "HTTP/1.0 GET URL into DST (DST-CAP bytes) via LIB:NET-*.
   Sets *HTTP-HDR-SKIP* and *HTTP-BODY-LEN* and returns total bytes read, or 0 on error/refusal."
  (declare (type u32 url-ea url-len dst dst-cap))
  (setq *http-body-len* 0 *http-hdr-skip* 0)
  (when (and (>= url-len 8)
             (= (mem-read 8 url-ea) 104) (= (mem-read 8 (+ url-ea 1)) 116)
             (= (mem-read 8 (+ url-ea 2)) 116) (= (mem-read 8 (+ url-ea 3)) 112)
             (= (mem-read 8 (+ url-ea 4)) 115) (= (mem-read 8 (+ url-ea 5)) 58))
    (when (= *http-tls-warned* 0)
      (setq *http-tls-warned* 1)
      (host-write-string "flash: https:// refused (no TLS layer in lib:net yet)")
      (host-newline))
    (return-from hle-http-get 0))
  (when (or (< url-len 8)
            (/= (mem-read 8 url-ea) 104) (/= (mem-read 8 (+ url-ea 1)) 116)
            (/= (mem-read 8 (+ url-ea 2)) 116) (/= (mem-read 8 (+ url-ea 3)) 112)
            (/= (mem-read 8 (+ url-ea 4)) 58) (/= (mem-read 8 (+ url-ea 5)) 47)
            (/= (mem-read 8 (+ url-ea 6)) 47))
    (return-from hle-http-get 0))
  (let ((hs 7) (he 7))
    (declare (type u32 hs he))
    (loop while (and (< he url-len) (/= (mem-read 8 (+ url-ea he)) 47))
          do (setq he (+ he 1)))
    (let ((dom (hle-http-parse-host (+ url-ea hs) (- he hs) 80)))
      (declare (type u32 dom))
      (when (= dom 0) (return-from hle-http-get 0))
      (unless (net-addr-loopback-p)
        (when (= *http-remote-warned* 0)
          (setq *http-remote-warned* 1)
          (host-write-string "flash: non-loopback HTTP refused (localhost only)")
          (host-newline))
        (return-from hle-http-get 0))
      (let ((id (net-open dom +net-stream+ 0)))
        (declare (type u32 id))
      (when (= id +net-fail+) (return-from hle-http-get 0))
      (when (= (net-connect id) +net-fail+)
        (net-close id)
        (return-from hle-http-get 0))
      ;; build "GET <path> HTTP/1.0\r\nHost: <host>\r\nConnection: close\r\n\r\n" in DST
      (let ((p 0)
            (hlen (- he hs))
            (plen (if (< he url-len) (- url-len he) 0)))
        (declare (type u32 p hlen plen))
        (when (> (+ 42 hlen plen) dst-cap)
          (net-close id)
          (return-from hle-http-get 0))
        (macrolet ((put-bytes (&rest bs)
                     `(progn ,@(loop for b in bs
                                     collect `(progn (mem-write 8 (+ dst p) ,b)
                                                     (setq p (+ p 1)))))))
          (put-bytes 71 69 84 32)
          (if (= plen 0)
              (put-bytes 47)
              (dotimes (j plen)
                (mem-write 8 (+ dst p) (mem-read 8 (+ url-ea he j)))
                (setq p (+ p 1))))
          (put-bytes 32 72 84 84 80 47 49 46 48 13 10 72 111 115 116 58 32)
          (dotimes (j hlen)
            (mem-write 8 (+ dst p) (mem-read 8 (+ url-ea hs j)))
            (setq p (+ p 1)))
          (put-bytes 13 10 67 111 110 110 101 99 116 105 111 110 58 32 99 108 111 115 101 13 10 13 10))
        (when (= (net-send id dst p 0 0) +net-fail+)
          (net-close id)
          (return-from hle-http-get 0)))
      ;; receive response until EOF or buffer full
      (let ((got 0))
        (declare (type u32 got))
        (loop while (< got dst-cap) do
          (let ((n (net-recv id (+ dst got) (- dst-cap got) 0)))
            (declare (type u32 n))
            (when (or (= n 0) (= n +net-fail+)) (return))
            (setq got (+ got n))))
        (net-close id)
        (let ((boff (hle-http-find-body dst got)))
          (declare (type u32 boff))
          (when (/= boff #xFFFFFFFF)
            (setq *http-hdr-skip* boff
                  *http-body-len* (- got boff))))
        got)))))
