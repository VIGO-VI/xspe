;;;; sys.lisp - the system's services a game asks for at boot: the display, the pad, the application's utilities.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; SceDisplay: the frame buffer (display.lisp shows it at the next vblank),
;;;; waits for vblanks (the thread blocks until the display's next one).
;;;; SceCtrl: pad 0 from the host (lib/hosts.lisp's host-pad-state, the
;;;; DualShock order, which SceCtrl's buttons share but for the shoulders:
;;;; the Vita's L and R are bits 8 and 9, the PS3's L1 and R1 here; L2 and R2
;;;; become the PS TV's L1 and R1, bits 10 and 11) [VITAHEADERS psp2/ctrl.h].
;;;; SceAppUtil and SceAppMgr: the system's parameters a game reads (English,
;;;; cross to enter), the application's (a full game). ScePower: the clock
;;;; stays at 444 MHz whatever is asked (params.lisp), a full battery on
;;;; mains power. SceFios2Kernel: no overlays, as on a console with no
;;;; patch mounted over the game [SCARLETNX src/vita/hle/io.c, misc.c].

(in-package :sys.vita)

;;; ---- the display --------------------------------------------------------------------------------------

;; SceDisplayFrameBuf: size, base, pitch, pixel format, width, height
(defvhle "sceDisplaySetFrameBuf" :ret :u32 :args ((param :addr) (sync :u32))
  (if (= param 0)
      (progn (display-set 0 0 0 0 0) 0)
      (progn
        (display-set (mem-read 32 (+ param 4) :le) (mem-read 32 (+ param 8) :le) (mem-read 32 (+ param 12) :le)
                     (mem-read 32 (+ param 16) :le) (mem-read 32 (+ param 20) :le))
        0)))

(defvhle "sceDisplayGetFrameBuf" :ret :u32 :args ((param :addr))
  (mem-write 32 (+ param 4) *dsp-base* :le)
  (mem-write 32 (+ param 8) *dsp-pitch* :le)
  (mem-write 32 (+ param 12) *dsp-format* :le)
  (mem-write 32 (+ param 16) *dsp-width* :le)
  (mem-write 32 (+ param 20) *dsp-height* :le)
  0)

;; the vblanks so far (vita-headers: db/360/SceDisplay.yml's NID; not in ScarletNX's table)
(defvhle-nid #xB6FDE0BA "sceDisplayGetVcount" :ret :u32 :args () (wrap 32 *dsp-vblanks*))

;; 59.94 Hz as an f32
(defvhle "sceDisplayGetRefreshRate" :ret :u32 :args ((at :addr)) (mem-write 32 at #x426FC28F :le) 0)

(defun vblank-wait (n)
  "the current thread waits for the Nth vblank from now (its call made again once: phase 1)"
  (declare (type u32 n))
  (if (= (thread-phase) 1)
      (progn (set-thread-phase 0) 0)
      (let ((at (+ *dsp-next-vblank* (* (max 1 n) +dsp-refresh-insns+) (- +dsp-refresh-insns+))))
        (when (= (thread-block-until +w-vblank+ 0 at) 1) (set-thread-phase 1))
        0)))

(defvhle "sceDisplayWaitVblankStart" :ret :u32 :args () (vblank-wait 1))
(defvhle "sceDisplayWaitVblankStartCB" :ret :u32 :args () (vblank-wait 1))
(defvhle "sceDisplayWaitVblankStartMulti" :ret :u32 :args ((n :u32)) (vblank-wait n))
(defvhle "sceDisplayWaitVblankStartMultiCB" :ret :u32 :args ((n :u32)) (vblank-wait n))
(defvhle "sceDisplayWaitSetFrameBuf" :ret :u32 :args () (vblank-wait 1))
(defvhle "sceDisplayWaitSetFrameBufCB" :ret :u32 :args () (vblank-wait 1))
(defvhle "sceDisplayWaitSetFrameBufMulti" :ret :u32 :args ((n :u32)) (vblank-wait n))
(defvhle "sceDisplayWaitSetFrameBufMultiCB" :ret :u32 :args ((n :u32)) (vblank-wait n))

;;; ---- the pad ------------------------------------------------------------------------------------------

(declaim (type u32 *ctrl-mode*))
(defparameter *ctrl-mode* 0)        ; SCE_CTRL_MODE_DIGITAL

(defun ctrl-buttons ()
  "pad 0's buttons as SceCtrl's"
  (let ((s (host-pad-state 0)))
    (logior (logand s #xF0FF) (if (logbitp 10 s) #x100 0) (if (logbitp 11 s) #x200 0)
            (if (logbitp 8 s) #x400 0) (if (logbitp 9 s) #x800 0))))

;; SceCtrlData (32 bytes): the time stamp, the buttons, lx ly rx ry, then each button's pressure
(defun ctrl-peek (data count)
  (declare (type u32 data count))
  (let ((b (ctrl-buttons)) (axes (host-pad-axes 0)))
    (dotimes (i count)
      (let ((d (+ data (* 32 i))))
        (guest-zero d 32)
        (mem-write 64 d (process-usec) :le)
        (mem-write 32 (+ d 8) b :le)
        (mem-write 8 (+ d 12) (if (= *ctrl-mode* 0) 128 (ldb (byte 8 8) axes)))
        (mem-write 8 (+ d 13) (if (= *ctrl-mode* 0) 128 (ldb (byte 8 0) axes)))
        (mem-write 8 (+ d 14) (if (= *ctrl-mode* 0) 128 (ldb (byte 8 24) axes)))
        (mem-write 8 (+ d 15) (if (= *ctrl-mode* 0) 128 (ldb (byte 8 16) axes)))))
    count))

(defvhle "sceCtrlPeekBufferPositive" :ret :u32 :args ((port :u32) (data :addr) (count :u32))
  (if (or (= data 0) (< count 1) (> count 64)) #x80340001 (ctrl-peek data count)))
(defvhle "sceCtrlPeekBufferPositive2" :ret :u32 :args ((port :u32) (data :addr) (count :u32))
  (if (or (= data 0) (< count 1) (> count 64)) #x80340001 (ctrl-peek data count)))
;; the read waits for the next sample, which the console takes at each vblank
(defvhle "sceCtrlReadBufferPositive" :ret :u32 :args ((port :u32) (data :addr) (count :u32))
  (if (= (thread-phase) 1)
      (progn (set-thread-phase 0) (ctrl-peek data count))
      (if (= (thread-block-until +w-vblank+ 0 *dsp-next-vblank*) 1)
          (progn (set-thread-phase 1) 0)
          (ctrl-peek data count))))
(defvhle "sceCtrlSetSamplingMode" :ret :u32 :args ()
  (let ((old *ctrl-mode*)) (setq *ctrl-mode* (min 2 (gr 0))) old))

;;; ---- the application's utilities ----------------------------------------------------------------------

(defvhle "sceAppUtilInit" :ret :u32 :args () 0)
(defvhle "sceAppUtilShutdown" :ret :u32 :args () 0)
;; SCE_SYSTEM_PARAM_ID_: LANG 1 (1 English, US), ENTER_BUTTON 2 (1 cross), USERNAME 3, DATE_FORMAT 4, TIME_FORMAT 5,
;; TIME_ZONE 6, DAYLIGHT_SAVINGS 7
(defvhle "sceAppUtilSystemParamGetInt" :ret :u32 :args ((id :u32) (out :addr))
  (mem-write 32 out (case id (1 1) (2 1) (t 0)) :le)
  (if (or (= id 1) (= id 2) (= id 4) (= id 5) (= id 6) (= id 7)) 0 #x80100602))
(defvhle "sceAppUtilSystemParamGetString" :ret :u32 :args ((id :u32) (out :addr) (size :u32))
  (if (and (= id 3) (>= size 5))
      (progn (put-literal out "xspe") (mem-write 8 (+ out 4) 0) 0)
      #x80100602))
;; SCE_APPUTIL_APPPARAM_ID_SKU_FLAG 0: 3, a full game
(defvhle "sceAppUtilAppParamGetInt" :ret :u32 :args ((id :u32) (out :addr))
  (mem-write 32 out (if (= id 0) 3 0) :le)
  0)
(defvhle "sceAppUtilPhotoMount" :ret :u32 :args () 0)
(defvhle "sceAppUtilPhotoUmount" :ret :u32 :args () 0)
(defvhle "sceAppUtilMusicMount" :ret :u32 :args () 0)
(defvhle "sceAppUtilMusicUmount" :ret :u32 :args () 0)
;; SceAppUtilAppEventParam: no event (type 0)
(defvhle "sceAppUtilReceiveAppEvent" :ret :u32 :args ((out :addr)) (guest-zero out 4) 0)

;; sceAppMgrAppParamGetString(pid, param, out, size): 12, the title ID
(defvhle "sceAppMgrAppParamGetString" :ret :u32 :args ((pid :u32) (param :u32) (out :addr) (size :u32))
  (if (and (= param 12) (> size *game-title-len*))
      (progn (guest-move out +game-title+ (+ *game-title-len* 1)) 0)
      #x80800001))
;; SceAppMgrAppState: nothing pending
(defvhle "_sceAppMgrGetAppState" :ret :u32 :args ((state :addr) (size :u32)) (guest-zero state (min size 64)) 0)
(defvhle "sceAppMgrIsGameProgram" :ret :u32 :args () 1)
;; no system event comes (SCE_APPMGR_ERROR_STATE, as ScarletNX answers)
(defvhle "sceAppMgrReceiveSystemEvent" :ret :u32 :args () #x80802013)
(defvhle "sceAppMgrAcquireBgmPort" :ret :u32 :args () 0)
(defvhle "sceAppMgrReleaseBgmPort" :ret :u32 :args () 0)

;;; ---- power ------------------------------------------------------------------------------------------

(defvhle "scePowerSetArmClockFrequency" :ret :u32 :args () 0)
(defvhle "scePowerGetArmClockFrequency" :ret :u32 :args () 444)
(defvhle "scePowerSetConfigurationMode" :ret :u32 :args () 0)
(defvhle "scePowerGetBatteryLifePercent" :ret :u32 :args () 100)
(defvhle "scePowerGetBatteryLifeTime" :ret :u32 :args () 300)
(defvhle "scePowerIsBatteryCharging" :ret :u32 :args () 0)
(defvhle "scePowerIsPowerOnline" :ret :u32 :args () 1)

;;; ---- SceFios2Kernel: no overlays ----------------------------------------------------------------------

;; (pid, flags, in, opt): opt holds the output buffer and its size; the path resolves to itself
(defvhle "_sceFiosKernelOverlayResolveWithRangeSync" :ret :u32 :args ((pid :u32) (flags :u32) (in :addr) (opt :addr))
  (let ((out (mem-read 32 opt :le)) (cap (mem-read 32 (+ opt 4) :le)) (n (+ (cstr-len in 1023) 1)))
    (if (> n cap) +kerr-error+ (progn (guest-move out in n) 0))))
(defvhle "_sceFiosKernelOverlayGetList" :ret :u32 :args () 0)
(defvhle "_sceFiosKernelOverlayGetRecommendedScheduler" :ret :u32 :args () 0)
(defvhle "_sceFiosKernelOverlayThreadSetDisabled" :ret :u32 :args () 0)

;;; ---- the summary --------------------------------------------------------------------------------------

(defun hle-say-summary ()
  (mix-flush)                           ; the sound that has played reaches the sink
  (when (>= *fmt-verbose* 2)
    (thread-say-all)
    (audio-say)
    (hle-write-calls))
  nil)
