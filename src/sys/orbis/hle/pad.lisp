;;;; pad.lisp - the controller (libScePad): one DualSense on port 0 of user 1, read from the host's
;;;; pad; its information, settings, trigger effects and vibration (taken, no host effect yet).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; One pad is connected, by Bluetooth, handle +pad-handle+; no special, remote or VR controller is
;;;; open, no DualShock 4, Move or Blaster is connected, no headset is plugged into the pad. Pads come
;;;; from the host (lib/hosts.lisp: host-pad-state, host-pad-axes). Arguments, results, layouts and
;;;; error codes as shadPS4's src/core/libraries/pad [SHADPS4], [ANYPS5] core/libs/prx/libScePad
;;;; (Export.cpp, include/Pad.hpp) and [KYTYPS5] src/libs/libPad.cpp, controller.cpp, padVr.cpp. Some
;;;; NIDs are of names that end in "_nid_postfix" (AnyPS5's export names): they answer as the function
;;;; of the name without it.

(in-package :sys.orbis)

;;; OrbisPadData (120 bytes): buttons u32 at 0, left stick x y at 4, right at 6, L2 R2 at 8, the
;;; orientation quaternion at 12 (w = 1.0 at 24), acceleration at 28, angular velocity at 40, touch data
;;; at 52, connected at 76, timestamp at 80, the extension unit at 88, connected count at 104. The
;;; host's buttons (hosts.lisp: the DualShock's order, as the PS3's) are the PS4's bit for bit from L3
;;; to Square (bit 1..15); select is the touch pad's click

(defconstant +pad-handle+ 1)
(defconstant +pad-data-size+ 120)

(defun pad-buttons (s)
  (declare (type u64 s))
  (logior (logand s #xFFFE) (if (logbitp 0 s) #x100000 0)))

(defun pad-fill (out)
  (declare (type u64 out))
  (let ((s (host-pad-state 0)) (axes (host-pad-axes 0)))
    (dotimes (i 15) (mem-write 64 (+ out (* 8 i)) 0 :le))
    (mem-write 32 out (pad-buttons s) :le)
    ;; axes: right x, right y, left x, left y from the top byte
    (mem-write 8 (+ out 4) (ldb (byte 8 8) axes)) (mem-write 8 (+ out 5) (ldb (byte 8 0) axes))
    (mem-write 8 (+ out 6) (ldb (byte 8 24) axes)) (mem-write 8 (+ out 7) (ldb (byte 8 16) axes))
    (mem-write 8 (+ out 8) (if (logbitp 8 s) 255 0)) (mem-write 8 (+ out 9) (if (logbitp 9 s) 255 0))
    (mem-write 32 (+ out 24) #x3F800000 :le)
    (mem-write 8 (+ out 76) (if (logbitp 32 s) 1 0))
    (mem-write 64 (+ out 80) (guest-usec) :le)
    (mem-write 8 (+ out 104) 1)
    nil))

;; initialized by scePadInit; the handle of the one pad is +pad-handle+ whatever is opened (the port type,
;; the user, a second opening: not checked)
(declaim (type u8 *pad-init*))
(defparameter *pad-init* 0)
(defhle "libScePad" "scePadInit" () (setq *pad-init* 1) 0)
(defhle "libScePad" "scePadOpen" (user type index param) +pad-handle+)
(defhle "libScePad" "scePadOpenExt" (user type index param) +pad-handle+)
(defhle "libScePad" "scePadGetHandle" (user type index) +pad-handle+)
(defhle "libScePad" "scePadClose" (handle) 0)
(defhle "libScePad" "scePadReadState" (handle out) (pad-fill out) 0)
;; scePadRead: up to NUM samples, the newest; one here
(defhle "libScePad" "scePadRead" (handle out num) (if (= num 0) 0 (progn (pad-fill out) 1)))
(defhle "libScePad" "scePadSetMotionSensorState" (handle on) 0)
(defhle "libScePad" "scePadSetLightBar" (handle color) 0)
(defhle "libScePad" "scePadResetLightBar" (handle) 0)
(defhle "libScePad" "scePadSetVibration" (handle param) 0)
(defhle "libScePad" "scePadResetOrientation" (handle) 0)
(defhle "libScePad" "scePadSetTiltCorrectionState" (handle on) 0)
(defhle "libScePad" "scePadSetAngularVelocityDeadbandState" (handle on) 0)
;; The DualSense's adaptive triggers and vibration mode are taken (no host effect yet) and no trigger
;; effect ever runs: its state (ScePadTriggerEffectState: two s32, L2 then R2) is 0, off; the pad is
;; the console's own, not a remote play one (bool). Checks and codes as [KYTYPS5] src/libs/controller.cpp
;; and libPad.cpp (PadCheckHandle: the open handle; the trigger effect parameter, 120 bytes, not read)
(defconstant +pad-error-invalid-arg+ #x80920001)
(defconstant +pad-error-invalid-handle+ #x80920003)
(defmacro define-pad-call (name params &body body)
  `(defhle "libScePad" ,name (handle ,@params)
     (cond ((/= (wrap 32 handle) +pad-handle+) +pad-error-invalid-handle+)
           ,@body)))
(define-pad-call "scePadSetTriggerEffect" (param)
  ((= param 0) +pad-error-invalid-arg+)
  (t 0))
(define-pad-call "scePadSetVibrationMode" (mode)
  (t 0))
(define-pad-call "scePadGetTriggerEffectState" (info)
  ((= info 0) +pad-error-invalid-arg+)
  (t (mem-write 64 info 0 :le) 0))
(define-pad-call "scePadIsRemoteController" (out)
  ((= out 0) +pad-error-invalid-arg+)
  (t (mem-write 8 out 0) 0))
;; OrbisPadControllerInformation: touch pad 1920x943 (pixel density 44.86 dots/mm), connection type 0
;; (local), one connection, connected, device class 0 (standard), dead zones 13
(defhle "libScePad" "scePadGetControllerInformation" (handle out)
  (dotimes (i 4) (mem-write 64 (+ out (* 8 i)) 0 :le))
  (mem-write 32 out #x42337AE1 :le)            ; 44.86f
  (mem-write 16 (+ out 4) 1920 :le) (mem-write 16 (+ out 6) 943 :le)
  (mem-write 8 (+ out 8) 0) (mem-write 8 (+ out 9) 1) (mem-write 8 (+ out 10) 1)
  (mem-write 8 (+ out 11) 13) (mem-write 8 (+ out 12) 13)
  0)

;; The PS5's device classes (KytyPS5's libPad.cpp [KYTYPS5]): the extended information (20 bytes) all
;; zero, a standard pad; the class data (24 bytes) of a pad's data: class 0 (standard), valid when it
;; is connected (76); a payload of its own (its length at 107, the bytes at 108) is class -1 with
;; up to 12 of them (length at 8, bytes at 12)
(defhle "libScePad" "scePadDeviceClassGetExtendedInformation" (handle info)
  (if (= info 0)
      #x80920001
      (progn (dotimes (i 5) (mem-write 32 (+ info (* 4 i)) 0 :le)) 0)))
(defhle "libScePad" "scePadDeviceClassParseData" (handle data cd)
  (if (or (= data 0) (= cd 0))
      #x80920001
      (let ((n (min 12 (mem-read 8 (+ data 107)))))
        (dotimes (i 3) (mem-write 64 (+ cd (* 8 i)) 0 :le))
        (mem-write 8 (+ cd 4) (mem-read 8 (+ data 76)))
        (when (> n 0)
          (mem-write 32 cd #xFFFFFFFF :le) (mem-write 8 (+ cd 8) n)
          (dotimes (i n) (mem-write 8 (+ cd 12 i) (mem-read 8 (+ data 108 i)))))
        0)))

;;; ---- the rest of what the references describe -----------------------------------------------------

(defconstant +pad-error-already-opened+ #x80920004)
(defconstant +pad-error-not-initialized+ #x80920005)
(defconstant +pad-error-device-not-connected+ #x80920007)

(defun pad-known-p (handle) (declare (type u64 handle)) (= (wrap 32 handle) +pad-handle+))
;; a call on an open pad: NOT_INITIALIZED, the output null (OUT; 1 when there is none), the handle,
;; then BODY
(defmacro define-pad-query (name params out &body body)
  `(defhle "libScePad" ,name (handle ,@params)
     (cond ((= *pad-init* 0) +pad-error-not-initialized+)
           ((= ,out 0) +pad-error-invalid-arg+)
           ((not (pad-known-p handle)) +pad-error-invalid-handle+)
           (t ,@body))))
;; a call that checks only the handle
(defmacro define-pad-handle-call (name params value)
  `(defhle "libScePad" ,name (handle ,@params)
     (if (pad-known-p handle) ,value +pad-error-invalid-handle+)))
;; what follows a call's checks is not described: said on the log, 0
(defmacro pad-undescribed (name)
  `(progn (say 1 ,(format nil "pad: ~A: what follows the checks is not described" name)) 0))

;; the PadData of no pad: sticks centred, orientation w and acceleration y 1.0
(defun pad-default-data (out)
  (declare (type u64 out))
  (guest-zero (wrap 32 out) +pad-data-size+)
  (dotimes (i 4) (mem-write 8 (+ out 4 i) #x80))
  (mem-write 32 (+ out 24) #x3F800000 :le) (mem-write 32 (+ out 32) #x3F800000 :le)
  nil)

(defhle "libScePad" "scePadInit_nid_postfix" () (setq *pad-init* 1) 0)
(defhle "libScePad" "scePadOpen_nid_postfix" (user type index param) +pad-handle+)
(define-pad-handle-call "scePadClose_nid_postfix" () 0)
;; (handle data num): 1 to 64 samples asked, the newest given
(defhle "libScePad" "scePadRead_nid_postfix" (handle out num)
  (cond ((= *pad-init* 0) +pad-error-not-initialized+)
        ((or (= out 0) (< (wrap 32 num) 1) (> (wrap 32 num) 64)) +pad-error-invalid-arg+)
        ((not (pad-known-p handle)) +pad-error-invalid-handle+)
        (t (pad-fill out) 1)))
;; PadInfo (#x59 bytes): the most pads (4) at 0, those connected at 1 (and remote ones at 2), then eight
;; of {port, status, device type (3: DualSense), connection type (2: Bluetooth), Bluetooth address[6]}
;; from 5: port 0, the address [ANYPS5]'s DC:8C:37:51:01:F4
(defhle "libScePad" "scePadGetInfo_nid_postfix" (info)
  (if (= info 0)
      +pad-error-invalid-arg+
      (progn (guest-zero (wrap 32 info) #x59)
             (mem-write 8 info 4) (mem-write 8 (+ info 1) 1)
             (mem-write 8 (+ info 6) 1) (mem-write 8 (+ info 7) 3) (mem-write 8 (+ info 8) 2)
             (let ((mac #xF40151378CDC))
               (dotimes (i 6) (mem-write 8 (+ info 9 i) (ldb (byte 8 (* 8 i)) mac))))
             0)))

(define-pad-query "scePadGetControllerBusType" (out) out (mem-write 32 out 2 :le) 0)      ; Bluetooth
(define-pad-query "scePadGetControllerType" (out) out (mem-write 32 out 2 :le) 0)         ; DualSense
(define-pad-query "scePadGetJackState" (out) out (mem-write 32 out 0 :le) 0)              ; nothing plugged
(define-pad-query "scePadGetAccessibilityControllerState" (out) out (mem-write 32 out 0 :le) 0)
(define-pad-query "scePadSetVolumeGain" (gain) gain 0)
(define-pad-query "scePadSetVibrationForce" (param) param 0)
(define-pad-query "scePadDisableTriggerEffect" (disabled) 1 0)
;; PadContainerIdInformation: its size (0) and an empty id
(define-pad-query "scePadGetContainerIdInformation" (info) info
  (mem-write 32 info 0 :le) (mem-write 8 (+ info 4) 0) 0)
(define-pad-query "scePadIsControllerUpdateRequired" () 1 0)
(define-pad-query "scePadIsSupportedAudioFunction" () 1 1)
;; (handle path): the pad's audio out path 0 to 4
(defhle "libScePad" "scePadSetAudioOutPath" (handle path)
  (cond ((= *pad-init* 0) +pad-error-not-initialized+)
        ((> (wrap 32 path) 4) +pad-error-invalid-arg+)
        ((not (pad-known-p handle)) +pad-error-invalid-handle+)
        (t 0)))
(define-pad-handle-call "scePadDisableVibration" (disabled) 0)
(define-pad-handle-call "scePadSetLightBarBaseBrightness" (brightness) 0)
(define-pad-handle-call "scePadIsLightBarBaseBrightnessControllable" () 1)
;; the motion sensor's position and timer unit, the Bluetooth address, a special pad's sphere: the
;; pad does not report them (DEVICE_NOT_CONNECTED; the timer unit 0.0 written first)
(defmacro define-pad-not-reported (name)
  `(defhle "libScePad" ,name (handle out)
     (cond ((= *pad-init* 0) +pad-error-not-initialized+)
           ((= out 0) +pad-error-invalid-arg+)
           ((not (pad-known-p handle)) +pad-error-invalid-handle+)
           (t +pad-error-device-not-connected+))))
(define-pad-not-reported "scePadGetMotionSensorPosition")
(define-pad-not-reported "scePadGetBluetoothAddress")
(defhle "libScePad" "scePadGetMotionTimerUnit" (handle out)
  (cond ((= *pad-init* 0) +pad-error-not-initialized+)
        ((= out 0) +pad-error-invalid-arg+)
        (t (mem-write 32 out 0 :le)
           (if (pad-known-p handle) +pad-error-device-not-connected+ +pad-error-invalid-handle+))))
;; (handle float*): a special pad's; none is open
(defhle "libScePad" "scePadGetSphereRadius" (handle out)
  (cond ((= *pad-init* 0) +pad-error-not-initialized+)
        ((= out 0) +pad-error-invalid-arg+)
        (t +pad-error-invalid-handle+)))
;; (handle data unique): no Leonardo (access controller) data: the 24 bytes cleared, then INVALID_HANDLE
(defhle "libScePad" "scePadParseUniqueDataLeonardo" (handle data unique)
  (cond ((= *pad-init* 0) +pad-error-not-initialized+)
        ((or (= data 0) (= unique 0)) +pad-error-invalid-arg+)
        (t (guest-zero (wrap 32 unique) 24) +pad-error-invalid-handle+)))
;; (handle port-type): open, and of that port type (0, standard)
(defhle "libScePad" "scePadIsValidHandle" (handle type)
  (if (and (= *pad-init* 1) (pad-known-p handle) (= (wrap 32 type) 0)) 1 0))
(defhle "libScePad" "scePadIsMoveReproductionModel" (handle)
  (if (= *pad-init* 0) +pad-error-not-initialized+ 0))
(defhle "libScePad" "scePadIsBlasterConnected" (handle) 0)
(defhle "libScePad" "scePadIsDS4Connected" (handle) 0)
(defhle "libScePad" "scePadIsMoveConnected" (handle) 0)
(defhle "libScePad" "scePadEnableExtensionPort" (enabled) 0)
(defhle "libScePad" "scePadSetProcessPrivilege" (privilege) 0)
(defhle "libScePad" "scePadSetVibrationTriggerEffectWeakWhileEmbeddedMicInUse" (enabled) 0)
;; (port-type): 0, 1 or 2
(defhle "libScePad" "scePadResetLightBarAllByPortType" (type)
  (if (> (wrap 32 type) 2) +pad-error-invalid-arg+ 0))
(defhle "libScePad" "scePadResetLightBarAll" () 0)
(declaim (type u8 *pad-particular*))
(defparameter *pad-particular* 0)
(defhle "libScePad" "scePadSetParticularMode" (mode) (setq *pad-particular* (if (= (wrap 8 mode) 0) 0 1)) 0)
(defhle "libScePad" "scePadGetParticularMode" ()
  (if (= *pad-init* 0) +pad-error-not-initialized+ *pad-particular*))
(defhle "libScePad" "scePadUnknown_n3kSX62fgNo" () (if (= *pad-init* 0) +pad-error-not-initialized+ 0))
;; (buffer a1 a2 size ...): the SIZE bytes (1 to #x1000) at BUFFER (from #x10000) cleared, as [KYTYPS5]
(defhle "libScePad" "#n3kSX62fgNo" (buf a1 a2 size)
  (when (and (>= buf #x10000) (> size 0) (<= size #x1000)) (guest-zero (wrap 32 buf) (wrap 32 size)))
  0)
(defhle "libScePad" "scePadGetExtControllerInformation" (handle info)
  (cond ((= *pad-init* 0) +pad-error-not-initialized+)
        ((pad-known-p handle) 0)
        (t +pad-error-invalid-handle+)))
;; (port data): a port's data read inside the system; before scePadInit the data of no pad
(defhle "libScePad" "scePadGetDataInternal" (port out)
  (cond ((= out 0) +pad-error-invalid-arg+)
        ((= *pad-init* 0) (pad-default-data out) +pad-error-not-initialized+)
        ((>= (wrap 8 port) 4) +pad-error-invalid-arg+)
        ((= (wrap 8 port) 0) (pad-fill out) 0)
        (t (guest-zero (wrap 32 out) +pad-data-size+) +pad-error-invalid-arg+)))

;; Checks made, then not described ([ANYPS5] stops at NotImplemented): the update data's size (u64 at 0)
;; #x8000; OpenExt2's parameter of #x10 bytes; a port type 0 or 2
(defmacro define-pad-update (name)
  `(defhle "libScePad" ,name (device data)
     (cond ((= *pad-init* 0) +pad-error-not-initialized+)
           ((or (= data 0) (/= (mem-read 64 data :le) #x8000)) +pad-error-invalid-arg+)
           (t (pad-undescribed ,name)))))
(define-pad-update "scePadBondUpdateSendData")
(define-pad-update "scePadControllerUpdateSendData")
(defhle "libScePad" "scePadControllerUpdateIsUpdateNeeded2" (device version status)
  (cond ((= status 0) +pad-error-invalid-arg+)
        (t (mem-write 16 status 0 :le)
           (if (= version 0) +pad-error-invalid-arg+ (pad-undescribed "scePadControllerUpdateIsUpdateNeeded2")))))
(defhle "libScePad" "scePadGetActiveTime" (handle type out)
  (cond ((= *pad-init* 0) +pad-error-not-initialized+)
        ((= out 0) +pad-error-invalid-arg+)
        (t (mem-write 64 out 0 :le)
           (if (pad-known-p handle) (pad-undescribed "scePadGetActiveTime") +pad-error-invalid-handle+))))
(defhle "libScePad" "scePadGetDeviceId" (handle out)
  (cond ((= *pad-init* 0) +pad-error-not-initialized+)
        ((= out 0) +pad-error-invalid-arg+)
        (t (mem-write 32 out #xFFFFFFFF :le)
           (if (pad-known-p handle) (pad-undescribed "scePadGetDeviceId") +pad-error-invalid-handle+))))
(defhle "libScePad" "scePadGetInfoByPortType" (type info)
  (cond ((= info 0) +pad-error-invalid-arg+)
        ((= *pad-init* 0) +pad-error-not-initialized+)
        ((/= (logand (wrap 32 type) (lognot 2)) 0) +pad-error-invalid-arg+)
        (t (pad-undescribed "scePadGetInfoByPortType"))))
(defhle "libScePad" "scePadOpenExt2" (user size param)
  (cond ((= *pad-init* 0) +pad-error-not-initialized+)
        ((or (/= (wrap 32 size) #x10) (= param 0)) +pad-error-invalid-arg+)
        (t (pad-undescribed "scePadOpenExt2"))))
(defhle "libScePad" "scePadReadStateExt" (handle data)
  (cond ((= data 0) +pad-error-invalid-arg+)
        ((= *pad-init* 0) +pad-error-not-initialized+)
        ((not (pad-known-p handle)) +pad-error-invalid-handle+)
        (t (pad-undescribed "scePadReadStateExt"))))

;;; ---- the PS VR2 Sense controllers: none is open ([KYTYPS5] padVr.cpp; handles #x10 left, #x11 right)

(defhle "libScePad" "scePadVrControllerReadState" (handle data)
  (cond ((not (or (= (wrap 32 handle) #x10) (= (wrap 32 handle) #x11))) +pad-error-invalid-handle+)
        ((= data 0) +pad-error-invalid-arg+)
        (t +pad-error-invalid-handle+)))
(defhle "libScePad" "scePadVrControllerGetDeviceInformation" (handle info)
  (cond ((= *pad-init* 0) +pad-error-not-initialized+)
        ((= info 0) +pad-error-invalid-arg+)
        (t +pad-error-invalid-handle+)))
;; (handle mode): modes 1 to 5
(defhle "libScePad" "scePadVrControllerSetVibrationMode" (handle mode)
  (cond ((= *pad-init* 0) +pad-error-not-initialized+)
        ((or (< (wrap 32 mode) 1) (> (wrap 32 mode) 5)) +pad-error-invalid-arg+)
        (t +pad-error-invalid-handle+)))
(defhle "libScePad" "scePadVrControllerSetTriggerEffects" (left right param) +pad-error-invalid-handle+)
(defmacro define-pad-vr-trigger-state (name)
  `(defhle "libScePad" ,name (left right info)
     (cond ((= *pad-init* 0) +pad-error-not-initialized+)
           ((= info 0) +pad-error-invalid-arg+)
           (t +pad-error-invalid-handle+))))
(define-pad-vr-trigger-state "scePadVrControllerGetTriggerEffectState")
(define-pad-vr-trigger-state "scePadVrControllerGetTriggerEffectStates")

;;; ---- no known behaviour -----------------------------------------------------------------------------
;;; Neither reference describes these (AnyPS5 says only NotImplemented; "#" names: NIDs whose names are
;;; not known): each logs its name at its first call and returns 0.

(defhle-todo "libScePad"
  "scePadAstonGetDeviceInformation" "scePadBondUpdateGetReconnectStatus" "scePadBondUpdateGetStatus"
  "scePadBondUpdateInit" "scePadBondUpdateIsReady" "scePadBondUpdateResetBond" "scePadBondUpdateStart"
  "scePadBondUpdateTerm" "scePadConnectPort" "scePadControllerUpdateGetReconnectStatus"
  "scePadControllerUpdateGetStatus" "scePadControllerUpdateInit" "scePadControllerUpdateIsReady"
  "scePadControllerUpdateResetController" "scePadControllerUpdateStart" "scePadControllerUpdateTerm"
  "scePadDeviceOpen" "scePadDisableActiveProfileChange" "scePadDisableActiveProfileChangeByDeviceId"
  "scePadDisableDataConversion" "scePadDisableTrackingLedBatterySaver" "scePadDisableTransportButtons"
  "scePadDisconnectDevice" "scePadDisconnectPort" "scePadEnableAutoDetect" "scePadEnableControllerIndicator"
  "scePadEnablePlayPauseEmulation" "scePadEnableProfileIndicator" "scePadEnablePs4CompatibleMode"
  "scePadEnableSpecificDeviceClass" "scePadEnableUsbConnection" "scePadGetActiveProfileInfo"
  "scePadGetAstonModel" "scePadGetCapability" "scePadGetControllerIdleCount"
  "scePadGetControllerTypeLeonardo" "scePadGetDeviceInfo" "scePadGetExtensionUnitInfo"
  "scePadGetFeatureReport" "scePadGetFeatureReport2" "scePadGetIdleCount"
  "scePadGetLicenseControllerInformation" "scePadGetLotusIrCodeSetResult" "scePadGetProfileEditMode"
  "scePadGetProfileEditModeLeonardo" "scePadGetProfileHunt" "scePadGetProfileInfo" "scePadGetProfileLeonardo"
  "scePadGetSavedSettingInfo" "scePadGetSelectButtonCustomizeMode" "scePadGetTelemetryInfo"
  "scePadGetTriggerEffectInternalState" "scePadGetUsbDetectionState" "scePadGetVersionInfo"
  "scePadInternalSetAssignLed" "scePadIsChargingCableConnected" "scePadIsCoPilot" "scePadIsInitialUserHandle"
  "scePadLastLotusButtonData" "scePadMbusInit" "scePadMbusTerm" "scePadOutputReport"
  "scePadReadAstonForTracker" "scePadReadBlasterForTracker" "scePadReadExt" "scePadReadForTracker"
  "scePadReadHistory" "scePadRegisterCollaboInputMgrProcess" "scePadRemoteControlInsertData"
  "scePadRemoteControlInsertDataForAston" "scePadResetHunt" "scePadResetLeonardo"
  "scePadResetOrientationForTracker" "scePadSetActiveProfileSlot"
  "scePadSetAngularVelocityBiasCorrectionState" "scePadSetAutoPowerOffCount" "scePadSetButtonRemappingInfo"
  "scePadSetConnection" "scePadSetControllerTypeLeonardo" "scePadSetExtensionReport" "scePadSetFeatureReport"
  "scePadSetFeatureReport2" "scePadSetForceIntercepted" "scePadSetIsCoPilot" "scePadSetLightBarBlinking"
  "scePadSetLightBarForTracker" "scePadSetLoginUserNumber" "scePadSetLotusDisableIrKey"
  "scePadSetLotusEnableIrKey" "scePadSetLotusIrCodeSetData" "scePadSetLotusIrCodeSetEnd"
  "scePadSetLotusIrCodeSetStart" "scePadSetMuteLed" "scePadSetPS4BcVibrationMode" "scePadSetPowerSavingState"
  "scePadSetProcessFocus" "scePadSetProcessPrivilegeOfButtonRemapping" "scePadSetProfileEditMode"
  "scePadSetProfileHunt" "scePadSetProfileIndicatorAnimation" "scePadSetProfileLeonardo"
  "scePadSetSavedSettingInfo" "scePadSetSelectButtonCustomizeMode" "scePadSetShareButtonMaskForRemotePlay"
  "scePadSetStickTriggerTuningMode" "scePadSetStickTuningParam" "scePadSetToggleAllReleaseLeonardo"
  "scePadSetTriggerEffectExt" "scePadSetTriggerEffectStrength" "scePadSetTriggerTuningParam"
  "scePadSetUserColor" "scePadSetUserNumber" "scePadSetVibrationRawStrength" "scePadSetVibrationStrength"
  "scePadSetVirtualDeviceComponentInformation" "scePadSetVrTrackingMode" "scePadShareOutputData"
  "scePadShareOutputDataWithFunctionType" "scePadStartRecording" "scePadStopRecording"
  "scePadSwitchConnection" "scePadUiReadState" "scePadUiReadStateForTuning" "scePadVertualDeviceAddDevice"
  "scePadVirtualDeviceAddDevice" "scePadVirtualDeviceDeleteDevice"
  "scePadVirtualDeviceDisableButtonRemapping" "scePadVirtualDeviceGetRemoteSetting"
  "scePadVirtualDeviceInsertData" "scePadVirtualDeviceInsertTriggerInternalState"
  "scePadVirtualDeviceInsertTriggerState" "scePadVirtualDeviceSetTriggerEffectSetting"
  "scePadVrControllerGetPhysicalUsbConnectionStatus" "scePadVrControllerRead"
  "scePadVrControllerReadCombinedState" "scePadVrControllerSetTriggerEffect" "scePadVrControllerSetVibration"
  "#1YXygubV1Gc" "#710T88tQmn4" "#7xA+hFtvBCA" "#FlTOSPI5cnk" "#KY0hSB+Uyfo" "#Ql4q5ePNaw0" "#WH0f85fU998"
  "#XFqNcPu1meI" "#eqldkyw7GAo" "#ickjfjk9okM" "#oARLr0ca9N8" "#ovL0DogAAww" "#qJgegDoE0g8" "#s7DjmajUf0I"
  "#vtIU85W8xpY")
