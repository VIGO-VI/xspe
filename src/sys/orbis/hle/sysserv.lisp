;;;; sysserv.lisp - the system service (libSceSystemService): the system's state as the program sees
;;;; it, its parameters, the running application, launch and process utilities (sceLncUtil*), the shell
;;;; core's utilities (sceShellCoreUtil*), codec activation, application messages (sceAppMessaging*),
;;;; USB storage seen through the system service, the system state manager.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; One application runs, app id 1, the "big app", launched by user 1 and never suspended; its title id
;;;; is the game's (savedata.lisp's title-id-load), its category 0 (a game). No system UI shows over it
;;;; and no other program starts: a web browser cannot be opened (EOPNOTSUPP), a program asked to
;;;; replace it ends the run. Remote play, share play, live streaming, the screen saver, background
;;;; music: off. Codecs are activated at once. No message ever comes from another application. No USB
;;;; storage device is attached. Arguments, results, layouts and error codes as shadPS4's
;;;; src/core/libraries/system/systemservice [SHADPS4], [ANYPS5] core/libs/prx/libSceSystemService
;;;; (Export.cpp, PendingExports.cpp, src/AppMessaging.cpp, SystemService.hpp, include/SystemService.hpp)
;;;; and core/libs/prx/libSceUsbStorage (Export.cpp, UsbStorage.hpp: what the system service's USB
;;;; storage calls answer), and [KYTYPS5] src/libs/libSystemService.cpp.

(in-package :sys.orbis)

;; SceSystemServiceStatus: event count, then flags (the system UI over the game, in the background, ...):
;; all 0
(defhle "libSceSystemService" "sceSystemServiceGetStatus" (out)
  (dotimes (i 8) (mem-write 64 (+ out (* 8 i)) 0 :le))
  (dotimes (i 9) (mem-write 64 (+ out 64 (* 8 i)) 0 :le))
  0)
