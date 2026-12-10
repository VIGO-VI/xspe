;;;; user.lisp - the users (libSceUserService): who is logged in, their names, numbers, colours,
;;;; settings, home directories, user groups and events.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; One user is logged in, user 1 ("kit"), the foreground and initial user, the only one registered (of
;;;; four a console logs in at once, ids 1 to 4 here); no guest. Its settings are the defaults the
;;;; references give. No user group exists: the system's user-group files (/system_data/priv/home/
;;;; user_list.dat and its numbered copies, user_group_name.dat.N) are not there, so asking or setting
;;;; the current group answers the kernel's ENOENT as opening them would. No user logs in or out after
;;;; the start, so a registered event callback is kept but never called. Arguments, results, layouts and
;;;; error codes as shadPS4's src/core/libraries/system/userservice [SHADPS4], [ANYPS5]
;;;; core/libs/prx/libSceUserService (Export.cpp, UserService.hpp) and [KYTYPS5]
;;;; src/libs/libUserService.cpp.

(in-package :sys.orbis)

(defconstant +user-id+ 1)
(defconstant +user-error-no-event+ #x80960007)

;; initialized: once Initialize or Initialize2 ran (Terminate forgets it). A second initialization is
;; accepted ([KYTYPS5]; [ANYPS5] answers ALREADY_INITIALIZED): the game and its plugins may each do it
(declaim (type u8 *user-init*))
(defparameter *user-init* 0)
(defhle "libSceUserService" "sceUserServiceInitialize" (params) (setq *user-init* 1) 0)
(defhle "libSceUserService" "sceUserServiceTerminate" () (setq *user-init* 0) 0)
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

;;; ---- the rest of what the references describe ----------------------------------------------------

(defconstant +user-error-not-initialized+ #x80960002)
(defconstant +user-error-buffer-too-short+ #x8096000A)
(defconstant +user-error-unknown-user+ #x80960105)
(defconstant +user-kernel-enoent+ #x80020002)
(defconstant +user-max+ 4)               ; users logged in at once: ids 1 to 4
(defconstant +user-groups-max+ 128)

(defun user-known-p (user)
  "is USER one of the ids a logged-in user can have"
  (declare (type u64 user))
  (let ((u (wrap 32 user))) (and (>= u +user-id+) (< u (+ +user-id+ +user-max+)))))
(defun user-logged-in-p (user)
  (declare (type u64 user))
  (= (wrap 32 user) +user-id+))

(defun put-hex8 (ea v)
  "store V as eight lower-case hex digits at EA"
  (declare (type u64 ea v))
  (dotimes (i 8)
    (let ((d (logand (ash v (- (* 4 (- 7 i)))) 15)))
      (mem-write 8 (+ ea i) (if (< d 10) (+ 48 d) (+ 87 d)))))
  nil)

(defhle "libSceUserService" "sceUserServiceGetForegroundUser" (out)
  (if (= out 0) +user-error-invalid-argument+ (progn (mem-write 32 out +user-id+ :le) 0)))
;; (priority affinity): the service thread's priority, #x100 to #x2FF
(defhle "libSceUserService" "sceUserServiceInitialize2" (priority mask)
  (let ((p (wrap 32 priority)))
    (if (or (< p #x100) (> p #x2FF)) +user-error-invalid-argument+ (progn (setq *user-init* 1) 0))))
;; the user's number: its place among the users logged in at once, from 1
(defhle "libSceUserService" "sceUserServiceGetUserNumber" (user out)
  (if (or (= out 0) (not (user-known-p user)))
      +user-error-invalid-argument+
      (progn (mem-write 32 out (- (wrap 32 user) +user-id+ -1) :le) 0)))
;; SceUserServiceRegisteredUserIdList: sixteen user ids, -1 where none
(defun put-registered-users (ids)
  (declare (type u64 ids))
  (mem-write 32 ids +user-id+ :le)
  (dotimes (i 15) (mem-write 32 (+ ids 4 (* 4 i)) #xFFFFFFFF :le))
  nil)
(defhle "libSceUserService" "sceUserServiceGetRegisteredUserIdList" (list)
  (if (= list 0) +user-error-invalid-argument+ (progn (put-registered-users list) 0)))
;; (ids[16] *count): the same list and the number of users in it
(defhle "libSceUserService" "sceUserServiceGetRegisteredHomeUserIdList" (ids count)
  (if (or (= ids 0) (= count 0))
      +user-error-invalid-argument+
      (progn (put-registered-users ids) (mem-write 32 count 1 :le) 0)))
(defhle "libSceUserService" "sceUserServiceIsLoggedInWithoutLock" (user)
  (cond ((= *user-init* 0) +user-error-not-initialized+)
        ((user-logged-in-p user) 1)
        (t 0)))
;; a guest's id has #x2 in its top three bits
(defhle "libSceUserService" "sceUserServiceIsGuestUser" (user)
  (if (= (logand user #xE0000000) #x20000000) 1 0))
;; the PSN account: none signed in, so 0
(defhle "libSceUserService" "sceUserServiceGetNpAccountId" (user out)
  (cond ((= *user-init* 0) +user-error-not-initialized+)
        ((= out 0) +user-error-invalid-argument+)
        ((not (user-logged-in-p user)) +user-error-unknown-user+)
        (t (mem-write 64 out 0 :le) 0)))
(define-user-setting "sceUserServiceGetPlatformPrivacyWs1" 0)
;; (user bool*): the PlayStation Plus game catalogue enabled, as [ANYPS5]
(defhle "libSceUserService" "sceUserServiceGetIsSpartacusEnabled" (user out)
  (if (= out 0) +user-error-invalid-argument+ (progn (mem-write 8 out 1) 0)))

;; The keyboard type follows the system language (sceSystemServiceParamGetInt 1, services.lisp: 1,
;; English (United States)): the type of each language 0 to 29 as [ANYPS5], 20 for any other. The
;; Japanese and traditional Chinese input variants: 0
(defconstant +user-language+ 1)
(declaim (type (simple-array u8 (30)) *user-keyboard-types*))
(defparameter *user-keyboard-types*
  (make-array 30 :element-type 'u8
                 :initial-contents '(37 20 26 21 17 28 29 33 34 38 39 40 23 35 16
                                     30 31 32 19 36 22 41 25 44 48 43 47 42 46 45)))
(defmacro define-user-keyboard (name value)
  `(defhle "libSceUserService" ,name (user out)
     (cond ((= out 0) +user-error-invalid-argument+)
           ((not (user-known-p user)) +user-error-unknown-user+)
           (t (mem-write 32 out ,value :le) 0))))
(define-user-keyboard "sceUserServiceGetKeyboardType" (aref *user-keyboard-types* +user-language+))
(define-user-keyboard "sceUserServiceGetJapaneseInputType" 0)
(define-user-keyboard "sceUserServiceGetTraditionalChineseInputType" 0)

;; (user path size): "/user/home/<user id, 8 hex digits>", and the secure one under the file system's
;; sandbox word ("/<word>/priv/home/<id>"); BUFFER_TOO_SHORT when SIZE does not hold it and its NUL.
;; The word is [ANYPS5]'s sceKernelGetFsSandboxRandomWord (each console has its own)
(defmacro define-user-home (name prefix)
  `(defhle "libSceUserService" ,name (user path size)
     (cond ((= path 0) +user-error-invalid-argument+)
           ((< size ,(+ (length prefix) 9)) +user-error-buffer-too-short+)
           (t (let ((n (put-literal path ,prefix)))
                (put-hex8 (+ path n) (wrap 32 user))
                (mem-write 8 (+ path n 8) 0)
                0)))))
(define-user-home "sceUserServiceGetHomeDirectory" "/user/home/")
(define-user-home "sceUserServiceGetSecureHomeDirectory" "/gkbHtXc3Wq/priv/home/")

;; Event callbacks (callback, user data): a pair is kept once; unregistering drops it. Called on a login
;; or logout, so never here
(defconstant +user-cb-max+ 16)
(declaim (type (simple-array u64 (16)) *user-cb* *user-cb-arg*))
(defparameter *user-cb* (make-array 16 :element-type 'u64 :initial-element 0))
(defparameter *user-cb-arg* (make-array 16 :element-type 'u64 :initial-element 0))
(defun user-cb-find (cb arg)
  "the slot of the pair (CB ARG), or -1"
  (declare (type u64 cb arg))
  (let ((r -1))
    (declare (type (signed-byte 32) r))
    (dotimes (i +user-cb-max+)
      (when (and (< r 0) (= (aref *user-cb* i) cb) (= (aref *user-cb-arg* i) arg)) (setq r i)))
    r))
(defhle "libSceUserService" "sceUserServiceRegisterEventCallback" (cb arg)
  (cond ((= *user-init* 0) +user-error-not-initialized+)
        ((or (= cb 0) (>= (user-cb-find cb arg) 0)) 0)
        (t (let ((i (user-cb-find 0 0)))
             (if (< i 0)
                 (say 1 "userservice: more than 16 event callbacks, one not kept")
                 (setf (aref *user-cb* i) cb (aref *user-cb-arg* i) arg))
             0))))
(defhle "libSceUserService" "sceUserServiceUnregisterEventCallback" (cb arg)
  (cond ((= *user-init* 0) +user-error-not-initialized+)
        ((= cb 0) +user-error-invalid-argument+)
        (t (let ((i (user-cb-find cb arg)))
             (when (>= i 0) (setf (aref *user-cb* i) 0 (aref *user-cb-arg* i) 0))
             0))))

;; User groups: none exists. A name buffer is 129 bytes, a name list (sixteen names of 17 bytes) #x110
(defhle "libSceUserService" "sceUserServiceGetUserGroupNum" (out)
  (if (= out 0) +user-error-invalid-argument+ (progn (mem-write 32 out 0 :le) 0)))
;; the name a new group gets: "User Group <the first free slot + 1>"
(defhle "libSceUserService" "sceUserServiceGetDefaultNewUserGroupName" (name size)
  (cond ((= name 0) +user-error-invalid-argument+)
        ((< size 129) +user-error-buffer-too-short+)
        (t (mem-write 8 (+ name (put-literal name "User Group 1")) 0) 0)))
(defhle "libSceUserService" "sceUserServiceGetUserGroupName" (group name size)
  (cond ((= name 0) +user-error-invalid-argument+)
        ((< size 129) +user-error-buffer-too-short+)
        (t +user-error-invalid-argument+)))  ; no such group
;; (group names size *count): group -1 is the list of every user, read from user_list.dat
(defhle "libSceUserService" "sceUserServiceGetUserGroupNameList" (group names size count)
  (cond ((or (= names 0) (= count 0)) +user-error-invalid-argument+)
        ((< size #x110) +user-error-buffer-too-short+)
        ((or (/= size #x110) (/= (wrap 32 group) #xFFFFFFFF)) +user-error-invalid-argument+)
        (t +user-kernel-enoent+)))
;; the current group: 0 written, then the file's ENOENT
(defhle "libSceUserService" "sceUserServiceGetCurrentUserGroupIndex" (out)
  (if (= out 0) +user-error-invalid-argument+ (progn (mem-write 32 out 0 :le) +user-kernel-enoent+)))
;; (index): -1 for none
(defhle "libSceUserService" "sceUserServiceSetUserGroupIndex" (index)
  (if (/= (wrap 32 index) #xFFFFFFFF) +user-error-invalid-argument+ +user-kernel-enoent+))
;; (group name): naming group 0 (the next new one) would create its file
(defhle "libSceUserService" "sceUserServiceSetUserGroupName" (group name)
  (cond ((or (= name 0) (/= (wrap 32 group) 0)) +user-error-invalid-argument+)
        (t +user-kernel-enoent+)))

;;; ---- no known behaviour -----------------------------------------------------------------------------
;;; Neither reference describes these (AnyPS5 says only NotImplemented; "#" names: NIDs whose names are
;;; not known): each logs its name at its first call and returns 0.

(defhle-todo "libSceUserService"
  "sceUserServiceDestroyUser" "sceUserServiceGetA11yControllerADeviceUniqueIds"
  "sceUserServiceGetA11yControllerAName" "sceUserServiceGetA11yControllerBDeviceUniqueIds"
  "sceUserServiceGetA11yControllerBName" "sceUserServiceGetA11yControllerInitialSetupProgress"
  "sceUserServiceGetA11yControllerLedBrightness" "sceUserServiceGetAccessibilityKeyremapData"
  "sceUserServiceGetAccessibilityKeyremapDataAston" "sceUserServiceGetAccessibilityKeyremapEnable"
  "sceUserServiceGetAccessibilityKeyremapEnableAston" "sceUserServiceGetAccessibilityZoom"
  "sceUserServiceGetAccountRemarks" "sceUserServiceGetAgeVerified" "sceUserServiceGetAppSortOrder"
  "sceUserServiceGetAppearOfflineSetting" "sceUserServiceGetAudioFocus" "sceUserServiceGetAutoLoginEnabled"
  "sceUserServiceGetCaptureStatus" "sceUserServiceGetCaptureStatus2" "sceUserServiceGetCaptureStatus3"
  "sceUserServiceGetChatStatus" "sceUserServiceGetControlCenterFunctionControlSettings"
  "sceUserServiceGetControlCenterStatus" "sceUserServiceGetCreatedVersion" "sceUserServiceGetDeletedUserInfo"
  "sceUserServiceGetDiscPlayerFlag" "sceUserServiceGetEventCalendarType"
  "sceUserServiceGetEventFilterTeamEvent" "sceUserServiceGetEventSortEvent" "sceUserServiceGetEventSortTitle"
  "sceUserServiceGetEventUiFlag" "sceUserServiceGetEventVsh" "sceUserServiceGetFaceRecognitionDeleteCount"
  "sceUserServiceGetFaceRecognitionRegisterCount" "sceUserServiceGetFileBrowserFilter"
  "sceUserServiceGetFileBrowserSortContent" "sceUserServiceGetFileBrowserSortTitle"
  "sceUserServiceGetFileSelectorFilter" "sceUserServiceGetFileSelectorSortContent"
  "sceUserServiceGetFileSelectorSortTitle" "sceUserServiceGetFriendCustomListLastFocus"
  "sceUserServiceGetFriendFlag" "sceUserServiceGetGazeActivate" "sceUserServiceGetGazeCalibData"
  "sceUserServiceGetGlsAccessTokenNiconicoLive" "sceUserServiceGetGlsAccessTokenTwitch"
  "sceUserServiceGetGlsAccessTokenUstream" "sceUserServiceGetGlsAnonymousUserId" "sceUserServiceGetGlsBcTags"
  "sceUserServiceGetGlsBcTitle" "sceUserServiceGetGlsBroadcastChannel" "sceUserServiceGetGlsBroadcastService"
  "sceUserServiceGetGlsBroadcastUiLayout" "sceUserServiceGetGlsBroadcastersComment"
  "sceUserServiceGetGlsBroadcastersCommentColor" "sceUserServiceGetGlsCamCrop"
  "sceUserServiceGetGlsCameraBgFilter" "sceUserServiceGetGlsCameraBrightness"
  "sceUserServiceGetGlsCameraChromaKeyLevel" "sceUserServiceGetGlsCameraContrast"
  "sceUserServiceGetGlsCameraDepthLevel" "sceUserServiceGetGlsCameraEdgeLevel"
  "sceUserServiceGetGlsCameraEffect" "sceUserServiceGetGlsCameraEliminationLevel"
  "sceUserServiceGetGlsCameraPosition" "sceUserServiceGetGlsCameraReflection"
  "sceUserServiceGetGlsCameraSize" "sceUserServiceGetGlsCameraTransparency" "sceUserServiceGetGlsCommunityId"
  "sceUserServiceGetGlsFloatingMessage" "sceUserServiceGetGlsHintFlag" "sceUserServiceGetGlsInitSpectating"
  "sceUserServiceGetGlsIsCameraHidden" "sceUserServiceGetGlsIsFacebookEnabled"
  "sceUserServiceGetGlsIsMuteEnabled" "sceUserServiceGetGlsIsRecDisabled"
  "sceUserServiceGetGlsIsRecievedMessageHidden" "sceUserServiceGetGlsIsTwitterEnabled"
  "sceUserServiceGetGlsLanguageFilter" "sceUserServiceGetGlsLfpsSortOrder" "sceUserServiceGetGlsLiveQuality"
  "sceUserServiceGetGlsLiveQuality2" "sceUserServiceGetGlsLiveQuality3" "sceUserServiceGetGlsLiveQuality4"
  "sceUserServiceGetGlsLiveQuality5" "sceUserServiceGetGlsMessageFilterLevel"
  "sceUserServiceGetGlsOverlayPosition" "sceUserServiceGetGlsStreamingMode" "sceUserServiceGetGlsTtsFlags"
  "sceUserServiceGetGlsTtsPitch" "sceUserServiceGetGlsTtsSpeed" "sceUserServiceGetGlsTtsVolume"
  "sceUserServiceGetHearingAssistAdjustmentLevelLeft" "sceUserServiceGetHearingAssistAdjustmentLevelRight"
  "sceUserServiceGetHearingAssistAudiogramData" "sceUserServiceGetHearingAssistMakeVoicesClearer"
  "sceUserServiceGetHearingAssistPresetType" "sceUserServiceGetHearingAssistSeparateLR"
  "sceUserServiceGetHearingAssistUseAudiogramData" "sceUserServiceGetHearingAssistUsePreset"
  "sceUserServiceGetHearingAssistWeakenAdjustment" "sceUserServiceGetHintShowFlag"
  "sceUserServiceGetHintShowFlag2" "sceUserServiceGetHintShowFlag3" "sceUserServiceGetHmd2Brightness"
  "sceUserServiceGetHmd2CinematicAudioRotation" "sceUserServiceGetHmd2GazeActivate"
  "sceUserServiceGetHmd2GazeTarget" "sceUserServiceGetHmd2HideCameraImage" "sceUserServiceGetHmd2MuteAssign"
  "sceUserServiceGetHmd2PlayAreaShape" "sceUserServiceGetHmd2ScreenSize" "sceUserServiceGetHmd2Vibration"
  "sceUserServiceGetHmuBrightness" "sceUserServiceGetHmuZoom" "sceUserServiceGetHoldAudioOutDevice"
  "sceUserServiceGetHrtf" "sceUserServiceGetIPDLeft" "sceUserServiceGetIPDRight"
  "sceUserServiceGetImeAutoCapitalEnabled" "sceUserServiceGetImeInitFlag" "sceUserServiceGetImeInputSettings"
  "sceUserServiceGetImeInputType" "sceUserServiceGetImeLastUnit" "sceUserServiceGetImePointerMode"
  "sceUserServiceGetImePredictiveTextEnabled" "sceUserServiceGetImeRunCount"
  "sceUserServiceGetIsCronosEnabled" "sceUserServiceGetIsFakePlus" "sceUserServiceGetIsFakePremium"
  "sceUserServiceGetIsHrtfEnabled" "sceUserServiceGetIsPersonalizedHrtfEnabled"
  "sceUserServiceGetIsQuickSignup" "sceUserServiceGetIsRemotePlayAllowed" "sceUserServiceGetKeyRepeatSpeed"
  "sceUserServiceGetKeyRepeatStartingTime" "sceUserServiceGetKratosPrimaryUser"
  "sceUserServiceGetLastLoginOrder" "sceUserServiceGetLightBarBaseBrightness" "sceUserServiceGetLoginFlag"
  "sceUserServiceGetMicLevel" "sceUserServiceGetMonoOutput" "sceUserServiceGetMouseHandType"
  "sceUserServiceGetMousePointerSpeed" "sceUserServiceGetNotificationBehavior"
  "sceUserServiceGetNotificationSettings" "sceUserServiceGetNotificationSettings2"
  "sceUserServiceGetNotificationSettings_1" "sceUserServiceGetNotificationSettings_2"
  "sceUserServiceGetNotificationSettings_3" "sceUserServiceGetNpAccountUpgradeFlag" "sceUserServiceGetNpAge"
  "sceUserServiceGetNpAuthErrorFlag" "sceUserServiceGetNpCountryCode" "sceUserServiceGetNpDateOfBirth"
  "sceUserServiceGetNpEnv" "sceUserServiceGetNpLanguageCode" "sceUserServiceGetNpLanguageCode2"
  "sceUserServiceGetNpLoginId" "sceUserServiceGetNpNpId" "sceUserServiceGetNpOfflineAccountAdult"
  "sceUserServiceGetNpOfflineAccountId" "sceUserServiceGetNpOnlineId" "sceUserServiceGetNpSubAccount"
  "sceUserServiceGetPadProfileDataHuntList" "sceUserServiceGetPadSpeakerVolume"
  "sceUserServiceGetParentalBdAge" "sceUserServiceGetParentalBrowser"
  "sceUserServiceGetParentalContentControl" "sceUserServiceGetParentalDvd"
  "sceUserServiceGetParentalDvdRegion" "sceUserServiceGetParentalGame"
  "sceUserServiceGetParentalGameAgeLevel" "sceUserServiceGetParentalGameWhiteList"
  "sceUserServiceGetParentalMorpheus" "sceUserServiceGetPartyChatTranscriptionFlag"
  "sceUserServiceGetPartyChatTranscriptionLanguageType" "sceUserServiceGetPartyMuteList"
  "sceUserServiceGetPartyMuteListA" "sceUserServiceGetPartySettingFlags" "sceUserServiceGetPasscode"
  "sceUserServiceGetPbtcAdditionalTime" "sceUserServiceGetPbtcFlag" "sceUserServiceGetPbtcFridayDuration"
  "sceUserServiceGetPbtcFridayHoursEnd" "sceUserServiceGetPbtcFridayHoursStart" "sceUserServiceGetPbtcMode"
  "sceUserServiceGetPbtcMondayDuration" "sceUserServiceGetPbtcMondayHoursEnd"
  "sceUserServiceGetPbtcMondayHoursStart" "sceUserServiceGetPbtcPlayTime"
  "sceUserServiceGetPbtcPlayTimeLastUpdated" "sceUserServiceGetPbtcSaturdayDuration"
  "sceUserServiceGetPbtcSaturdayHoursEnd" "sceUserServiceGetPbtcSaturdayHoursStart"
  "sceUserServiceGetPbtcSundayDuration" "sceUserServiceGetPbtcSundayHoursEnd"
  "sceUserServiceGetPbtcSundayHoursStart" "sceUserServiceGetPbtcThursdayDuration"
  "sceUserServiceGetPbtcThursdayHoursEnd" "sceUserServiceGetPbtcThursdayHoursStart"
  "sceUserServiceGetPbtcTuesdayDuration" "sceUserServiceGetPbtcTuesdayHoursEnd"
  "sceUserServiceGetPbtcTuesdayHoursStart" "sceUserServiceGetPbtcTzOffset"
  "sceUserServiceGetPbtcWednesdayDuration" "sceUserServiceGetPbtcWednesdayHoursEnd"
  "sceUserServiceGetPbtcWednesdayHoursStart" "sceUserServiceGetPlatformPrivacyWs1Internal"
  "sceUserServiceGetPlayTogetherFlags" "sceUserServiceGetPlayingBigAppTitleId"
  "sceUserServiceGetProControllerAlreadyNoticed" "sceUserServiceGetProControllerBtAddress"
  "sceUserServiceGetProControllerUniqueId1" "sceUserServiceGetProControllerUniqueId2"
  "sceUserServiceGetProControllerUniqueId3" "sceUserServiceGetPsCloudFeedbackTime"
  "sceUserServiceGetPsnPasswordForDebug" "sceUserServiceGetSaveDataAutoSync"
  "sceUserServiceGetSaveDataAutoUpload" "sceUserServiceGetSaveDataSort"
  "sceUserServiceGetSaveDataTutorialFlag" "sceUserServiceGetShareButtonAssign"
  "sceUserServiceGetShareDailymotionAccessToken" "sceUserServiceGetShareDailymotionRefreshToken"
  "sceUserServiceGetSharePlayFlags" "sceUserServiceGetSharePlayFramerateHost"
  "sceUserServiceGetSharePlayResolutionHost" "sceUserServiceGetShareStatus" "sceUserServiceGetShareStatus2"
  "sceUserServiceGetShareStatus3" "sceUserServiceGetSparkEqIndex" "sceUserServiceGetSparkEqParam"
  "sceUserServiceGetSparkEqProfile" "sceUserServiceGetSystemLoggerHashedAccountId"
  "sceUserServiceGetSystemLoggerHashedAccountIdClockType" "sceUserServiceGetSystemLoggerHashedAccountIdParam"
  "sceUserServiceGetSystemLoggerHashedAccountIdTtl" "sceUserServiceGetTeamShowAboutTeam"
  "sceUserServiceGetThemeBgImageDimmer" "sceUserServiceGetThemeBgImageWaveColor"
  "sceUserServiceGetThemeBgImageZoom" "sceUserServiceGetThemeEntitlementId"
  "sceUserServiceGetThemeHomeShareOwner" "sceUserServiceGetThemeTextShadow" "sceUserServiceGetThemeWaveColor"
  "sceUserServiceGetTopMenuLimitItem" "sceUserServiceGetTopMenuNotificationFlag"
  "sceUserServiceGetTopMenuTutorialFlag" "sceUserServiceGetTriggerEffectEnabled"
  "sceUserServiceGetTriggerEffectStrength" "sceUserServiceGetUserStatus"
  "sceUserServiceGetUserWithHearingAssist" "sceUserServiceGetVibrationEnabled"
  "sceUserServiceGetVibrationStrength" "sceUserServiceGetVoiceAgentEnable"
  "sceUserServiceGetVoiceAgentEnableByButton" "sceUserServiceGetVoiceAgentEnableFeedback"
  "sceUserServiceGetVoiceAgentEnableWup" "sceUserServiceGetVoiceAgentLanguage"
  "sceUserServiceGetVoiceAgentSessionTimeout" "sceUserServiceGetVoiceAgentStatusBit"
  "sceUserServiceGetVoiceAgentStatusBitFactory" "sceUserServiceGetVoiceAgentTtsSpeed"
  "sceUserServiceGetVoiceAgentTtsVolume" "sceUserServiceGetVoiceRecognitionLastUsedOsk"
  "sceUserServiceGetVoiceRecognitionTutorialState" "sceUserServiceGetVolumeForController"
  "sceUserServiceGetVolumeForGenericUSB" "sceUserServiceGetVolumeForMorpheusSidetone"
  "sceUserServiceGetVolumeForSidetone" "sceUserServiceInitializeForShellCore"
  "sceUserServiceIsKratosPrimaryUser" "sceUserServiceIsKratosUser" "sceUserServiceIsLoggedIn"
  "sceUserServiceIsSharePlayClientUser" "sceUserServiceIsUserStorageAccountBound" "sceUserServiceLogin"
  "sceUserServiceLogout" "sceUserServiceSetA11yControllerADeviceUniqueIds"
  "sceUserServiceSetA11yControllerAName" "sceUserServiceSetA11yControllerBDeviceUniqueIds"
  "sceUserServiceSetA11yControllerBName" "sceUserServiceSetAccessibilityKeyremapData"
  "sceUserServiceSetAccessibilityKeyremapDataAston" "sceUserServiceSetAccessibilityKeyremapEnable"
  "sceUserServiceSetAccessibilityKeyremapEnableAston" "sceUserServiceSetAccessibilityZoom"
  "sceUserServiceSetAccountRemarks" "sceUserServiceSetAgeVerified" "sceUserServiceSetAppSortOrder"
  "sceUserServiceSetAppearOfflineSetting" "sceUserServiceSetAutoLoginEnabled"
  "sceUserServiceSetCaptureStatus" "sceUserServiceSetCaptureStatus2" "sceUserServiceSetCaptureStatus3"
  "sceUserServiceSetChatStatus" "sceUserServiceSetControlCenterFunctionControlSettings"
  "sceUserServiceSetControlCenterStatus" "sceUserServiceSetCreatedVersion" "sceUserServiceSetDiscPlayerFlag"
  "sceUserServiceSetEventCalendarType" "sceUserServiceSetEventFilterTeamEvent"
  "sceUserServiceSetEventSortEvent" "sceUserServiceSetEventSortTitle" "sceUserServiceSetEventUiFlag"
  "sceUserServiceSetFaceRecognitionDeleteCount" "sceUserServiceSetFaceRecognitionRegisterCount"
  "sceUserServiceSetFileBrowserFilter" "sceUserServiceSetFileBrowserSortContent"
  "sceUserServiceSetFileBrowserSortTitle" "sceUserServiceSetFileSelectorFilter"
  "sceUserServiceSetFileSelectorSortContent" "sceUserServiceSetFileSelectorSortTitle"
  "sceUserServiceSetForegroundUser" "sceUserServiceSetFriendCustomListLastFocus"
  "sceUserServiceSetFriendFlag" "sceUserServiceSetGamePresets" "sceUserServiceSetGazeActivate"
  "sceUserServiceSetGazeCalibData" "sceUserServiceSetGlsAccessTokenNiconicoLive"
  "sceUserServiceSetGlsAccessTokenTwitch" "sceUserServiceSetGlsAccessTokenUstream"
  "sceUserServiceSetGlsAnonymousUserId" "sceUserServiceSetGlsBcTags" "sceUserServiceSetGlsBcTitle"
  "sceUserServiceSetGlsBroadcastChannel" "sceUserServiceSetGlsBroadcastService"
  "sceUserServiceSetGlsBroadcastUiLayout" "sceUserServiceSetGlsBroadcastersComment"
  "sceUserServiceSetGlsBroadcastersCommentColor" "sceUserServiceSetGlsCamCrop"
  "sceUserServiceSetGlsCameraBgFilter" "sceUserServiceSetGlsCameraBrightness"
  "sceUserServiceSetGlsCameraChromaKeyLevel" "sceUserServiceSetGlsCameraContrast"
  "sceUserServiceSetGlsCameraDepthLevel" "sceUserServiceSetGlsCameraEdgeLevel"
  "sceUserServiceSetGlsCameraEffect" "sceUserServiceSetGlsCameraEliminationLevel"
  "sceUserServiceSetGlsCameraPosition" "sceUserServiceSetGlsCameraReflection"
  "sceUserServiceSetGlsCameraSize" "sceUserServiceSetGlsCameraTransparency" "sceUserServiceSetGlsCommunityId"
  "sceUserServiceSetGlsFloatingMessage" "sceUserServiceSetGlsHintFlag" "sceUserServiceSetGlsInitSpectating"
  "sceUserServiceSetGlsIsCameraHidden" "sceUserServiceSetGlsIsFacebookEnabled"
  "sceUserServiceSetGlsIsMuteEnabled" "sceUserServiceSetGlsIsRecDisabled"
  "sceUserServiceSetGlsIsRecievedMessageHidden" "sceUserServiceSetGlsIsTwitterEnabled"
  "sceUserServiceSetGlsLanguageFilter" "sceUserServiceSetGlsLfpsSortOrder" "sceUserServiceSetGlsLiveQuality"
  "sceUserServiceSetGlsLiveQuality2" "sceUserServiceSetGlsLiveQuality3" "sceUserServiceSetGlsLiveQuality4"
  "sceUserServiceSetGlsLiveQuality5" "sceUserServiceSetGlsMessageFilterLevel"
  "sceUserServiceSetGlsOverlayPosition" "sceUserServiceSetGlsStreamingMode" "sceUserServiceSetGlsTtsFlags"
  "sceUserServiceSetGlsTtsPitch" "sceUserServiceSetGlsTtsSpeed" "sceUserServiceSetGlsTtsVolume"
  "sceUserServiceSetHearingAssistAdjustmentLevelLeft" "sceUserServiceSetHearingAssistAdjustmentLevelRight"
  "sceUserServiceSetHearingAssistAudiogramData" "sceUserServiceSetHearingAssistMakeVoicesClearer"
  "sceUserServiceSetHearingAssistPresetType" "sceUserServiceSetHearingAssistSeparateLR"
  "sceUserServiceSetHearingAssistUseAudiogramData" "sceUserServiceSetHearingAssistUsePreset"
  "sceUserServiceSetHearingAssistWeakenAdjustment" "sceUserServiceSetHintShowFlag"
  "sceUserServiceSetHintShowFlag2" "sceUserServiceSetHintShowFlag3" "sceUserServiceSetHmd2Brightness"
  "sceUserServiceSetHmd2CinematicAudioRotation" "sceUserServiceSetHmd2GazeActivate"
  "sceUserServiceSetHmd2GazeTarget" "sceUserServiceSetHmd2MuteAssign" "sceUserServiceSetHmd2PlayAreaShape"
  "sceUserServiceSetHmd2ScreenSize" "sceUserServiceSetHmd2Vibration" "sceUserServiceSetHmuBrightness"
  "sceUserServiceSetHmuZoom" "sceUserServiceSetHoldAudioOutDevice" "sceUserServiceSetHrtf"
  "sceUserServiceSetIPDLeft" "sceUserServiceSetIPDRight" "sceUserServiceSetImeAutoCapitalEnabled"
  "sceUserServiceSetImeInitFlag" "sceUserServiceSetImeInputSettings" "sceUserServiceSetImeInputType"
  "sceUserServiceSetImeLastUnit" "sceUserServiceSetImePointerMode"
  "sceUserServiceSetImePredictiveTextEnabled" "sceUserServiceSetImeRunCount" "sceUserServiceSetIsFakePlus"
  "sceUserServiceSetIsFakePremium" "sceUserServiceSetIsHrtfEnabled"
  "sceUserServiceSetIsPersonalizedHrtfEnabled" "sceUserServiceSetIsQuickSignup"
  "sceUserServiceSetIsRemotePlayAllowed" "sceUserServiceSetJapaneseInputType"
  "sceUserServiceSetKeyRepeatSpeed" "sceUserServiceSetKeyRepeatStartingTime" "sceUserServiceSetKeyboardType"
  "sceUserServiceSetLightBarBaseBrightness" "sceUserServiceSetLoginFlag" "sceUserServiceSetMicLevel"
  "sceUserServiceSetMonoOutput" "sceUserServiceSetMouseHandType" "sceUserServiceSetMousePointerSpeed"
  "sceUserServiceSetNotificationBehavior" "sceUserServiceSetNotificationSettings"
  "sceUserServiceSetNotificationSettings2" "sceUserServiceSetNotificationSettings_1"
  "sceUserServiceSetNotificationSettings_2" "sceUserServiceSetNotificationSettings_3"
  "sceUserServiceSetNpAccountUpgradeFlag" "sceUserServiceSetNpAge" "sceUserServiceSetNpAuthErrorFlag"
  "sceUserServiceSetNpCountryCode" "sceUserServiceSetNpDateOfBirth" "sceUserServiceSetNpEnv"
  "sceUserServiceSetNpLanguageCode" "sceUserServiceSetNpLanguageCode2" "sceUserServiceSetNpLoginId"
  "sceUserServiceSetNpNpId" "sceUserServiceSetNpOfflineAccountAdult" "sceUserServiceSetNpOnlineId"
  "sceUserServiceSetNpSubAccount" "sceUserServiceSetPadProfileDataHuntList"
  "sceUserServiceSetPadSpeakerVolume" "sceUserServiceSetParentalBdAge" "sceUserServiceSetParentalBrowser"
  "sceUserServiceSetParentalContentControl" "sceUserServiceSetParentalDvd"
  "sceUserServiceSetParentalDvdRegion" "sceUserServiceSetParentalGame"
  "sceUserServiceSetParentalGameAgeLevel" "sceUserServiceSetParentalGameWhiteList"
  "sceUserServiceSetParentalMorpheus" "sceUserServiceSetPartyChatTranscriptionFlag"
  "sceUserServiceSetPartyChatTranscriptionLanguageType" "sceUserServiceSetPartyChatTranscriptionVoiceType"
  "sceUserServiceSetPartyMuteList" "sceUserServiceSetPartyMuteListA" "sceUserServiceSetPartySettingFlags"
  "sceUserServiceSetPasscode" "sceUserServiceSetPbtcAdditionalTime" "sceUserServiceSetPbtcFlag"
  "sceUserServiceSetPbtcFridayDuration" "sceUserServiceSetPbtcFridayHoursEnd"
  "sceUserServiceSetPbtcFridayHoursStart" "sceUserServiceSetPbtcMode" "sceUserServiceSetPbtcMondayDuration"
  "sceUserServiceSetPbtcMondayHoursEnd" "sceUserServiceSetPbtcMondayHoursStart"
  "sceUserServiceSetPbtcPlayTime" "sceUserServiceSetPbtcPlayTimeLastUpdated"
  "sceUserServiceSetPbtcSaturdayDuration" "sceUserServiceSetPbtcSaturdayHoursEnd"
  "sceUserServiceSetPbtcSaturdayHoursStart" "sceUserServiceSetPbtcSundayDuration"
  "sceUserServiceSetPbtcSundayHoursEnd" "sceUserServiceSetPbtcSundayHoursStart"
  "sceUserServiceSetPbtcThursdayDuration" "sceUserServiceSetPbtcThursdayHoursEnd"
  "sceUserServiceSetPbtcThursdayHoursStart" "sceUserServiceSetPbtcTuesdayDuration"
  "sceUserServiceSetPbtcTuesdayHoursEnd" "sceUserServiceSetPbtcTuesdayHoursStart"
  "sceUserServiceSetPbtcTzOffset" "sceUserServiceSetPbtcWednesdayDuration"
  "sceUserServiceSetPbtcWednesdayHoursEnd" "sceUserServiceSetPbtcWednesdayHoursStart"
  "sceUserServiceSetPlatformPrivacyWs1" "sceUserServiceSetPlayTogetherFlags"
  "sceUserServiceSetProControllerAlreadyNoticed" "sceUserServiceSetProControllerUniqueId1"
  "sceUserServiceSetProControllerUniqueId2" "sceUserServiceSetProControllerUniqueId3"
  "sceUserServiceSetPsCloudFeedbackTime" "sceUserServiceSetPsnPasswordForDebug"
  "sceUserServiceSetSaveDataAutoSync" "sceUserServiceSetSaveDataAutoUpload" "sceUserServiceSetSaveDataSort"
  "sceUserServiceSetSaveDataTutorialFlag" "sceUserServiceSetShareButtonAssign"
  "sceUserServiceSetShareDailymotionAccessToken" "sceUserServiceSetShareDailymotionRefreshToken"
  "sceUserServiceSetSharePlayFlags" "sceUserServiceSetSharePlayFramerateHost"
  "sceUserServiceSetSharePlayResolutionHost" "sceUserServiceSetShareStatus" "sceUserServiceSetShareStatus2"
  "sceUserServiceSetShareStatus3" "sceUserServiceSetSparkEqIndex" "sceUserServiceSetSparkEqProfile"
  "sceUserServiceSetSystemLoggerHashedAccountId" "sceUserServiceSetSystemLoggerHashedAccountIdClockType"
  "sceUserServiceSetSystemLoggerHashedAccountIdParam" "sceUserServiceSetSystemLoggerHashedAccountIdTtl"
  "sceUserServiceSetTeamShowAboutTeam" "sceUserServiceSetThemeBgImageDimmer"
  "sceUserServiceSetThemeBgImageWaveColor" "sceUserServiceSetThemeBgImageZoom"
  "sceUserServiceSetThemeEntitlementId" "sceUserServiceSetThemeHomeShareOwner"
  "sceUserServiceSetThemeTextShadow" "sceUserServiceSetThemeWaveColor" "sceUserServiceSetTopMenuLimitItem"
  "sceUserServiceSetTopMenuNotificationFlag" "sceUserServiceSetTopMenuTutorialFlag"
  "sceUserServiceSetTraditionalChineseInputType" "sceUserServiceSetTriggerEffectEnabled"
  "sceUserServiceSetTriggerEffectStrength" "sceUserServiceSetUserName" "sceUserServiceSetUserStatus"
  "sceUserServiceSetUserWithHearingAssist" "sceUserServiceSetVibrationEnabled"
  "sceUserServiceSetVibrationStrength" "sceUserServiceSetVoiceAgentEnable"
  "sceUserServiceSetVoiceAgentEnableByButton" "sceUserServiceSetVoiceAgentEnableFeedback"
  "sceUserServiceSetVoiceAgentEnableWup" "sceUserServiceSetVoiceAgentLanguage"
  "sceUserServiceSetVoiceAgentSessionTimeout" "sceUserServiceSetVoiceAgentStatusBit"
  "sceUserServiceSetVoiceAgentStatusBitFactory" "sceUserServiceSetVoiceAgentTtsSpeed"
  "sceUserServiceSetVoiceAgentTtsVolume" "sceUserServiceSetVoiceRecognitionLastUsedOsk"
  "sceUserServiceSetVoiceRecognitionTutorialState" "sceUserServiceSetVolumeForController"
  "sceUserServiceSetVolumeForGenericUSB" "sceUserServiceSetVolumeForMorpheusSidetone"
  "sceUserServiceSetVolumeForSidetone" "sceUserServiceTerminateForShellCore"
  "sceUserServiceUpdateCronosCountryList" "#-JCFmPNhxY8" "#-dkPbHlL9O8" "#-o+vKoB+bIw" "#0VWuaS7yx4Q"
  "#0X4L-lGkR0U" "#0kfh-kXBoGw" "#0rgUYD57RHc" "#1OMFZTrGEOY" "#1b1BuBizZ2Q" "#1fV-P4lyYAM" "#213TW6eCaV0"
  "#2Sr4VoLCSNI" "#2lFquavP21M" "#3eALPjo6QXU" "#3f6-jkXQLFk" "#59d4Z516iOk" "#59xv0xdNes0" "#6Qsib4RLbFw"
  "#6erDJ4-MGCs" "#7ZIQ70nCU3c" "#8HyYroq9wLo" "#9Azht0PAl5Y" "#9jQ101Vehu8" "#A-wBTL+Cs5A" "#Aspwt4NNVto"
  "#BdzmN4JP3JM" "#Bx+ESDBWJm4" "#BxPuER5Yc10" "#Ca3vW3flGe4" "#Cqt7pJZRKLI" "#D5lYX9Wm7PI" "#DItHYL5cEC4"
  "#DJScQvHT3YY" "#DL6cKVeISqs" "#Dnwjs7-f2GE" "#EN2UKJiRpps" "#Ebq9pcMYrko" "#ErTMkmSho4E" "#FPLmWbOSKfU"
  "#FQbXslA0yZM" "#FwUItKJJWR4" "#GDMZXo8xr9E" "#GbRykQBfmM8" "#IhQQePmqld0" "#J4pLTH8a1mc" "#JD766DzZIIU"
  "#JjxkX1xhsmk" "#JuN4qbB2LW8" "#L9NSPGwLZTQ" "#MN7x6irI8as" "#NfkyXrR6zF0" "#OJBuVxGTYWk" "#P+pOA+RRvF8"
  "#P9V9+1y1ZYA" "#PBJH7EFon8c" "#PiP-7eI7IPY" "#Pmp6wxMYRcI" "#QET6KBJeQwY" "#QOLeFO68FaE" "#QWDb1Gpriqc"
  "#RQgycMlOM8k" "#RwBASVJunNM" "#SjfUPNYJxmU" "#Spe5cSAxIFw" "#TFedVAGIeWs" "#UKInJ0LzusI" "#V4DYvLza+hk"
  "#VYS3iJdpOPM" "#WGYLbMB95kM" "#WhbS9jlb7To" "#Y1nezlvRv5I" "#YZwUXHtKrXI" "#Zh9dupumXA8" "#ZvAy-RmIp5U"
  "#aKx9SVQFoXo" "#eGAd8M8YAn8" "#eQBzz8K6DJU" "#eocuDBjKlOk" "#fPmaQlxVoqI" "#fckKicGEsqE" "#gmtJoK7i8fI"
  "#gtKMfHm4SzI" "#gvuNFHPW9D8" "#hKzuaakSOLE" "#i1NiYr7za48" "#i9shhWDcEao" "#iRkGgbFAhcw" "#iW+LvgfcVX4"
  "#isbcQWjV-qU" "#jNsBCHVryzs" "#keFAPHk6pIc" "#ld0saw1ClfQ" "#mH-AzatKOgI" "#oF3Ygwz32Bs" "#ozyi9A3JfUs"
  "#pfgU0SxMMxw" "#pr3J39r9ArQ" "#qRKreqPOBh8" "#rd5nxid3adQ" "#shuQwNy79HM" "#t+lVru0bCCM" "#tPbEIE0wYCM"
  "#u5SR3+a0lTw" "#vpKwTiaFqCo" "#xFuJQZLWhD4" "#yUJo-ds9Rks" "#ys8aAGjUads" "#zZ0CN7-ga54" "#zo3J12rxOTc")
