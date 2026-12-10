;;;; scenet.lisp - libSceNet's sockets, resolver, pools and epoll; libSceNetCtl's state, offline.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; libSceNet's sockets are libkernel's (net.lisp): the same descriptors
;;;; and calls, the numbers FreeBSD's. Its errors are its own: an errno e
;;;; is answered as #x80410100 + e (SCE_NET_ERROR_EPERM #x80410101 and so
;;;; on) and kept in the thread's net errno, whose address
;;;; sceNetErrnoLoc gives (thread.lisp's +thr-net-errno+). The resolver's
;;;; errors are the same base and its own numbers (ENOSPACE #xDE, ENOHOST
;;;; #xE6). [ANYPS5] core/libs/prx/libSceNet/Export.cpp and [KYTYPS5]
;;;; src/libs/network.cpp give the codes, the arguments and the checks.
;;;;
;;;; There is no DNS here: a host name does not resolve (RESOLVER_ENOHOST);
;;;; a numeric IPv4 address is its own answer. The state has no IPv6:
;;;; an AF_INET6 socket is EAFNOSUPPORT (inet_pton reads IPv6 text all the
;;;; same). A resolver's work is done when it starts, so an asynchronous
;;;; start (flag 1) is complete at once: its answer is ResolverGetError's,
;;;; and an epoll that holds the resolver reports it ready to read once.
;;;; Pools hold nothing: the sockets' memory is the state's.
;;;;
;;;; libSceNetCtl answers as a console whose cable is out: the device is
;;;; wired, its link down; what needs an address is NOT_CONNECTED.

(in-package :sys.orbis)

(defconstant +snet-error-base+ #x80410100)
(defconstant +snet-ebadf+ 9)
(defconstant +snet-enomem+ 12)
(defconstant +snet-efault+ 14)
(defconstant +snet-eexist+ 17)
(defconstant +snet-einval+ 22)
(defconstant +snet-enfile+ 23)
(defconstant +snet-enoent+ 2)
(defconstant +snet-eafnosupport+ 47)
(defconstant +snet-resolver-enospace+ #xDE)
(defconstant +snet-resolver-enohost+ #xE6)

(defun snet-fail (e)
  "libSceNet's error of errno E: it kept as the thread's net errno"
  (declare (type u64 e))
  (mem-write 32 (net-errno-ea) e :le)
  (+ +snet-error-base+ e))

(defun snet-ret (r)
  "a kernel call's result R as libSceNet's: a SCE_KERNEL_ERROR_ becomes the same errno's net error"
  (declare (type u64 r))
  (if (and (>= r #x80020000) (< r #x80030000)) (snet-fail (- r #x80020000)) r))

(defhle "libSceNet" "sceNetErrnoLoc" () (net-errno-ea))

;; sceNetHtons (its name not in the NID lists: the 16-bit byte swap it is, [KYTYPS5] src/libs/libNet.cpp)
(defhle "libSceNet" "#iWQWrwiSt8A" (x) (bswap 16 (wrap 16 x)))

;;; ---- sockets ------------------------------------------------------------------------------------
;;; (name family type protocol): TYPE SOCK_DGRAM_P2P 6 and SOCK_STREAM_P2P 10 are UDP and TCP sockets here

(defhle "libSceNet" "sceNetSocket" (name family type protocol)
  (if (= family 28)
      (snet-fail +snet-eafnosupport+)
      (snet-ret (sock-open family (case type (6 2) (10 1) (t type)) protocol))))
(defhle "libSceNet" "sceNetSocketClose" (fd)
  (if (= (sock-of fd) +net-sockets+) (snet-ret (sock-bad fd)) (snet-ret (fd-close fd))))
(defhle "libSceNet" "sceNetBind" (fd at len) (snet-ret (sock-bind fd at len)))
(defhle "libSceNet" "sceNetListen" (fd backlog) (snet-ret (sock-listen fd backlog)))
(defhle "libSceNet" "sceNetAccept" (fd at len-at) (snet-ret (sock-accept fd at len-at)))
(defhle "libSceNet" "sceNetConnect" (fd at len) (snet-ret (sock-connect fd at len)))
(defhle "libSceNet" "sceNetGetsockname" (fd at len-at) (snet-ret (sock-name fd at len-at)))
(defhle "libSceNet" "sceNetSend" (fd data size flags) (snet-ret (sock-send fd data size flags)))
(defhle "libSceNet" "sceNetSendto" (fd data size flags at len)
  (snet-ret (sock-sendto fd data size flags at len)))
(defhle "libSceNet" "sceNetRecv" (fd data size flags) (snet-ret (sock-recv fd data size flags)))
(defhle "libSceNet" "sceNetRecvfrom" (fd data size flags at len-at)
  (snet-ret (sock-recvfrom fd data size flags at len-at)))
(defhle "libSceNet" "sceNetSetsockopt" (fd level name val len) (snet-ret (sock-setopt fd level name val len)))
(defhle "libSceNet" "sceNetGetsockopt" (fd level name val lenp) (snet-ret (sock-getopt fd level name val lenp)))

;; (af src dst): inet_pton's (net.lisp) with libSceNet's error
(defhle "libSceNet" "sceNetInetPton" (af src dst)
  (case (wrap 32 af)
    (2 (inet4-parse src dst))
    (28 (inet6-parse src dst))
    (t (snet-fail +snet-eafnosupport+))))

;;; ---- memory pools -----------------------------------------------------------------------------
;;; (name size flags) -> an id from 1; a size not above 0 EINVAL; 32 at most (ENFILE)

(defconstant +snet-pools+ 32)
(declaim (type (simple-array u64 (32)) *snet-pool-size*))
(defparameter *snet-pool-size* (make-array 32 :element-type 'u64 :initial-element 0))

(defhle "libSceNet" "sceNetPoolCreate" (name size flags)
  (let ((free +snet-pools+))
    (declare (type u64 free))
    (dotimes (i +snet-pools+) (when (and (= free +snet-pools+) (= (aref *snet-pool-size* i) 0)) (setq free i)))
    (cond ((or (= (wrap 32 size) 0) (logbitp 31 size)) (snet-fail +snet-einval+))
          ((= free +snet-pools+) (snet-fail +snet-enfile+))
          (t (setf (aref *snet-pool-size* free) (wrap 32 size)) (+ free 1)))))
(defhle "libSceNet" "sceNetPoolDestroy" (id)
  (if (or (< id 1) (> id +snet-pools+) (= (aref *snet-pool-size* (- id 1)) 0))
      (snet-fail +snet-ebadf+)
      (progn (setf (aref *snet-pool-size* (- id 1)) 0) 0)))

;;; ---- the resolver -----------------------------------------------------------------------------
;;; A resolver's id is +snet-resolver-id+ + its slot (above every descriptor: an epoll tells them apart).
;;; (name memid flags): NAME NULL or FLAGS not 0 EINVAL; 16 at most (RESOLVER_ENOSPACE).
;;; (rid hostname *addr timeout retry flags): TIMEOUT in microseconds, 0 or at least 1 s; RETRY not
;;; negative; FLAGS only #x1 (asynchronous) and #x10000; else EINVAL.

(defconstant +snet-resolvers+ 16)
(defconstant +snet-resolver-id+ 1024)
(declaim (type (simple-array u64 (16)) *snet-res-used* *snet-res-error* *snet-res-ready*))
(defparameter *snet-res-used* (make-array 16 :element-type 'u64 :initial-element 0))
(defparameter *snet-res-error* (make-array 16 :element-type 'u64 :initial-element 0))
(defparameter *snet-res-ready* (make-array 16 :element-type 'u64 :initial-element 0))   ; an epoll may report it

(defun snet-resolver (rid)
  "resolver RID's slot, or +snet-resolvers+ when there is none"
  (declare (type u64 rid))
  (if (and (>= rid +snet-resolver-id+) (< rid (+ +snet-resolver-id+ +snet-resolvers+))
           (= (aref *snet-res-used* (- rid +snet-resolver-id+)) 1))
      (- rid +snet-resolver-id+)
      +snet-resolvers+))

(defhle "libSceNet" "sceNetResolverCreate" (name memid flags)
  (let ((free +snet-resolvers+))
    (declare (type u64 free))
    (dotimes (i +snet-resolvers+) (when (and (= free +snet-resolvers+) (= (aref *snet-res-used* i) 0)) (setq free i)))
    (cond ((or (= name 0) (/= (wrap 32 flags) 0)) (snet-fail +snet-einval+))
          ((= free +snet-resolvers+) (snet-fail +snet-resolver-enospace+))
          (t (setf (aref *snet-res-used* free) 1 (aref *snet-res-error* free) 0 (aref *snet-res-ready* free) 0)
             (+ +snet-resolver-id+ free)))))
(defhle "libSceNet" "sceNetResolverDestroy" (rid)
  (let ((r (snet-resolver rid)))
    (if (= r +snet-resolvers+)
        (snet-fail +snet-ebadf+)
        (progn (setf (aref *snet-res-used* r) 0) 0))))
(defhle "libSceNet" "sceNetResolverGetError" (rid status)
  (let ((r (snet-resolver rid)))
    (cond ((= status 0) (snet-fail +snet-einval+))
          ((= r +snet-resolvers+) (snet-fail +snet-ebadf+))
          (t (mem-write 32 status (aref *snet-res-error* r) :le) 0))))
(defhle "libSceNet" "sceNetResolverStartNtoa" (rid hostname addr timeout retry flags)
  (let ((r (snet-resolver rid)) (to (wrap 32 timeout)))
    (declare (type u64 r to))
    (cond ((or (logbitp 31 to) (and (/= to 0) (< to 1000000)) (logbitp 31 retry)
               (/= (logand (wrap 32 flags) #xFFFEFFFE) 0) (= hostname 0) (= addr 0))
           (snet-fail +snet-einval+))
          ((= r +snet-resolvers+) (snet-fail +snet-ebadf+))
          (t (let* ((top *stage-top*) (buf (stage-alloc 4))
                    (e (if (= (inet4-parse hostname buf) 1)
                           (progn (mem-write 32 addr (mem-read 32 buf) :be) 0)
                           (+ +snet-error-base+ +snet-resolver-enohost+))))
               (declare (type u64 e))
               (setq *stage-top* top)
               (if (= e 0)
                   (say 1 "net: resolve " (text (wrap 32 hostname) (cstr-len (wrap 32 hostname) 255)) ": an address")
                   (say 1 "net: resolve " (text (wrap 32 hostname) (cstr-len (wrap 32 hostname) 255))
                        ": no host, there is no DNS"))
               (setf (aref *snet-res-error* r) e (aref *snet-res-ready* r) 1)
               (cond ((logbitp 0 flags) 0)
                     ((= e 0) 0)
                     (t (snet-fail +snet-resolver-enohost+))))))))

;;; ---- epoll -------------------------------------------------------------------------------------
;;; struct SceNetEpollEvent {events u32, reserved u32, ident u64, data u64}: 24 bytes. Events IN 1, OUT
;;; 2, ERR 8, HUP #x10. (name flags) -> an id from 1: NAME NULL or FLAGS not 0 EINVAL, 16 at most ENFILE.
;;; (eid op id *event): op ADD 1, MOD 2, DEL 3; ID a socket or a resolver; ADD of one held EEXIST, MOD
;;; or DEL of one not held ENOENT; 32 held at most (ENOMEM). (eid *events maxevents timeout): TIMEOUT
;;; microseconds, -1 for ever, 0 a look; ERR and HUP are reported whether asked for or not, as epoll's are.

(defconstant +snet-epolls+ 16)
(defconstant +snet-epoll-held+ 32)
(declaim (type (simple-array u64 (16)) *snet-ep-used*)
         (type (simple-array u64 (512)) *snet-ep-id* *snet-ep-events* *snet-ep-data*))
(defparameter *snet-ep-used* (make-array 16 :element-type 'u64 :initial-element 0))
(defparameter *snet-ep-id* (make-array 512 :element-type 'u64 :initial-element 0))     ; id + 1, 0 free
(defparameter *snet-ep-events* (make-array 512 :element-type 'u64 :initial-element 0))
(defparameter *snet-ep-data* (make-array 512 :element-type 'u64 :initial-element 0))

(defun snet-epoll (eid)
  "epoll EID's slot, or +snet-epolls+"
  (declare (type u64 eid))
  (if (and (>= eid 1) (<= eid +snet-epolls+) (= (aref *snet-ep-used* (- eid 1)) 1)) (- eid 1) +snet-epolls+))

(defun snet-ep-find (e v)
  "the first entry of epoll slot E whose id field (the id + 1, 0 when free) is V, or +snet-epoll-held+"
  (declare (type u64 e v))
  (let ((r +snet-epoll-held+))
    (declare (type u64 r))
    (dotimes (i +snet-epoll-held+ r)
      (when (and (= r +snet-epoll-held+) (= (aref *snet-ep-id* (+ (* e +snet-epoll-held+) i)) v))
        (setq r i)))))

(defhle "libSceNet" "sceNetEpollCreate" (name flags)
  (let ((free +snet-epolls+))
    (declare (type u64 free))
    (dotimes (i +snet-epolls+) (when (and (= free +snet-epolls+) (= (aref *snet-ep-used* i) 0)) (setq free i)))
    (cond ((or (= name 0) (/= (wrap 32 flags) 0)) (snet-fail +snet-einval+))
          ((= free +snet-epolls+) (snet-fail +snet-enfile+))
          (t (setf (aref *snet-ep-used* free) 1)
             (dotimes (i +snet-epoll-held+) (setf (aref *snet-ep-id* (+ (* free +snet-epoll-held+) i)) 0))
             (+ free 1)))))
(defhle "libSceNet" "sceNetEpollDestroy" (eid)
  (let ((e (snet-epoll eid)))
    (if (= e +snet-epolls+) (snet-fail +snet-ebadf+) (progn (setf (aref *snet-ep-used* e) 0) 0))))

(defhle "libSceNet" "sceNetEpollControl" (eid op id event)
  (let* ((e (snet-epoll eid)) (o (wrap 32 op)) (i (wrap 32 id)) (at (if (= e +snet-epolls+) 0 (snet-ep-find e (+ i 1)))))
    (declare (type u64 e o i at))
    (cond ((or (< o 1) (> o 3)) (snet-fail +snet-einval+))
          ((and (/= o 3) (or (= event 0) (= (mem-read 32 event :le) 0))) (snet-fail +snet-einval+))
          ((= e +snet-epolls+) (snet-fail +snet-ebadf+))
          ((and (= (sock-of i) +net-sockets+) (= (snet-resolver i) +snet-resolvers+)) (snet-fail +snet-ebadf+))
          ((= o 3)
           (if (= at +snet-epoll-held+)
               (snet-fail +snet-enoent+)
               (progn (setf (aref *snet-ep-id* (+ (* e +snet-epoll-held+) at)) 0) 0)))
          ((and (= o 1) (< at +snet-epoll-held+)) (snet-fail +snet-eexist+))
          ((and (= o 2) (= at +snet-epoll-held+)) (snet-fail +snet-enoent+))
          (t (let ((k (if (= o 2) at (snet-ep-find e 0))))                        ; ADD: a free entry
               (declare (type u64 k))
               (if (= k +snet-epoll-held+)
                   (snet-fail +snet-enomem+)
                   (let ((x (+ (* e +snet-epoll-held+) k)))
                     (setf (aref *snet-ep-id* x) (+ i 1)
                           (aref *snet-ep-events* x) (mem-read 32 event :le)
                           (aref *snet-ep-data* x) (mem-read 64 (+ event 16) :le))
                     0)))))))

(defun snet-ep-ready (x)
  "the events entry X has now"
  (declare (type u64 x))
  (let* ((id (- (aref *snet-ep-id* x) 1)) (want (logior (aref *snet-ep-events* x) #x18)) (s (sock-of id)))
    (declare (type u64 id want s))
    (if (< s +net-sockets+)
        (let ((ev (net-events s)))
          (declare (type u32 ev))
          (logand want (logior (if (/= (logand ev +net-pollin+) 0) 1 0) (if (/= (logand ev +net-pollout+) 0) 2 0)
                               (if (/= (logand ev +net-pollerr+) 0) 8 0) (if (/= (logand ev +net-pollhup+) 0) #x10 0))))
        (let ((r (snet-resolver id)))
          (declare (type u64 r))
          (if (and (< r +snet-resolvers+) (= (aref *snet-res-ready* r) 1)) (logand want 1) 0)))))

(defhle "libSceNet" "sceNetEpollWait" (eid events maxevents timeout)
  (let ((e (snet-epoll eid)) (n 0) (max (wrap 32 maxevents)) (to (wrap 32 timeout)))
    (declare (type u64 e n max to))
    (cond
      ((or (= events 0) (= max 0) (logbitp 31 max)) (snet-fail +snet-einval+))
      ((= e +snet-epolls+) (snet-fail +snet-ebadf+))
      (t
        (dotimes (k +snet-epoll-held+)
          (let ((x (+ (* e +snet-epoll-held+) k)))
            (declare (type u64 x))
            (when (and (< n max) (/= (aref *snet-ep-id* x) 0))
              (let ((ev (snet-ep-ready x)) (at (+ events (* 24 n))))
                (declare (type u64 ev at))
                (unless (= ev 0)
                  (mem-write 32 at ev :le)
                  (mem-write 32 (+ at 4) 0 :le)
                  (mem-write 64 (+ at 8) (- (aref *snet-ep-id* x) 1) :le)
                  (mem-write 64 (+ at 16) (aref *snet-ep-data* x) :le)
                  (let ((r (snet-resolver (- (aref *snet-ep-id* x) 1))))
                    (declare (type u64 r))
                    (when (< r +snet-resolvers+) (setf (aref *snet-res-ready* r) 0)))
                  (setq n (+ n 1)))))))
        (cond ((or (> n 0) (= to 0) (= (thread-timed-out-p) 1)) (onet-woken) n)
              ((= (thread-block +wait-net+ 0 (if (logbitp 31 to) 0 to)) 1) 0)
              (t n))))))

;;; ---- libSceNetCtl ---------------------------------------------------------------------------------
;;; (code info): union SceNetCtlInfo, 256 bytes. CODE 1..21: 1 the device (wired, 0), 2 the Ethernet
;;; address (a locally administered one, 02:00:00:00:00:01), 3 the MTU (1500), 4 the link (0, down);
;;; the others need a connection: NOT_CONNECTED. INFO NULL INVALID_ADDR, another code INVALID_CODE.
;;; [KYTYPS5] src/libs/network.cpp (the codes, the union, the errors)

(defconstant +netctl-error-invalid-code+ #x80412106)
(defconstant +netctl-error-invalid-addr+ #x80412107)
(defconstant +netctl-error-not-connected+ #x80412108)

(defhle "libSceNetCtl" "sceNetCtlGetInfo" (code info)
  (let ((c (wrap 32 code)))
    (declare (type u64 c))
    (cond ((= info 0) +netctl-error-invalid-addr+)
          ((or (< c 1) (> c 21)) +netctl-error-invalid-code+)
          ((> c 4) +netctl-error-not-connected+)
          (t (guest-zero (wrap 32 info) 256)
             (case c
               (2 (mem-write 8 info 2) (mem-write 8 (+ info 5) 1))
               (3 (mem-write 32 info 1500 :le)))
             0))))