;; SceSystemServiceDisplaySafeAreaInfo: the ratio (float) of the screen the game may use, then 128
;; reserved bytes: the whole screen (1.0), as shadPS4's systemservice.cpp. Unity asks it every frame and
;; reads its ratio whatever the call returned
(defhle "libSceSystemService" "sceSystemServiceGetDisplaySafeAreaInfo" (info)
  (if (= info 0)
      #x80A10003                         ; SCE_SYSTEM_SERVICE_ERROR_PARAMETER
      (progn (guest-zero (wrap 32 info) 132)
             (mem-write 32 info #x3F800000 :le)
             0)))
;; no system event (resume, on-screen keyboard closed, ...) ever comes
(defhle "libSceSystemService" "sceSystemServiceReceiveEvent" (event)
  (if (= event 0) #x80A10003 #x80A10004))   ; SCE_SYSTEM_SERVICE_ERROR_PARAMETER, _NO_EVENT
(defhle "libSceSystemService" "sceSystemServiceHideSplashScreen" () 0)
;; (bool *skip): whether the game may skip its notice screen; KytyPS5 answers its configuration
;; [KYTYPS5]; here true, the notice taken as seen (*unverified* as the console's default; [ANYPS5] has
;; false until sceSystemServiceSetNoticeScreenSkipFlag)
(defconstant +ss-error-parameter+ #x80A10003)
(declaim (type u8 *notice-skip*))
(defparameter *notice-skip* 1)
(defhle "libSceSystemService" "sceSystemServiceGetNoticeScreenSkipFlag" (out)
  (if (= out 0) +ss-error-parameter+ (progn (mem-write 8 out *notice-skip*) 0)))
(defhle "libSceSystemService" "sceSystemServiceSetNoticeScreenSkipFlag" () (setq *notice-skip* 1) 0)
(defhle "libSceSystemService" "sceSystemServiceDisableNoticeScreenSkipFlagAutoSet" () 0)
;; The rest of what a PS5 game asks of the system service, as [ANYPS5] core/libs/prx/
;; libSceSystemService/Export.cpp and [KYTYPS5] src/libs/libSystemService.cpp answer it: an abnormal
;; end reported (to nobody), the power tick (the screen never dims), the controller settings, a
;; challenge activity, a tournament occurrence or another player's profile shown at once (no system UI
;; to draw them: the game goes on). SceSystemServicePlayerDialogParam (64 bytes): its size (u64) at 0,
;; the mode at 8, the user (-1: none) at 12, the target account (u64) at 16. The HDR tone-map
;; luminance (three floats: the full frame's maximum, the maximum, the minimum) of an SDR display:
;; 100, 100 and 0 nits
(defhle "libSceSystemService" "sceSystemServiceReportAbnormalTermination" (info) 0)
(defhle "libSceSystemService" "sceSystemServicePowerTick" () 0)
(defhle "libSceSystemService" "sceSystemServiceShowControllerSettings" () 0)
(defhle "libSceSystemService" "sceSystemServiceOpenChallengeActivity" () 0)
(defhle "libSceSystemService" "sceSystemServiceOpenTournamentOccurrence" (param) 0)
(defhle "libSceSystemService" "sceSystemServiceInitializePlayerDialogParam" (param)
  (when (/= param 0)
    (guest-zero (wrap 32 param) 64)
    (mem-write 64 param 64 :le)
    (mem-write 32 (+ param 12) #xFFFFFFFF :le))
  0)
(defhle "libSceSystemService" "sceSystemServiceLaunchPlayerDialog" (param)
  (if (= param 0) +ss-error-parameter+ 0))
(defhle "libSceSystemService" "sceSystemServiceGetHdrToneMapLuminance" (lum)
  (if (= lum 0)
      +ss-error-parameter+
      (progn (mem-write 32 lum #x42C80000 :le) (mem-write 32 (+ lum 4) #x42C80000 :le)
             (mem-write 32 (+ lum 8) 0 :le)
             0)))
;; (path argv): the program asks to be replaced by another one ("exit": none). Running another
;; executable is not described: the run stops there, as the program's own end would
(defun ss-load-exec (path)
  (declare (type u64 path))
  (if (or (= path 0) (= (mem-read 8 path) 0))
      +ss-error-parameter+
      (progn (say 0 "systemservice: LoadExec " (text (wrap 32 path) (cstr-len (wrap 32 path) 1024))
                  ": another program is not run, the run stops")
             (setq *cpu-stopped* 1 *exit-code* 0)
             0)))
(defhle "libSceSystemService" "sceSystemServiceLoadExec" (path argv) (ss-load-exec path))

(defhle "libSceSystemService" "sceSystemServiceDisableMusicPlayer" () 0)
(defhle "libSceSystemService" "sceSystemServiceReenableMusicPlayer" () 0)
;; parameters (OrbisSystemServiceParamId): language 1 (English, United States), date format 0, time
;; format 0 (12 hours), time zone 0, summer time 0, game parental level 0, the enter button 1 (cross)
(defhle "libSceSystemService" "sceSystemServiceParamGetInt" (id out)
  (mem-write 32 out (case id (1 1) (1000 1) (t 0)) :le)
  0)
(defhle "libSceSystemService" "sceSystemServiceParamGetString" (id buf size)
  (when (>= size 1) (mem-write 8 buf 0))
  0)

;;; ---- the running application -----------------------------------------------------------------------

(defconstant +ss-error-unavailable+ #x80A10002)
(defconstant +ss-error-rejected+ #x80A10005)
(defconstant +ss-error-uri-too-long+ #x80A10007)
(defconstant +ss-error-uri-scheme+ #x80A10008)
(defconstant +lnc-error-not-initialized+ #x80940001)
(defconstant +lnc-error-invalid-argument+ #x80940005)
(defconstant +lnc-error-game-process+ #x8094000F)
(defconstant +shell-error-invalid-argument+ #x80E30003)
(defconstant +shell-error-invalid-pointer+ #x80E30005)   ; [ANYPS5]'s other "invalid argument"
(defconstant +ss-kernel-eopnotsupp+ #x8002002D)
(defconstant +ss-app-id+ 1)               ; the running application
(defconstant +ss-category+ 0)             ; applicationCategoryType: a game

(declaim (type u8 *lnc-init* *ss-suspend-dialog* *shell-zoom-locked*) (type u32 *ss-gpu-load-mode*))
(defparameter *lnc-init* 0)
(defparameter *ss-suspend-dialog* 1)
(defparameter *shell-zoom-locked* 0)
(defparameter *ss-gpu-load-mode* 1)       ; 0 off, 1 normal

(defun ss-title-put (buf)
  "the running title's id and a NUL at BUF (at most 9 characters: a 10-byte buffer)"
  (declare (type u64 buf))
  (title-id-load)
  (let ((n (min 9 *title-id-len*)))
    (dotimes (k n) (mem-write 8 (+ buf k) (aref *title-id* k)))
    (mem-write 8 (+ buf n) 0))
  nil)
(defun ss-title-is-running-p (title)
  "is the NUL-ended title id at TITLE (at most 9 characters) the running title's"
  (declare (type u64 title))
  (title-id-load)
  (let ((n (min 9 *title-id-len*)))
    (and (= (cstr-len (wrap 32 title) 10) n)
         (dotimes (k n t) (unless (= (mem-read 8 (+ title k)) (aref *title-id* k)) (return nil))))))
;; (title) -> the app id of the title running, 1; -1 for none (another title does not run)
(defun ss-app-id (title)
  (declare (type u64 title))
  (if (and (/= title 0) (ss-title-is-running-p title)) +ss-app-id+ #xFFFFFFFF))

;; (bool *out): a status the system answers false, ERR when OUT is null
(defmacro define-ss-status (lib name err)
  `(defhle ,lib ,name (out)
     (if (= out 0) ,err (progn (mem-write 8 out 0) 0))))
;; a call of no arguments whose answer is fixed
(defmacro define-ss-answer (lib value &rest names)
  `(progn ,@(mapcar (lambda (n) `(defhle ,lib ,n () ,value)) names)))

(defhle "libSceSystemService" "sceSystemServiceGetAppIdOfRunningBigApp" () +ss-app-id+)
(defhle "libSceSystemService" "sceSystemServiceGetAppId" (title) (ss-app-id title))
(defhle "libSceSystemService" "sceSystemServiceGetAppTitleId" (app buf)
  (if (or (/= (wrap 32 app) +ss-app-id+) (= buf 0)) +ss-error-parameter+ (progn (ss-title-put buf) 0)))
(defhle "libSceSystemService" "sceSystemServiceGetMainAppTitleId" (buf)
  (if (= buf 0) +ss-error-parameter+ (progn (ss-title-put buf) 0)))
(defhle "libSceSystemService" "sceSystemServiceGetAppCategoryType" (app out)
  (cond ((= out 0) +ss-error-parameter+)
        ((/= (wrap 32 app) +ss-app-id+) +lnc-error-game-process+)
        (t (mem-write 32 out +ss-category+ :le) 0)))

;;; ---- launch and process utilities (sceLncUtil*) ------------------------------------------------------

(defhle "libSceSystemService" "sceLncUtilInitialize" () (setq *lnc-init* 1) 0)
(defhle "libSceSystemService" "sceLncUtilGetAppId" (title)
  (cond ((= title 0) #xFFFFFFFF)
        ((= *lnc-init* 0) +lnc-error-not-initialized+)
        (t (ss-app-id title))))
(defhle "libSceSystemService" "sceLncUtilGetAppIdOfRunningBigApp" () +ss-app-id+)
(defhle "libSceSystemService" "sceLncUtilGetAppTitleId" (app buf)
  (if (or (/= (wrap 32 app) +ss-app-id+) (= buf 0)) +ss-error-parameter+ (progn (ss-title-put buf) 0)))
(defhle "libSceSystemService" "sceLncUtilGetAppCategoryType" (app out)
  (if (or (= out 0) (/= (wrap 32 app) +ss-app-id+))
      +lnc-error-invalid-argument+
      (progn (mem-write 32 out +ss-category+ :le) 0)))
;; (ids capacity *count): the big apps running, at most CAPACITY (below 4) of them: the one
(defun lnc-big-apps (ids capacity count)
  (declare (type u64 ids capacity count))
  (cond ((or (= ids 0) (= count 0) (>= (wrap 32 capacity) 4)) +lnc-error-invalid-argument+)
        ((= *lnc-init* 0) +lnc-error-not-initialized+)
        ((= (wrap 32 capacity) 0) (mem-write 32 count 0 :le) 0)
        (t (mem-write 32 ids +ss-app-id+ :le) (mem-write 32 count 1 :le) 0)))
(defhle "libSceSystemService" "sceLncUtilGetAppIdListOfBigApp" (ids capacity count) (lnc-big-apps ids capacity count))
(defhle "libSceSystemService" "sceSystemServiceGetAppIdListOfBigApp" (ids capacity count)
  (lnc-big-apps ids capacity count))
;; (app *user): the user who launched the application
(defun lnc-launched-user (app out)
  (declare (type u64 app out))
  (if (or (= out 0) (/= (wrap 32 app) +ss-app-id+))
      +lnc-error-invalid-argument+
      (progn (mem-write 32 out +user-id+ :le) 0)))
(defhle "libSceSystemService" "sceLncUtilGetAppLaunchedUser" (app out) (lnc-launched-user app out))
(defhle "libSceSystemService" "sceSystemServiceGetAppLaunchedUser" (app out) (lnc-launched-user app out))
(defhle "libSceSystemService" "sceShellCoreUtilGetUserFocus" (app out)
  (if (= out 0) +shell-error-invalid-argument+ (lnc-launched-user app out)))
;; (title bool*): whether that title runs
(defhle "libSceSystemService" "sceLncUtilIsAppLaunched" (title out)
  (cond ((or (= title 0) (= out 0)) +lnc-error-invalid-argument+)
        ((= *lnc-init* 0) +lnc-error-not-initialized+)
        (t (mem-write 8 out (if (ss-title-is-running-p title) 1 0)) 0)))
;; (app bool*): the application is never suspended, nor launched speculatively
(defun lnc-app-flag (app out)
  (declare (type u64 app out))
  (if (or (= out 0) (/= (wrap 32 app) +ss-app-id+))
      +lnc-error-invalid-argument+
      (progn (mem-write 8 out 0) 0)))
(defhle "libSceSystemService" "sceLncUtilIsAppSuspended" (app out) (lnc-app-flag app out))
(defhle "libSceSystemService" "sceSystemServiceIsAppSuspended" (app out) (lnc-app-flag app out))
(defhle "libSceSystemService" "sceLncUtilIsSpeculativeLaunch" (app out) (lnc-app-flag app out))
(define-ss-status "libSceSystemService" "sceLncUtilIsPs2Emu" +lnc-error-invalid-argument+)
(define-ss-answer "libSceSystemService" 0
  "sceLncUtilIsShellUiFgAndGameBgCpuMode" "sceSystemServiceIsShellUiFgAndGameBgCpuMode"
  "sceLncUtilEnableSuspendNotification" "sceLncUtilDisableSuspendNotification"
  "sceSystemServiceEnableSuspendNotification" "sceSystemServiceDisableSuspendNotification")
;; killing the running application ends the run, as its exit would; another one: refused
(defun lnc-kill (app)
  (declare (type u64 app))
  (if (/= (wrap 32 app) +ss-app-id+)
      +lnc-error-invalid-argument+
      (progn (say 0 "systemservice: the application is killed, the run stops")
             (setq *cpu-stopped* 1 *exit-code* 0)
             0)))
(defhle "libSceSystemService" "sceLncUtilKillApp" (app) (lnc-kill app))
(defhle "libSceSystemService" "sceLncUtilKillAppWithReason" (app reason) (lnc-kill app))
(defhle "libSceSystemService" "sceSystemServiceKillApp" (app how reason dump) (lnc-kill app))
;; (title argv param): launching another application: the title id is checked, then nothing is launched
;; (what follows is not described: 0, as a defhle-todo answers)
(defhle "libSceSystemService" "sceLncUtilLaunchApp" (title argv param)
  (if (= title 0)
      +lnc-error-invalid-argument+
      (progn (say 1 "systemservice: LaunchApp " (text (wrap 32 title) (cstr-len (wrap 32 title) 10)) " not launched")
             0)))
(defhle "libSceSystemService" "sceLncUtilLoadExec" (path argv)
  (if (= path 0) +lnc-error-invalid-argument+ (ss-load-exec path)))

;;; ---- the system's state ------------------------------------------------------------------------------

;; clocks, compute units and media play: accepted, nothing changes
(define-ss-answer "libSceSystemService" 0
  "sceSystemServiceChangeCpuClock" "sceSystemServiceChangeGpuClock" "sceSystemServiceChangeMemoryClock"
  "sceSystemServiceChangeMemoryClockToBaseMode" "sceSystemServiceChangeMemoryClockToDefault"
  "sceSystemServiceChangeMemoryClockToMultiMediaMode" "sceSystemServiceChangeNumberOfGpuCu"
  "sceSystemServiceChangeSamuClock" "sceSystemServiceChangeUvdClock" "sceSystemServiceChangeVceClock"
  "sceSystemServiceDisableMediaPlay" "sceSystemServiceReenableMediaPlay"
  "sceSystemServiceShowDisplaySafeAreaSettings")
;; the frame buffer 0, party voice, voice recognition, the video service: not available to a game
(define-ss-answer "libSceSystemService" +ss-error-unavailable+
  "sceSystemServiceAcquireFb0" "sceSystemServiceReleaseFb0" "sceSystemServiceDisablePartyVoice"
  "sceSystemServiceReenablePartyVoice" "sceSystemServiceReenableVoiceRecognition"
  "sceSystemServiceLoadExecVideoServiceWebApp")
(defhle "libSceSystemService" "sceSystemServiceRequestToChangeRenderingMode" () +ss-error-rejected+)
;; background music, the screen saver, live streaming, the shell over the game, a BD drive: none
(define-ss-answer "libSceSystemService" 0
  "sceSystemServiceIsBgmPlaying" "sceSystemServiceIsBgmCpuBudgetAvailable" "sceSystemServiceIsScreenSaverOn"
  "sceSystemServiceIsGameLiveStreamingOnAir" "sceShellCoreUtilIsBgmPlaying"
  "sceShellCoreUtilIsBgmCpuBudgetAvailable" "sceShellCoreUtilIsBgmCpuBudgetAcquired"
  "sceShellCoreUtilIsScreenSaverOn" "sceShellCoreUtilIsGameLiveStreamingOnAir"
  "sceShellCoreUtilIsImposeScreenOverlaid" "sceShellCoreUtilIsExternalStorageAppMoveInProgress"
  "sceSystemStateMgrIsBdDriveReady" "sceSystemStateMgrIsShellUIShutdownInProgress")
(defhle "libSceSystemService" "sceShellCoreUtilIsUsbMassStorageMounted" (device) 0)
;; [ANYPS5] answers this with #x80020000
(defhle "libSceSystemService" "sceShellCoreUtilIsRemotePlayCpuBudgetAcquired" () #x80020000)
(define-ss-status "libSceSystemService" "sceSystemServiceGetRemoteplayStatus" +shell-error-invalid-argument+)
(define-ss-status "libSceSystemService" "sceShellCoreUtilGetRemotePlayStatus" +shell-error-invalid-argument+)
(define-ss-status "libSceSystemService" "sceShellCoreUtilGetSharePlayStatus" +shell-error-invalid-argument+)
(define-ss-status "libSceSystemService" "sceShellCoreUtilGetSocialScreenStatus" +shell-error-invalid-argument+)
(define-ss-status "libSceSystemService" "sceShellCoreUtilGetGameLiveStreamingStatus" +shell-error-invalid-argument+)
;; (user u8*): the headset's eye-to-eye distance never adjusted
(defhle "libSceSystemService" "sceSystemServiceIsEyeToEyeDistanceAdjusted" (user out)
  (if (= out 0) +ss-error-parameter+ (progn (mem-write 8 out 0) 0)))
(defhle "libSceSystemService" "sceSystemServiceEnableSuspendConfirmationDialog" () (setq *ss-suspend-dialog* 1) 0)
(defhle "libSceSystemService" "sceSystemServiceDisableSuspendConfirmationDialog" () (setq *ss-suspend-dialog* 0) 0)
(defhle "libSceSystemService" "sceShellCoreUtilAccessibilityZoomLock" () (setq *shell-zoom-locked* 1) 0)
(defhle "libSceSystemService" "sceShellCoreUtilAccessibilityZoomUnlock" () (setq *shell-zoom-locked* 0) 0)
;; the GPU load emulation mode: 0 off, 1 normal (the start); another mode is kept, said on the log
(defun ss-set-gpu-load (mode)
  (declare (type u64 mode))
  (when (> (wrap 32 mode) 1) (say 1 "systemservice: GPU load emulation mode " (udec (wrap 32 mode))))
  (setq *ss-gpu-load-mode* (wrap 32 mode))
  0)
(defhle "libSceSystemService" "sceSystemServiceSetGpuLoadEmulationMode" (mode) (ss-set-gpu-load mode))
(defhle "libSceSystemService" "sceShellCoreUtilSetGpuLoadEmulationMode" (mode) (ss-set-gpu-load mode))
(defhle "libSceSystemService" "sceSystemServiceGetGpuLoadEmulationMode" () *ss-gpu-load-mode*)
(defhle "libSceSystemService" "sceShellCoreUtilGetGpuLoadEmulationMode" () *ss-gpu-load-mode*)
(defhle "libSceSystemService" "sceShellCoreUtilGetGpuLoadEmulationModeByAppId" (app) *ss-gpu-load-mode*)
;; (count*): the content feature flags' item count, 50 as [ANYPS5]
(defhle "libSceSystemService" "sceShellCoreUtilDebugGetNumberOfCffItems" (out)
  (if (= out 0) +shell-error-invalid-pointer+ (progn (mem-write 32 out 50 :le) 0)))
;; free space: 1 GiB in the A/V contents' temporary area and the user partition, of 64 GiB
;; (*unverified* sizes: [ANYPS5] answers the host's)
(defconstant +shell-free-size+ #x40000000)
(defconstant +shell-total-size+ #x1000000000)
(defhle "libSceSystemService" "sceShellCoreUtilGetFreeSizeOfAvContentsTmp" () +shell-free-size+)
(defhle "libSceSystemService" "sceShellCoreUtilGetFreeSizeOfUserPartition" (free total)
  (when (/= free 0) (mem-write 64 free +shell-free-size+ :le))
  (when (/= total 0) (mem-write 64 total +shell-total-size+ :le))
  0)
;; a launch-by-URI parameter: {0, #xFFFFFFFF}
(defhle "libSceSystemService" "sceShellCoreUtilLaunchByUriParamInit" (param)
  (when (/= param 0) (mem-write 32 param 0 :le) (mem-write 32 (+ param 4) #xFFFFFFFF :le))
  0)
;; (event *button): the PS button's event (types #x20000001, #x20000002) out of a system event
;; (SceSystemServiceEvent: its type at 0, then data): {type s32, data u32 (event+12), data u64 (event+4)}
(defhle "libSceSystemService" "sceSystemServiceGetPSButtonEvent" (event out)
  (if (or (= event 0) (= out 0))
      +ss-error-parameter+
      (let ((type (mem-read 32 event :le)))
        (if (or (< type #x20000001) (> type #x20000002))
            +ss-error-parameter+
            (let ((d0 (mem-read 64 (+ event 4) :le)) (d8 (mem-read 32 (+ event 12) :le)))
              (mem-write 32 out type :le) (mem-write 32 (+ out 4) d8 :le) (mem-write 64 (+ out 8) d0 :le)
              0)))))
;; (uri): an http:, https: or psno: URI of at most 6015 bytes; there is no browser to open it
(defhle "libSceSystemService" "sceSystemServiceLaunchWebBrowser" (uri)
  (cond ((= uri 0) +ss-error-parameter+)
        ((>= (cstr-len (wrap 32 uri) 6016) 6016) +ss-error-uri-too-long+)
        ((not (or (bytes= uri "http:") (bytes= uri "https:") (bytes= uri "psno:"))) +ss-error-uri-scheme+)
        (t (say 1 "systemservice: no web browser for " (text (wrap 32 uri) (cstr-len (wrap 32 uri) 256)))
           +ss-kernel-eopnotsupp+)))

;;; ---- codec activation --------------------------------------------------------------------------------
;;; Every codec (MPEG-2, HEVC, HEVC in software) is activated already: a handle from #x1000 by 4, its
;;; status 2 (done) with result 0. The system service's calls refuse a null handle

(declaim (type u64 *ss-activate-handle*))
(defparameter *ss-activate-handle* #x1000)
(defun shell-activate-init (handle)
  (declare (type u64 handle))
  (if (= handle 0)
      +shell-error-invalid-pointer+
      (progn (mem-write 64 handle *ss-activate-handle* :le)
             (setq *ss-activate-handle* (wrap 64 (+ *ss-activate-handle* 4)))
             0)))
(defun shell-activate-status (status result)
  (declare (type u64 status result))
  (if (or (= status 0) (= result 0))
      +shell-error-invalid-pointer+
      (progn (mem-write 32 status 2 :le) (mem-write 32 result 0 :le) 0)))
(defun shell-activated (out)
  (declare (type u64 out))
  (if (= out 0) +shell-error-invalid-pointer+ (progn (mem-write 8 out 1) 0)))
(defhle "libSceSystemService" "sceShellCoreUtilActivateInit" (type handle) (shell-activate-init handle))
(defhle "libSceSystemService" "sceShellCoreUtilActivateGetStatus" (handle status result)
  (shell-activate-status status result))
(defhle "libSceSystemService" "sceShellCoreUtilActivateIsActivated" (type out) (shell-activated out))
(defhle "libSceSystemService" "sceShellCoreUtilActivateStart" (handle) 0)
(defhle "libSceSystemService" "sceShellCoreUtilActivateStartAsync" (handle) 0)
(defhle "libSceSystemService" "sceShellCoreUtilActivateAbort" (handle) 0)
(defhle "libSceSystemService" "sceShellCoreUtilActivateTerm" (handle) 0)
(defhle "libSceSystemService" "sceShellCoreUtilActivateRecordActivation" () 0)
(define-ss-answer "libSceSystemService" 0 "sceSystemServiceActivateHevc" "sceSystemServiceActivateHevcSoft")
;; one codec's calls: <prefix>Init, IsActivated, GetStatus, Start, Abort, Term
(defmacro define-ss-activation (prefix)
  (flet ((n (s) (concatenate 'string prefix s)))
    `(progn
       (defhle "libSceSystemService" ,(n "Init") (handle)
         (if (= handle 0) +ss-error-parameter+ (shell-activate-init handle)))
       (defhle "libSceSystemService" ,(n "IsActivated") (out)
         (if (= out 0) +ss-error-parameter+ (shell-activated out)))
       (defhle "libSceSystemService" ,(n "GetStatus") (handle status result)
         (if (or (= handle 0) (= status 0) (= result 0)) +ss-error-parameter+ (shell-activate-status status result)))
       ,@(mapcar (lambda (s) `(defhle "libSceSystemService" ,(n s) (handle) (if (= handle 0) +ss-error-parameter+ 0)))
                 '("Start" "Abort" "Term")))))
(define-ss-activation "sceSystemServiceActivateMpeg2")
(define-ss-activation "sceSystemServiceActivateHevc")
(define-ss-activation "sceSystemServiceActivateHevcSoft")

;;; ---- application messages (sceAppMessaging*) ---------------------------------------------------------
;;; A message (AppMessagingMessage: sender s32, type u32, payload[8192], payload size u32, time u64) is
;;; sent to no one; none ever comes, so receiving one waits for ever. The event flags (u64) are the
;;; program's own

(defconstant +appmsg-error-invalid-argument+ #x80C50001)
(defconstant +appmsg-error-null-pointer+ #x80C50004)
(defconstant +appmsg-error-no-message+ #x80C50005)
(defconstant +wait-appmsg+ 20)            ; a thread waits for an application message (thread-block)
(declaim (type u64 *appmsg-flags*))
(defparameter *appmsg-flags* 0)
(defun appmsg-check (data size)
  (declare (type u64 data size))
  (if (or (> size 8192) (and (/= size 0) (= data 0))) +appmsg-error-invalid-argument+ 0))
(defhle "libSceSystemService" "sceAppMessagingSendMsg" (to type data size flags) (appmsg-check data size))
(defhle "libSceSystemService" "sceAppMessagingSendMsgToShellCore" (type data size flags) (appmsg-check data size))
(defhle "libSceSystemService" "sceAppMessagingSendMsgToShellUI" (type data size flags) (appmsg-check data size))
(defhle "libSceSystemService" "sceAppMessagingTryReceiveMsg" (msg)
  (if (= msg 0) +appmsg-error-null-pointer+ +appmsg-error-no-message+))
(defhle "libSceSystemService" "sceAppMessagingReceiveMsg" (msg)
  (cond ((= msg 0) +appmsg-error-null-pointer+)
        ((= (thread-block +wait-appmsg+ 0 0) 1) 0)
        (t +appmsg-error-no-message+)))   ; in a guest-call, where no thread can wait
(defhle "libSceSystemService" "sceAppMessagingSetEventFlag" (app flags)
  (setq *appmsg-flags* (logior *appmsg-flags* flags)) 0)
(defhle "libSceSystemService" "sceAppMessagingClearEventFlag" (app flags)
  (setq *appmsg-flags* (logand *appmsg-flags* (lognot flags))) 0)
;; (mask *flags clear)
(defhle "libSceSystemService" "sceAppMessagingTryGetEventFlag" (mask out clear)
  (if (= out 0)
      +appmsg-error-null-pointer+
      (let ((v (logand *appmsg-flags* mask)))
        (mem-write 64 out v :le)
        (when (/= (wrap 8 clear) 0) (setq *appmsg-flags* (logand *appmsg-flags* (lognot v))))
        0)))

;;; ---- USB storage through the system service ----------------------------------------------------------
;;; No device is attached: the list is empty, a device is not found, nothing maps. Callbacks for mount
;;; (1) and unmount (2) events are accepted and never called

(defconstant +usbs-error-invalid-argument+ #x80F40002)
(defconstant +usbs-error-device-not-found+ #x80F40004)
(defconstant +usbs-error-not-supported+ #x80F40005)
(define-ss-answer "libSceSystemService" 0 "sceSystemServiceUsbStorageTerm")
(defhle "libSceSystemService" "sceSystemServiceUsbStorageInit" (attr) 0)
(defhle "libSceSystemService" "sceSystemServiceUsbStorageGetDeviceList" (devices count)
  (if (or (= devices 0) (= count 0)) +usbs-error-invalid-argument+ (progn (mem-write 32 count 0 :le) 0)))
(defhle "libSceSystemService" "sceSystemServiceUsbStorageGetDeviceInfo" (device info)
  (if (= info 0) +usbs-error-invalid-argument+ +usbs-error-device-not-found+))
(defhle "libSceSystemService" "sceSystemServiceUsbStorageGetdentsOpen" (device fd size)
  (if (or (= fd 0) (= size 0)) +usbs-error-invalid-argument+ +usbs-error-device-not-found+))
;; (fd buffer size *read): no listing is open
(defhle "libSceSystemService" "sceSystemServiceUsbStorageGetdentsRead" (fd buf size out)
  (if (or (= buf 0) (= out 0)) +usbs-error-invalid-argument+ (progn (mem-write 64 out 0 :le) +usbs-error-not-supported+)))
;; (device directory u8*): the directory does not exist; the call answers 1 ([ANYPS5])
(defhle "libSceSystemService" "sceSystemServiceUsbStorageIsExist" (device dir out)
  (if (= out 0) +usbs-error-invalid-argument+ (progn (mem-write 8 out 0) 1)))
(defun usbs-event-check (type cb)
  (declare (type u64 type cb))
  (if (or (= cb 0) (not (or (= (wrap 32 type) 1) (= (wrap 32 type) 2)))) +usbs-error-invalid-argument+ 0))
(defhle "libSceSystemService" "sceSystemServiceUsbStorageRegisterCallback" (type cb arg) (usbs-event-check type cb))
(defhle "libSceSystemService" "sceSystemServiceUsbStorageUnregisterCallback" (type cb) (usbs-event-check type cb))
(defhle "libSceSystemService" "sceSystemServiceUsbStorageRegisterCallbackForMapAvailable" (device dir cb arg)
  (if (or (= dir 0) (= cb 0)) +usbs-error-invalid-argument+ 0))
(defhle "libSceSystemService" "sceSystemServiceUsbStorageRegisterCallbackForMapUnavailable" (device dir cb arg)
  (if (or (= dir 0) (= cb 0)) +usbs-error-invalid-argument+ 0))
(defhle "libSceSystemService" "sceSystemServiceUsbStorageRequestMap" (device dir flags size mp id)
  +usbs-error-device-not-found+)
(defhle "libSceSystemService" "sceSystemServiceUsbStorageRequestMapWSB" (device dir flags unknown mp status)
  +usbs-error-device-not-found+)

;;; ---- no known behaviour ------------------------------------------------------------------------------
;;; Neither reference describes these (AnyPS5 says only NotImplemented, or passes them on to a function
;;; that does; "#" names: NIDs whose names are not known): each logs its name at its first call and
;;; returns 0.

(defhle-todo "libSceSystemService"
  "sceCoredumpSequenceHandlerCancelCoredump" "sceCoredumpSequenceHandlerGetCoredumpStatus"
  "sceCoredumpSequenceHandlerGetCoredumpStatusByAppId" "sceCoredumpSequenceHandlerGetEventCache"
  "sceCoredumpSequenceHandlerGetWorkingEventSummary" "sceCoredumpSequenceHandlerUpdateEventCache"
  "sceCsbMgrCreateLocalSandbox" "sceCsbMgrDestroyLocalSandbox" "sceCsbMgrGetCurrentLocalSandboxId"
  "sceCsbMgrGetLocalSandboxIdList" "sceCsbMgrGetLocalSandboxInfo" "sceCsbMgrInitialize"
  "sceCsbMgrIssueStreamingSandboxInfo" "sceCsbMgrSetLocalSandboxInfo" "sceCsbMgrSwitchLocalSandbox"
  "sceCsbMgrTerminate" "sceLncUtilAcquireCpuBudgetOfExtraAudioDevices"
  "sceLncUtilAcquireCpuBudgetOfImeForBigApp" "sceLncUtilAcquireCpuBudgetOfInGameStore"
  "sceLncUtilActivateCdlg" "sceLncUtilAddLocalProcess" "sceLncUtilBlockAppSuspend"
  "sceLncUtilBlockingGetEventForDaemon" "sceLncUtilContinueApp" "sceLncUtilCrashSyscore"
  "sceLncUtilDeactivateCdlg" "sceLncUtilDeclareReadyForSuspend" "sceLncUtilExportSpmemConfigJson"
  "sceLncUtilFinishSpecialResume" "sceLncUtilForceKillApp" "sceLncUtilForceKillLocalProcess"
  "sceLncUtilGetAppCategory" "sceLncUtilGetAppFocusedAppStatus" "sceLncUtilGetAppStatus"
  "sceLncUtilGetAppStatusList" "sceLncUtilGetAppStatusListForShellUIReboot" "sceLncUtilGetAppType"
  "sceLncUtilGetCdlgExec" "sceLncUtilGetCdlgType" "sceLncUtilGetCoredumpState"
  "sceLncUtilGetDbgExecutablePath" "sceLncUtilGetEventForDaemon" "sceLncUtilGetEventForShellUI"
  "sceLncUtilGetGpuCrashFullDumpAppStatus" "sceLncUtilGetLocalProcessStatusList" "sceLncUtilGetParentSocket"
  "sceLncUtilGetResultKillApp" "sceLncUtilGetResultLaunchAppByTitleId"
  "sceLncUtilGetSpmemAllocatorConfigValue" "sceLncUtilGetSpmemConfigJson" "sceLncUtilGetVideoFinalizeState"
  "sceLncUtilImportSpmemConfigJson" "sceLncUtilIsActiveCdlg" "sceLncUtilIsCdlgActivated"
  "sceLncUtilIsCpuBudgetOfExtraAudioDevicesAvailable" "sceLncUtilIsHostBoot"
  "sceLncUtilKickCoredumpOnlyProcMem" "sceLncUtilKillLocalProcess" "sceLncUtilNotifyCoredumpRequestEnd"
  "sceLncUtilNotifyCoredumpRequestProgress" "sceLncUtilNotifyVshReady" "sceLncUtilRaiseException"
  "sceLncUtilRaiseExceptionLocalProcess" "sceLncUtilRegisterCallEntries"
  "sceLncUtilRegisterCdlgSharedMemoryName" "sceLncUtilRegisterDaemon" "sceLncUtilRegisterShellUI"
  "sceLncUtilReleaseCpuBudgetOfExtraAudioDevices" "sceLncUtilReleaseCpuBudgetOfImeForBigApp"
  "sceLncUtilReleaseCpuBudgetOfInGameStore" "sceLncUtilResumeApp" "sceLncUtilResumeLocalProcess"
  "sceLncUtilSetAppFocus" "sceLncUtilSetCdlgExec" "sceLncUtilSetControllerFocus"
  "sceLncUtilSetControllerFocusPermission" "sceLncUtilStartKillApp" "sceLncUtilStartLaunchAppByTitleId"
  "sceLncUtilSuspendApp" "sceLncUtilSuspendBackgroundApp" "sceLncUtilSuspendLocalProcess"
  "sceLncUtilTerminate" "sceLncUtilTryBlockAppSuspend" "sceLncUtilUnblockAppSuspend"
  "sceLncUtilUnregisterCdlgSharedMemoryName" "sceLncUtilUnregisterDaemon" "sceLncUtilUnregisterShellUI"
  "sceReportSequenceHandlerCancelReport" "sceReportSequenceHandlerExistsEvent"
  "sceReportSequenceHandlerGetEventCache" "sceReportSequenceHandlerRequestReport"
  "sceReportSequenceHandlerUpdateEventCache" "sceShellCoreUtilAcquireBgmCpuBudget"
  "sceShellCoreUtilAcquireRemotePlayCpuBudget" "sceShellCoreUtilAcquireSharePlayCpuBudget"
  "sceShellCoreUtilChangePbtcMode" "sceShellCoreUtilChangeRunLevel" "sceShellCoreUtilChangeToStaffModeForIDU"
  "sceShellCoreUtilCheckerAbort" "sceShellCoreUtilCleanupCrashReport" "sceShellCoreUtilClearAppData"
  "sceShellCoreUtilClearPs4AppCategoryDefaultsListUpdate" "sceShellCoreUtilClearPsnAccountInfo"
  "sceShellCoreUtilCrashReportRequestCancel" "sceShellCoreUtilDebugGetCffInfo"
  "sceShellCoreUtilDebugSetCffStatus" "sceShellCoreUtilDeclareBeginOfExternalStorageAppMove"
  "sceShellCoreUtilDeclareEndOfExternalStorageAppMove"
  "sceShellCoreUtilDeleteDiscInstalledTitleWorkaroundFile" "sceShellCoreUtilDeleteDownloadedHidConfigFile"
  "sceShellCoreUtilDeleteDownloadedNetEvConfigFile" "sceShellCoreUtilDeleteDownloadedTitleWorkaroundFile"
  "sceShellCoreUtilDoFsck" "sceShellCoreUtilDownloadHidConfigFileFromServer"
  "sceShellCoreUtilDownloadNetEvConfigFileFromServer" "sceShellCoreUtilDownloadTitleWorkaroundFileFromServer"
  "sceShellCoreUtilEndUmmDictation" "sceShellCoreUtilEnterPowerLockSection"
  "sceShellCoreUtilExecuteCrashReport" "sceShellCoreUtilExfatFormatExternalHdd" "sceShellCoreUtilExitApp"
  "sceShellCoreUtilExitAppWithValue" "sceShellCoreUtilExitMiniApp" "sceShellCoreUtilExitMiniAppWithValue"
  "sceShellCoreUtilFormatExternalHdd" "sceShellCoreUtilFormatHddForRestore" "sceShellCoreUtilGetAppData"
  "sceShellCoreUtilGetAppEnableTTS" "sceShellCoreUtilGetAppEnterButtonAssign"
  "sceShellCoreUtilGetAppLaunchTypeInfo" "sceShellCoreUtilGetAppLaunchedParamInt"
  "sceShellCoreUtilGetAppLaunchedParamIntByBudgetType" "sceShellCoreUtilGetAppLaunchedParamString"
  "sceShellCoreUtilGetAppLaunchedParamStringByBudgetType" "sceShellCoreUtilGetAutoPowerDownRemainingSeconds"
  "sceShellCoreUtilGetAvailableSizeM2" "sceShellCoreUtilGetBasicProductShape"
  "sceShellCoreUtilGetCdlgEnabledFreezeRendering" "sceShellCoreUtilGetCffConfig"
  "sceShellCoreUtilGetCheckerString" "sceShellCoreUtilGetCheckerStringEx"
  "sceShellCoreUtilGetCloudClientStatus" "sceShellCoreUtilGetConsoleToken"
  "sceShellCoreUtilGetCrashReportCoreFileSetSize" "sceShellCoreUtilGetCrashReportFilterInfoStart"
  "sceShellCoreUtilGetCrashReportInfoForBoot" "sceShellCoreUtilGetCrashReportInfoForBootStart"
  "sceShellCoreUtilGetCrashReportInfoStart" "sceShellCoreUtilGetCrashReportResult"
  "sceShellCoreUtilGetCrashReportStatus" "sceShellCoreUtilGetCrashReportUploadStatus"
  "sceShellCoreUtilGetDeviceIdByDeviceUniqueId" "sceShellCoreUtilGetDeviceIndexBehavior"
  "sceShellCoreUtilGetDeviceIndexBehaviorWithTimeout" "sceShellCoreUtilGetDeviceUniqueIdByDeviceId"
  "sceShellCoreUtilGetEffectiveTotalSizeOfUserPartition" "sceShellCoreUtilGetFsckProgress"
  "sceShellCoreUtilGetGnmCompositorOnScreenProfilerFlag" "sceShellCoreUtilGetHidConfigFileInfoString"
  "sceShellCoreUtilGetHidConfigFileString" "sceShellCoreUtilGetHidConfigName"
  "sceShellCoreUtilGetHidConfigNum" "sceShellCoreUtilGetIDUMode" "sceShellCoreUtilGetImposeMenuFlagForPs2Emu"
  "sceShellCoreUtilGetManifestFileStatus" "sceShellCoreUtilGetNeedSizeOfAppContent"
  "sceShellCoreUtilGetNetEvConfigFileInfoString" "sceShellCoreUtilGetNoticeScreenSkipFlagByAppId"
  "sceShellCoreUtilGetNpTitleId" "sceShellCoreUtilGetOutOfVrPlayZoneWarning" "sceShellCoreUtilGetPapcGamePcl"
  "sceShellCoreUtilGetPasscodeDisplayInfo" "sceShellCoreUtilGetPasscodeInputType"
  "sceShellCoreUtilGetPbtcUserInfoList" "sceShellCoreUtilGetPeripheralConnectionSessionId"
  "sceShellCoreUtilGetPlatformPrivacyDefinitionEventData" "sceShellCoreUtilGetProgressOfFormatExternalHdd"
  "sceShellCoreUtilGetProgressOfFsck" "sceShellCoreUtilGetPs4AppCategoryDefaultsListId"
  "sceShellCoreUtilGetPs4AppCategoryForTitleId" "sceShellCoreUtilGetPsStoreIconLayout"
  "sceShellCoreUtilGetPsStoreIconState" "sceShellCoreUtilGetPsnAccountInfo" "sceShellCoreUtilGetRunLevel"
  "sceShellCoreUtilGetSplashScreenState" "sceShellCoreUtilGetStreamingClientInfo"
  "sceShellCoreUtilGetSupportSiteURL" "sceShellCoreUtilGetSuspendConfirmationDialogFlag"
  "sceShellCoreUtilGetSystemBGState" "sceShellCoreUtilGetSystemBGWaveColor"
  "sceShellCoreUtilGetSystemBGWaveState" "sceShellCoreUtilGetTelemetryToken"
  "sceShellCoreUtilGetTitleWorkaroundFileInfoString" "sceShellCoreUtilGetTitleWorkaroundFileString"
  "sceShellCoreUtilGetUIStatus" "sceShellCoreUtilGetUmmStatus" "sceShellCoreUtilGetUserIdOfMorpheusUser"
  "sceShellCoreUtilGetVMStatsForTelemetry" "sceShellCoreUtilGetVRBaseMatRectangles"
  "sceShellCoreUtilGetVersionNumberOfCameraCalibrationData"
  "sceShellCoreUtilGoBackToKratosCurrentSessionGame" "sceShellCoreUtilHideBlocksFromUser"
  "sceShellCoreUtilIncrementVersionNumberOfCameraCalibrationData" "sceShellCoreUtilIsAccessibilityZoomLocked"
  "sceShellCoreUtilIsCronosInGameCommerceEnabled" "sceShellCoreUtilIsDddTemperatureDanger"
  "sceShellCoreUtilIsEChassisVariant" "sceShellCoreUtilIsEyeToEyeDistanceAdjusted"
  "sceShellCoreUtilIsIDUState" "sceShellCoreUtilIsInSystemSuspendBlackList"
  "sceShellCoreUtilIsInternalCronosUser" "sceShellCoreUtilIsInternalKratosUser"
  "sceShellCoreUtilIsKilledOrSuspendedByLogout" "sceShellCoreUtilIsLaunchBlockDialog"
  "sceShellCoreUtilIsLotusMicActivated" "sceShellCoreUtilIsM2StorageTemperatureDanger"
  "sceShellCoreUtilIsNeededCrashReport" "sceShellCoreUtilIsPowerSaveAlertRequested"
  "sceShellCoreUtilIsSharePlayCpuBudgetAcquired" "sceShellCoreUtilIsShowCrashReport"
  "sceShellCoreUtilIsTemperatureDanger" "sceShellCoreUtilIsTitleWorkaroundEnabled"
  "sceShellCoreUtilLaunchByUri" "sceShellCoreUtilLeavePowerLockSection" "sceShellCoreUtilLemSettingGet"
  "sceShellCoreUtilLemSettingGetList" "sceShellCoreUtilLemSettingReset" "sceShellCoreUtilLemSettingSet"
  "sceShellCoreUtilMakeManifestFile" "sceShellCoreUtilMicMuteKeyPressed" "sceShellCoreUtilMountAppRight"
  "sceShellCoreUtilMountDownloadDataForShellUI" "sceShellCoreUtilMountHddForBackup"
  "sceShellCoreUtilMountHddForRestore" "sceShellCoreUtilNavigateToAnotherApp"
  "sceShellCoreUtilNavigateToGoHome" "sceShellCoreUtilNavigateToLaunchedApp"
  "sceShellCoreUtilNotificationCancelForIDU" "sceShellCoreUtilNotificationRequestedForIDU"
  "sceShellCoreUtilNotifyBgmCoreTermination" "sceShellCoreUtilNotifyConnectAccountStatusChanged"
  "sceShellCoreUtilNotifyFsReadError" "sceShellCoreUtilNotifyImeStatusChanged"
  "sceShellCoreUtilNotifyPsnAccountInfoReceived" "sceShellCoreUtilNotifyStartEventToUniversalMicMute"
  "sceShellCoreUtilNotifySystemResumeTelemetryInfo" "sceShellCoreUtilNotifySystemSuspendTelemetryInfo"
  "sceShellCoreUtilNpDebugSpecialNotification" "sceShellCoreUtilPfAuthClientConsoleTokenClearCache"
  "sceShellCoreUtilPostActivityForPsNow" "sceShellCoreUtilPostErrorLog"
  "sceShellCoreUtilPostLaunchConfirmResult" "sceShellCoreUtilPostPsmEventToShellUI"
  "sceShellCoreUtilPreNotifyOfGameLiveStreaming" "sceShellCoreUtilPreNotifyOfRemotePlay"
  "sceShellCoreUtilPreNotifyOfSharePlay" "sceShellCoreUtilReleaseBgmCpuBudget"
  "sceShellCoreUtilReleaseRemotePlayCpuBudget" "sceShellCoreUtilReleaseSharePlayCpuBudget"
  "sceShellCoreUtilRemoveCffConfigFile" "sceShellCoreUtilReportSessionErrorToGaikaiController"
  "sceShellCoreUtilReportUnexpectedFatalErrorToSystemTelemetry" "sceShellCoreUtilRequestCameraCalibration"
  "sceShellCoreUtilRequestCffUpdate" "sceShellCoreUtilRequestEjectDevice" "sceShellCoreUtilRequestRebootApp"
  "sceShellCoreUtilRequestShutdown" "sceShellCoreUtilResetAllNoticeScreenSkipFlag"
  "sceShellCoreUtilResetAutoPowerDownTimer" "sceShellCoreUtilResetBgdcConfig"
  "sceShellCoreUtilResetNoticeScreenSkipFlag" "sceShellCoreUtilSetAppData"
  "sceShellCoreUtilSetBgmProhibition" "sceShellCoreUtilSetDeviceIndexBehavior"
  "sceShellCoreUtilSetGameLiveStreamingOnAirFlag" "sceShellCoreUtilSetGameLiveStreamingStatus"
  "sceShellCoreUtilSetGnmCompositorOnScreenProfilerFlag" "sceShellCoreUtilSetGpuLoadEmulationModeByAppId"
  "sceShellCoreUtilSetIDUMode" "sceShellCoreUtilSetImposeStatusFlag" "sceShellCoreUtilSetPsStoreIconLayout"
  "sceShellCoreUtilSetPsStoreIconState" "sceShellCoreUtilSetRemotePlayStatus"
  "sceShellCoreUtilSetSharePlayStatus" "sceShellCoreUtilSetSkipUpdateCheck"
  "sceShellCoreUtilSetSocialScreenStatus" "sceShellCoreUtilSetSplashScreenState"
  "sceShellCoreUtilSetSystemBGState" "sceShellCoreUtilSetSystemBGWaveColor"
  "sceShellCoreUtilSetSystemBGWaveState" "sceShellCoreUtilSetUIStatus" "sceShellCoreUtilSetUserFocus"
  "sceShellCoreUtilSetVRBaseMatRectangles" "sceShellCoreUtilShowCriticalErrorDialog"
  "sceShellCoreUtilShowErrorDialog" "sceShellCoreUtilShowErrorDialogWithFormatArgs"
  "sceShellCoreUtilShowErrorDialogWithParam" "sceShellCoreUtilShowPsUnderLockIndicator"
  "sceShellCoreUtilSignalUserInput" "sceShellCoreUtilStartPsNowGame" "sceShellCoreUtilStartUmmDictation"
  "sceShellCoreUtilStopPsNowGame" "sceShellCoreUtilSwitchMicMute" "sceShellCoreUtilTalkKeyEventReceived"
  "sceShellCoreUtilTelemetryCacheData" "sceShellCoreUtilTestBusTransferSpeed" "sceShellCoreUtilTickHeartBeat"
  "sceShellCoreUtilTriggerPapcUpdate" "sceShellCoreUtilTurnOffScreenSaver" "sceShellCoreUtilUnmountAppRight"
  "sceShellCoreUtilUnmountDownloadDataForShellUI" "sceShellCoreUtilUnmountHddForBackup"
  "sceShellCoreUtilUnmountHddForRestore" "sceShellCoreUtilUpdateTelemetryToken"
  "sceShellCoreutilGetCrashReportProcessInformation" "sceSystemModalDialogClose" "sceSystemModalDialogOpen"
  "sceSystemServiceAcquireBgmCpuBudget" "sceSystemServiceAddLocalProcess"
  "sceSystemServiceAddLocalProcessForJvm" "sceSystemServiceAddLocalProcessForPs2Emu"
  "sceSystemServiceAddLocalProcessForPsmKit" "sceSystemServiceAppGetAppInstallStatus"
  "sceSystemServiceChangeAcpClock" "sceSystemServiceChangeClock" "sceSystemServiceChangeCpuPstate"
  "sceSystemServiceChangeMemPstate" "sceSystemServiceDeclareReadyForSuspend"
  "sceSystemServiceDisablePersonalEyeToEyeDistanceSetting" "sceSystemServiceDisableVoiceRecognition"
  "sceSystemServiceEnablePersonalEyeToEyeDistanceSetting" "sceSystemServiceGetAppFocusedAppStatus"
  "sceSystemServiceGetAppStatus" "sceSystemServiceGetAppStatusListContainsDaemon"
  "sceSystemServiceGetAppType" "sceSystemServiceGetDbgExecutablePath" "sceSystemServiceGetEventForDaemon"
  "sceSystemServiceGetLocalProcessStatusList" "sceSystemServiceGetParentSocket"
  "sceSystemServiceGetParentSocketForJvm" "sceSystemServiceGetParentSocketForPs2Emu"
  "sceSystemServiceGetParentSocketForPsmKit" "sceSystemServiceGetPlatformPrivacyDefinitionData"
  "sceSystemServiceGetPlatformPrivacyDefinitionVersion" "sceSystemServiceGetPlatformPrivacySetting"
  "sceSystemServiceGetRecentLotusPushedButton" "sceSystemServiceGetRenderingMode"
  "sceSystemServiceGetSpotifyTitleId" "sceSystemServiceGetSubAppTitleId"
  "sceSystemServiceGetSubAppTitleIdForSP" "sceSystemServiceGetTitleWorkaroundInfo"
  "sceSystemServiceGetUIStatus" "sceSystemServiceGetVersionNumberOfCameraCalibrationData"
  "sceSystemServiceInitializeForShellCore" "sceSystemServiceInvokeAppLaunchLink"
  "sceSystemServiceKillLocalProcess" "sceSystemServiceKillLocalProcessForJvm"
  "sceSystemServiceKillLocalProcessForPs2Emu" "sceSystemServiceKillLocalProcessForPsmKit"
  "sceSystemServiceLaunchApp" "sceSystemServiceLaunchEventDetails" "sceSystemServiceLaunchStore"
  "sceSystemServiceLaunchSystemDeeplink" "sceSystemServiceLaunchTournamentList"
  "sceSystemServiceLaunchTournamentsTeamProfile" "sceSystemServiceLaunchUdsApp"
  "sceSystemServiceLaunchWebApp" "sceSystemServiceNavigateToAnotherApp" "sceSystemServiceNavigateToGoBack"
  "sceSystemServiceNavigateToGoBackWithValue" "sceSystemServiceNavigateToGoHome"
  "sceSystemServiceNotifyBgmCoreTermination" "sceSystemServiceRaiseExceptionLocalProcess"
  "sceSystemServiceRegisterDaemon" "sceSystemServiceReleaseBgmCpuBudget"
  "sceSystemServiceRequestCameraCalibration" "sceSystemServiceRequestPowerOff"
  "sceSystemServiceRequestReboot" "sceSystemServiceResumeLocalProcess" "sceSystemServiceSaveVideoToken"
  "sceSystemServiceSetControllerFocusPermission" "sceSystemServiceSetOutOfVrPlayAreaFlag"
  "sceSystemServiceSetOutOfVrPlayZoneWarning" "sceSystemServiceSetPowerSaveLevel"
  "sceSystemServiceShowClosedCaptionAdvancedSettings" "sceSystemServiceShowClosedCaptionSettings"
  "sceSystemServiceShowErrorDialog" "sceSystemServiceShowEyeToEyeDistanceSetting"
  "sceSystemServiceShowImposeMenuForPs2Emu" "sceSystemServiceSuspendBackgroundApp"
  "sceSystemServiceSuspendLocalProcess" "sceSystemServiceSwitchToNonVRApp" "sceSystemServiceSwitchToVRApp"
  "sceSystemServiceTelemetrySetData" "sceSystemServiceTelemetrySetData2"
  "sceSystemServiceTelemetrySetData2WithUserId" "sceSystemServiceTickVideoPlayback"
  "sceSystemServiceTurnOffScreenSaver" "sceSystemServiceUnknown_M_KwxF0amiw"
  "sceSystemServiceUsbStorageGetdentsClose" "sceSystemServiceUsbStorageRequestUnmap"
  "sceSystemServiceUsbStorageUnregisterCallbackForMapAvailable"
  "sceSystemServiceUsbStorageUnregisterCallbackForMapUnavailable" "sceSystemStateMgrCancelShutdownTimer"
  "sceSystemStateMgrEnterMediaPlaybackMode" "sceSystemStateMgrEnterStandby"
  "sceSystemStateMgrExtendShutdownTimer" "sceSystemStateMgrExtendShutdownTimerForPostAutoUpdateProcess"
  "sceSystemStateMgrGetCurrentState" "sceSystemStateMgrGetRebootCause" "sceSystemStateMgrGetTriggerCode"
  "sceSystemStateMgrIsGpuPerformanceNormal" "sceSystemStateMgrIsStandbyModeEnabled"
  "sceSystemStateMgrLeaveMediaPlaybackMode" "sceSystemStateMgrNotifySystemSuspendResumeProgress"
  "sceSystemStateMgrReboot" "sceSystemStateMgrRequestToKeepMainOnStandby"
  "sceSystemStateMgrSendCecOneTouchPlayCommand" "sceSystemStateMgrStartRebootTimer"
  "sceSystemStateMgrStartShutdownTimer" "sceSystemStateMgrStartStadbyTimer"
  "sceSystemStateMgrStartVshAutoUpdateTimer" "sceSystemStateMgrTickMusicPlayback"
  "sceSystemStateMgrTickPartyChat" "sceSystemStateMgrTickVideoPlayback" "sceSystemStateMgrTurnOff"
  "sceSystemStateMgrVshAutoUpdate" "sceSystemStateMgrWaitVshAutoUpdateVerifyDone" "sceSystemStateMgrWakeUp"
  "#16waHD4tFBo" "#1m-E1Xh8COo" "#7eu2qjQGigw" "#90unWbnI0qE" "#E-bXVJqwGZw" "#G3oPdw3lkps" "#KgiwSrROsIQ"
  "#LxGOxroprpg" "#M+KwxF0amiw" "#NXFtO8BfVeo" "#Oxh0CSsTZ78" "#OyTwhCKWXi4" "#U0HutHWnMBM" "#VDs9VSjSJh0"
  "#ZWNP+-dWr8E" "#axzblV8OvWU" "#bJyWctnSXyU" "#bUNkT3XDg0Y" "#c5+4Scso9EU" "#fBGD-HNimSk" "#fPAZ5DBsDxo"
  "#ifJiF5witJ4" "#kDGjRMtUDxo" "#lgpIdZ8T0xg" "#pj1SzIAxPlk" "#qdTPJWjquDc" "#rIqPq0oWlrg" "#sgYo-zXHQRE"
  "#tPMOYbbviYs" "#uElcdmhh-c8" "#xn-HgPW29x4" "#y16IXiJfafA" "#yOiZq+9-ZMQ")
