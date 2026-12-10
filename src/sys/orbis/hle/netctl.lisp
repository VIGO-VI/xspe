;;;; netctl.lisp - libSceNetCtl's state, results and callbacks, its IPC forms; libSceNetCtlAp; offline.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The console is offline (scenet.lisp): the state is DISCONNECTED (0), for IPv4 and IPv6, and the
;;;; calls that need an address are NOT_CONNECTED. A call other than GetInfo and GetNatInfo needs
;;;; sceNetCtlInit first (NOT_INITIALIZED, #x80412101). Callbacks: four tables of 8 (the game's, IPv6,
;;;; NpToolkit's, the libraries'), a callback id its index; a check calls each callback of its table (the
;;;; game's: and the IPv6 table's) once with the event DISCONNECTED (1), the next checks not again until
;;;; the state changes, which it does not here: callback (event, arg). A result of the events
;;;; DISCONNECT_REQ_FINISHED (2) and IPOBTAINED (3) is refused (#x8041210F); DISCONNECTED's is 0.
;;;; The access point calls (ApRp*) answer 0. libSceNetCtlAp: its own init, 8 callbacks never called
;;;; (no event), the state STOPPED (0), info and connection info NOT_STARTED (#x8041298F) after their
;;;; size checks (152 and 184 bytes). Facts: [ANYPS5] core/libs/prx/libSceNetCtl/Export.cpp and
;;;; libSceNetCtlAp/Export.cpp (codes, checks, states, sizes); [KYTYPS5] src/libs/network.cpp.

(in-package :sys.orbis)

(defconstant +netctl-not-init+ #x80412101)
(defconstant +netctl-callback-max+ #x80412103)
(defconstant +netctl-id-not-found+ #x80412104)
(defconstant +netctl-invalid-id+ #x80412105)
(defconstant +netctl-event-refused+ #x8041210F)

;; the tables: 0 the game's, 1 IPv6, 2 NpToolkit's, 3 the libraries'; 8 slots each
(declaim (type (simple-array u64 (32)) *netctl-cb* *netctl-cb-arg* *netctl-cb-last*))
(defparameter *netctl-cb* (make-array 32 :element-type 'u64 :initial-element 0))
(defparameter *netctl-cb-arg* (make-array 32 :element-type 'u64 :initial-element 0))
(defparameter *netctl-cb-last* (make-array 32 :element-type 'u64 :initial-element 0))

(defmacro with-netctl (&body body) `(if (= *netctl-inited* 0) +netctl-not-init+ (progn ,@body)))

(defun netctl-register (tab fn arg cid)
  (declare (type u64 tab fn arg cid))
  (with-netctl
    (if (or (= fn 0) (= cid 0))
        +netctl-error-invalid-addr+
        (let ((free 8))
          (declare (type u64 free))
          (dotimes (i 8) (when (and (= free 8) (= (aref *netctl-cb* (+ (* tab 8) i)) 0)) (setq free i)))
          (if (= free 8)
              +netctl-callback-max+
              (let ((k (+ (* tab 8) free)))
                (setf (aref *netctl-cb* k) fn (aref *netctl-cb-arg* k) arg (aref *netctl-cb-last* k) 0)
                (mem-write 32 cid free :le)
                0))))))
(defun netctl-unregister (tab cid)
  (declare (type u64 tab cid))
  (with-netctl
    (cond ((>= (wrap 32 cid) 8) +netctl-invalid-id+)
          ((= (aref *netctl-cb* (+ (* tab 8) cid)) 0) +netctl-id-not-found+)
          (t (setf (aref *netctl-cb* (+ (* tab 8) cid)) 0) 0))))
(defun netctl-deliver (tab)
  "each callback of table TAB not told yet: called with DISCONNECTED"
  (declare (type u64 tab))
  (dotimes (i 8)
    (let ((k (+ (* tab 8) i)))
      (when (and (/= (aref *netctl-cb* k) 0) (/= (aref *netctl-cb-last* k) 1))
        (setf (aref *netctl-cb-last* k) 1)
        (guest-call (aref *netctl-cb* k) 1 (aref *netctl-cb-arg* k) 0))))
  nil)
(defun netctl-check (tab v6)
  (declare (type u64 tab v6))
  (with-netctl (netctl-deliver tab) (when (= v6 1) (netctl-deliver 1)) 0))

(defmacro defnetctl-callbacks (tab check register unregister)
  `(progn
     ,@(when check `((defhle "libSceNetCtl" ,check () (netctl-check ,tab ,(if (= tab 0) 1 0)))))
     ,@(mapcar (lambda (n) `(defhle "libSceNetCtl" ,n (fn arg cid) (netctl-register ,tab fn arg cid))) register)
     ,@(mapcar (lambda (n) `(defhle "libSceNetCtl" ,n (cid) (netctl-unregister ,tab cid))) unregister)))
(defnetctl-callbacks 0 "sceNetCtlCheckCallback" ("sceNetCtlRegisterCallback" "sceNetCtlRegisterCallbackIpcInt")
  ("sceNetCtlUnregisterCallback" "sceNetCtlUnregisterCallbackIpcInt"))
(defnetctl-callbacks 1 nil ("sceNetCtlRegisterCallbackV6" "sceNetCtlRegisterCallbackV6IpcInt")
  ("sceNetCtlUnregisterCallbackV6" "sceNetCtlUnregisterCallbackV6IpcInt"))
(defnetctl-callbacks 2 "sceNetCtlCheckCallbackForNpToolkit" ("sceNetCtlRegisterCallbackForNpToolkit")
  ("sceNetCtlUnregisterCallbackForNpToolkit"))
(defnetctl-callbacks 3 "sceNetCtlCheckCallbackForLibIpcInt" ("sceNetCtlRegisterCallbackForLibIpcInt")
  ("sceNetCtlUnregisterCallbackForLibIpcInt"))

;;; ---- state and results -----------------------------------------------------------------------------

(defun netctl-state (out)
  (declare (type u64 out))
  (with-netctl (if (= out 0) +netctl-error-invalid-addr+ (progn (mem-write 32 out 0 :le) 0))))
(defhle "libSceNetCtl" "sceNetCtlGetState" (out) (netctl-state out))
(defhle "libSceNetCtl" "sceNetCtlGetStateIpcInt" (out) (netctl-state out))
(defhle "libSceNetCtl" "sceNetCtlGetStateV6" (out) (netctl-state out))
(defhle "libSceNetCtl" "sceNetCtlGetStateV6IpcInt" (out) (netctl-state out))
;; (event *result): another event than 1..3 is not known to [ANYPS5]: it is answered as DISCONNECTED's
;; (*unverified*)
(defun netctl-result (event out)
  (declare (type u64 event out))
  (with-netctl (cond ((= out 0) +netctl-error-invalid-addr+)
                     ((or (= (wrap 32 event) 2) (= (wrap 32 event) 3)) +netctl-event-refused+)
                     (t (mem-write 32 out 0 :le) 0))))
(defhle "libSceNetCtl" "sceNetCtlGetResult" (event out) (netctl-result event out))
(defhle "libSceNetCtl" "sceNetCtlGetResultIpcInt" (event out) (netctl-result event out))
(defun netctl-result-v6 (event out)
  (declare (type u64 event out))
  (if (= out 0) +netctl-error-invalid-addr+ (progn (mem-write 32 out 0 :le) 0)))
(defhle "libSceNetCtl" "sceNetCtlGetResultV6" (event out) (netctl-result-v6 event out))
(defhle "libSceNetCtl" "sceNetCtlGetResultV6IpcInt" (event out) (netctl-result-v6 event out))
(defhle "libSceNetCtl" "sceNetCtlGetInfoIpcInt" (code info) (netctl-info code info))
(defhle "libSceNetCtl" "sceNetCtlGetNatInfoIpcInt" (info) (netctl-nat-info info))
;; (code *info): codes 1..5; no IPv6 address
(defun netctl-info-v6 (code info)
  (declare (type u64 code info))
  (with-netctl (cond ((= info 0) +netctl-error-invalid-addr+)
                     ((or (< (wrap 32 code) 1) (> (wrap 32 code) 5)) +netctl-error-invalid-code+)
                     (t +netctl-error-not-connected+))))
(defhle "libSceNetCtl" "sceNetCtlGetInfoV6" (code info) (netctl-info-v6 code info))
(defhle "libSceNetCtl" "sceNetCtlGetInfoV6IpcInt" (code info) (netctl-info-v6 code info))
(defhle "libSceNetCtl" "sceNetCtlGetIfStat" (stat)
  (with-netctl (if (= stat 0) +netctl-error-invalid-addr+ +netctl-error-not-connected+)))
;; (*mode) and (*type): 0 ([ANYPS5] writes 0 and goes no further)
(defhle "libSceNetCtl" "sceNetCtlGetEtherLinkMode" (out) (if (= out 0) +netctl-error-invalid-addr+ (progn (mem-write 32 out 0 :le) 0)))
(defhle "libSceNetCtl" "sceNetCtlGetWifiType" (out) (if (= out 0) +netctl-error-invalid-addr+ (progn (mem-write 32 out 0 :le) 0)))
(defhle "libSceNetCtl" "sceInetStatInit" () (setq *netctl-inited* 1) 0)

(defmacro defnetctl-zero (&rest names) `(progn ,@(mapcar (lambda (n) `(defhle "libSceNetCtl" ,n () 0)) names)))
(defnetctl-zero "sceNetCtlApRpCheckCallback" "sceNetCtlApRpClearEvent" "sceNetCtlApRpGetInfo" "sceNetCtlApRpGetResult"
  "sceNetCtlApRpGetState" "sceNetCtlApRpRegisterCallback" "sceNetCtlApRpStart" "sceNetCtlApRpStartConf"
  "sceNetCtlApRpStartWithRetry" "sceNetCtlApRpStop" "sceNetCtlApRpUnregisterCallback")

;; no known behaviour (AnyPS5 says NotImplemented or knows no name)
(defhle-todo "libSceNetCtl" "sceInetStatTerm" "sceNetBweCheckCallbackIpcInt" "sceNetBweClearEventIpcInt"
  "sceNetBweFinishInternetConnectionTestIpcInt" "sceNetBweGetInfoIpcInt" "sceNetBweRegisterCallbackIpcInt"
  "sceNetBweSetInternetConnectionTestResultIpcInt" "sceNetBweStartInternetConnectionTestBandwidthTestIpcInt"
  "sceNetBweStartInternetConnectionTestIpcInt" "sceNetBweUnregisterCallbackIpcInt" "sceNetConnSwitcherStop"
  "sceNetCtlApAppInitWpaKey" "sceNetCtlApAppInitWpaKeyForQa" "sceNetCtlApAppStartWithRetry"
  "sceNetCtlApAppStartWithRetryPid" "sceNetCtlApCpCheckCallback" "sceNetCtlApCpClearEvent" "sceNetCtlApCpGetConnectInfo"
  "sceNetCtlApCpGetInfo" "sceNetCtlApCpGetResult" "sceNetCtlApCpGetState" "sceNetCtlApCpRegisterCallback"
  "sceNetCtlApCpStart" "sceNetCtlApCpStartWithRetry" "sceNetCtlApCpStop" "sceNetCtlApCpUnregisterCallback"
  "sceNetCtlApRestart" "sceNetCtlClearEventForLibIpcInt" "sceNetCtlClearEventForNpToolkit" "sceNetCtlClearEventIpcInt"
  "sceNetCtlConnectConfIpcInt" "sceNetCtlConnectIpcInt" "sceNetCtlConnectWithRetryIpcInt"
  "sceNetCtlDisableBandwidthManagementIpcInt" "sceNetCtlDisconnectIpcInt" "sceNetCtlEnableBandwidthManagementIpcInt"
  "sceNetCtlGetBandwidthInfoIpcInt" "sceNetCtlGetConnectionElapsedTimeIpcInt" "sceNetCtlGetNetEvConfigInfoIpcInt"
  "sceNetCtlGetScanInfoBssidForSsidListScanIpcInt" "sceNetCtlGetScanInfoBssidIpcInt" "sceNetCtlGetScanInfoByBssidIpcInt"
  "sceNetCtlGetScanInfoForSsidListScanIpcInt" "sceNetCtlGetScanInfoForSsidScanIpcInt" "sceNetCtlGetState2IpcInt"
  "sceNetCtlGetWifiInfoIpcInt" "sceNetCtlIsBandwidthManagementEnabledIpcInt" "sceNetCtlScanIpcInt"
  "sceNetCtlSetErrorNotificationEnabledIpcInt" "sceNetCtlSetStunWithPaddingFlagIpcInt"
  "sceNetCtlUnsetStunWithPaddingFlagIpcInt"
  "#1PGApDf96ao" "#1mrTXfVGn+g" "#2Ny2lzU3o9w" "#3cNKxJXXYYk" "#BSERkV-a9e8" "#KUdWtCC6w-0" "#QnQ4RBu546Y" "#sngJX5nUjVM")

;;; ---- libSceNetCtlAp ----------------------------------------------------------------------------------

(defconstant +ap-not-started+ #x8041298F)
(defconstant +ap-invalid-type+ #x80412990)
(defconstant +ap-invalid-addr+ #x80412991)
(defconstant +ap-not-init+ #x80412994)
(defparameter *ap-inited* 0)
(declaim (type u64 *ap-inited*) (type (simple-array u64 (8)) *ap-cb*))
(defparameter *ap-cb* (make-array 8 :element-type 'u64 :initial-element 0))
(defmacro with-ap (&body body) `(if (= *ap-inited* 0) +ap-not-init+ (progn ,@body)))
(defun ap-event-ok (e) (declare (type u64 e)) (and (>= (wrap 32 e) 1) (<= (wrap 32 e) 4)))

;; a second Init is not known to [ANYPS5]: 0 (*unverified*)
(defhle "libSceNetCtlAp" "sceNetCtlApInit" () (setq *ap-inited* 1) 0)
(defhle "libSceNetCtlAp" "sceNetCtlApTerm" () (setq *ap-inited* 0) (dotimes (i 8) (setf (aref *ap-cb* i) 0)) 0)
(defhle "libSceNetCtlAp" "sceNetCtlApCheckCallback" () (with-ap 0))
(defhle "libSceNetCtlAp" "sceNetCtlApClearEvent" (e) (with-ap (if (ap-event-ok e) 0 +ap-invalid-type+)))
(defhle "libSceNetCtlAp" "sceNetCtlApStop" () (with-ap +ap-not-started+))
(defhle "libSceNetCtlAp" "sceNetCtlApGetState" (out)
  (with-ap (if (= out 0) +ap-invalid-addr+ (progn (mem-write 32 out 0 :le) 0))))
(defhle "libSceNetCtlAp" "sceNetCtlApGetResult" (e out)
  (with-ap (cond ((= out 0) +ap-invalid-addr+) ((not (ap-event-ok e)) +ap-invalid-type+) (t (mem-write 32 out 0 :le) 0))))
;; (*info): its size (u64) first, 152
(defhle "libSceNetCtlAp" "sceNetCtlApGetInfo" (info)
  (with-ap (cond ((= info 0) +ap-invalid-addr+) ((/= (mem-read 64 info :le) 152) #x80412998) (t +ap-not-started+))))
;; (opt *info): OPT a string of 8 at most (else INVALID_OPT_STR), the info's size 184
(defhle "libSceNetCtlAp" "sceNetCtlApGetConnectInfo" (opt info)
  (with-ap (cond ((and (/= opt 0) (> (cstr-len (wrap 32 opt) 9) 8)) #x80412901)
                 ((= info 0) +ap-invalid-addr+)
                 ((/= (mem-read 64 info :le) 184) #x80412998)
                 (t +ap-not-started+))))
(defhle "libSceNetCtlAp" "sceNetCtlApRegisterCallback" (fn arg cid)
  (with-ap
    (if (or (= fn 0) (= cid 0))
        +ap-invalid-addr+
        (let ((free 8))
          (declare (type u64 free))
          (dotimes (i 8) (when (and (= free 8) (= (aref *ap-cb* i) 0)) (setq free i)))
          (if (= free 8)
              (progn (mem-write 32 cid #xFFFFFFFF :le) #x80412995)
              (progn (setf (aref *ap-cb* free) fn) (mem-write 32 cid free :le) 0))))))
(defhle "libSceNetCtlAp" "sceNetCtlApUnregisterCallback" (cid)
  (with-ap (cond ((>= (wrap 32 cid) 8) #x80412996) ((= (aref *ap-cb* cid) 0) #x80412997) (t (setf (aref *ap-cb* cid) 0) 0))))
