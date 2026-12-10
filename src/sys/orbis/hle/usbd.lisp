;;;; usbd.lisp - libSceUsbd (libusb's interface on the console) with no USB device attached.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; No device is attached: the device list is empty ([KYTYPS5] src/libs/libUsbd.cpp gives 0 devices;
;;;; [ANYPS5] core/libs/prx/libSceUsbd/Export.cpp, commit 4c882c3, its empty list when it has no libusb
;;;; context), so the guest has no device or handle that is one. A call on one answers INVALID_ARG when it
;;;; is null (as AnyPS5) and NO_DEVICE otherwise (AnyPS5 stops: "not returned by sceUsbdGetDeviceList";
;;;; libusb's own answer for a device gone, *unverified*). Events never come: a wait with a timeout
;;;; sleeps for it on the guest's clock and answers as libusb on a timeout; one without waits for ever.
;;;; The transfers are the guest's structures, filled as libusb fills them.
;;;;
;;;; Errors are libusb's (-N) as #x80240000 + N (AnyPS5's ToGuestError): INVALID_ARG #x80240002, NO_DEVICE
;;;; #x80240004, NOT_FOUND #x80240005. SceUsbdTimeval: seconds, microseconds (s64). SceUsbdTransfer
;;;; (AnyPS5's include/Api.hpp): deviceHandle at 0, flags at 8, endpoint at 9, type at 10 (0 control, 1
;;;; isochronous, 2 bulk, 3 interrupt), timeout (u32) at 12, status at 16, length at 20, actualLength at
;;;; 24, callback at 32, userData at 40, buffer at 48, numIsoPackets at 56, the packets (length,
;;;; actualLength, status: 12 bytes each) from 60. A control transfer's buffer starts with the 8-byte setup.

(in-package :sys.orbis)

