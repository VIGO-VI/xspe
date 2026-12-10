;;;; vout2.lisp - the rest of libSceVideoOut: events, colour settings, content records, modes, cursors.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Facts from AnyPS5's core/libs/prx/libSceVideoOut (src/Output.cpp, src/Event.cpp, src/Buffer.cpp,
;;;; src/VideoOutDriver.cpp, InventoryExports.cpp, include/VideoOutDriver.hpp, SceTypes.hpp) [ANYPS5] and
;;;; KytyPS5's src/graphics/presentation/videoOut.cpp and src/libs/errno.h [KYTYPS5]. The port is the
;;;; Orbis HLE's one (src/sys/orbis/hle/videoout.lisp: handle 1, the main bus, 1920x1080 SDR 59.94 Hz)
;;;; with the PS5's buffers (videoout.lisp). Where AnyPS5 raises a guest exception these answer the
;;;; error code it names (*approximate*: no exception).
;;;;
;;;; The events these add are kevents of the VideoOut filter whose ident is AnyPS5's and KytyPS5's
;;;; event kind: pre-vblank start 2, set mode (output mode) 8, VRR status 16 (the flip and vblank
;;;; events keep the Orbis idents 6 and 7). A set-mode event is triggered when added (fflags 1, data
;;;; the output mode << 16 | a count of 1). Nothing triggers the pre-vblank or VRR ones: the display has
;;;; no such phase and a fixed rate.

(in-package :sys.ps5)

