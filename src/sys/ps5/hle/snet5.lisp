;;;; snet5.lisp - libSceNet's other exports on the PS5: interfaces, DNS, sync objects, threads, the rest.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Offline, as scenet.lisp: there is one interface, the loopback lo0 (interface 0, host index 1,
;;;; 127.0.0.1/8, MTU 16384, flags UP LOOPBACK RUNNING MULTICAST); eth0 has no address, so it is not
;;;; listed. DNS servers are none until the program sets some (they are kept, and given back; nothing
;;;; asks them). The Ethernet address is NetCtl's (02:00:00:00:00:01). The daemons (DHCP, DHCP server,
;;;; address configuration for IPv6, duplicate address detection, PPPoE, info dumps) are not started
;;;; and say so; network emulation is not supported; no packet dump is made.
;;;; libSceNet has an initialised state (sceNetInit, sceNetInitParam once, sceNetTerm): the calls that
;;;; need it are ENOTINIT (200) without it. Its five sync objects are made by the first init.
;;;; A sync object (struct {mutex, cond, signals u32, reserved}, 24 bytes) is a set of signal bits: a
;;;; wait takes them all and returns them, or blocks until a signal (*TIMEOUT in microseconds; when it
;;;; runs out #xFFFFFFFF is written there and the answer is 0). Its mutex and condition are not made.
;;;; A libSceNet thread (struct {entry, arg, reserved, flags}) is a pthread running ENTRY (ARG),
;;;; detached when no handle is asked for. The resolver answers as scenet.lisp's: a numeric address is
;;;; its own answer, a name has none (RESOLVER_ENOHOST). Facts: [ANYPS5] core/libs/prx/libSceNet
;;;; (Export.cpp, InventoryExports.cpp, include/Net.hpp): the checks, error codes, layouts and states.

(in-package :sys.orbis)

(defconstant +snet-eintr+ 4)
(defconstant +snet-ebusy+ 16)
(defconstant +snet-enotty+ 25)
(defconstant +snet-eopnotsupp+ 45)
(defconstant +snet-eaddrnotavail+ 49)
(defconstant +snet-enodata+ #xA4)
(defconstant +snet-enotinit+ 200)
(defconstant +snet-daemon-not-started+ #x8041150A)
(defconstant +wait-netsync+ 25)

(defparameter *snet-inited* 0)
(defparameter *snet-param-set* 0)
(defparameter *snet-syncs* 0)          ; the five sync objects' guest memory, made by the first init
(defparameter *snet-names* 0)          ; the interfaces' names, 8 bytes each, and "" at 80
(defparameter *snet-dns* 0)            ; the IPv4 servers set (primary low, secondary high)
(defparameter *snet-dns-set* 0)
(declaim (type u64 *snet-inited* *snet-param-set* *snet-syncs* *snet-names* *snet-dns* *snet-dns-set*)
         (type (simple-array u8 (32)) *snet-dns6*))
(defparameter *snet-dns6* (make-array 32 :element-type 'u8 :initial-element 0))

(defun snet-init ()
  (when (= *snet-syncs* 0)
    (setq *snet-syncs* (kmem-alloc #x80 16))
    (guest-zero (wrap 32 *snet-syncs*) #x80)
    (dotimes (i 5) (mem-write 32 (+ *snet-syncs* (* 24 i) 16) 1 :le)))
  (setq *snet-inited* 1)
  0)
(defmacro with-snet (&body body)
  "BODY when libSceNet is initialised, else ENOTINIT"
  `(if (= *snet-inited* 0) (snet-fail +snet-enotinit+) (progn ,@body)))

;;; ---- the library ---------------------------------------------------------------------------------

(defhle "libSceNet" "sceNetInit" () (snet-init))
(defhle-named "libSceNet" "#gxvikDSCaEA" "sceNetInit" () (snet-init))
;; (*param): 32 bytes, read once (EBUSY after)
(defhle "libSceNet" "sceNetInitParam" (p)
  (cond ((= *snet-param-set* 1) (snet-fail +snet-ebusy+))
        ((= p 0) (snet-fail +snet-einval+))
        (t (setq *snet-param-set* 1) (snet-init))))
(defhle "libSceNet" "sceNetTerm" () (setq *snet-inited* 0) 0)
(defhle "libSceNet" "sceNetHtonl" (x) (bswap 32 (wrap 32 x)))
(defhle-named "libSceNet" "#V-VjYDAy+m8" "sceNetHtonl" (x) (bswap 32 (wrap 32 x)))
(defhle "libSceNet" "sceNetNtohl" (x) (bswap 32 (wrap 32 x)))
(defhle-named "libSceNet" "#Eb6qzFxE4Ao" "sceNetNtohl" (x) (bswap 32 (wrap 32 x)))
(defhle-named "libSceNet" "#hACt7DmUHgw" "sceNetHtons" (x) (bswap 16 (wrap 16 x)))
(defhle-named "libSceNet" "#vv6lJAC8Rys" "sceNetNtohs" (x) (bswap 16 (wrap 16 x)))
(defhle "libSceNet" "sceNetHtonll" (x) (bswap 64 x))
(defhle "libSceNet" "sceNetNtohll" (x) (bswap 64 x))
(defhle "libSceNet" "sceNetGetSystemTime" (out) (when (/= out 0) (mem-write 64 out (guest-usec) :le)) 0)
(defhle "libSceNet" "sceNetGetRandom" (out)
  (with-snet (if (= out 0) (snet-fail +snet-einval+) (progn (mem-write 32 out (wrap 32 (random-next)) :le) 0))))
;; (us): libkernel's usleep with libSceNet's errors
(defhle "libSceNet" "sceNetUsleep" (us)
  (with-snet (if (logbitp 31 us) (snet-fail +snet-einval+) (progn (thread-sleep (wrap 32 us)) 0))))
(defhle "libSceNet" "sceNetClearDnsCache" (flags)
  (with-snet (if (/= (wrap 32 flags) 0) (snet-fail +snet-einval+) 0)))

;;; ---- memory --------------------------------------------------------------------------------------

;; (size flags): 64-byte aligned from the heap; flag 2 zero-filled
(defhle "libSceNet" "sceNetMemoryAllocate" (size flags)
  (if (or (= (wrap 32 size) 0) (logbitp 31 size))
      0
      (let ((p (heap-alloc (wrap 32 size) 64)))
        (when (and (/= p 0) (logbitp 1 flags)) (guest-zero (wrap 32 p) (wrap 32 size)))
        p)))
(defhle "libSceNet" "sceNetMemoryFree" (p) (when (/= p 0) (heap-free p)) 0)
;; (memid *stats): {pool_size, max_inuse_size, current_inuse_size}: nothing is taken from a pool here
(defhle "libSceNet" "sceNetGetMemoryPoolStats" (id out)
  (cond ((or (< id 1) (> id +snet-pools+) (= (aref *snet-pool-size* (- id 1)) 0)) (snet-fail +snet-ebadf+))
        ((= out 0) (snet-fail +snet-einval+))
        (t (mem-write 64 out (aref *snet-pool-size* (- id 1)) :le) (mem-write 64 (+ out 8) 0 :le)
           (mem-write 64 (+ out 16) 0 :le) 0)))
;; (*info flags): the free sizes 16 MiB, no packets
(defhle "libSceNet" "sceNetGetStatisticsInfo" (info flags)
  (if (= info 0)
      (snet-fail +snet-efault+)
      (progn (dotimes (i 6) (mem-write 32 (+ info (* 4 i)) (if (or (= i 2) (= i 3)) 0 #x1000000) :le)) 0)))
(defun snet-pool-ok (id) (and (>= id 1) (<= id +snet-pools+) (/= (aref *snet-pool-size* (- id 1)) 0)))

;;; ---- interfaces ------------------------------------------------------------------------------------

(defun snet-names ()
  "the interfaces' names: lo0 eth0 eth1 dbg0 wlan0 wlan1 gbe0 bt0 phone0 pppoe0, 8 bytes apart; \"\" at 80"
  (when (= *snet-names* 0)
    (let ((p (kmem-alloc 96 16)))
      (guest-zero (wrap 32 p) 96)
      (mem-write 8 (+ p (put-literal p "lo0")) 0)
      (mem-write 8 (+ p 8 (put-literal (+ p 8) "eth0")) 0)
      (mem-write 8 (+ p 16 (put-literal (+ p 16) "eth1")) 0)
      (mem-write 8 (+ p 24 (put-literal (+ p 24) "dbg0")) 0)
      (mem-write 8 (+ p 32 (put-literal (+ p 32) "wlan0")) 0)
      (mem-write 8 (+ p 40 (put-literal (+ p 40) "wlan1")) 0)
      (mem-write 8 (+ p 48 (put-literal (+ p 48) "gbe0")) 0)
      (mem-write 8 (+ p 56 (put-literal (+ p 56) "bt0")) 0)
      (mem-write 8 (+ p 64 (put-literal (+ p 64) "phone0")) 0)
      (mem-write 8 (+ p 72 (put-literal (+ p 72) "pppoe0")) 0)
      (setq *snet-names* p)))
  *snet-names*)
(defhle "libSceNet" "sceNetGetIfName" (i)
  (if (>= (wrap 32 i) 10) (progn (snet-fail +snet-einval+) (+ (snet-names) 80)) (+ (snet-names) (* 8 (wrap 32 i)))))
;; (interface): its host index; only lo0 (1) has one
(defhle "libSceNet" "sceNetGetNameToIndex" (i)
  (cond ((= (wrap 32 i) #xFFFFFFFF) (snet-fail +snet-einval+)) ((= (wrap 32 i) 0) 1) (t (snet-fail +snet-enodata+))))
;; (*ids n flags): flag 1 with the loopback: [0]; without, none
(defhle "libSceNet" "sceNetGetIfnameNumList" (ids n flags)
  (with-snet (cond ((or (= ids 0) (= (wrap 32 n) 0) (logbitp 31 n) (> (wrap 32 flags) 1)) (snet-fail +snet-einval+))
                   ((= (wrap 32 flags) 1) (mem-write 32 ids 0 :le) 1)
                   (t 0))))
;; (interface *list n): struct SceNetInterfaceInfo (#x1E0 bytes) of lo0: name, id 2 at #x20, address
;; #x28, broadcast, destination, netmask (network order), flags #x48 (u16), MTU #x58 and metric #x5C
(defhle "libSceNet" "sceNetGetIfList" (id list n)
  (with-snet
    (let ((one (/= (wrap 32 id) #xFFFFFFFF)))
      (cond ((and one (or (/= list 0) (/= n 0)) (or (= list 0) (/= (wrap 32 n) 1))) (snet-fail +snet-einval+))
            ((or (= list 0) (= (wrap 32 n) 0) (and one (/= (wrap 32 id) 2))) 0)
            (t (guest-zero (wrap 32 list) #x1E0)
               (mem-write 8 (+ list (put-literal list "lo0")) 0)
               (mem-write 32 (+ list #x20) 2 :le)
               (dotimes (k 3) (mem-write 32 (+ list #x28 (* 4 k)) #x7F000001 :be))
               (mem-write 32 (+ list #x34) #xFF000000 :be)
               (mem-write 16 (+ list #x48) #x8049 :le)
               (mem-write 32 (+ list #x58) 16384 :le) (mem-write 32 (+ list #x5C) 16384 :le)
               1)))))
;; (interface *flags): lo0's
(defhle "libSceNet" "sceNetConfigGetIfFlags" (id out)
  (cond ((= out 0) #x8041130E) ((>= (wrap 32 id) 10) #xFFFFFFFF) (t (mem-write 32 out (if (= (wrap 32 id) 0) #x8049 0) :le) 0)))
(defhle "libSceNet" "sceNetConfigGetDefaultRoute" (gw) (with-snet #x8041130C))        ; NO_ROUTE
(defhle "libSceNet" "sceNetGetMacAddress" (out flags)
  (if (or (= out 0) (/= (wrap 32 flags) 0))
      (snet-fail +snet-einval+)
      (progn (mem-write 32 out #x02 :le) (mem-write 16 (+ out 4) #x0100 :le) 0)))
;; (*stats flags): {tx, rx, reserved[12]}: no traffic
(defhle "libSceNet" "sceNetGetInterfaceStats" (out flags)
  (if (= out 0) (snet-fail +snet-einval+) (progn (guest-zero (wrap 32 out) 64) 0)))

;;; ---- DNS -------------------------------------------------------------------------------------------

;; (*info flags): {primary, secondary} -> how many are set
(defhle "libSceNet" "sceNetGetDnsInfo" (info flags)
  (with-snet (if (or (/= (wrap 32 flags) 0) (= info 0))
                 (snet-fail +snet-einval+)
                 (progn (mem-write 64 info (if (= *snet-dns-set* 1) *snet-dns* 0) :le)
                        (cond ((= *snet-dns-set* 0) 0) ((= (ash *snet-dns* -32) 0) 1) (t 2))))))
(defun snet-set-dns (info flags)
  (declare (type u64 info flags))
  (with-snet (cond ((/= (wrap 32 flags) 0) (snet-fail +snet-einval+))
                   ((and (/= info 0) (= (mem-read 32 info :le) 0)) (snet-fail +snet-einval+))
                   (t (setq *snet-dns-set* (if (= info 0) 0 1) *snet-dns* (if (= info 0) 0 (mem-read 64 info :le))) 0))))
(defhle "libSceNet" "sceNetSetDnsInfo" (info flags) (snet-set-dns info flags))
(defhle "libSceNet" "sceNetSetDnsInfoToKernel" (info flags) (snet-set-dns info flags))
(defun snet-dns6-zero (at) (declare (type u64 at)) (let ((z t)) (dotimes (k 16) (when (/= (aref *snet-dns6* (+ at k)) 0) (setq z nil))) z))
(defhle "libSceNet" "sceNetGetDns6Info" (info flags)
  (with-snet (if (or (/= (wrap 32 flags) 0) (= info 0))
                 (snet-fail +snet-einval+)
                 (progn (dotimes (k 32) (mem-write 8 (+ info k) (aref *snet-dns6* k)))
                        (cond ((snet-dns6-zero 0) 0) ((snet-dns6-zero 16) 1) (t 2))))))
(defun snet-set-dns6 (info flags)
  (declare (type u64 info flags))
  (with-snet
    (cond ((/= (wrap 32 flags) 0) (snet-fail +snet-einval+))
          (t (let ((z t))
               (when (/= info 0) (dotimes (k 16) (when (/= (mem-read 8 (+ info k)) 0) (setq z nil))))
               (if (and (/= info 0) z)
                   (snet-fail +snet-einval+)
                   (progn (dotimes (k 32) (setf (aref *snet-dns6* k) (if (= info 0) 0 (mem-read 8 (+ info k))))) 0)))))))
(defhle "libSceNet" "sceNetSetDns6Info" (info flags) (snet-set-dns6 info flags))
(defhle "libSceNet" "sceNetSetDns6InfoToKernel" (info flags) (snet-set-dns6 info flags))

;;; ---- addresses -----------------------------------------------------------------------------------

(defhle "libSceNet" "sceNetEtherNtostr" (n str len)
  (if (or (= n 0) (= str 0) (< (wrap 32 len) 18))
      (snet-fail +snet-einval+)
      (progn (dotimes (i 6)
               (let ((b (mem-read 8 (+ n i))))
                 (mem-write 8 (+ str (* 3 i)) (hex-char (ash b -4)))
                 (mem-write 8 (+ str (* 3 i) 1) (hex-char (logand b 15)))
                 (mem-write 8 (+ str (* 3 i) 2) (if (= i 5) 0 58))))
             0)))
(defun hex-char (v) (declare (type u64 v)) (if (< v 10) (+ 48 v) (+ 87 v)))
;; text "xx:xx:xx:xx:xx:xx": a NUL in the first 17 bytes EINVAL; a byte not a digit or letter counts #x7F
(defun ether-digit (c) (declare (type u64 c))
  (cond ((and (>= c 48) (<= c 57)) (- c 48)) ((and (>= c 97) (<= c 122)) (- c 87)) ((and (>= c 65) (<= c 90)) (- c 55)) (t #x7F)))
(defhle "libSceNet" "sceNetEtherStrton" (text out)
  (cond ((or (= text 0) (= out 0)) (snet-fail +snet-einval+))
        ((< (cstr-len (wrap 32 text) 17) 17) (snet-fail +snet-einval+))
        (t (dotimes (i 6)
             (mem-write 8 (+ out i) (wrap 8 (+ (* 16 (ether-digit (mem-read 8 (+ text (* 3 i)))))
                                                (ether-digit (mem-read 8 (+ text (* 3 i) 1)))))))
           0)))
;; (af src dst size): for AF_INET the classic forms (a, a.b, a.b.c, each part decimal, octal or hex)
(defhle "libSceNet" "sceNetInetPtonEx" (af src dst flags)
  (cond ((/= (wrap 32 af) 2) (case (wrap 32 af) (28 (inet6-parse src dst)) (t (snet-fail +snet-eafnosupport+))))
        ((= src 0) (snet-fail +snet-einval+))
        (t (let ((v (inet4-classic src)))
             (cond ((logbitp 32 v) 0) ((= dst 0) 1) (t (mem-write 32 dst (wrap 32 v) :be) 1))))))
;; the text's parts, as FreeBSD's inet_aton reads them: each starts with a digit; 0x a hex part (its digits
;; may be none), another leading 0 an octal one (8 and 9 bad); a part's value wraps at 32 bits
(defun digit-of (c)
  (declare (type u64 c))
  (cond ((and (>= c 48) (<= c 57)) (- c 48)) ((and (>= c 97) (<= c 102)) (- c 87))
        ((and (>= c 65) (<= c 70)) (- c 55)) (t 99)))
(defun inet4-part (src i)
  "the number at SRC + I -> (value << 8) | its length, bit 63 set when it is bad"
  (declare (type u64 src i))
  (let ((c0 (mem-read 8 (+ src i))) (base 10) (j i) (v 0) (go 1) (bad 0))
    (declare (type u64 c0 base j v go bad))
    (if (or (< c0 48) (> c0 57))
        (setq bad 1 go 0)
        (when (= c0 48)
          (setq j (+ i 1))
          (let ((c1 (mem-read 8 (+ src j))))
            (cond ((or (= c1 120) (= c1 88)) (setq base 16 j (+ j 1)))
                  ((/= c1 57) (setq base 8))))))
    (loop while (= go 1)
          do (let* ((c (mem-read 8 (+ src j))) (d (digit-of c)))
               (cond ((and (< d 10) (= base 8) (>= d 8)) (setq bad 1 go 0))
                     ((and (< d base) (< (- j i) 64)) (setq v (wrap 32 (+ (* v base) d)) j (+ j 1)))
                     (t (setq go 0)))))
    (if (= bad 1) (ash 1 63) (logior (ash v 8) (- j i)))))
(defun inet4-classic (src)
  "inet_aton's forms (a, a.b, a.b.c, a.b.c.d; white space may end the text) at SRC -> the address, bit 32
   set when the text is not one"
  (declare (type u64 src))
  (let ((a 0) (b 0) (c 0) (v 0) (n 0) (i 0) (bad 0) (go 1))
    (declare (type u64 a b c v n i bad go))
    (loop while (= go 1)
          do (let ((p (inet4-part src i)))
               (if (logbitp 63 p)
                   (setq bad 1 go 0)
                   (progn
                     (setq v (ash p -8) i (+ i (logand p #xFF)))
                     (if (/= (mem-read 8 (+ src i)) 46)
                         (setq go 0)
                         (if (or (= n 3) (> v 255))
                             (setq bad 1 go 0)
                             (progn (case n (0 (setq a v)) (1 (setq b v)) (t (setq c v)))
                                    (setq n (+ n 1) i (+ i 1)))))))))
    (let ((e (mem-read 8 (+ src i))))
      (when (and (= bad 0) (/= e 0) (/= e 32) (not (and (>= e 9) (<= e 13)))) (setq bad 1)))
    (cond ((= bad 1) (ash 1 32))
          ((> v (ash #xFFFFFFFF (- (* 8 n)))) (ash 1 32))
          (t (logior v (if (> n 0) (ash a 24) 0) (if (> n 1) (ash b 16) 0) (if (> n 2) (ash c 8) 0))))))
;; (family text *addr *scope): an IPv6 text, "%lo0" its only scope (host index 1); another name 0
(defhle "libSceNet" "sceNetInetPtonWithScopeId" (af text addr scope)
  (cond ((/= (wrap 32 af) 28) (snet-fail +snet-eafnosupport+))
        ((= text 0) (snet-fail +snet-einval+))
        (t (let* ((n (cstr-len (wrap 32 text) 255)) (pct n))
             (declare (type u64 n pct))
             (when (/= scope 0) (dotimes (k n) (when (and (= pct n) (= (mem-read 8 (+ text k)) 37)) (setq pct k))))
             (let* ((top *stage-top*) (copy (stage-alloc 256)) (zone 0)
                    (ok (or (= pct n)
                            (and (= (- n pct 1) 3) (= (mem-read 8 (+ text pct 1)) 108) (= (mem-read 8 (+ text pct 2)) 111)
                                 (= (mem-read 8 (+ text pct 3)) 48)))))
               (declare (type u64 zone))
               (when (< pct n) (setq zone 1))
               (guest-move (wrap 32 copy) (wrap 32 text) pct) (mem-write 8 (+ copy pct) 0)
               (let ((r (if ok (inet6-parse copy (if (= addr 0) (stage-alloc 16) addr)) 0)))
                 (when (and (= r 1) (/= scope 0)) (mem-write 32 scope zone :le))
                 (setq *stage-top* top)
                 r))))))
;; (family *addr text size scope): the text and "%lo0" for scope 1; another scope EINVAL (*unverified*)
(defhle "libSceNet" "sceNetInetNtopWithScopeId" (af src dst size sc)
  (let ((scope (wrap 32 sc)))
    (cond ((or (= src 0) (= dst 0)) (snet-fail +snet-enospc+) 0)
          ((/= (wrap 32 af) 28) (snet-fail +snet-eafnosupport+) 0)
          ((> scope 1) (snet-fail +snet-einval+) 0)
          (t (let* ((top *stage-top*) (buf (stage-alloc 64)) (n (ntop-v6 buf src)))
               (declare (type u64 n))
               (when (= scope 1) (setq n (+ n (put-literal (+ buf n) "%lo0"))))
               (mem-write 8 (+ buf n) 0)
               (let ((r (if (>= n (wrap 32 size))
                            (progn (snet-fail +snet-enospc+) 0)
                            (progn (guest-move (wrap 32 dst) (wrap 32 buf) (+ n 1)) dst))))
                 (setq *stage-top* top)
                 r))))))

;;; ---- sockets -------------------------------------------------------------------------------------

(defhle-named "libSceNet" "#4cG6uTnOREM" "sceNetBind" (fd at len) (snet-ret (sock-bind fd at len)))
(defhle "libSceNet" "sceNetGetpeername" (fd at len-at)
  (cond ((= (sock-of fd) +net-sockets+) (snet-fail +snet-ebadf+))
        ((or (= at 0) (= len-at 0)) (snet-fail +snet-einval+))
        (t (snet-ret (sock-peer fd at len-at)))))
(defhle "libSceNet" "sceNetShutdown" (fd how)
  (cond ((= (sock-of fd) +net-sockets+) (snet-fail +snet-ebadf+))
        ((> (wrap 32 how) 2) (snet-fail +snet-einval+))
        (t (snet-ret (sock-shutdown fd how)))))
(defhle "libSceNet" "sceNetSendmsg" (fd msg flags) (snet-ret (sock-sendmsg fd msg flags)))
(defhle "libSceNet" "sceNetSocketInternal" (name family type protocol)
  (if (= family 28) (snet-fail +snet-eafnosupport+) (snet-ret (sock-open family type protocol))))
(defhle "libSceNet" "sceNetGetsockoptEx" (fd level name val lenp) (snet-ret (sock-getopt fd level name val lenp)))
(defhle "libSceNet" "sceNetSetsockoptEx" (fd level name val len) (snet-ret (sock-setopt fd level name val len)))
;; (s command *arg): FIONBIO (#x8004667E) sets SO_NBIO, FIONREAD (#x4004667F) the bytes waiting; another
;; well-formed command on an IPv4 socket EADDRNOTAVAIL, interface (i), route (r) and file (f) ones ENOTTY
(defhle "libSceNet" "sceNetIoctl" (fd cmd arg)
  (let ((s (sock-of fd)) (c (wrap 32 cmd)))
    (declare (type u64 s c))
    (cond ((= s +net-sockets+) (snet-fail (if (fd-ok fd) +snet-enotty+ +snet-ebadf+)))
          ((or (= c #x8004667E) (= c #x4004667F))
           (cond ((= arg 0) (snet-fail +snet-efault+))
                 ((= c #x8004667E) (snet-ret (sock-setopt fd #xFFFF #x1200 arg 4)))
                 (t (let ((q (net-pending s))) (mem-write 32 arg (if (= q +net-fail+) 0 q) :le) 0))))
          (t (let ((len (logand (ash c -16) #x1FFF)) (g (logand (ash c -8) #xFF)))
               (cond ((or (= (logand c #xE0000000) 0) (and (/= (logand c #xC0000000) 0) (= len 0))
                          (and (logbitp 29 c) (/= len 0) (/= len 4)))
                      (snet-fail +snet-enotty+))
                     ((or (= g 105) (= g 114) (= g 102) (= c #x40047307) (= c #x80047308) (= c #x40047309))
                      (snet-fail +snet-enotty+))
                     (t (snet-fail +snet-eaddrnotavail+))))))))
;; (s *info n flags): IPv6 sockets there are none; with IPV46 (#x1000) the IPv4 ones as sceNetGetSockInfo's
(defhle "libSceNet" "sceNetGetSockInfo6" (fd info n flags)
  (let ((f (wrap 32 flags)) (one (not (logbitp 31 fd))) (cnt (wrap 32 n)))
    (declare (type u64 f cnt))
    (cond ((/= (logand f (lognot #x1040)) 0) (snet-fail +snet-einval+))
          ((and one (= info 0)) (snet-fail +snet-einval+))
          ((and (/= info 0) (or (= cnt 0) (logbitp 31 cnt))) (snet-fail +snet-einval+))
          ((not (logbitp 12 f)) (if one (snet-fail (if (= (sock-of fd) +net-sockets+) +snet-ebadf+ +snet-eafnosupport+)) 0))
          (one (let ((e (sockinfo-put (wrap 32 fd) info))) (if (/= e 0) (snet-fail e) 1)))
          (t (let ((w 0) (top *stage-top*) (tmp (stage-alloc 160)))
               (declare (type u64 w))
               (dotimes (i +max-fds+)
                 (when (and (or (= info 0) (< w cnt)) (= (sockinfo-put i (if (= info 0) tmp (+ info (* 160 w)))) 0))
                   (setq w (+ w 1))))
               (setq *stage-top* top)
               w)))))
(defhle "libSceNet" "sceNetEpollAbort" (eid flags)
  (let ((e (snet-epoll eid)))
    (if (= e +snet-epolls+)
        (snet-fail +snet-ebadf+)
        (progn (setf (aref *snet-ep-abort* e) 1) (onet-woken) 0))))

;;; ---- the resolver ----------------------------------------------------------------------------------

(defun snet-res-end (r e async)
  "resolver slot R's answer E (0 or a net error) kept -> the call's result"
  (declare (type u64 r e async))
  (setf (aref *snet-res-error* r) e (aref *snet-res-ready* r) 1)
  (cond ((= e 0) 0) ((= async 1) 0) (t (snet-fail (- e +snet-error-base+)))))
;; (rid flags): a resolver's work is done when it starts: nothing runs to abort
(defhle "libSceNet" "sceNetResolverAbort" (rid flags)
  (cond ((= (snet-resolver rid) +snet-resolvers+) (snet-fail +snet-ebadf+))
        ((/= (logand (wrap 32 flags) (lognot 3)) 0) (snet-fail +snet-einval+))
        (t 0)))
;; (rid *addr hostname len timeout retry flags): no reverse lookup without DNS
(defhle "libSceNet" "sceNetResolverStartAton6" (rid addr hostname len timeout retry)
  (let ((r (snet-resolver rid)))
    (cond ((/= (wrap 32 (stack-arg 0)) 0) (snet-fail +snet-einval+))
          ((or (= addr 0) (= hostname 0) (= (wrap 32 len) 0) (logbitp 31 len)) (snet-fail +snet-einval+))
          ((= r +snet-resolvers+) (snet-fail +snet-ebadf+))
          (t (snet-res-end r (+ +snet-error-base+ +snet-resolver-enohost+) 0)))))
;; (rid hostname *addr timeout retry flags): an IPv6 text is its own answer
(defhle "libSceNet" "sceNetResolverStartNtoa6" (rid hostname addr timeout retry flags)
  (let ((r (snet-resolver rid)))
    (cond ((/= (wrap 32 flags) 0) (snet-fail +snet-einval+))
          ((or (= hostname 0) (= addr 0)) (snet-fail +snet-einval+))
          ((= r +snet-resolvers+) (snet-fail +snet-ebadf+))
          (t (snet-res-end r (if (= (inet6-parse hostname addr) 1) 0 (+ +snet-error-base+ +snet-resolver-enohost+)) 0)))))
;; (rid hostname *info timeout retry flags): struct SceNetResolverInfo: records[10] of {address, address6[12],
;; family, reserved[3]} (32 bytes), count #x140, count4 #x144, reserved; 384 bytes
(defun snet-records (rid hostname info flags)
  (declare (type u64 rid hostname info flags))
  (let ((r (snet-resolver rid)))
    (cond ((/= (wrap 32 flags) 0) (snet-fail +snet-einval+))
          ((or (= hostname 0) (= info 0)) (snet-fail +snet-einval+))
          ((= r +snet-resolvers+) (snet-fail +snet-ebadf+))
          (t (let* ((top *stage-top*) (buf (stage-alloc 4)) (ok (= (inet4-parse hostname buf) 1)))
               (when ok
                 (guest-zero (wrap 32 info) 384)
                 (mem-write 32 info (mem-read 32 buf :le) :le)
                 (mem-write 32 (+ info 16) 2 :le)
                 (mem-write 32 (+ info #x140) 1 :le) (mem-write 32 (+ info #x144) 1 :le))
               (setq *stage-top* top)
               (snet-res-end r (if ok 0 (+ +snet-error-base+ +snet-resolver-enohost+)) 0))))))
(defhle "libSceNet" "sceNetResolverStartNtoaMultipleRecords" (rid hostname info timeout retry flags)
  (snet-records rid hostname info flags))
(defhle "libSceNet" "sceNetResolverStartNtoaMultipleRecordsEx" (rid hostname info timeout retry flags)
  (snet-records rid hostname info flags))
;; (*connection): byte #x1D8 bit 0 tells a connection made; none is made here (EBADF)
(defhle "libSceNet" "sceNetResolverConnectDestroy" (c)
  (with-snet (cond ((= c 0) (snet-fail +snet-einval+))
                   ((not (logbitp 0 (mem-read 8 (+ c #x1D8)))) (snet-fail +snet-ebadf+))
                   (t 0))))

;;; ---- sync objects --------------------------------------------------------------------------------

(defhle "libSceNet" "sceNetSyncCreate" (sync signals name)
  (with-snet (if (= sync 0)
                 (snet-fail +snet-einval+)
                 (progn (mem-write 64 sync 0 :le) (mem-write 64 (+ sync 8) 0 :le)
                        (mem-write 32 (+ sync 16) (wrap 32 signals) :le) (mem-write 32 (+ sync 20) 0 :le) 0))))
(defhle "libSceNet" "sceNetSyncDestroy" (sync) (with-snet (if (= sync 0) (snet-fail +snet-einval+) 0)))
(defhle "libSceNet" "sceNetSyncGet" (i) (if (or (>= (wrap 32 i) 5) (= *snet-syncs* 0)) 0 (+ *snet-syncs* (* 24 (wrap 32 i)))))
(defhle "libSceNet" "sceNetSyncSignal" (sync signals)
  (with-snet (if (= sync 0)
                 (snet-fail +snet-einval+)
                 (progn (mem-write 32 (+ sync 16) (logior (mem-read 32 (+ sync 16) :le) (wrap 32 signals)) :le)
                        (thread-wake +wait-netsync+ sync)
                        0))))
;; (sync *timeout): the signals, taken; 0 when the time ran out
(defhle "libSceNet" "sceNetSyncWait" (sync to)
  (let ((s (if (= sync 0) 0 (mem-read 32 (+ sync 16) :le))))
    (cond ((= sync 0) (snet-fail +snet-einval+))
          ((/= s 0) (mem-write 32 (+ sync 16) 0 :le) s)
          ((= (thread-timed-out-p) 1) (when (/= to 0) (mem-write 32 to #xFFFFFFFF :le)) 0)
          ((= (thread-block +wait-netsync+ sync (if (= to 0) 0 (max 1 (mem-read 32 to :le)))) 1) 0)
          (t 0))))

;;; ---- threads -------------------------------------------------------------------------------------

;; (*thread *param name): param {entry, arg, reserved, flags}
(defhle "libSceNet" "sceNetThreadCreate" (out p name)
  (if (= p 0)
      (snet-fail +snet-einval+)
      (let* ((top *stage-top*) (cell (if (= out 0) (stage-alloc 8) out))
             (e (thread-create cell 0 (mem-read 64 p :le) (mem-read 64 (+ p 8) :le) name)))
        (when (and (= e 0) (= out 0))
          (setf (aref *thr-detached* (thread-of-handle (mem-read 64 cell :le))) 1))
        (setq *stage-top* top)
        (if (= e 0) 0 (+ #x80020000 e)))))
(defhle "libSceNet" "sceNetThreadExit" () (thread-exit 0))
(defhle "libSceNet" "sceNetThreadJoin" (h) (let ((e (thread-join h 0))) (if (= e 0) 0 (+ #x80020000 e))))
;; RunNetThread(*param): what a libSceNet thread runs, ENTRY (ARG); called directly it starts nothing
(defhle "libSceNet" "RunNetThread" (p) 0)

;;; ---- daemons, dumps, emulation, display: none ----------------------------------------------------

(defmacro defnet-not-started (&rest names)
  `(progn ,@(mapcar (lambda (n) `(defhle "libSceNet" ,n () +snet-daemon-not-started+)) names)))
(defnet-not-started "sceNetAddrConfig6GetInfo" "sceNetAddrConfig6Stop" "sceNetDhcpGetAutoipInfo" "sceNetDhcpGetInfo"
  "sceNetDhcpGetInfoEx" "sceNetDhcpStop" "sceNetDhcpdStop" "sceNetInfoDumpStop")
(defhle "libSceNet" "sceNetDuplicateIpStop" (i) (if (= (wrap 32 i) 3) #x80411A03 #x80411A01))
(defhle "libSceNet" "sceNetPppoeStop" () #x80411406)
(defmacro defnet-opnotsupp (&rest names)
  `(progn ,@(mapcar (lambda (n) `(defhle "libSceNet" ,n () (snet-fail +snet-eopnotsupp+))) names)))
(defnet-opnotsupp "sceNetEmulationDebugSettingsGet" "sceNetEmulationDebugSettingsSet" "sceNetEmulationGet"
  "sceNetEmulationSet")
;; (name size flags) and (id *buf size *flags): the checks; no dump is made (EOPNOTSUPP, *unverified*)
(defhle "libSceNet" "sceNetDumpCreate" (name size flags)
  (with-snet (cond ((= name 0) (snet-fail +snet-einval+))
                   ((or (< (wrap 32 size) #x800) (logbitp 31 size) (> (wrap 32 flags) 4) (= (wrap 32 flags) 3)) (snet-fail +snet-einval+))
                   (t (snet-fail +snet-eopnotsupp+)))))
(defhle "libSceNet" "sceNetDumpRead" (id buf size flags)
  (with-snet (cond ((or (= buf 0) (logbitp 31 size)) (snet-fail +snet-einval+))
                   ((and (/= flags 0) (/= (logand (mem-read 32 flags :le) (lognot #x20)) 0)) (snet-fail +snet-einval+))
                   (t (snet-fail +snet-eopnotsupp+)))))
(defhle "libSceNet" "sceNetEventCallbackDestroy" (i flags) (with-snet (snet-fail +snet-einval+)))
(defhle "libSceNet" "sceNetEventCallbackGetError" (i e flags) (with-snet (snet-fail +snet-einval+)))
(defhle "libSceNet" "sceNetEventCallbackWaitCB" (to data flags)
  (with-snet (snet-fail (if (/= (wrap 32 flags) 0) +snet-einval+ +snet-enoent+))))
(defhle "libSceNet" "sceNetFreeAllRouteInfo" (p) (with-snet (when (/= p 0) (heap-free p)) 0))
(defhle "libSceNet" "sceNetSysctl" (name len old oldlenp new)
  (let ((r (sysctl-mib name len old oldlenp new))) (if (= r 0) 0 (snet-ret r))))
;; the displays: said at --log 1
(defhle "libSceNet" "sceNetShowIfconfig" ()
  (with-snet (say 1 "net: lo0 (index=2) inet:127.0.0.1/255.0.0.0 UP MULTICAST CONNECTED MTU:16384; no DNS addresses") 0))
(defhle "libSceNet" "sceNetShowNetstat" () (with-snet (say 1 "net: netstat (the sockets are not listed)") 0))
(defhle "libSceNet" "sceNetShowNetstatEx" (flags) (if (logbitp 16 flags) (snet-fail +snet-einval+) 0))
(defhle "libSceNet" "sceNetShowPolicy" () 0)
(defhle "libSceNet" "sceNetShowRoute" () 0)
(defhle "libSceNet" "sceNetShowRoute6" () 0)
(defmacro defnet-show-pool (&rest names)
  `(progn ,@(mapcar (lambda (n) `(defhle "libSceNet" ,n (id) (if (snet-pool-ok id) 0 (snet-fail +snet-ebadf+)))) names)))
(defnet-show-pool "sceNetShowIfconfigWithMemory" "sceNetShowNetstatWithMemory" "sceNetShowPolicyWithMemory"
  "sceNetShowRouteWithMemory" "sceNetShowRoute6WithMemory")
;; #DnB6WJ91HGg (options len *option): the DHCP option of code option->code in OPTIONS ({code, length,
;; value...}): option->value its value's address, ->length (#x9) its length within LEN, ->declaredLength
;; (#xA) the length it gives; a malformed list or NULL #x80411506
(defhle "libSceNet" "#DnB6WJ91HGg" (opts len opt)
  (let ((bad #x80411506) (l (wrap 32 len)))
    (if (or (= opts 0) (= opt 0))
        bad
        (let ((want (mem-read 8 (+ opt 8))) (off 0) (p opts) (r 1))
          (declare (type u64 want off p r))
          (mem-write 16 (+ opt 9) 0 :le)
          (if (or (logbitp 31 len) (< l 2))
              bad
              (progn
                (loop while (and (= r 1) (< off l))
                      do (if (< (- l off) 2)
                             (setq r bad)
                             (let* ((code (mem-read 8 p)) (size (mem-read 8 (+ p 1))) (rest (- l (+ off 2))))
                               (setq off (+ off 2) p (+ p 2))
                               (cond ((= code want)
                                      (mem-write 8 (+ opt 9) (min size rest)) (mem-write 8 (+ opt 10) size)
                                      (mem-write 64 opt p :le) (setq r 0))
                                     ((or (= size 0) (<= rest size)) (setq r bad))
                                     (t (setq off (+ off size) p (+ p size)))))))
                (if (= r 1) 0 r)))))))

;; no known behaviour (AnyPS5 says NotImplemented or knows no name)
(defhle-todo "libSceNet" "sceNetAddrConfig6Start" "sceNetAllocateAllRouteInfo" "sceNetAllocateAllRouteInfo6"
  "sceNetBandwidthControlGetDataTraffic" "sceNetBandwidthControlGetDefaultParam" "sceNetBandwidthControlSetDefaultParam"
  "sceNetConfigAddArp" "sceNetConfigAddArpWithInterface" "sceNetConfigAddIfaddr" "sceNetConfigAddIfaddr6"
  "sceNetConfigAddMRoute" "sceNetConfigAddRoute" "sceNetConfigAddRoute6" "sceNetConfigAddRouteWithInterface"
  "sceNetConfigCleanUpAllInterfaces" "sceNetConfigDelArp" "sceNetConfigDelArpWithInterface" "sceNetConfigDelDefaultRoute"
  "sceNetConfigDelDefaultRoute6" "sceNetConfigDelDefaultRouteDev" "sceNetConfigDelIfaddr" "sceNetConfigDelIfaddr6"
  "sceNetConfigDelMRoute" "sceNetConfigDelRoute" "sceNetConfigDelRoute6" "sceNetConfigDownInterface"
  "sceNetConfigEtherGetLinkMode" "sceNetConfigEtherPostPlugInOutEvent" "sceNetConfigEtherSetLinkMode"
  "sceNetConfigFlushRoute" "sceNetConfigFlushRoute6" "sceNetConfigGetDefaultRoute6" "sceNetConfigGetIfaddr"
  "sceNetConfigGetIfaddr6" "sceNetConfigRoutingShowRoutingConfig" "sceNetConfigRoutingShowtCtlVar"
  "sceNetConfigRoutingStart" "sceNetConfigRoutingStop" "sceNetConfigSetDefaultRoute" "sceNetConfigSetDefaultRoute6"
  "sceNetConfigSetDefaultRouteDev" "sceNetConfigSetDefaultScope" "sceNetConfigSetIfFlags" "sceNetConfigSetIfLinkLocalAddr6"
  "sceNetConfigSetIfaddr" "sceNetConfigSetIfaddr6" "sceNetConfigSetIfaddr6WithFlags" "sceNetConfigSetIfmtu"
  "sceNetConfigUnsetIfFlags" "sceNetConfigUpInterface" "sceNetConfigUpInterfaceWithFlags"
  "sceNetConfigWlanAdhocClearWakeOnWlan" "sceNetConfigWlanAdhocCreate" "sceNetConfigWlanAdhocGetWakeOnWlanInfo"
  "sceNetConfigWlanAdhocJoin" "sceNetConfigWlanAdhocLeave" "sceNetConfigWlanAdhocPspEmuClearWakeOnWlan"
  "sceNetConfigWlanAdhocPspEmuGetWakeOnWlanInfo" "sceNetConfigWlanAdhocPspEmuSetWakeOnWlan" "sceNetConfigWlanAdhocScanJoin"
  "sceNetConfigWlanAdhocSetExtInfoElement" "sceNetConfigWlanAdhocSetWakeOnWlan" "sceNetConfigWlanApStart"
  "sceNetConfigWlanApStop" "sceNetConfigWlanBackgroundScanQuery" "sceNetConfigWlanBackgroundScanStart"
  "sceNetConfigWlanBackgroundScanStop" "sceNetConfigWlanDiagGetDeviceInfo" "sceNetConfigWlanDiagSetAntenna"
  "sceNetConfigWlanDiagSetTxFixedRate" "sceNetConfigWlanGetDeviceConfig" "sceNetConfigWlanInfraGetRssiInfo"
  "sceNetConfigWlanInfraLeave" "sceNetConfigWlanInfraScanJoin" "sceNetConfigWlanScan" "sceNetConfigWlanSetDeviceConfig"
  "sceNetControl" "sceNetDbgInit" "sceNetDhcpStart" "sceNetDhcpdStart" "sceNetDumpAbort" "sceNetDumpDestroy"
  "sceNetDumpSetFilterParam" "sceNetDuplicateIpStart" "sceNetEventCallbackCreate" "sceNetGetAppMemInfo"
  "sceNetGetArpInfo" "sceNetGetIfListEx" "sceNetGetIfListOnce" "sceNetGetRouteInfo" "sceNetGetStatisticsInfoInternal"
  "sceNetGetSystemMemInfo" "sceNetInfoDumpStart" "sceNetPppoeStart" "sceNetRecvmsg" "sceNetResolverConnect"
  "sceNetResolverConnectAbort" "sceNetResolverConnectCreate" "sceNetShowIfconfigForBuffer" "sceNetShowNetstatExForBuffer"
  "sceNetShowNetstatForBuffer" "sceNetShowRoute6ForBuffer" "sceNetShowRouteForBuffer"
  "#+hZ3zpjYiYw" "#-qjsa0xOWMc" "#HMievhVSU3g" "#YQZkUbAw6rg" "#guwFkKH+wP8" "#mnXcgCBmiV0" "#pGboVhl-6P0")
