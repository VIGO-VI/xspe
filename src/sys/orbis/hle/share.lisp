;;;; share.lisp - libSceShare: the console's screenshots, video clips and sharing menu, disabled.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Nothing is captured and nothing is shared: a capture or the share menu
;;;; is not supported (its request id -1), no feature is recording or
;;;; running, and the game's settings (features permitted or prohibited, the
;;;; capture source, the content parameters, an overlay image, a content
;;;; event callback) are taken and kept nowhere. A feature flag set must not
;;;; be 0. ShareCurrentStatus (16 bytes): the 2K and 4K recording statuses
;;;; (u32 each) then 8 reserved bytes, all 0. ShareScreenshotParamExtended
;;;; (24 bytes) and ShareVideoClipParamExtended (40 bytes) each begin with
;;;; their size (u64). Arguments, checks and error codes as [KYTYPS5]
;;;; src/libs/libShare.cpp and [ANYPS5] core/libs/prx/libSceShare (Export.cpp).

(in-package :sys.orbis)

(defconstant +share-error-invalid-param+ #x81960002)
(defconstant +share-error-not-supported+ #x81960007)

(defhle "libSceShare" "sceShareInitialize" :ret :i32 :args ((heap :usize) (priority :i32) (affinity :u64)) 0)
(defhle "libSceShare" "sceShareTerminate" :ret :i32 :args () 0)

(defmacro define-share-flags (name params &body body)
  "a call taking a feature flag set first: 0 refused"
  `(defhle "libSceShare" ,name (flags ,@params)
     (if (= (wrap 32 flags) 0) +share-error-invalid-param+ (progn ,@body))))
(define-share-flags "sceShareFeaturePermit" () 0)
(define-share-flags "sceShareFeatureProhibit" () 0)
(define-share-flags "sceShareSetCaptureSource" (tap) 0)
(define-share-flags "sceShareGetCurrentStatus" (status)
  (if (= status 0) +share-error-invalid-param+ (progn (guest-zero (wrap 32 status) 16) 0)))

(defhle "libSceShare" "sceShareGetRunningStatus" :ret :i32 :args ((status :addr))
  (if (= status 0) +share-error-invalid-param+ (progn (mem-write 32 status 0 :le) 0)))
(defhle "libSceShare" "sceShareSetContentParam" :ret :i32 :args ((param :addr)) (if (= param 0) +share-error-invalid-param+ 0))
(defhle "libSceShare" "sceShareSetContentParamForApplicationTitle" :ret :i32 :args ((title :addr))
  (if (or (= title 0) (= (mem-read 8 title) 0)) +share-error-invalid-param+ 0))
(defhle "libSceShare" "sceShareSetScreenshotOverlayImage" :ret :i32 :args ((path :addr) (x :i32) (y :i32) (origin :i32)) 0)
(defhle "libSceShare" "sceShareRegisterContentEventCallback" :ret :i32 :args ((callback :addr) (data :addr)) 0)
(defhle "libSceShare" "sceShareOpenMenuForContent" :ret :i32 :args ((content :addr)) +share-error-not-supported+)

;; captures: (param *request_id) -> not supported, the request id -1; an extended parameter's size checked
(defmacro define-share-capture (name size)
  `(defhle "libSceShare" ,name (param req)
     (cond ((and (> ,size 0) (or (= param 0) (/= (mem-read 64 param :le) ,size))) +share-error-invalid-param+)
           (t (when (/= req 0) (mem-write 32 req #xFFFFFFFF :le))
              +share-error-not-supported+))))
(define-share-capture "sceShareCaptureScreenshot" 0)
(define-share-capture "sceShareCaptureVideoClip" 0)
(define-share-capture "sceShareCaptureScreenshotExtended" 24)
(define-share-capture "sceShareCaptureVideoClipExtended" 40)