(defconstant +vo-error-invalid-pitch+ #x80290004)
(defconstant +vo-error-invalid-tiling+ #x80290007)
(defconstant +vo-error-invalid-aspect+ #x80290008)
(defconstant +vo-error-invalid-event-queue+ #x8029000C)
(defconstant +vo-error-invalid-event-ps5+ #x8029000D)    ; the Orbis file's #x80290009 is shadPS4's
(defconstant +vo-error-no-device+ #x80290018)
(defconstant +vo-error-port-unsupported+ #x8029001B)     ; also NOT_MAIN_BUS
(defconstant +vo-error-unsupported-operation+ #x8029001C) ; also CURVE_SAMPLE_POINTS, a fresh handle
(defconstant +vo-error-device-failure+ #x802900FF)
(defconstant +vo-error-no-memory+ #x8029100C)
(defconstant +vo-event-pre-vblank+ 2)
(defconstant +vo-event-set-mode+ 8)
(defconstant +vo-event-vrr+ 16)

(defun vo2-fresh ()
  "no buffer was ever registered on the port"
  (let ((any (if (> sys.orbis::*vo-groups* 0) 1 0)))
    (dotimes (k 16) (when (= (aref *vo2-buffer-used* k) 1) (setq any 1)))
    (= any 0)))

;;; ---- events ----------------------------------------------------------------------------------------

(defun vo2-add-event (eq handle ident udata)
  (declare (type u64 eq handle ident udata))
  (cond ((/= (wrap 32 handle) 1) +vo-error-invalid-handle+)
        ((= (sys.orbis::eq-index eq) 16) +vo-error-invalid-event-queue+)
        (t (let ((r (sys.orbis::equeue-add eq ident sys.orbis::+filter-video-out+ 1 udata)))
             (cond ((/= r 0) (if (= r sys.orbis::+kernel-enomem+) +vo-error-no-memory+ +vo-error-invalid-event-queue+))
                   (t (when (= ident +vo-event-set-mode+)
                        (let ((s (sys.orbis::eq-find (sys.orbis::eq-index eq) ident sys.orbis::+filter-video-out+)))
                          (setf (aref sys.orbis::*ev-triggered* s) 1 (aref sys.orbis::*ev-fflags* s) 1
                                (aref sys.orbis::*ev-data* s) (logior (ash *vo2-output-mode* 16) (ash 1 12)))))
                      0))))))
(defun vo2-delete-event (eq handle ident)
  (declare (type u64 eq handle ident))
  (cond ((/= (wrap 32 handle) 1) +vo-error-invalid-handle+)
        ((= (sys.orbis::eq-index eq) 16) +vo-error-invalid-event-queue+)
        (t (let ((r (sys.orbis::equeue-delete eq ident sys.orbis::+filter-video-out+)))
             (cond ((= r 0) 0)
                   ((= r sys.orbis::+kernel-enoent+) +vo-error-invalid-event-ps5+)
                   ((= r sys.orbis::+kernel-enomem+) +vo-error-no-memory+)
                   ((= r sys.orbis::+kernel-ebadf+) +vo-error-invalid-event-queue+)
                   (t +vo-error-device-failure+))))))
;; (equeue, handle, udata) / (equeue, handle)
(defhle "libSceVideoOut" "sceVideoOutAddPreVblankStartEvent" (eq h ud) (vo2-add-event eq h +vo-event-pre-vblank+ ud))
(defhle "libSceVideoOut" "sceVideoOutDeletePreVblankStartEvent" (eq h) (vo2-delete-event eq h +vo-event-pre-vblank+))
(defhle "libSceVideoOut" "sceVideoOutAddOutputModeEvent" (eq h ud) (vo2-add-event eq h +vo-event-set-mode+ ud))
(defhle "libSceVideoOut" "sceVideoOutDeleteOutputModeEvent" (eq h) (vo2-delete-event eq h +vo-event-set-mode+))
(defhle "libSceVideoOut" "sceVideoOutAddSetModeEvent" (eq h ud) (vo2-add-event eq h +vo-event-set-mode+ ud))
(defhle "libSceVideoOut" "sceVideoOutDeleteSetModeEvent" (eq h) (vo2-delete-event eq h +vo-event-set-mode+))
(defhle "libSceVideoOut" "sceVideoOutAddVrrActiveStatusEvent" (eq h ud) (vo2-add-event eq h +vo-event-vrr+ ud))
(defhle "libSceVideoOut" "sceVideoOutDeleteVrrActiveStatusEvent" (eq h) (vo2-delete-event eq h +vo-event-vrr+))
;; (equeue, port index 0 or 1, udata): the port's handle index + 1
(defhle "libSceVideoOut" "sceVideoOutSysAddSetModeEvent2" (eq index ud)
  (let ((i (wrap 32 index)))
    (if (> i 1) +vo-error-invalid-value+ (vo2-add-event eq (+ i 1) +vo-event-set-mode+ ud))))
;; the display-position event (ident 12): never added here (AnyPS5 stops there), deleting finds none
(defhle "libSceVideoOut" "sceVideoOutDeleteDisplayPositionEvent" (eq h) (vo2-delete-event eq h 12))

;;; ---- the output ------------------------------------------------------------------------------------

;; (handle, status[80]): the output status (videoout.lisp's) and 32 bytes of VRR state, none; before any
;; buffer is registered #x8029001C
(defhle "libSceVideoOut" "sceVideoOutGetOutputStatusWithVrr" (handle status)
  (cond ((= status 0) +vo-error-invalid-address+)
        ((/= (wrap 32 handle) 1) +vo-error-invalid-handle+)
        ((vo2-fresh) +vo-error-unsupported-operation+)
        (t (dotimes (i 10) (mem-write 64 (+ status (* 8 i)) 0 :le))
           (mem-write 32 status 1 :le) (mem-write 32 (+ status 4) 1 :le) (mem-write 64 (+ status 8) 3 :le)
           0)))
;; (handle, u64 *info, size 8): capability 1
(defhle "libSceVideoOut" "sceVideoOutGetDeviceCapabilityInfo_" (handle info size)
  (cond ((/= (wrap 32 handle) 1) +vo-error-invalid-handle+)
        ((or (= info 0) (/= size 8)) +vo-error-invalid-value+)
        (t (mem-write 64 info 1 :le) 0)))
;; (bus, mode *): the open port has no device to report a mode of (AnyPS5); another bus *unverified*
(defhle "libSceVideoOut" "sceVideoOutGetCurrentOutputMode_" (bus mode)
  (cond ((= mode 0) +vo-error-invalid-address+)
        ((= bus 1) +vo-error-no-device+)
        (t +vo-error-invalid-value+)))
;; (u32 *out, reserved): no pipeline status to read
(defhle "libSceVideoOut" "sceVideoOutGetPipelineStatus" (out reserved)
  (if (or (= out 0) (/= reserved 0)) +vo-error-invalid-address+ +vo-error-device-failure+))
;; (options[16 u32]): all 0, as videoout.lisp's checks want them (KytyPS5; AnyPS5 sets a first word)
(defhle "libSceVideoOut" "sceVideoOutInitializeOutputOptions" (opts)
  (if (= opts 0) +vo-error-invalid-address+ (progn (dotimes (i 8) (mem-write 64 (+ opts (* 8 i)) 0 :le)) 0)))
;; the port is its own master: one port, no slaves (KytyPS5: the same port UNSUPPORTED_OPERATION)
(defhle "libSceVideoOut" "sceVideoOutSetFlipMaster" (slave master)
  (if (or (/= (wrap 32 slave) 1) (/= (wrap 32 master) 1)) +vo-error-invalid-handle+ +vo-error-unsupported-operation+))
;; the handle's bus: 0, the main one
(defhle "libSceVideoOut" "sceVideoOutSysGetBus" (handle) (if (= (wrap 32 handle) 1) 0 +vo-error-invalid-handle+))
(defhle "libSceVideoOut" "sceVideoOutSysGetMonitorInfo_" () #xFFFFFFFF)
(defhle "libSceVideoOut" "sceVideoOutDriverGetLatestEopHandle" () +vo-error-device-failure+)
(defhle "libSceVideoOut" "sceVideoOutCurveSamplePointsCalc_" () +vo-error-unsupported-operation+)

;; handle checks only: the latency and WQHD calls, the blend space
(defmacro define-vo2-handle-only (name &rest args)
  `(defhle "libSceVideoOut" ,name (handle ,@args)
     (progn ,@args (if (= (wrap 32 handle) 1) 0 +vo-error-invalid-handle+))))
(define-vo2-handle-only "sceVideoOutAllowOutputResolutionWqhdDetection")
(define-vo2-handle-only "sceVideoOutLatencyControlWaitBeforeInput")
(define-vo2-handle-only "sceVideoOutLatencyMeasureSetStartPoint" point)
(define-vo2-handle-only "sceVideoOutSetGlobalBlendSpace" space option)
;; the main port has no global alpha: #x8029001B
(defhle "libSceVideoOut" "sceVideoOutSetGlobalAlpha" (handle enable alpha)
  (progn enable alpha (if (= (wrap 32 handle) 1) +vo-error-port-unsupported+ +vo-error-invalid-handle+)))
(defhle "libSceVideoOut" "sceVideoOutSetAlphaControl" (handle enable alpha control reserved)
  (progn enable alpha control
         (cond ((/= reserved 0) +vo-error-invalid-option+)
               ((/= (wrap 32 handle) 1) +vo-error-invalid-handle+)
               (t +vo-error-port-unsupported+))))
;; privileges and callbacks: granted, nothing to do
(defhle "libSceVideoOut" "sceVideoOutAddVrrStatusFlagsPrivilege" () 0)
(defhle "libSceVideoOut" "sceVideoOutAddBufferHdrPrivilege" () 0)
(defhle "libSceVideoOut" "sceVideoOutRazorRecallCallbacks" () 0)
(defhle "libSceVideoOut" "sceVideoOutSysUpdateRenderingMode" () 0)

;; cursors: cursor 0 of the port takes the calls and shows nothing; another cursor *unverified*
(defmacro define-vo2-cursor (name &rest args)
  `(defhle "libSceVideoOut" ,name (handle index ,@args)
     (progn ,@args
            (cond ((/= (wrap 32 index) 0) +vo-error-invalid-value+)
                  ((/= (wrap 32 handle) 1) +vo-error-invalid-handle+)
                  (t 0)))))
(define-vo2-cursor "sceVideoOutCursorDisable")
(define-vo2-cursor "sceVideoOutCursorSet2xMagnify" on)
(define-vo2-cursor "sceVideoOutCursorSetHotSpot" x y)
(define-vo2-cursor "sceVideoOutCursorSetPosition" x y)

;;; ---- colour settings -------------------------------------------------------------------------------

;; VideoOutColorSettings {f32 gamma; u32 reserved[3]} (16 bytes); the colour-space conversion settings
;; 32 bytes; the "_" forms take the size, too small: INVALID_VALUE
(defconstant +f32-gamma-min+ #x3DCCCCCD)   ; 0.1
(defconstant +f32-gamma-max+ #x40000000)   ; 2.0
(defun vo2-adjust-color (handle settings)
  (declare (type u64 handle settings))
  (cond ((= settings 0) +vo-error-invalid-address+)
        ((/= (wrap 32 handle) 1) +vo-error-invalid-handle+)
        (t 0)))
(defhle "libSceVideoOut" "sceVideoOutAdjustColor_" (handle settings size)
  (if (< (wrap 32 size) 16) +vo-error-invalid-value+ (vo2-adjust-color handle settings)))
(defhle "libSceVideoOut" "sceVideoOutAdjustColorSpaceConversion" (handle settings) (vo2-adjust-color handle settings))
(defhle "libSceVideoOut" "sceVideoOutAdjustColorSpaceConversion_" (handle settings size)
  (if (< (wrap 32 size) 32) +vo-error-invalid-value+ (vo2-adjust-color handle settings)))
;; (settings, float gamma, size): gamma 0.1 to 2.0 stored
(sys.orbis::defhle-fp "libSceVideoOut" "sceVideoOutColorSettingsSetGamma_" :int ((settings :int) (gamma :f32) (size :int))
  (cond ((< (wrap 32 size) 16) +vo-error-invalid-value+)
        ((= settings 0) +vo-error-invalid-address+)
        ((or (fnan-p :f32 gamma) (= (flt :f32 gamma +f32-gamma-min+) 1) (= (flt :f32 +f32-gamma-max+ gamma) 1))
         +vo-error-invalid-value+)
        (t (mem-write 32 settings gamma :le) 0)))
;; the SDR-to-HDR conversion: the default is all zero; a set conversion keeps nothing (an SDR output)
(defun vo2-csc-default (settings)
  (declare (type u64 settings))
  (if (= settings 0) +vo-error-invalid-address+ (progn (dotimes (i 4) (mem-write 64 (+ settings (* 8 i)) 0 :le)) 0)))
(defhle "libSceVideoOut" "sceVideoOutColorSpaceConversionSettingsSetDefaultSdrToHdrConversion" (settings)
  (vo2-csc-default settings))
(defhle "libSceVideoOut" "sceVideoOutColorSpaceConversionSettingsSetDefaultSdrToHdrConversion_" (settings size)
  (if (< (wrap 32 size) 32) +vo-error-invalid-value+ (vo2-csc-default settings)))
(sys.orbis::defhle-fp "libSceVideoOut" "sceVideoOutColorSpaceConversionSettingsSetSdrToHdrConversion" :int
    ((settings :int) (luma :f32) (option :int))
  (progn luma option (if (= settings 0) +vo-error-invalid-address+ 0)))
(sys.orbis::defhle-fp "libSceVideoOut" "sceVideoOutColorSpaceConversionSettingsSetSdrToHdrConversion_" :int
    ((settings :int) (luma :f32) (option :int) (size :int))
  (progn luma option
         (cond ((< (wrap 32 size) 32) +vo-error-invalid-value+) ((= settings 0) +vo-error-invalid-address+) (t 0))))

;;; ---- buffer attributes -----------------------------------------------------------------------------

;; the option (u64 at #x18) of a SceVideoOutBufferAttribute2 with bits set or cleared; none: nothing
(defhle "libSceVideoOut" "sceVideoOutAddBufferAttributeOption" (attr option)
  (progn (unless (= attr 0) (mem-write 64 (+ attr #x18) (logior (mem-read 64 (+ attr #x18) :le) option) :le)) 0))
(defhle "libSceVideoOut" "sceVideoOutRemoveBufferAttributeOption" (attr option)
  (progn (unless (= attr 0)
           (mem-write 64 (+ attr #x18) (logand (mem-read 64 (+ attr #x18) :le) (lognot option) #xFFFFFFFFFFFFFFFF) :le))
         0))
;; (handle, set, const SceVideoOutBufferAttribute *): the PS4 attribute's checks (reserved words 0,
;; aspect 0, width within the pitch, tiling 0 or 1); the set's buffers keep showing as registered
;; (*approximate*: the Orbis registration keeps no per-set list to change)
(defhle "libSceVideoOut" "sceVideoOutSubmitChangeBufferAttribute" (handle set attr)
  (let ((s (wrap 32 set)))
    (cond ((= attr 0) +vo-error-invalid-address+)
          ((/= (wrap 32 handle) 1) +vo-error-invalid-handle+)
          ((or (>= s 4) (>= s sys.orbis::*vo-groups*)) +vo-error-invalid-index+)
          ((or (/= (mem-read 32 (+ attr 28) :le) 0) (/= (mem-read 64 (+ attr 32) :le) 0)) +vo-error-invalid-option+)
          ((/= (mem-read 32 (+ attr 8) :le) 0) +vo-error-invalid-aspect+)
          ((> (mem-read 32 (+ attr 12) :le) (mem-read 32 (+ attr 20) :le)) +vo-error-invalid-pitch+)
          ((> (mem-read 32 (+ attr 4) :le) 1) +vo-error-invalid-tiling+)
          (t 0))))
;; (handle, index (-1 black), flip mode 1..6, arg, u32 *token) -> 0: the flip at the GPU's end of pipe;
;; done at once here (*approximate*), the token a running count
(declaim (type u32 *vo2-eop-token*))
(defparameter *vo2-eop-token* 0)
(defhle "libSceVideoOut" "sceVideoOutSubmitEopFlip" (handle index mode arg token)
  (let ((i (wrap 32 index)) (m (wrap 32 mode)))
    (cond ((= token 0) +vo-error-invalid-address+)
          ((/= (wrap 32 handle) 1) +vo-error-invalid-handle+)
          ((or (< m 1) (> m 6)) +vo-error-invalid-value+)
          ((and (/= i #xFFFFFFFF) (or (>= i 16) (= (aref *vo2-buffer-used* i) 0))) +vo-error-invalid-index+)
          (t (unless (= i #xFFFFFFFF) (sys.orbis::vo-flip i arg))
             (setq *vo2-eop-token* (wrap 32 (+ *vo2-eop-token* 1)))
             (when (= *vo2-eop-token* 0) (setq *vo2-eop-token* 1))
             (mem-write 32 token *vo2-eop-token* :le)
             0))))

;;; ---- content records and modes ---------------------------------------------------------------------

;; a content record (#x40 bytes): u16 mode (at most #x1C), type (2: under 5 or #xFF), byte 3 0 or 2,
;; dynamic range (4: 0 or 1), flags (u32 at 8, at most #xF), #x30 reserved bytes from #x10 all 0
(defun vo2-content-valid (r)
  (declare (type u64 r))
  (let ((ok (and (<= (mem-read 16 r :le) #x1C)
                 (let ((ty (mem-read 8 (+ r 2) :le))) (or (< ty 5) (= ty #xFF)))
                 (let ((b (mem-read 8 (+ r 3) :le))) (or (= b 0) (= b 2)))
                 (<= (mem-read 8 (+ r 4) :le) 1)
                 (<= (mem-read 32 (+ r 8) :le) #xF))))
    (when ok (dotimes (i 6) (when (/= (mem-read 64 (+ r #x10 (* 8 i)) :le) 0) (setq ok nil))))
    ok))
(defhle "libSceVideoOut" "sceVideoOutSetContentType" (ty record)
  (cond ((= record 0) +vo-error-invalid-address+)
        ((or (> (wrap 32 ty) 4) (not (vo2-content-valid record))) +vo-error-invalid-value+)
        (t (mem-write 8 (+ record 2) ty :le) 0)))
(defhle "libSceVideoOut" "sceVideoOutSetContentDynamicRange" (range record)
  (cond ((= record 0) +vo-error-invalid-address+)
        ((or (> (wrap 32 range) 1) (not (vo2-content-valid record))) +vo-error-invalid-value+)
        (t (mem-write 8 (+ record 4) range :le) 0)))

;; a mode record: u32 size, ..., byte 6 the colour mode, u64 at #x10 the format, u32 flags at #x20 (bit
;; 0 not the system default, 1 VR, 2 legacy VR)
(defun vo2-mode-flags (mode) (declare (type u64 mode)) (if (= mode 0) 0 (mem-read 32 (+ mode #x20) :le)))
(defhle "libSceVideoOut" "sceVideoOutSysInitMode" (mode)
  (progn (unless (= mode 0) (dotimes (i 4) (mem-write 64 (+ mode (* 8 i)) #xFFFFFFFFFFFFFFFF :le)) (mem-write 32 mode #x20 :le)) 0))
(defhle "libSceVideoOut" "sceVideoOutSysModeIsSystemDefault" (mode) (logand (lognot (vo2-mode-flags mode)) 1))
(defhle "libSceVideoOut" "sceVideoOutSysModeIsVrLegacy" (mode) (if (= (logand (vo2-mode-flags mode) 6) 6) 1 0))
(defhle "libSceVideoOut" "sceVideoOutSysModeIsVrNative" (mode) (if (= (logand (vo2-mode-flags mode) 6) 2) 1 0))
(defhle "libSceVideoOut" "sceVideoOutSysModeIsVr" (mode) (logand (ash (vo2-mode-flags mode) -1) 1))
;; stereo 3D: the format #xA0 or #xA1, or the "any" pattern #xFFFFFFFF81FFFFFF
(defhle "libSceVideoOut" "sceVideoOutSysIsModeS3d" (mode)
  (if (= mode 0)
      0
      (let ((v (mem-read 64 (+ mode #x10) :le))) (if (or (= v #xA0) (= v #xA1) (= v #xFFFFFFFF81FFFFFF)) 1 0))))
;; HDR: the colour mode 12 to 17
(defhle "libSceVideoOut" "sceVideoOutSysModeIsHdr" (mode)
  (if (= mode 0) 0 (let ((v (mem-read 8 (+ mode 6) :le))) (if (and (>= v 12) (< v 18)) 1 0))))

;;; ---- no known behaviour ----------------------------------------------------------------------------

;; These have no known behaviour (AnyPS5 only says NotImplemented, or stops after its checks, or the
;; name is unknown)
(defhle-todo "libSceVideoOut"
  "sceVideoOutAddBuffer4k2kPrivilege" "sceVideoOutAddBufferAnisoPrivilege" "sceVideoOutAddBufferYccPrivilege"
  "sceVideoOutAddS3dHmdPrivilege" "sceVideoOutAddStereoBuffer" "sceVideoOutClearVrrMaster" "sceVideoOutConfigureLayout"
  "sceVideoOutConfigureOutputEx" "sceVideoOutConfigureOutputModeExSubmitDoneUnsafe_" "sceVideoOutCursorIsUpdatePending"
  "sceVideoOutCursorSetPositionStereo" "sceVideoOutDebugAddVrrPrivilege" "sceVideoOutDebugBlankPipe"
  "sceVideoOutDebugLatencyMeasureGetLatestLatency" "sceVideoOutDebugSetDrr" "sceVideoOutDebugSetGlobalAlpha"
  "sceVideoOutDriverAddEvent" "sceVideoOutDriverDecrementBufferLabel" "sceVideoOutDriverGetBufferLabelAddress"
  "sceVideoOutDriverGetEopHandle" "sceVideoOutDriverIncrementBufferLabel" "sceVideoOutDriverTriggerEvent"
  "sceVideoOutGetBufferInformation" "sceVideoOutGetHandleByBus" "sceVideoOutGetHdmiMonitorInfoNoMask_"
  "sceVideoOutGetHdmiMonitorInfo_" "sceVideoOutGetMonitorInfo" "sceVideoOutGetPortStatusInfo"
  "sceVideoOutGetPortStatusInfoByBusSpecifier_" "sceVideoOutGetStatusForWebcore"
  "sceVideoOutHdmiMonitorInfoIsSupportedHdcpVersion" "sceVideoOutHdmiMonitorInfoIsSupportedVideoOutMode_"
  "sceVideoOutLatencyMeasureSetStartPointAuto" "sceVideoOutPostProcessorRemoveCallback" "sceVideoOutRazorAddCallback"
  "sceVideoOutRegisterBufferAttribute" "sceVideoOutRegisterStereoBuffers" "sceVideoOutSetConfigurationMode"
  "sceVideoOutSetGamutMetadata_" "sceVideoOutSetVrrMaster" "sceVideoOutSysAddFlipEvent" "sceVideoOutSysAddSetModeEvent"
  "sceVideoOutSysAddVblankEvent" "sceVideoOutSysChangePipelineLayout" "sceVideoOutSysConfigureLayout"
  "sceVideoOutSysConfigureOutputMode" "sceVideoOutSysCursorDisable" "sceVideoOutSysCursorRelease"
  "sceVideoOutSysCursorSetPosition" "sceVideoOutSysDeleteFlipEvent" "sceVideoOutSysDeleteVblankEvent"
  "sceVideoOutSysDeleteVblankEvent2" "sceVideoOutSysGetCurrentOutputMode" "sceVideoOutSysGetCursorInfo"
  "sceVideoOutSysGetDeviceInfo" "sceVideoOutSysGetKsvList" "sceVideoOutSysGetMonitorInfo"
  "sceVideoOutSysGetPipelineStatus" "sceVideoOutSysGetResolutionStatus2" "sceVideoOutSysGetVblankStatus"
  "sceVideoOutSysGetVblankStatus2" "sceVideoOutSysHdmiMonitorInfoIsMorpheus" "sceVideoOutSysIsSupportedByMonitorInfo_"
  "sceVideoOutSysIsUserStatusHdr" "sceVideoOutSysIsUserStatusVr" "sceVideoOutSysOpenInternal"
  "sceVideoOutSysOpenPostProcessor" "sceVideoOutSysOpenVrNative" "sceVideoOutSysReadCrc" "sceVideoOutSysResetAtGpuReset"
  "sceVideoOutSysSetDcePipeMode" "sceVideoOutSysSetDimmer2" "sceVideoOutSysSetDrrPeg" "sceVideoOutSysSetHdcpEncryption"
  "sceVideoOutSysSetHdrMetadata" "sceVideoOutSysSetVrrSetting" "sceVideoOutSysUpdateDisplayParameter"
  "sceVideoOutSysUpdatePrivilege" "sceVideoOutUnlockBuffer" "sceVideoOutUnregisterBufferAttribute"
  "sceVideoOutClearFlipMaster" "sceVideoOutCursorEnable" "sceVideoOutCursorSetImageAddress"
  "sceVideoOutGetFlipStatusNative" "sceVideoOutGetOutputStatusEx" "sceVideoOutAddDisplayPositionEvent"
  "sceVideoOutGetDeviceInfoEx_"
  "sceDbgVideoOutAddOutputModeVr60Privilege" "sceVideoOutAddBuffer" "sceVideoOutAddDriver" "sceVideoOutAdjustColor2_"
  "sceVideoOutConfigureOptionsInitialize_" "sceVideoOutConfigureOutputModeEx_" "sceVideoOutControlHdcpEncryption"
  "sceVideoOutDebugReadCrc" "sceVideoOutDebugTriggerRefresh" "sceVideoOutDeleteDriver" "sceVideoOutDriverDeleteEvent"
  "sceVideoOutDriverGetFinishedEopHandle" "sceVideoOutDriverResetBufferLabel" "sceVideoOutGetCoredumpOutputMode"
  "sceVideoOutGetDeviceInfoExOts_" "sceVideoOutGetHdmiKsvList_" "sceVideoOutGetHdmiRawEdid_" "sceVideoOutGetPortStatusInfo_"
  "sceVideoOutGetVideoOutModeByBusSpecifier_" "sceVideoOutLockBuffer" "sceVideoOutPostProcessorAddCallback"
  "sceVideoOutRazorRemoveCallback" "sceVideoOutRemoveBuffer" "sceVideoOutSetBlankAfterResume"
  "sceVideoOutSetDisplayEventPosition" "sceVideoOutSetDrrMonitorCapability" "sceVideoOutSetToneMap_"
  "sceVideoOutSysAddVblankEvent2" "sceVideoOutSysClose" "sceVideoOutSysConfigureOutput" "sceVideoOutSysCursorEnable"
  "sceVideoOutSysCursorIsUpdatePending" "sceVideoOutSysCursorObtain" "sceVideoOutSysCursorSetSize" "sceVideoOutSysFloatPort"
  "sceVideoOutSysGetColorConversionStatus" "sceVideoOutSysGetFlipStatus" "sceVideoOutSysGetOutputStatus"
  "sceVideoOutSysGetOutputStatusEx" "sceVideoOutSysGetResolutionStatus" "sceVideoOutSysGetVideoOutModeByBusSpecifier"
  "sceVideoOutSysIsOutputSupported" "sceVideoOutSysIsUserStatusSystemDefault" "sceVideoOutSysLatencyMeasureGetLatestLatency"
  "sceVideoOutSysReadCrc64" "sceVideoOutSysSetBusTransfer" "sceVideoOutSysSetColorMode" "sceVideoOutSysSetDimmer"
  "sceVideoOutSysSetDrrPegRefreshRate" "sceVideoOutSysSetOverscanRatio"
  "#+ZuoGRI+U-g" "#-5AIEU9+11g" "#-7inAKRfvfE" "#0y3VgFMy99k" "#1r0tse0IXgU" "#24GHCH4jyzU" "#32RkOEsOvQE" "#3xrSV8U0Hsg"
  "#7ZOVeum-aAg" "#8nnuVJFfTaM" "#96hq3WwT3DE" "#99wK8O6hGtY" "#9ho7J3ihMlg" "#9jqDAT2tPAg" "#B8siTU85n8M" "#BIfepC2zRH4"
  "#DFNafp+tWs8" "#Ek7XQBAkFYA" "#F3cj7Bea07w" "#G0FPxnpizUc" "#IQMqDChUkMM" "#IkyDS23qu4g" "#InORxXcUzR8" "#JDjWoYVTvdk"
  "#Ji+6MtHGDHU" "#JpVPYbAVxRQ" "#KEOpdUvfQHQ" "#LMgBlt8J+8A" "#M4lTPTxoeN0" "#MuM1bZDAvV8" "#N0AyfJuu8-w" "#NyVCSlocu3k"
  "#OWn+sZtXKbg" "#P5a32OulZQk" "#P96+z-0vEqs" "#QLfXO66LPcI" "#RGGakYPkFIo" "#UW7CnswVJFQ" "#VKBIGfxIuAA" "#Wu+K43K3ToE"
  "#XGIE4BsuS6A" "#aB6EqO5VB38" "#d7eh3psk1J8" "#fWJeR0LHh1s" "#gQwfLPPIZQ8" "#iUybgvm4EPM" "#koLWa3yaO-8" "#l-NHggThj7U"
  "#nrZ1di4tauc" "#oNJ4gsibB6c" "#pTxsULu4Nh0" "#q9HFykGcuWU" "#qWRDqFaC9GE" "#rJmjlPlreu4" "#spvjek0G4es" "#tHObJYt1qSM"
  "#udcfTO7aAyM" "#v9gmbZSAovI" "#vXMpe7Murfc" "#wKJpFhCTrX0" "#wZI4fmUJMlw" "#xqlbOlrMbBs" "#yGMBA0AKcgQ" "#yoK0AjkkBkI"
  "#ys239q8VgXY")

;; libSceVideoOutSecondary: these have no known behaviour (the names are unknown)
(defhle-todo "libSceVideoOutSecondary" "#KJWkt9y7YC4" "#s+isXKLpwS0")