(defconstant +usbd-error-invalid-arg+ #x80240002)
(defconstant +usbd-error-no-device+ #x80240004)
(defconstant +usbd-error-not-found+ #x80240005)

(declaim (type u64 *usbd-init* *usbd-empty* *usbd-events*))
(defparameter *usbd-init* 0)       ; Init's count
(defparameter *usbd-empty* 0)      ; the empty device list (a NULL entry)
(defparameter *usbd-events* 0)     ; the thread holding the event lock + 1, 0 none

(defhle "libSceUsbd" "sceUsbdInit" () (setq *usbd-init* (+ *usbd-init* 1)) 0)
(defhle "libSceUsbd" "sceUsbdExit" () (when (> *usbd-init* 0) (setq *usbd-init* (- *usbd-init* 1))) 0)

(defhle "libSceUsbd" "sceUsbdGetDeviceList" (list)
  (if (= list 0)
      +usbd-error-invalid-arg+
      (progn (when (= *usbd-empty* 0) (setq *usbd-empty* (kmem-alloc 16 16)))
             (mem-write 64 list *usbd-empty* :le)
             0)))
(defhle "libSceUsbd" "sceUsbdFreeDeviceList" (list unref) 0)

;; a call on a device or a handle: none is attached
(defmacro define-usbd-device-call (name params &body before)
  `(defhle "libSceUsbd" ,name (dev ,@params)
     (if (= dev 0) +usbd-error-invalid-arg+ (progn ,@before +usbd-error-no-device+))))
(define-usbd-device-call "sceUsbdOpen" (handle) (when (/= handle 0) (mem-write 64 handle 0 :le)))
(define-usbd-device-call "sceUsbdAttachKernelDriver" (interface))
(define-usbd-device-call "sceUsbdDetachKernelDriver" (interface))
(define-usbd-device-call "sceUsbdKernelDriverActive" (interface))
(define-usbd-device-call "sceUsbdCheckConnected" ())
(define-usbd-device-call "sceUsbdClaimInterface" (interface))
(define-usbd-device-call "sceUsbdReleaseInterface" (interface))
(define-usbd-device-call "sceUsbdSetInterfaceAltSetting" (interface alternate))
(define-usbd-device-call "sceUsbdResetDevice" ())
(define-usbd-device-call "sceUsbdSetConfiguration" (configuration))
(define-usbd-device-call "sceUsbdGetConfiguration" (configuration))
(define-usbd-device-call "sceUsbdClearHalt" (endpoint))
(define-usbd-device-call "sceUsbdControlTransfer" (type request value index data))
(define-usbd-device-call "sceUsbdBulkTransfer" (endpoint data length transferred)
  (when (/= transferred 0) (mem-write 32 transferred 0 :le)))
(define-usbd-device-call "sceUsbdInterruptTransfer" (endpoint data length transferred)
  (when (/= transferred 0) (mem-write 32 transferred 0 :le)))
(define-usbd-device-call "sceUsbdGetStringDescriptor" (index language data length))
(define-usbd-device-call "sceUsbdGetStringDescriptorAscii" (index data length))
(define-usbd-device-call "sceUsbdGetDescriptor" (type index data length))
(define-usbd-device-call "sceUsbdGetDeviceDescriptor" (descriptor))
(define-usbd-device-call "sceUsbdGetActiveConfigDescriptor" (config) (when (/= config 0) (mem-write 64 config 0 :le)))
(define-usbd-device-call "sceUsbdGetConfigDescriptor" (index config) (when (/= config 0) (mem-write 64 config 0 :le)))
(define-usbd-device-call "sceUsbdGetConfigDescriptorByValue" (value config) (when (/= config 0) (mem-write 64 config 0 :le)))
(define-usbd-device-call "sceUsbdGetMaxPacketSize" (endpoint))
(define-usbd-device-call "sceUsbdGetMaxIsoPacketSize" (endpoint))
;; the device's numbers and speed: 0 (unknown); its handle's device none; a reference the same device
(defhle "libSceUsbd" "sceUsbdGetBusNumber" (dev) 0)
(defhle "libSceUsbd" "sceUsbdGetDeviceAddress" (dev) 0)
(defhle "libSceUsbd" "sceUsbdGetDeviceSpeed" (dev) 0)
(defhle "libSceUsbd" "sceUsbdGetDevice" (handle) 0)
(defhle "libSceUsbd" "sceUsbdRefDevice" (dev) dev)
(defhle "libSceUsbd" "sceUsbdUnrefDevice" (dev) 0)
(defhle "libSceUsbd" "sceUsbdClose" (handle) 0)
(defhle "libSceUsbd" "sceUsbdFreeConfigDescriptor" (config) 0)
(defhle "libSceUsbd" "sceUsbdOpenDeviceWithVidPid" (vendor product) 0)

;;; ---- transfers ----------------------------------------------------------------------------------

(defun usbd-transfer-size (n) (declare (type u64 n)) (logand (+ 60 (* 12 n) 15) (lognot 15)))

(defhle "libSceUsbd" "sceUsbdAllocTransfer" (iso)
  (if (logbitp 31 iso)
      0
      (let ((t0 (kmem-alloc (usbd-transfer-size (wrap 32 iso)) 16)))
        (declare (type u64 t0))
        (when (/= t0 0) (mem-write 32 (+ t0 56) iso :le))
        t0)))
;; given back by the size its packets' count says (the count a FillIsoTransfer set is at most the one allocated)
(defhle "libSceUsbd" "sceUsbdFreeTransfer" (t0)
  (when (/= t0 0)
    (let ((n (mem-read 32 (+ t0 56) :le)) (done 0))
      (declare (type u64 n done))
      (dotimes (k 64)
        (when (= done 0) (setq done (kmem-free t0 (usbd-transfer-size (+ n k)) 0))))))
  0)

(defun usbd-fill (t0 dev endpoint type buffer length callback data timeout)
  (declare (type u64 t0 dev endpoint type buffer length callback data timeout))
  (when (/= t0 0)
    (mem-write 64 t0 dev :le) (mem-write 8 (+ t0 9) endpoint) (mem-write 8 (+ t0 10) type)
    (mem-write 32 (+ t0 12) timeout :le) (mem-write 64 (+ t0 48) buffer :le) (mem-write 32 (+ t0 20) length :le)
    (mem-write 64 (+ t0 40) data :le) (mem-write 64 (+ t0 32) callback :le))
  0)

(defhle "libSceUsbd" "sceUsbdFillInterruptTransfer" (t0 dev endpoint buffer length callback)
  (usbd-fill t0 dev endpoint 3 buffer length callback (stack-arg 0) (wrap 32 (stack-arg 1))))
(defhle "libSceUsbd" "sceUsbdFillBulkTransfer" (t0 dev endpoint buffer length callback)
  (usbd-fill t0 dev endpoint 2 buffer length callback (stack-arg 0) (wrap 32 (stack-arg 1))))
(defhle "libSceUsbd" "sceUsbdFillIsoTransfer" (t0 dev endpoint buffer length n)
  (when (/= t0 0) (mem-write 32 (+ t0 56) n :le))
  (usbd-fill t0 dev endpoint 1 buffer length (stack-arg 0) (stack-arg 1) (wrap 32 (stack-arg 2))))
(defhle "libSceUsbd" "sceUsbdFillControlTransfer" (t0 dev buffer callback data timeout)
  (usbd-fill t0 dev 0 0 buffer (if (= buffer 0) 0 (+ 8 (mem-read 16 (+ buffer 6) :le))) callback data (wrap 32 timeout)))
;; the setup packet: requestType, request, value, index, length (little-endian)
(defhle "libSceUsbd" "sceUsbdFillControlSetup" (buffer type request value index length)
  (when (/= buffer 0)
    (mem-write 8 buffer type) (mem-write 8 (+ buffer 1) request) (mem-write 16 (+ buffer 2) value :le)
    (mem-write 16 (+ buffer 4) index :le) (mem-write 16 (+ buffer 6) length :le))
  0)
(defhle "libSceUsbd" "sceUsbdControlTransferGetSetup" (t0) (if (= t0 0) 0 (mem-read 64 (+ t0 48) :le)))
(defhle "libSceUsbd" "sceUsbdControlTransferGetData" (t0)
  (let ((b (if (= t0 0) 0 (mem-read 64 (+ t0 48) :le)))) (declare (type u64 b)) (if (= b 0) 0 (+ b 8))))
(defhle "libSceUsbd" "sceUsbdSetIsoPacketLengths" (t0 length)
  (when (/= t0 0)
    (dotimes (k (mem-read 32 (+ t0 56) :le)) (mem-write 32 (+ t0 60 (* 12 k)) length :le)))
  0)
;; packet K's place in the buffer: after the lengths of those before it, inside the transfer's length
(defhle "libSceUsbd" "sceUsbdGetIsoPacketBuffer" (t0 k)
  (if (= t0 0)
      0
      (let ((n (mem-read 32 (+ t0 56) :le)) (b (mem-read 64 (+ t0 48) :le)) (len (mem-read 32 (+ t0 20) :le))
            (off 0))
        (declare (type u64 n b len off))
        (if (or (logbitp 31 n) (>= (wrap 32 k) n) (= b 0) (logbitp 31 len))
            0
            (progn (dotimes (i (wrap 32 k)) (setq off (+ off (mem-read 32 (+ t0 60 (* 12 i)) :le))))
                   (if (> (+ off (mem-read 32 (+ t0 60 (* 12 (wrap 32 k))) :le)) len) 0 (+ b off)))))))
(defhle "libSceUsbd" "sceUsbdSubmitTransfer" (t0)
  (cond ((= t0 0) +usbd-error-invalid-arg+)
        ((= (mem-read 64 t0 :le) 0) +usbd-error-invalid-arg+)
        (t +usbd-error-no-device+)))
;; nothing is in flight
(defhle "libSceUsbd" "sceUsbdCancelTransfer" (t0) +usbd-error-not-found+)

;;; ---- events: none comes ---------------------------------------------------------------------------

(defun usbd-timeout-usec (tv)
  "the SceUsbdTimeval at TV in microseconds; #xFFFFFFFFFFFFFFFF when it is not valid"
  (declare (type u64 tv))
  (let ((s (mem-read 64 tv :le)) (us (mem-read 64 (+ tv 8) :le)))
    (declare (type u64 s us))
    (if (or (logbitp 63 s) (logbitp 63 us) (>= us 1000000) (> s #x7FFFFFFF))
        #xFFFFFFFFFFFFFFFF
        (+ (* s 1000000) us))))

(defun usbd-wait (tv)
  "no event comes: the time at TV slept (0 its result), or for ever when TV is 0"
  (declare (type u64 tv))
  (if (= tv 0)
      (progn (thread-block +wait-sleep+ 0 0) 0)
      (let ((us (usbd-timeout-usec tv)))
        (declare (type u64 us))
        (if (= us #xFFFFFFFFFFFFFFFF) +usbd-error-invalid-arg+ (thread-sleep us)))))

(defhle "libSceUsbd" "sceUsbdHandleEventsTimeout" (tv) (if (= tv 0) +usbd-error-invalid-arg+ (usbd-wait tv)))
(defhle "libSceUsbd" "sceUsbdHandleEventsLocked" (tv) (usbd-wait tv))
(defhle "libSceUsbd" "sceUsbdHandleEvents" () (usbd-wait 0))
;; libusb_wait_for_event: 1 when the time ran out
(defhle "libSceUsbd" "sceUsbdWaitForEvent" (tv)
  (let ((r (usbd-wait tv))) (declare (type u64 r)) (if (= r 0) 1 r)))

(defhle "libSceUsbd" "sceUsbdLockEvents" () (setq *usbd-events* (+ *cur-thread* 1)) 0)
(defhle "libSceUsbd" "sceUsbdUnlockEvents" () (setq *usbd-events* 0) 0)
;; 0 when the lock is taken, 1 when another thread holds it
(defhle "libSceUsbd" "sceUsbdTryLockEvents" ()
  (if (/= *usbd-events* 0) 1 (progn (setq *usbd-events* (+ *cur-thread* 1)) 0)))
(defhle "libSceUsbd" "sceUsbdEventHandlingOk" () (if (= *usbd-events* (+ *cur-thread* 1)) 1 0))
(defhle "libSceUsbd" "sceUsbdEventHandlerActive" () (if (/= *usbd-events* 0) 1 0))
(defhle "libSceUsbd" "sceUsbdLockEventWaiters" () 0)
(defhle "libSceUsbd" "sceUsbdUnlockEventWaiters" () 0)
