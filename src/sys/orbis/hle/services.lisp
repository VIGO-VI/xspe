;;;; services.lisp - the system services a game initializes: users, app content, dialogs, system
;;;; modules, the system service, the input method, the disc map, pads, audio out, signals,
;;;; exception handlers.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; What a game asks of the system at start-up before it draws: one user
;;;; logged in (user 1, "kit"), every system module "loaded" (the HLE is the
;;;; module), no add-on content, no system dialogs, the system UI never over
;;;; the game. Pads come from the host (lib/hosts.lisp: host-pad-state,
;;;; host-pad-axes); audio out paces its caller as the device would (a port's
;;;; output call returns when its previous buffer has played) and plays
;;;; nothing yet. Names, NIDs, arguments, structures and error codes as
;;;; shadPS4's src/core/libraries (user_service, app_content, sysmodule,
;;;; system/systemservice, ime, disc_map, pad, audio/audioout, ajm) declare them
;;;; [SHADPS4]; signals as FreeBSD's (sys/signal.h).

(in-package :sys.orbis)

;;; ---- users (libSceUserService) -------------------------------------------------------------------

(defconstant +user-id+ 1)
(defconstant +user-error-no-event+ #x80960007)

(defhle "libSceUserService" "sceUserServiceInitialize" (params) 0)
(defhle "libSceUserService" "sceUserServiceTerminate" () 0)
(defhle "libSceUserService" "sceUserServiceGetInitialUser" (out) (mem-write 32 out +user-id+ :le) 0)
;; SceUserServiceLoginUserIdList: four user ids, -1 where none
(defhle "libSceUserService" "sceUserServiceGetLoginUserIdList" (out)
  (mem-write 32 out +user-id+ :le)
  (dotimes (i 3) (mem-write 32 (+ out 4 (* 4 i)) #xFFFFFFFF :le))
  0)
(defhle "libSceUserService" "sceUserServiceGetUserName" (user name size)
  (when (>= size 4)
    (mem-write 8 name 107) (mem-write 8 (+ name 1) 105) (mem-write 8 (+ name 2) 116) (mem-write 8 (+ name 3) 0))
  0)
;; SceUserServiceEvent (type: 0 login, 1 logout; the user id): user 1's login, once, as the system
;; queues it when the user is logged in at boot (shadPS4's user_manager.cpp LoginUser, AddUserServiceEvent);
;; then no login or logout ever happens. Unity's PS4 player fills its user slots (id, colour, name,
;; pad) only from these events
(declaim (type u32 *user-login-sent*))
(defparameter *user-login-sent* 0)
(defhle "libSceUserService" "sceUserServiceGetEvent" (event)
  (cond ((= *user-login-sent* 1) +user-error-no-event+)
        (t (setq *user-login-sent* 1)
           (mem-write 32 event 0 :le)
           (mem-write 32 (+ event 4) +user-id+ :le)
           0)))
;; SceUserServiceUserColor: 0 blue, the first player's
(defhle "libSceUserService" "sceUserServiceGetUserColor" (user out)
  (cond ((= out 0) #x80960005)          ; SCE_USER_SERVICE_ERROR_INVALID_ARGUMENT
        ((/= user +user-id+) #x80960009)  ; _NOT_LOGGED_IN
        (t (mem-write 32 out 0 :le) 0)))
;; The user's settings: the accessibility ones a game reads (u32 each: chat transcription off, the
;; press-and-hold delay 0 (normal), trigger effects on, vibration on, zoom off, zoom following the
;; focus on), the age level (#xFFFFFFFF: no restriction) and the game presets (SceUserServiceGamePresets,
;; 40 bytes: its size u64 at 0, then difficulty, priority, four view inversions, subtitles and audio
;; language, u32 each, all 0), as [ANYPS5] core/libs/prx/libSceUserService/Export.cpp and [KYTYPS5]
;; src/libs/libUserService.cpp answer them
(defconstant +user-error-invalid-argument+ #x80960005)
(defconstant +user-error-not-logged-in+ #x80960009)
(defmacro define-user-setting (name value)
  `(defhle "libSceUserService" ,name (user out)
     (cond ((/= (wrap 32 user) +user-id+) +user-error-not-logged-in+)
           ((= out 0) +user-error-invalid-argument+)
           (t (mem-write 32 out ,value :le) 0))))
(define-user-setting "sceUserServiceGetAccessibilityChatTranscription" 0)
(define-user-setting "sceUserServiceGetAccessibilityPressAndHoldDelay" 0)
(define-user-setting "sceUserServiceGetAccessibilityTriggerEffect" 1)
(define-user-setting "sceUserServiceGetAccessibilityVibration" 1)
(define-user-setting "sceUserServiceGetAccessibilityZoomEnabled" 0)
(define-user-setting "sceUserServiceGetAccessibilityZoomFollowFocus" 1)
(define-user-setting "sceUserServiceGetAgeLevel" #xFFFFFFFF)
;; the presets: the size the game set (40 when 0 or more) cleared, then 40 as the size
(defhle "libSceUserService" "sceUserServiceGetGamePresets" (user presets)
  (cond ((= presets 0) +user-error-invalid-argument+)
        ((/= (wrap 32 user) +user-id+) +user-error-not-logged-in+)
        (t (let ((n (mem-read 64 presets :le)))
             (guest-zero (wrap 32 presets) (if (or (= n 0) (> n 40)) 40 n))
             (mem-write 64 presets 40 :le)
             0))))

;;; ---- app content, dialogs, system modules ----------------------------------------------------------

;; SceAppContentBootParam: attr (no add-on content at boot) and reserved bytes
(defhle "libSceAppContent" "sceAppContentInitialize" (init boot)
  (when (/= boot 0) (dotimes (i 8) (mem-write 32 (+ boot (* 4 i)) 0 :le)))
  0)
(defhle "libSceAppContent" "sceAppContentAppParamGetInt" (id out) (mem-write 32 out 0 :le) 0)
(defhle "libSceAppContent" "sceAppContentGetAddcontInfoList" (label list n hit)
  (when (/= hit 0) (mem-write 32 hit 0 :le))
  0)
;; Add-on content: there is none, so none mounts (the mount point, 16 bytes, cleared) and none is
;; mounted. Download data: no quota declared, so 0 KiB free in "/download0".."/download2". Temporary
;; data: "/temp0", one mount (BUSY a second time), with 1 GiB free (KytyPS5's answer when the host's
;; is not known). Arguments, mount points and error codes as [ANYPS5] core/libs/prx/libSceAppContent/
;; Export.cpp and [KYTYPS5] src/libs/libAppContent.cpp. The kernel's file calls do not reach "/temp0"
;; yet (kernel.lisp's mounts are "/savedataN" and "/data")
(defconstant +ac-error-parameter+ #x80D90002)
(defconstant +ac-error-busy+ #x80D90003)
(defconstant +ac-error-not-mounted+ #x80D90004)
(defconstant +ac-error-not-found+ #x80D90005)
(declaim (type u32 *ac-temp-mounted*))
(defparameter *ac-temp-mounted* 0)

(defhle "libSceAppContent" "sceAppContentAddcontMount" (service label mp)
  (cond ((or (= mp 0) (= label 0)) +ac-error-parameter+)
        (t (guest-zero (wrap 32 mp) 16) +ac-error-not-found+)))
(defhle "libSceAppContent" "sceAppContentAddcontUnmount" (mp)
  (if (= mp 0) +ac-error-parameter+ +ac-error-not-found+))
(defhle "libSceAppContent" "sceAppContentDownloadDataGetAvailableSpaceKb" (mp out)
  (cond ((or (= mp 0) (= out 0)) +ac-error-parameter+)
        ((not (and (bytes= mp "/download") (>= (mem-read 8 (+ mp 9)) 48) (<= (mem-read 8 (+ mp 9)) 50)
                   (= (mem-read 8 (+ mp 10)) 0)))
         +ac-error-not-mounted+)
        (t (mem-write 64 out 0 :le) 0)))
(defun ac-temp-p (mp)
  "is the mount point at MP \"/temp0\", mounted?"
  (declare (type u64 mp))
  (and (= *ac-temp-mounted* 1) (bytes= mp "/temp0") (= (mem-read 8 (+ mp 6)) 0)))
;; (option mount-point): option 1 formats it (clears it) as it mounts
(defhle "libSceAppContent" "sceAppContentTemporaryDataMount2" (option mp)
  (cond ((or (= mp 0) (> (wrap 32 option) 1)) +ac-error-parameter+)
        ((= *ac-temp-mounted* 1) +ac-error-busy+)
        (t (guest-zero (wrap 32 mp) 16)
           (put-literal mp "/temp0")
           (setq *ac-temp-mounted* 1)
           0)))
(defhle "libSceAppContent" "sceAppContentTemporaryDataFormat" (mp)
  (cond ((= mp 0) +ac-error-parameter+)
        ((not (ac-temp-p mp)) +ac-error-not-mounted+)
        (t 0)))
(defhle "libSceAppContent" "sceAppContentTemporaryDataGetAvailableSpaceKb" (mp out)
  (cond ((or (= mp 0) (= out 0)) +ac-error-parameter+)
        ((not (ac-temp-p mp)) +ac-error-not-mounted+)
        (t (mem-write 64 out 1048576 :le) 0)))
(defhle "libSceCommonDialog" "sceCommonDialogInitialize" () 0)
(defhle "libSceCommonDialog" "sceCommonDialogIsUsed" () 0)
;; A system module the game ships (sysmodule's "game" modules, flag 4 in shadPS4's
;; sysmodule_table.h: /app0/sce_module/<name>.prx) is loaded and started as guest code (LLE),
;; once (load-start-module); the others are the HLE, "loaded" already. The names by id, as the table
(defmacro define-sysmodule-game-load (&rest pairs)
  `(defun sysmodule-game-load (id)
     "load the game's module for sysmodule ID -> 0, an error, or #xFFFFFFFF when ID is not a game module"
     (declare (type u64 id))
     (case id
       ,@(mapcar (lambda (p)
                   `(,(first p)
                     (let* ((top *stage-top*) (buf (stage-alloc 256))
                            (n (put-literal buf ,(format nil "/app0/sce_module/~A.prx" (second p)))))
                       (mem-write 8 (+ buf n) 0)
                       (let ((r (load-start-module buf 0 0 0)))
                         (setq *stage-top* top)
                         r))))
                 pairs)
       (otherwise #xFFFFFFFF))))
(define-sysmodule-game-load
  (#x38 "libSceFace") (#x39 "libSceSmart") (#x86 "libSceS3DConversion") (#x93 "libSceHand")
  (#xCB "libSceHeadTracker") (#xD8 "libSceFaceTracker") (#xD9 "libSceHandTracker")
  (#xE8 "libSceAudioLatencyEstimation") (#xF7 "libSceNpToolkit") (#xFE "libSceJobManager")
  (#x102 "libSceNpToolkit2") (#x115 "libSceNpCppWebApi") (#x135 "libSceFontGsm"))

(defhle "libSceSysmodule" "sceSysmoduleLoadModule" (id)
  (let ((r (sysmodule-game-load id))) (if (= r #xFFFFFFFF) 0 r)))
(defhle "libSceSysmodule" "sceSysmoduleLoadModuleInternal" (id) 0)
(defhle "libSceSysmodule" "sceSysmoduleLoadModuleInternalWithArg" (id) 0)
(defhle "libSceSysmodule" "sceSysmoduleUnloadModule" (id) 0)
(defhle "libSceSysmodule" "sceSysmoduleIsLoaded" (id) 0)

;;; ---- the system service ------------------------------------------------------------------------------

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
(defhle "libSceSystemService" "sceSystemServiceLoadExec" (path argv)
  (if (or (= path 0) (= (mem-read 8 path) 0))
      +ss-error-parameter+
      (progn (say 0 "systemservice: LoadExec " (text (wrap 32 path) (cstr-len (wrap 32 path) 1024))
                  ": another program is not run, the run stops")
             (setq *cpu-stopped* 1 *exit-code* 0)
             0)))

;; (device *request size blocking): a notification the system shows over the program, here said on
;; the log. The request's message is a C string at offset #x2D of the request (of #xC30 bytes) and the
;; result 0 *unverified*: neither reference declares the function; the layout is the homebrew SDKs'
;; OrbisNotificationRequest as remembered, and a PS5 test program writes its text at #x2D with a size
;; of #xC30
(defhle "libkernel" "sceKernelSendNotificationRequest" (device req size blocking)
  (when (and (/= req 0) (> size #x2D))
    (let ((msg (wrap 32 (+ req #x2D))))
      (say 0 "notification: " (text msg (cstr-len msg (wrap 32 (min 1023 (- size #x2E))))))))
  0)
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

;;; ---- the input method (libSceIme): no USB keyboard attached ---------------------------------------
;;; sceImeKeyboardOpen keeps nothing but that it is open (the library then waits for a keyboard);
;;; sceImeUpdate then delivers no event (OK), and without an open keyboard or IME says NOT_OPENED, as
;;; shadPS4's ime.cpp. With it open, no keyboard is connected: the resource ids
;;; (SceImeKeyboardResourceIdArray: the user, then five ids, 0 for none) say the connection failed, and
;;; no resource id has information (SceImeKeyboardInfo is not written), as [KYTYPS5] src/libs/ime.cpp

(declaim (type u32 *ime-keyboard-open*))
(defparameter *ime-keyboard-open* 0)
(defconstant +ime-error-not-opened+ #x80BC0002)
(defconstant +ime-error-busy+ #x80BC0001)

(defhle "libSceIme" "sceImeKeyboardOpen" (user param)
  (cond ((= param 0) #x80BC0031)          ; SCE_IME_ERROR_INVALID_ADDRESS
        ((= *ime-keyboard-open* 1) +ime-error-busy+)
        (t (setq *ime-keyboard-open* 1) 0)))
(defhle "libSceIme" "sceImeKeyboardClose" (user)
  (if (= *ime-keyboard-open* 0) +ime-error-not-opened+ (progn (setq *ime-keyboard-open* 0) 0)))
(defhle "libSceIme" "sceImeUpdate" (handler)
  (if (= *ime-keyboard-open* 0) +ime-error-not-opened+ 0))
(defconstant +ime-error-connection-failed+ #x80BC0004)
(defconstant +ime-error-invalid-user-id+ #x80BC0010)
(defconstant +ime-error-no-resource-id+ #x80BC0023)
(defconstant +ime-error-invalid-address+ #x80BC0031)
(defhle "libSceIme" "sceImeKeyboardGetResourceId" (user ids)
  (cond ((= ids 0) +ime-error-invalid-address+)
        ((= (wrap 32 user) #xFFFFFFFF) +ime-error-invalid-user-id+)
        (t (guest-zero (wrap 32 ids) 24)
           (mem-write 32 ids user :le)
           (if (= *ime-keyboard-open* 1) +ime-error-connection-failed+ +ime-error-not-opened+))))
(defhle "libSceIme" "sceImeKeyboardGetInfo" (id info)
  (cond ((= info 0) +ime-error-invalid-address+)
        ((= *ime-keyboard-open* 0) +ime-error-not-opened+)
        (t +ime-error-no-resource-id+)))

;;; ---- the disc map (libSceDiscMap: Fios2 asks where a file's bytes lie) -----------------------------
;;; no bitmap: every request is read from the package, as shadPS4's src/core/libraries/disc_map

(defconstant +disc-map-error-no-bitmap-info+ #x81100004)
(defhle "libSceDiscMap" "sceDiscMapIsRequestOnHDD" (path offset nbytes ret) +disc-map-error-no-bitmap-info+)
(defhle "libSceDiscMap" "sceDiscMapGetPackageSize" (flags r1 r2) +disc-map-error-no-bitmap-info+)
(defhle "libSceDiscMap" "Func_7C980FFB0AA27E7A" (path offset nbytes flags r1 r2)
  (when (/= flags 0) (mem-write 32 flags 0 :le))
  (when (/= r1 0) (mem-write 32 r1 0 :le))
  (when (/= r2 0) (mem-write 32 r2 0 :le))
  0)

;;; ---- signals --------------------------------------------------------------------------------------
;;; masks and POSIX actions are kept nowhere: an old set or action reads empty (sigset_t: 128 bits;
;;; struct sigaction: handler, flags, mask: 32 bytes). The exception handlers (sceKernelRaiseException's
;;; signals) are thread.lisp's

(defhle "libkernel" "_sigprocmask" (how set oset) (when (/= oset 0) (mem-write 128 oset 0 :le)) 0)
(defhle "libkernel" "sigprocmask" (how set oset) (when (/= oset 0) (mem-write 128 oset 0 :le)) 0)
(defhle "libkernel" "_sigaction" (sig act oact)
  (when (/= oact 0) (mem-write 128 oact 0 :le) (mem-write 128 (+ oact 16) 0 :le))
  0)
(defhle "libkernel" "sigaction" (sig act oact)
  (when (/= oact 0) (mem-write 128 oact 0 :le) (mem-write 128 (+ oact 16) 0 :le))
  0)
;; signal sets (sigset_t: four 32-bit words, signal N at bit N - 1), as shadPS4's
;; src/core/libraries/kernel/threads/exception.cpp
(defhle "libkernel" "sigemptyset" (set) (mem-write 128 set 0 :le) 0)
(defhle "libkernel" "sigfillset" (set) (mem-write 128 set (1- (ash 1 128)) :le) 0)
(defun sigset-bit (set sig on)
  (declare (type u64 set sig on))
  (if (or (< sig 1) (> sig 128))
      (progn (set-errno 22) #xFFFFFFFF)                ; EINVAL, -1
      (let* ((w (+ set (* 4 (floor (- sig 1) 32)))) (b (ash 1 (mod (- sig 1) 32))) (v (mem-read 32 w :le)))
        (mem-write 32 w (if (= on 1) (logior v b) (logand v (lognot b))) :le)
        0)))
(defhle "libkernel" "sigaddset" (set sig) (sigset-bit set sig 1))
(defhle "libkernel" "sigdelset" (set sig) (sigset-bit set sig 0))
;; the page size: 16 KiB (shadPS4's kernel.cpp posix_getpagesize)
(defhle "libkernel" "getpagesize" () #x4000)
(defhle "libkernel" "_sceKernelRtldSetApplicationHeapAPI" (api) 0)
(defhle "libkernel" "sceLibcHeapGetTraceInfo" (info) 0)

;;; ---- pads (libScePad) --------------------------------------------------------------------------------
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

(defhle "libScePad" "scePadInit" () 0)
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

;; the mouse (libSceMouse, KytyPS5's): one, never moved; a read gives no samples
(defhle "libSceMouse" "sceMouseInit" () 0)
(defhle "libSceMouse" "sceMouseOpen" (user type index param)
  (if (or (/= (wrap 32 type) 0) (> (wrap 32 index) 1)) #x80DF0001 1))
(defhle "libSceMouse" "sceMouseClose" (handle) (if (= (wrap 32 handle) 0) #x80DF0003 0))
(defhle "libSceMouse" "sceMouseRead" (handle data num)
  (cond ((or (= (wrap 32 handle) 0) (>= (wrap 32 handle) #x80000000)) #x80DF0003)
        ((or (= data 0) (= (wrap 32 num) 0) (>= (wrap 32 num) #x80000000)) #x80DF0001)
        (t 0)))

;; the motion controller (libSceMove): none attached
(defhle "libSceMove" "sceMoveInit" () 0)
(defhle "libSceMove" "sceMoveTerm" () 0)

;;; ---- audio out (libSceAudioOut) ---------------------------------------------------------------------
;;; Ports by handle (1..8): their grain (samples per output call), rate, type and format (the low
;;; byte of the open's param: 0..2 s16 mono, stereo, 8 channels, 3..5 the same in float, 6 and 7 s16
;;; and float 8 channels in the standard order, as [KYTYPS5] src/libs/audio.cpp AudioOutOpen reads
;;; it). An output call sleeps for its buffer's time (grain / rate), which is what paces a game's
;;; mixer thread; the samples are not played yet (TODO: to the host's audio sink, hosts.lisp's
;;; host-audio-block). The port state and pad speaker calls are audio.lisp's. Error codes as
;;; [KYTYPS5] src/libs/errno.h (INVALID_PORT #x80260003; #x80260004 is INVALID_POINTER)

(declaim (type (simple-array u32 (9)) *aout-grain* *aout-rate* *aout-type* *aout-format*))
(defparameter *aout-grain* (make-array 9 :element-type 'u32 :initial-element 0))
(defparameter *aout-rate* (make-array 9 :element-type 'u32 :initial-element 0))
(defparameter *aout-type* (make-array 9 :element-type 'u32 :initial-element 0))
(defparameter *aout-format* (make-array 9 :element-type 'u32 :initial-element 0))
(declaim (type (simple-array u64 (9)) *aout-last*))
(defparameter *aout-last* (make-array 9 :element-type 'u64 :initial-element 0))   ; the last output's time
(defconstant +aout-error-port-full+ #x80260005)
(defconstant +aout-error-invalid-port+ #x80260003)

(defhle "libSceAudioOut" "sceAudioOutInit" () 0)
(defhle "libSceAudioOut" "sceAudioOutOpen" (user type index len freq param)
  (let ((h 0))
    (dotimes (k 8) (when (and (= h 0) (= (aref *aout-grain* (+ k 1)) 0)) (setq h (+ k 1))))
    (if (= h 0)
        +aout-error-port-full+
        (progn (setf (aref *aout-last* h) 0 (aref *aout-grain* h) (max 1 (wrap 32 len)) (aref *aout-rate* h) (max 1 (wrap 32 freq))
                     (aref *aout-type* h) (wrap 32 type) (aref *aout-format* h) (logand param #xFF))
               h))))
(defhle "libSceAudioOut" "sceAudioOutClose" (h)
  (if (and (>= h 1) (<= h 8)) (progn (setf (aref *aout-grain* h) 0) 0) +aout-error-invalid-port+))
(defhle "libSceAudioOut" "sceAudioOutSetVolume" (h flag vol) 0)
(defhle "libSceAudioOut" "sceAudioOutOutput" (h ptr)
  (if (and (>= h 1) (<= h 8) (/= (aref *aout-grain* h) 0))
      (if (= ptr 0)
          0
          (progn (setf (aref *aout-last* h) (floor *cpu-insns* 1600))
                 (thread-sleep (floor (* 1000000 (aref *aout-grain* h)) (aref *aout-rate* h)))))
      +aout-error-invalid-port+))

;;; ---- the audio codec manager (libSceAjm): a context, no codec yet -----------------------------------

(defhle "libSceAjm" "sceAjmInitialize" (reserved ctx) (mem-write 32 ctx 1 :le) 0)
(defhle "libSceAjm" "sceAjmModuleRegister" (ctx codec reserved) 0)
(defhle "libSceAjm" "sceAjmModuleUnregister" (ctx codec) 0)
(defhle "libSceAjm" "sceAjmFinalize" (ctx) 0)

;;; ---- the PS5's system state ---------------------------------------------------------------------
;;; Not a PS5 Pro ("Trinity"): the operation mode 2, submode 0; the GPO lights set nothing; a UUID
;;; from a counter (a run is the same each time). As [KYTYPS5] src/libs/libKernel.cpp answers them.
(declaim (type u64 *uuid-seq*))
(defparameter *uuid-seq* 0)
(defhle "libkernel" "sceKernelIsTrinityMode" () 0)
(defhle "libkernel" "sceKernelGetOperationMode" (mode submode)
  (when (/= mode 0) (mem-write 32 mode 2 :le))
  (when (/= submode 0) (mem-write 32 submode 0 :le))
  0)
(defhle "libkernel" "sceKernelSetGPO" (bits) 0)
(defhle "libkernel" "sceKernelUuidCreate" (uuid)
  (if (= uuid 0)
      #x80020016
      (progn (setq *uuid-seq* (wrap 64 (+ *uuid-seq* 1)))
             (mem-write 64 uuid #x4B49543A55554944 :le)       ; "DIUU:TIK", then the counter
             (mem-write 64 (+ uuid 8) *uuid-seq* :le)
             0)))
