;;;; agcdrv.lisp - libSceAgcDriver: submissions, user-data packets, the registry and the debug answers.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Facts from AnyPS5's core/libs/prx/libSceAgcDriver (Submit/src, Resource/src, State/src, Eq/src,
;;;; Unimplemented.cpp) [ANYPS5] and KytyPS5's src/libs/agc.cpp [KYTYPS5]. A retail console without a
;;;; debugger: the resource registry, captures, validation, GPU printf, razor and GPU reset are not
;;;; there and answer their "unavailable" codes. Where AnyPS5 raises a guest exception (null outputs,
;;;; bad arguments) these answer SCE_KERNEL_ERROR_EINVAL (*approximate*).

(in-package :sys.ps5)

(defconstant +agcd-einval+ #x80020016)
(defconstant +agcd-empty-submit+ #x8A6D0109)          ; AGC_DRIVER_ERROR_EMPTY_SUBMIT [KYTYPS5]
(defconstant +agcd-feature-unavailable+ #x8A6D0001)
(defconstant +agcd-null-output+ #x8A6D0003)
(defconstant +agcd-invalid-kind+ #x8A6D0005)
(defconstant +agcd-debug-unavailable+ #x8A6C1000)     ; validation and captures
(defconstant +agcd-gpu-reset-unavailable+ #x8A6C0045)
(defconstant +agcd-app-gpu-debug-unavailable+ #x8A6C0047)
(defconstant +agcd-stream-not-registered+ #x8A6C003A)

;;; ---- submissions -----------------------------------------------------------------------------------

;; COUNT buffers (u32 **addresses, u32 *sizes in dwords) run in order, as one submission each; none:
;; AGC_DRIVER_ERROR_EMPTY_SUBMIT (KytyPS5; AnyPS5 answers 0), no arrays: EINVAL
(defun agcd-submit-many (addrs sizes n)
  (declare (type u64 addrs sizes n))
  (cond ((= n 0) +agcd-empty-submit+)
        ((or (= addrs 0) (= sizes 0)) +agcd-einval+)
        (t (dotimes (i n)
             (gpu-submit (mem-read 64 (+ addrs (* 8 i)) :le) (mem-read 32 (+ sizes (* 4 i)) :le)))
           (agc-take-irqs)
           0)))
(defhle "libSceAgcDriver" "sceAgcDriverAgrSubmitMultiDcbs" (addrs sizes n)
  (agcd-submit-many addrs sizes (logand n #xFFFFFFFF)))
;; (queue, u32 **acbs, sizes, count): the compute queues run at once as the graphics one does
(defhle "libSceAgcDriver" "sceAgcDriverSubmitMultiAcbs" (queue acbs sizes n)
  (progn queue (agcd-submit-many acbs sizes (logand n #xFFFFFFFF))))
;; (queue context (its queue id the u32 at +4), struct Packet {u32 *addr; u32 dwords; u8 flags} *)
(defhle "libSceAgcDriver" "sceAgcDriverSubmitCommandBuffer" (ctx packet)
  (if (or (= ctx 0) (= packet 0))
      +agcd-einval+
      (progn (gpu-submit (mem-read 64 packet :le) (mem-read 32 (+ packet 8) :le)) (agc-take-irqs) 0)))
(defhle "libSceAgcDriver" "sceAgcDriverSubmitMultiCommandBuffers" (ctx bufs sizes n)
  (let ((c (logand n #xFFFFFFFF)))
    (if (and (/= c 0) (= ctx 0)) +agcd-einval+ (agcd-submit-many bufs sizes c))))

;; (const struct kevent *) -> its type: a graphics event's (filter -14) data's low 32 bits, else the data
(defhle "libSceAgcDriver" "sceAgcDriverGetEqEventType" (ev)
  (if (= ev 0) +agcd-einval+ (logand (mem-read 64 (+ ev 16) :le) #xFFFFFFFF)))

;;; ---- packets ---------------------------------------------------------------------------------------

;; The user-data packet: SET_UCONFIG_REG (#x79) of register #x342 (the value, and with data its first 4
;; bytes), then for more data a WRITE_DATA (#x37, control #x06010000, destination #xC343) of the rest,
;; padded to dwords. The graphics queue's packets have the shader-type bit (4 in the header's low byte);
;; the asynchronous compute queue's not. Its size: 3 dwords without data, 4 for up to 4 bytes, else the
;; data's dwords + 7
(defun agcd-userdata-dwords (bytes)
  (declare (type u64 bytes))
  (let ((p (ash (+ bytes 3) -2)))
    (cond ((= bytes 0) 3) ((= p 1) 4) (t (+ p 7)))))
(defun agcd-write-userdata (cmd async value data size)
  "the packet at CMD -> its dwords"
  (declare (type u64 cmd async value data size))
  (let* ((inl (and (/= data 0) (/= size 0))) (q (if (= async 0) 4 0)) (n 3) (rest size) (src data))
    (mem-write 32 cmd (+ #xC0017900 (if inl #x10000 0) q) :le)
    (mem-write 32 (+ cmd 4) #x342 :le)
    (mem-write 32 (+ cmd 8) value :le)
    (when inl
      (let ((fst (min size 4)))
        (mem-write 32 (+ cmd 12) 0 :le)
        (dotimes (i fst) (mem-write 8 (+ cmd 12 i) (mem-read 8 (+ src i) :le) :le))
        (setq rest (- size fst) src (+ src fst) n 4)))
    (when (and (/= data 0) (/= rest 0))
      (let* ((padded (+ rest 3)) (dw (ash padded -2)) (nx (+ cmd (* 4 n))))
        (mem-write 32 nx (+ #xC0003700 q (logand (+ (ash padded 14) #x20000) #x3FFF0000)) :le)
        (mem-write 32 (+ nx 4) #x06010000 :le)
        (mem-write 32 (+ nx 8) #xC343 :le)
        (mem-write 32 (+ nx 12) 0 :le)
        (dotimes (i dw) (mem-write 32 (+ nx 16 (* 4 i)) 0 :le))
        (dotimes (i rest) (mem-write 8 (+ nx 16 i) (mem-read 8 (+ src i) :le) :le))
        (setq n (+ n 4 dw))))
    n))
;; a marker's value: the kind (push #xC1000000, set #xC0000000, pop #xC2000000), the name's dwords
;; ((size << 13) + #x6000, bits 22:15) and the colour packed to 5:5:5 (#xRRGGBBAA's top bits)
(defun agcd-marker-value (kind size colour)
  (declare (type u64 kind size colour))
  (logand (+ kind (logand (+ (ash size 13) #x6000) #x7F8000)
             (logior (logand (ash colour -1) #x7C00) (logand (ash colour -14) #x3E0) (ash colour -27)))
          #xFFFFFFFF))

(defhle "libSceAgcDriver" "sceAgcDriverUserDataGetPacketSize" (bytes) (agcd-userdata-dwords (logand bytes #xFFFFFFFF)))
(defhle "libSceAgcDriver" "sceAgcDriverUserDataWritePacket" (cmd async value data size)
  (if (= cmd 0) +agcd-einval+ (agcd-write-userdata cmd (logand async #xFFFFFFFF) (logand value #xFFFFFFFF) data (logand size #xFFFFFFFF))))
(defhle "libSceAgcDriver" "sceAgcDriverUserDataWritePushMarker" (cmd async name size colour)
  (let ((n (logand size #xFFFFFFFF)))
    (if (= cmd 0) +agcd-einval+
        (agcd-write-userdata cmd (logand async #xFFFFFFFF) (agcd-marker-value #xC1000000 n (logand colour #xFFFFFFFF)) name n))))
(defhle "libSceAgcDriver" "sceAgcDriverUserDataWriteSetMarker" (cmd async name size colour)
  (let ((n (logand size #xFFFFFFFF)))
    (if (= cmd 0) +agcd-einval+
        (agcd-write-userdata cmd (logand async #xFFFFFFFF) (agcd-marker-value #xC0000000 n (logand colour #xFFFFFFFF)) name n))))
(defhle "libSceAgcDriver" "sceAgcDriverUserDataWritePopMarker" (cmd async)
  (if (= cmd 0) +agcd-einval+ (agcd-write-userdata cmd (logand async #xFFFFFFFF) #xC2000000 0 0)))
;; the immediate forms: 0, nothing written (AnyPS5)
(defhle "libSceAgcDriver" "sceAgcDriverUserDataImmediateWrite" () 0)
(defhle "libSceAgcDriver" "sceAgcDriverUserDataImmediateWritePacket" () 0)

;; the packet sizes: the user-data packet of 8 bytes + 9 for workloads active, of none + 9 for one
;; complete, of 8 bytes for a stream inactive; the rendering wait 4, the flip 6; a NOP of data: its
;; dwords + 2
(defhle "libSceAgcDriver" "sceAgcDriverGetWaitRenderingPacketSizeInDwords" () 4)
(defhle "libSceAgcDriver" "sceAgcDriverGetSetFlipPacketSizeInDwords" () 6)
(defhle "libSceAgcDriver" "sceAgcDriverGetSetWorkloadsActivePacketSize" () (+ (agcd-userdata-dwords 8) 9))
(defhle "libSceAgcDriver" "sceAgcDriverGetSetWorkloadCompletePacketSize" () (+ (agcd-userdata-dwords 0) 9))
(defhle "libSceAgcDriver" "sceAgcDriverGetSetWorkloadStreamInactivePacketSize" () (agcd-userdata-dwords 8))
(defhle "libSceAgcDriver" "sceAgcDriverNopDataGetPacketSize" (bytes) (+ (ash (+ (logand bytes #xFFFFFFFF) 3) -2) 2))

;; (void *dst, u32 address, data, bytes) -> dwords: a NOP whose count covers the address and the data
;; (zero-padded to dwords); 2 when there is no data. No DST: #x8A6D0003
(defhle "libSceAgcDriver" "sceAgcDriverNopDataWritePacket" (dst address data bytes)
  (let* ((b (logand bytes #xFFFFFFFF)) (total (+ (logand (+ b 3) #xFFFFFFFC) 8)))
    (if (= dst 0)
        +agcd-null-output+
        (progn
          (mem-write 32 dst (logior (logand (+ (ash total 14) #x3FFE0000) #xFFFFFFFF) #xC0001000) :le)
          (mem-write 32 (+ dst 4) (logand address #xFFFFFFFF) :le)
          (dotimes (i (ash (- total 8) -2)) (mem-write 32 (+ dst 8 (* 4 i)) 0 :le))
          (unless (= data 0) (dotimes (i b) (mem-write 8 (+ dst 8 i) (mem-read 8 (+ data i) :le) :le)))
          (if (or (= data 0) (= b 0)) 2 (ash total -2))))))

;; (u32 **cursor, capacity, mode, video-out handle, buffer index) -> 0: a 4-dword NOP (#xC0021018,
;; the handle, the index, the mode) at *cursor, the cursor past it. The command processor passes it
;; over: flips here finish at once (*approximate*). Under 4 dwords, a mode, a negative index: EINVAL
(defhle "libSceAgcDriver" "sceAgcDriverWaitUntilSafeForRendering" (cursor cap mode handle index)
  (let ((m (logand mode #xFFFFFFFF)) (i (logand index #xFFFFFFFF)))
    (if (or (= cursor 0) (< (logand cap #xFFFFFFFF) 4) (/= m 0) (logbitp 31 i) (= (mem-read 64 cursor :le) 0))
        +agcd-einval+
        (let ((p (mem-read 64 cursor :le)))
          (mem-write 32 p #xC0021018 :le) (mem-write 32 (+ p 4) (logand handle #xFFFFFFFF) :le)
          (mem-write 32 (+ p 8) i :le) (mem-write 32 (+ p 12) m :le)
          (mem-write 64 cursor (+ p 16) :le)
          0))))

;;; ---- state -----------------------------------------------------------------------------------------

;; the tessellation-factor ring (base #xFF0000000, #x20000 bytes until set) and the HS off-chip
;; parameters (granularity 1:0, buffering 8:0; 0 until set)
(declaim (type u64 *agcd-tf-base*) (type u32 *agcd-tf-size* *agcd-hs-gran* *agcd-hs-buf*))
(defparameter *agcd-tf-base* #xFF0000000)
(defparameter *agcd-tf-size* #x20000)
(defparameter *agcd-hs-gran* 0)
(defparameter *agcd-hs-buf* 0)
(defhle "libSceAgcDriver" "sceAgcDriverSetTFRing" (base size)
  (let ((s (logand size #xFFFFFFFF)))
    (if (or (= base 0) (= s 0)) +agcd-einval+ (progn (setq *agcd-tf-base* base *agcd-tf-size* s) 0))))
(defhle "libSceAgcDriver" "sceAgcDriverGetTFRing" (base size)
  (if (or (= base 0) (= size 0))
      +agcd-einval+
      (progn (mem-write 64 base *agcd-tf-base* :le) (mem-write 32 size *agcd-tf-size* :le) 0)))
(defhle "libSceAgcDriver" "sceAgcDriverSetHsOffchipParam" (gran buf)
  (progn (setq *agcd-hs-gran* (logand gran 3) *agcd-hs-buf* (logand buf #x1FF)) 0))
(defhle "libSceAgcDriver" "sceAgcDriverGetHsOffchipParam" (gran buf)
  (if (or (= gran 0) (= buf 0))
      +agcd-einval+
      (progn (mem-write 16 gran *agcd-hs-gran* :le) (mem-write 16 buf *agcd-hs-buf* :le) 0)))

;; (id) -> 0: the stream (agcmisc.lisp) no longer registered; outside 1..31 #x8A6C0033, not
;; registered #x8A6C003A
(defhle "libSceAgcDriver" "sceAgcDriverUnregisterWorkloadStream" (id)
  (let ((i (logand id #xFFFFFFFF)))
    (cond ((or (< i 1) (> i 31)) +agc-error-workload-stream-id+)
          ((not (logbitp i *agc-workload-streams*)) +agcd-stream-not-registered+)
          (t (setq *agc-workload-streams* (logand *agc-workload-streams* (lognot (ash 1 i)) #xFFFFFFFF)) 0))))

;;; ---- the resource registry: not on a retail console ------------------------------------------------

(defmacro define-agcd-unavailable (&rest names)
  `(progn ,@(loop for n in names collect `(defhle "libSceAgcDriver" ,n () +agc-registration-unavailable+))))
(define-agcd-unavailable
  "sceAgcDriverGetDefaultOwner" "sceAgcDriverGetResourceRegistrationMaxNameLength"
  "sceAgcDriverInitResourceRegistration" "sceAgcDriverUnregisterOwnerAndResources"
  "sceAgcDriverUnregisterResource" "sceAgcDriverGetOwnerName" "sceAgcDriverGetResourceName"
  "sceAgcDriverGetResourceType" "sceAgcDriverGetResourceUserData" "sceAgcDriverSetResourceUserData"
  "sceAgcDriverGetResourceBaseAddressAndSizeInBytes" "sceAgcDriverGetResourceShaderGuid"
  "sceAgcDriverFindResourcesPublic" "sceAgcDriverRegisterOwnerForSystem"
  "sceAgcDriverInitResourceRegistrationInterface" "sceAgcDriverRegisterGdsResource"
  "sceAgcDriverRegisterMultipleResources" "sceAgcDriverUnregisterAllResourcesForOwner"
  ;; KytyPS5; AnyPS5 answers 0
  "sceAgcDriverRegisterDefaultOwner")
(defhle "libSceAgcDriver" "sceAgcDriverSetResourceRegistrationInfo" () 0)
;; (u64 *bytes): none needed (0 written), still unavailable
(defhle "libSceAgcDriver" "sceAgcDriverQueryResourceRegistrationUserMemoryRequirements" (out)
  (progn (unless (= out 0) (mem-write 64 out 0 :le)) +agc-registration-unavailable+))

;;; ---- debugging: captures, validation, tools ---------------------------------------------------------

(defmacro define-agcd-answer (value &rest names)
  `(progn ,@(loop for n in names collect `(defhle "libSceAgcDriver" ,n () ,value))))
(define-agcd-answer 0
  "sceAgcDriverIsCaptureInProgress" "sceAgcDriverIsTraceInProgress" "sceAgcDriverIsSubmitValidationEnabled"
  "sceAgcDriverDbgReadRegister" "sceAgcDriverIsPaDebug" "sceAgcDriverGetExceptionStatus"
  "sceAgcDriverGetTraceInitiator" "sceAgcDriverRegisterGpuResetCallbacks"
  "sceAgcDriverUnregisterGpuResetCallbacks" "sceAgcDriverSysSubmitFlipHandleProxy"
  "sceAgcDriverIsCoredumpValid" "sceAgcDriverGetCoredumpAddress" "sceAgdGetApplicationGpuDebug"
  "sceAgdGetSystemGpuDebug")
(define-agcd-answer 1 "sceAgcDriverGetShaderDebuggingStatus")
(define-agcd-answer +agcd-debug-unavailable+
  "sceAgcDriverRequestCaptureStart" "sceAgcDriverRequestCaptureStop" "sceAgcDriverTriggerCapture"
  "sceAgcDriverSetValidationErrorOutputFrequency" "sceAgcDriverSetSubmitValidationMode"
  "sceAgcDriverGetSubmitValidationConfig" "sceAgcDriverGetSubmitValidationMode"
  "sceAgcDriverSetSubmitValidationConfig" "sceAgcDriverSetValidationDisabled"
  "sceAgcDriverGetCaptureConfig" "sceAgcDriverSetCaptureConfig")
(define-agcd-answer +agcd-feature-unavailable+
  "sceAgcDriverGetGpuPrintfWorkArea" "sceAgcDriverSetGpuPrintfEnabled" "sceAgcDriverDbgWriteRegister"
  "sceAgcDriverGetGpuRefClks" "sceAgcDriverIsSuspendPointInFlight" "sceAgcDriverSetTFRingDirect"
  "sceAgcDriverIsSuspendPointInFlightDirect" "sceAgcDriverReleaseRazorACQ"
  "sceAgcDriverSdmaCopyLinearBlocking" "sceAgcDriverRegisterCaptureInterface"
  "sceAgcDriverDeregisterCaptureInterface" "sceAgcDriverSetTargetRingForDiag"
  "sceAgcDriverAcquireRazorACQ" "sceAgcDriverGetPaDebugInterfaceVersion"
  "sceAgcDriverSetHsOffchipParamDirect" "sceAgcDriverSubmitMultiCommandBuffersDirect"
  "sceAgcDriverSubmitToRazorACQ" "sceAgcDriverSuspendPointSubmitDirect")
(define-agcd-answer +agcd-gpu-reset-unavailable+ "sceAgdResetGpu")
(define-agcd-answer +agcd-app-gpu-debug-unavailable+ "sceAgdSetApplicationGpuDebug")
(define-agcd-answer +agcd-null-output+ "sceAgcDriverModuleRegistration")

;; (u32 *mode) -> 0: no core dumps (0); no MODE #x8A6D0003
(defhle "libSceAgcDriver" "sceAgcDriverGetCoredumpMode" (out)
  (if (= out 0) +agcd-null-output+ (progn (mem-write 32 out 0 :le) 0)))
;; the tool memory for a GPU reset: none; its 12-byte range record cleared
(defhle "libSceAgcDriver" "sceAgcDriverAllocateToolMemoryForGpuReset" (a b c range)
  (progn a b c (unless (= range 0) (dotimes (i 12) (mem-write 8 (+ range i) 0 :le))) +agcd-feature-unavailable+))
(defhle "libSceAgcDriver" "sceAgcDriverGetAllocatedToolMemoryForGpuReset" (a range)
  (progn a (unless (= range 0) (dotimes (i 12) (mem-write 8 (+ range i) 0 :le))) +agcd-feature-unavailable+))
;; (kind, arg): kind 1 with no argument raises the debugger's exception #xA002030A (no debugger: not
;; raised) and answers #x8A6D0003; another kind #x8A6D0003, an argument #x8A6D0005
(defun agcd-raise (kind arg)
  (declare (type u64 kind arg))
  (if (and (= (logand kind #xFFFFFFFF) 1) (/= arg 0)) +agcd-invalid-kind+ +agcd-null-output+))
(defhle "libSceAgcDriver" "#yuO+lNrj+Do" (kind arg) (agcd-raise kind arg))
;; the name AnyPS5 gives it, which the NID table holds as a name of its own
(defhle "libSceAgcDriver" "sceAgcDriverUnknown_yuO_plus_lNrj_plus_Do" (kind arg) (agcd-raise kind arg))

;;; ---- no known behaviour ----------------------------------------------------------------------------

;; These have no known behaviour (AnyPS5 only says NotImplemented, or the name is unknown)
(defhle-todo "libSceAgcDriver"
  "sceAgcDriverAcquireHDRScopesACQ" "sceAgcDriverHp3dLockStart" "sceAgcDriverHp3dLockEnd"
  "sceAgcDriverIsEsvmProcess" "sceAgcDriverSetWorkloadStreamInactive" "sceAgcDriverSetWorkloadsActive"
  "sceAgcDriverSetWorkloadComplete" "sceAgcDriverSubmitReprojectionAcb"
  "sceAgcDriverSysGetGfxAppGpuResetStatus" "sceAgcDriverCwsrResumeAcq" "sceAgcDriverCwsrSuspendAcq"
  "sceAgcDriverCreateQueue" "sceAgcDriverDestroyQueue" "sceAgcDriverDebugHardwareStatus"
  "sceAgcDriverGetRegShadowInfo" "sceAgcDriverGetRegShadowInfoAgr" "sceAgcDriverGetReservedDmemForAgc"
  "sceAgcDriverGetWorkloadStreamInfo" "sceAgcDriverIDHSSubmit" "sceAgcDriverNotifyDefaultStates"
  "sceAgcDriverPassInfoDownward" "sceAgcDriverPatchClearState" "sceAgcDriverSetFlip"
  "sceAgcDriverSetupAsyncGraphics" "sceAgcDriverSetupRegisterShadow" "sceAgcDriverSubmitToHDRScopesACQ"
  "sceAgcDriverReleaseHDRScopesACQ" "sceAgcDriverSuspendPointSubmit" "sceAgcDriverSuspendPointSubmitCdbg"
  "sceAgcDriverSysEnableSubmitDone45Exception" "sceAgcDriverSysGetClientNumber"
  "sceAgcDriverSysIsGameClosed" "sceAgcDriverTmpInitIdhs" "sceAgcDriverSetValueToSharedGds"
  "sceAgcSdmaOpen" "sceAgcSdmaClose" "sceAgcSdmaConstFill" "sceAgcSdmaCopyLinear" "sceAgcSdmaCopyTiledBC"
  "sceAgcSdmaCopyTiledGen2" "sceAgcSdmaCopyWindowBC" "sceAgcSdmaCopyWindowGen2" "sceAgcSdmaFlush"
  "sceAgcSdmaSetTileModesBC"
  "#6WO4CscVnfM" "#6v-D6CQHA4Y" "#8CXPPlNmvIc" "#Cia3HgY0WiY" "#DGN+IaHNR8o" "#EqwPDQyh+Ec" "#IGYqP+WKCgc"
  "#LgctzJSGy7s" "#NmE3PfE211o" "#O144kUYDSBo" "#gpF0LZ3+19c" "#mxyUaQfPgb8" "#oFb2hMcoJa4"
  "#sW7yp7NVlrk" "#tD2ECNSuTQQ" "#wxdcyVqXJEY")
