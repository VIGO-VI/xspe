;;;; np.lisp - libSceNpManager, libSceNpWebApi2 and libSceRemoteplay for a user not signed in to PSN.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The one user is signed out and the console is offline. libSceNpManager
;;;; says so: the state SIGNED_OUT (1), PSN not reachable (0); the account
;;;; id and the country are SIGNED_OUT errors, the outputs zero.
;;;; libSceNpWebApi2's set-up works (library and user contexts, requests,
;;;; kept as handles); a request sent is NOT_SIGNED_IN and has no
;;;; response: no data, no headers. libSceRemoteplay is never connected.
;;;; The codes, the values and the checks are those [KYTYPS5]
;;;; src/libs/network.cpp (NpManager), src/libs/libNpWebApi2.cpp,
;;;; src/libs/libNet.cpp (Remoteplay) and [ANYPS5]
;;;; core/libs/prx/libSceRemoteplay/Export.cpp give.

(in-package :sys.orbis)

;;; ---- libSceNpManager ----------------------------------------------------------------------------

(defconstant +np-error-invalid-argument+ #x80550003)
(defconstant +np-error-signed-out+ #x80550006)
(defconstant +np-state-signed-out+ 1)
(defconstant +np-reachability-unavailable+ 0)

;; (userId *state)
(defhle "libSceNpManager" "sceNpGetState" (user state)
  (if (= state 0)
      +np-error-invalid-argument+
      (progn (mem-write 32 state +np-state-signed-out+ :le) 0)))
(defhle "libSceNpManager" "sceNpGetNpReachabilityState" (user state)
  (if (= state 0)
      +np-error-invalid-argument+
      (progn (mem-write 32 state +np-reachability-unavailable+ :le) 0)))
;; (userId *accountId): 0, SIGNED_OUT
(defhle "libSceNpManager" "sceNpGetAccountIdA" (user id)
  (if (= id 0)
      +np-error-invalid-argument+
      (progn (mem-write 64 id 0 :le) +np-error-signed-out+)))
;; (userId *SceNpCountryCode): {data[2], term, padding}: zeros, SIGNED_OUT
(defhle "libSceNpManager" "sceNpGetAccountCountryA" (user cc)
  (if (= cc 0)
      +np-error-invalid-argument+
      (progn (mem-write 32 cc 0 :le) +np-error-signed-out+)))

;;; ---- libSceNpWebApi2 ----------------------------------------------------------------------------
;;; Library contexts from 1 (16 at most), user contexts from 1 (16), request ids from 1001 (64).
;;; SceNpWebApi2ResponseInformationOption {httpStatus s32, errorObject char* at 8, errorObjectSize at
;;; 16, responseDataSize at 24}.

(defconstant +webapi2-error-invalid-argument+ #x80553402)
(defconstant +webapi2-error-invalid-lib-context-id+ #x80553403)
(defconstant +webapi2-error-lib-context-not-found+ #x80553404)
(defconstant +webapi2-error-request-not-found+ #x80553406)
(defconstant +webapi2-error-not-signed-in+ #x80553407)

(defconstant +webapi2-libs+ 16)
(defconstant +webapi2-users+ 16)
(defconstant +webapi2-requests+ 64)
(defconstant +webapi2-request-id+ 1001)
(declaim (type (simple-array u64 (16)) *webapi2-lib-pool* *webapi2-user*)
         (type (simple-array u64 (64)) *webapi2-req*))
(defparameter *webapi2-lib-pool* (make-array 16 :element-type 'u64 :initial-element 0))   ; 0 free
(defparameter *webapi2-user* (make-array 16 :element-type 'u64 :initial-element 0))       ; 0 free
(defparameter *webapi2-req* (make-array 64 :element-type 'u64 :initial-element 0))        ; 0 free

(defun webapi2-lib-check (id)
  "0 when library context ID is there, else its error"
  (declare (type u64 id))
  (let ((i (sext 32 (wrap 32 id))))
    (declare (type (signed-byte 64) i))
    (cond ((<= i 0) +webapi2-error-invalid-lib-context-id+)
          ((or (> i +webapi2-libs+) (= (aref *webapi2-lib-pool* (- i 1)) 0)) +webapi2-error-lib-context-not-found+)
          (t 0))))

(defun webapi2-req-of (id)
  "request ID's slot, or +webapi2-requests+"
  (declare (type u64 id))
  (if (and (>= id +webapi2-request-id+) (< id (+ +webapi2-request-id+ +webapi2-requests+))
           (/= (aref *webapi2-req* (- id +webapi2-request-id+)) 0))
      (- id +webapi2-request-id+)
      +webapi2-requests+))

;; the first free row (0) of the N-row TABLE, or N
(defmacro webapi2-free-slot (table n)
  (let ((free (gensym "FREE")) (i (gensym "I")))
    `(let ((,free ,n))
       (declare (type u64 ,free))
       (dotimes (,i ,n ,free) (when (and (= ,free ,n) (= (aref ,table ,i) 0)) (setq ,free ,i))))))

;; (libHttpCtxId poolSize): the pool rounded up to 16 KiB
(defhle "libSceNpWebApi2" "sceNpWebApi2Initialize" (http pool)
  (let ((free (webapi2-free-slot *webapi2-lib-pool* +webapi2-libs+)))
    (declare (type u64 free))
    (if (or (= free +webapi2-libs+) (> pool (- #xFFFFFFFFFFFFFFFF #x3FFF)))
        +webapi2-error-invalid-argument+
        (progn (setf (aref *webapi2-lib-pool* free) (logior 1 (logand (+ pool #x3FFF) (lognot #x3FFF))))
               (+ free 1)))))
(defhle "libSceNpWebApi2" "sceNpWebApi2Terminate" (lib)
  (let ((e (webapi2-lib-check lib)))
    (if (/= e 0) e (progn (setf (aref *webapi2-lib-pool* (- lib 1)) 0) 0))))
;; (libCtxId userId) -> a user context id
(defhle "libSceNpWebApi2" "sceNpWebApi2CreateUserContext" (lib user)
  (let ((e (webapi2-lib-check lib)) (free (webapi2-free-slot *webapi2-user* +webapi2-users+)))
    (declare (type u64 e free))
    (cond ((/= e 0) e)
          ((= free +webapi2-users+) +webapi2-error-invalid-argument+)
          (t (setf (aref *webapi2-user* free) lib) (+ free 1)))))
(defhle "libSceNpWebApi2" "sceNpWebApi2DeleteUserContext" (uc)
  (when (and (>= uc 1) (<= uc +webapi2-users+)) (setf (aref *webapi2-user* (- uc 1)) 0))
  0)
;; (userCtxId apiGroup path method *contentParameter *requestId)
(defhle "libSceNpWebApi2" "sceNpWebApi2CreateRequest" (uc group path method content out)
  (let ((free (webapi2-free-slot *webapi2-req* +webapi2-requests+)))
    (declare (type u64 free))
    (cond ((= out 0) +webapi2-error-invalid-argument+)
          ((= free +webapi2-requests+) +webapi2-error-invalid-argument+)
          (t (setf (aref *webapi2-req* free) 1)
             (mem-write 64 out (+ +webapi2-request-id+ free) :le)
             0))))
(defhle "libSceNpWebApi2" "sceNpWebApi2DeleteRequest" (req)
  (let ((s (webapi2-req-of req)))
    (unless (= s +webapi2-requests+) (setf (aref *webapi2-req* s) 0))
    0))
(defhle "libSceNpWebApi2" "sceNpWebApi2AbortRequest" (req)
  (if (= (webapi2-req-of req) +webapi2-requests+) +webapi2-error-request-not-found+ 0))
;; (requestId name value)
(defhle "libSceNpWebApi2" "sceNpWebApi2AddHttpRequestHeader" (req name value)
  (cond ((or (= name 0) (= value 0)) +webapi2-error-invalid-argument+)
        ((= (webapi2-req-of req) +webapi2-requests+) +webapi2-error-request-not-found+)
        (t 0)))
;; (requestId data size *responseInformationOption): not signed in; the option's status and sizes 0
(defhle "libSceNpWebApi2" "sceNpWebApi2SendRequest" (req data size info)
  (if (= (webapi2-req-of req) +webapi2-requests+)
      +webapi2-error-request-not-found+
      (progn
        (unless (= info 0)
          (mem-write 32 info 0 :le)
          (mem-write 64 (+ info 24) 0 :le)
          (let ((eo (mem-read 64 (+ info 8) :le)))
            (when (and (/= eo 0) (/= (mem-read 64 (+ info 16) :le) 0)) (mem-write 8 eo 0))))
        (say 1 "npwebapi2: request " (udec req) " sent: not signed in")
        +webapi2-error-not-signed-in+)))
;; (requestId data size): no response, 0 bytes
(defhle "libSceNpWebApi2" "sceNpWebApi2ReadData" (req data size)
  (cond ((or (= data 0) (= size 0)) +webapi2-error-invalid-argument+)
        ((= (webapi2-req-of req) +webapi2-requests+) +webapi2-error-request-not-found+)
        (t 0)))
;; (requestId fieldName *valueLength): no response, no header: 0
(defhle "libSceNpWebApi2" "sceNpWebApi2GetHttpResponseHeaderValueLength" (req name len)
  (cond ((or (= name 0) (= len 0)) +webapi2-error-invalid-argument+)
        ((= (webapi2-req-of req) +webapi2-requests+) +webapi2-error-request-not-found+)
        (t (mem-write 64 len 0 :le) 0)))
;; (requestId fieldName value valueSize): an empty string
(defhle "libSceNpWebApi2" "sceNpWebApi2GetHttpResponseHeaderValue" (req name value size)
  (cond ((or (= name 0) (= value 0) (= size 0)) +webapi2-error-invalid-argument+)
        ((= (webapi2-req-of req) +webapi2-requests+) +webapi2-error-request-not-found+)
        (t (mem-write 8 value 0) 0)))

;;; ---- libSceRemoteplay ---------------------------------------------------------------------------

(defconstant +remoteplay-error-invalid-arg+ #x80FC0001)
(defconstant +remoteplay-error-already-initialized+ #x80FC0003)
(defconstant +remoteplay-error-not-initialized+ #x80FC0004)
(defconstant +remoteplay-min-heap+ #x1800)
(defconstant +remoteplay-disconnected+ 0)
(declaim (type u32 *remoteplay-up*))
(defparameter *remoteplay-up* 0)

;; (heap heapSize): a heap given must hold #x1800 bytes
(defhle "libSceRemoteplay" "sceRemoteplayInitialize" (heap size)
  (cond ((= *remoteplay-up* 1) +remoteplay-error-already-initialized+)
        ((and (/= heap 0) (< size +remoteplay-min-heap+)) +remoteplay-error-invalid-arg+)
        (t (setq *remoteplay-up* 1) 0)))
;; (userId *status): disconnected
(defhle "libSceRemoteplay" "sceRemoteplayGetConnectionStatus" (user status)
  (cond ((= *remoteplay-up* 0) +remoteplay-error-not-initialized+)
        ((= status 0) +remoteplay-error-invalid-arg+)
        (t (mem-write 32 status +remoteplay-disconnected+ :le) 0)))
