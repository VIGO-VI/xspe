;;;; devsvc.lisp - device services with nothing attached: Bluetooth HID, the device service, keycodes.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; No Bluetooth HID device is attached and none ever connects: the library initializes, takes a
;;;; callback (never called) and the devices a game asks for. The checks and error codes are [ANYPS5]'s
;;;; core/libs/prx/libSceBluetoothHid/Export.cpp (commit 4c882c3: NOT_INITIALIZED #x81540004, INVALID_ARG
;;;; #x81540001, NO_CALLBACK #x81540006, the debug version #x1E); [KYTYPS5] src/libs/libBluetoothHid.cpp
;;;; (commit d3e3251) answers 0 to each without a check. SceBluetoothHidParam (16 bytes): threadParam* at
;;;; 0, reserved (u32, must be 0) at 8. SceBluetoothHidThreadParam (24): priority (s32) at 0, affinity mask
;;;; at 8, reserved (u32) at 16.
;;;;
;;;; The device service (library libSceMbus): initialized, no event pending (0), no device of any class
;;;; ([KYTYPS5] src/libs/libDeviceService.cpp answers 0; the parameter checks, INVALID_ARGUMENT #x809B0080
;;;; and the 112-byte information size are [ANYPS5] core/libs/prx/libSceMbus/Export.cpp). SceDeviceServiceInitParam
;;;; (16): size (u32, 16) at 0, reserved (u32, 0) at 4, threadParam* at 8. The usage filter (6): page,
;;;; minimum, maximum usage (u16 each).
;;;;
;;;; The keyboard type of the input method: 0 for every user ([KYTYPS5] src/libs/libConvertKeycode.cpp;
;;;; AnyPS5 asks the user service for the user's settings, whose keyboard is the default one here).

(in-package :sys.orbis)

(defconstant +bthid-error-invalid-arg+ #x81540001)
(defconstant +bthid-error-not-initialized+ #x81540004)
(defconstant +bthid-error-no-callback+ #x81540006)

(declaim (type u8 *bthid-init* *bthid-callback*))
(defparameter *bthid-init* 0)
(defparameter *bthid-callback* 0)

(defhle "libSceBluetoothHid" "sceBluetoothHidInit" :ret :i32 :args () (setq *bthid-init* 1) 0)
(defhle "libSceBluetoothHid" "sceBluetoothHidDebugGetVersion" :ret :i32 :args () #x1E)

;; the parameter's reserved words must be 0 (AnyPS5 stops at a thread parameter of the game's own: its
;; worker's scheduling is not modelled, nor here, where the callback is never called)
(defhle "libSceBluetoothHid" "sceBluetoothHidRegisterCallback" :ret :i32
  :args ((callback :addr) (data :addr) (param :addr))
  (cond ((= *bthid-init* 0) +bthid-error-not-initialized+)
        ((= callback 0) +bthid-error-invalid-arg+)
        ((and (/= param 0) (/= (mem-read 32 (+ param 8) :le) 0)) +bthid-error-invalid-arg+)
        ((and (/= param 0) (/= (mem-read 64 param :le) 0) (/= (mem-read 32 (+ (mem-read 64 param :le) 16) :le) 0))
         +bthid-error-invalid-arg+)
        (t (setq *bthid-callback* 1) 0)))
(defhle "libSceBluetoothHid" "sceBluetoothHidUnregisterCallback" :ret :i32 :args ()
  (cond ((= *bthid-init* 0) +bthid-error-not-initialized+)
        ((= *bthid-callback* 0) +bthid-error-no-callback+)
        (t (setq *bthid-callback* 0) 0)))
;; the device is looked for; none comes
(defhle "libSceBluetoothHid" "sceBluetoothHidRegisterDevice" :ret :i32 :args ((vendor :u16) (product :u16))
  (cond ((= *bthid-init* 0) +bthid-error-not-initialized+)
        ((= *bthid-callback* 0) +bthid-error-no-callback+)
        (t 0)))
(defhle "libSceBluetoothHid" "sceBluetoothHidUnregisterDevice" :ret :i32 :args ((vendor :u16) (product :u16))
  (if (= *bthid-init* 0) +bthid-error-not-initialized+ 0))

(defhle "libSceBluetoothHid" "sceBluetoothHidParamInitialize" :ret :i32 :args ((param :addr) (thread :addr))
  (if (= param 0)
      +bthid-error-invalid-arg+
      (progn (mem-write 64 param thread :le) (mem-write 32 (+ param 8) 0 :le) 0)))
(defhle "libSceBluetoothHid" "sceBluetoothHidThreadParamInitialize" :ret :i32
  :args ((param :addr) (priority :i32) (affinity :u64))
  (if (= param 0)
      +bthid-error-invalid-arg+
      (progn (mem-write 32 param priority :le) (mem-write 64 (+ param 8) affinity :le)
             (mem-write 32 (+ param 16) 0 :le) 0)))

;;; ---- the device service ------------------------------------------------------------------------------

(defconstant +devsvc-error-invalid-argument+ #x809B0080)

(defun devsvc-answer (infos max count size)
  "no device: COUNT 0 when the information array is well formed"
  (declare (type u64 infos max count size))
  (cond ((or (/= size 112) (logbitp 63 max) (and (/= max 0) (= infos 0))) +devsvc-error-invalid-argument+)
        (t (when (/= count 0) (mem-write 32 count 0 :le)) 0)))

(defhle "libSceMbus" "sceDeviceServiceInitialize" :ret :i32 :args ((mode :i32) (param :addr))
  (if (and (/= param 0) (or (/= (mem-read 32 param :le) 16) (/= (mem-read 32 (+ param 4) :le) 0)))
      +devsvc-error-invalid-argument+
      0))
(defhle "libSceMbus" "sceDeviceServiceTerminate" :ret :i32 :args () 0)
(defhle "libSceMbus" "sceDeviceServiceGetEventState" :ret :i32 :args ((clear :i32)) 0)
(defhle "libSceMbus" "sceDeviceServiceGetGeneration" :ret :i32 :args () 0)
;; the known classes take no filter but #x8001, whose usage range must be ordered; no device: count 0
(defhle "libSceMbus" "sceDeviceServiceQueryDeviceInfo_" :ret :i32
  :args ((class :i32) (filter :addr) (arg2 :i32) (infos :addr) (max :i32) (count :addr) (reserved :addr)
         (size :u32))
  (cond ((= class #x8001)
         (if (or (= filter 0) (> (mem-read 16 (+ filter 2) :le) (mem-read 16 (+ filter 4) :le)))
             +devsvc-error-invalid-argument+
             (devsvc-answer infos max count size)))
        ((or (= class #x1001) (= class #x2001) (= class #x3001) (= class #x4001) (= class #x4002)
             (= class #x5001) (= class #x6001) (= class #x7001) (= class #x9001))
         (if (/= filter 0) +devsvc-error-invalid-argument+ (devsvc-answer infos max count size)))
        (t +devsvc-error-invalid-argument+)))

;;; ---- keycodes --------------------------------------------------------------------------------------------

(defhle "libSceConvertKeycode" "sceConvertKeycodeGetImeKeyboardType" :ret :i32 :args ((user :i32) (type :addr))
  (cond ((= type 0) #x80BC0031)
        ((logbitp 63 user) #x80BC0010)
        (t (mem-write 32 type 0 :le) 0)))
