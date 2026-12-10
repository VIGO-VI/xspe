;;;; acc.lisp - acc:u0, acc:u1 and acc:su: the console's one user, its profile, a network service account with no server.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;; Copyright 2026 the ScarletNX contributors
;;;; Ported from ScarletNX's src/nx/hle/services/acc.c and
;;;; src/common/utilities/users.c ([SCARLETNX]), which are ported from Eden
;;;; (src/core/hle/service/acc/acc.cpp, errors.h):
;;;; SPDX-FileCopyrightText: Copyright 2026 Eden Emulator Project
;;;; SPDX-FileCopyrightText: Copyright 2018 yuzu Emulator Project (GPL-2.0-or-later)
;;;;
;;;; The interfaces are declared here (DEFIPC-COMMAND), as
;;;; ScarletNX's acc.swipc first declared them (src/sys/horizon/ipc/ifaces.lisp).
;;;;
;;;;   * One user: ScarletNX's first, uid 0123456789ABCDEF FEDCBA9876543210
;;;;     (its two halves, little-endian, as the program keeps them),
;;;;     nickname "Player", its profile last changed 2019-01-01. It is open
;;;;     since the launch: the open users, the last opened, the qualified
;;;;     users, and TrySelectUserWithoutInteraction's choice (one user, so
;;;;     no selector). A list is the users, then zeros to the buffer's end.
;;;;   * GetProfile and GetBaasAccountManager*: InvalidUserId for a uid no
;;;;     user has. The profile's user data (icon, colours) is zeros, the
;;;;     default. The user's picture is ScarletNX's for a user with none of
;;;;     its own, a JPEG of 256x256 (accpic.lisp): GetImageSize answers its
;;;;     size, and LoadImage writes as much of it as the buffer holds and
;;;;     answers its whole size.
;;;;   * The network service account: an id made from the uid as Eden makes
;;;;     it (the first half xor the second turned left by one bit), no id
;;;;     token (LoadIdTokenCache, 19.0.0+, 0x100 zeros at most; the
;;;;     deprecated one, nothing), each operation done at once and succeeded
;;;;     (an IAsyncContext whose event is signaled), no license, no online
;;;;     account (the system's pages that read one: UnderMaintenance).
;;;;   * ListOpenContextStoredUsers: none until StoreOpenContext.
;;;;   * IsUserAccountSwitchLocked: 0. ScarletNX reads it from the game's
;;;;     control.nacp, which the kit does not read yet.
;;;;   * StoreSaveDataThumbnail: checked (a uid, 256x144 RGBA) and not kept.
;;;;
;;;; Not ported: acc:su's registration, deletion, order and profile editor
;;;; (200 to 205), which write ScarletNX's users.ini: answered with success
;;;; and zeros, counted and said once (*IPC-TODO*).
;;;;
;;;; Results: Switchbrew "Error codes", module 124.

(in-package :sys.horizon.service)

(defconstant rc-acc-invalid-user-id #x287C)        ; 124-20 InvalidUserId
(defconstant rc-acc-invalid-array-length #x407C)   ; 124-32 InvalidArrayLength
(defconstant rc-acc-under-maintenance #x28F07C)    ; 124-5249 UnderMaintenance

(defconstant +acc-uid0+ #x0123456789ABCDEF)
(defconstant +acc-uid1+ #xFEDCBA9876543210)
(defconstant +acc-nickname+ #x726579616C50)        ; "Player"
(defconstant +acc-last-edit+ 1546300800)            ; 2019-01-01 00:00:00 UTC
(defconstant +acc-thumbnail-size+ #x24000)          ; a save's thumbnail: 256x144 RGBA
(defconstant +acc-empty-token+ #x100)

(declaim (type (unsigned-byte 8) *acc-context-stored*))
(defparameter *acc-context-stored* 0)

;; acc's part of SERVICES-RESET (hooks.lisp)
(defun acc-reset ()
  (setq *acc-context-stored* 0)
  nil)

(defun acc-user-at-p (a)
  "the uid at guest address A is the user's"
  (declare (type (unsigned-byte 64) a))
  (and (= (wr64 a) +acc-uid0+) (= (wr64 (+ a 8)) +acc-uid1+)))

(defun acc-list (buf size n)
  "the user N times (0 or 1) into the list at BUF of SIZE bytes, then zeros"
  (declare (type (unsigned-byte 64) buf size) (type (unsigned-byte 32) n))
  (dotimes (i size) (ww8 (+ buf i) 0))
  (when (and (= n 1) (>= size 16))
    (ww64 buf +acc-uid0+)
    (ww64 (+ buf 8) +acc-uid1+))
  nil)

(defun acc-put-uid (off)
  (declare (type (unsigned-byte 32) off))
  (out-put off 8 +acc-uid0+)
  (out-put (+ off 8) 8 +acc-uid1+)
  nil)

(defun acc-put-base (off)
  "the ProfileBase (0x38 bytes) at offset OFF of the reply's data"
  (declare (type (unsigned-byte 32) off))
  (acc-put-uid off)
  (out-put (+ off 16) 8 +acc-last-edit+)
  (out-put (+ off 24) 8 +acc-nickname+)
  (dotimes (i 3) (out-put (+ off 32 (* 8 i)) 8 0))
  nil)

(defun acc-account-id ()
  (logxor +acc-uid0+ (logior (ldb (byte 64 0) (ash +acc-uid1+ 1)) (ash +acc-uid1+ -63))))

;; an object of IFACE out into VAR, for the user at UID -> the result
(defmacro acc-give (var uid iface)
  (let ((o (gensym "OBJ")))
    `(if (not (acc-user-at-p ,uid))
         rc-acc-invalid-user-id
         (let ((,o (obj-new (iface-of ,iface) (aref *obj-name* self))))
           (declare (type (unsigned-byte 32) ,o))
           (if (= ,o obj-max) rc-out-of-handles (progn (setq ,var (+ ,o 1)) rc-ok))))))

(defmacro acc-async (var)
  (let ((o (gensym "OBJ")))
    `(let ((,o (obj-new (iface-of "nn::account::detail::IAsyncContext") (aref *obj-name* self))))
       (declare (type (unsigned-byte 32) ,o))
       (if (= ,o obj-max) rc-out-of-handles (progn (setq ,var (+ ,o 1)) rc-ok)))))

;; the token: none here. LoadIdTokenCache answers zeros, as far as the buffer takes up to 0x100; the
;; deprecated one writes nothing and answers 0 (ScarletNX's acc_load_token: a game tells the two apart)
(defun acc-token (buf bsize pad)
  (declare (type (unsigned-byte 64) buf bsize) (type (unsigned-byte 8) pad))
  (let ((n (if (= pad 1) (min bsize +acc-empty-token+) 0)))
    (declare (type (unsigned-byte 64) n))
    (dotimes (i n) (ww8 (+ buf i) 0))
    n))

(defun acc-thumbnail (uid size)
  (declare (type (unsigned-byte 64) uid size))
  (cond ((and (= (wr64 uid) 0) (= (wr64 (+ uid 8)) 0)) rc-acc-invalid-user-id)
        ((/= size +acc-thumbnail-size+) rc-acc-invalid-array-length)
        (t rc-ok)))

(defipc-command "nn::account::IAccountServiceForApplication" 0 "GetUserCount"
  :outs ((count i32))
  (setq count 1) rc-ok)

(defipc-command "nn::account::IAccountServiceForApplication" 1 "GetUserExistence"
  :args ((uid "nn::account::Uid"))
  :outs ((exists b8))
  (setq exists (if (acc-user-at-p uid) 1 0)) rc-ok)

(defipc-command "nn::account::IAccountServiceForApplication" 2 "ListAllUsers"
  :buffers ((users #xA (bytes #x10)))
  (acc-list users users-size 1) rc-ok)

(defipc-command "nn::account::IAccountServiceForApplication" 3 "ListOpenUsers"
  :buffers ((users #xA (bytes #x10)))
  (acc-list users users-size 1) rc-ok)

(defipc-command "nn::account::IAccountServiceForApplication" 4 "GetLastOpenedUser"
  :outs ((uid "nn::account::Uid"))
  (acc-put-uid uid) rc-ok)

(defipc-command "nn::account::IAccountServiceForApplication" 5 "GetProfile"
  :args ((uid "nn::account::Uid"))
  :out-objects ((profile "nn::account::profile::IProfile"))
  (acc-give profile uid "nn::account::profile::IProfile"))

(defipc-command "nn::account::IAccountServiceForApplication" 6 "GetProfileDigest"
  :args ((uid "nn::account::Uid"))
  :outs ((digest "nn::account::ProfileDigest"))
  :stub t)

(defipc-command "nn::account::IAccountServiceForApplication" 50 "IsUserRegistrationRequestPermitted"
  :args ((pid pid))
  :outs ((permitted b8))
  (setq permitted 1) rc-ok)

(defipc-command "nn::account::IAccountServiceForApplication" 51 "TrySelectUserWithoutInteractionDeprecated"
  :args ((is-network-service-account-required b8))
  :outs ((uid "nn::account::Uid"))
  (acc-put-uid uid) rc-ok)

(defipc-command "nn::account::IAccountServiceForApplication" 52 "TrySelectUserWithoutInteraction"
  :args ((is-network-service-account-required b8))
  :outs ((uid "nn::account::Uid"))
  (acc-put-uid uid) rc-ok)

(defipc-command "nn::account::IAccountServiceForApplication" 60 "ListOpenContextStoredUsersOld"
  :buffers ((users #xA (bytes #x10)))
  (acc-list users users-size *acc-context-stored*) rc-ok)

(defipc-command "nn::account::IAccountServiceForApplication" 100 "InitializeApplicationInfoV0"
  :args ((pid pid))
  :stub t)

(defipc-command "nn::account::IAccountServiceForApplication" 101 "GetBaasAccountManagerForApplication"
  :args ((uid "nn::account::Uid"))
  :out-objects ((manager "nn::account::baas::IManagerForApplication"))
  (acc-give manager uid "nn::account::baas::IManagerForApplication"))

(defipc-command "nn::account::IAccountServiceForApplication" 110 "StoreSaveDataThumbnail"
  :args ((uid "nn::account::Uid"))
  :buffers ((image #x5))
  (acc-thumbnail uid image-size))

(defipc-command "nn::account::IAccountServiceForApplication" 111 "ClearSaveDataThumbnail"
  :args ((uid "nn::account::Uid"))
  :stub t)

(defipc-command "nn::account::IAccountServiceForApplication" 130 "LoadOpenContext"
  :args ((uid "nn::account::Uid"))
  :out-objects ((manager "nn::account::baas::IManagerForApplication"))
  (acc-give manager uid "nn::account::baas::IManagerForApplication"))

(defipc-command "nn::account::IAccountServiceForApplication" 131 "ListOpenContextStoredUsers"
  :buffers ((users #xA (bytes #x10)))
  (acc-list users users-size *acc-context-stored*) rc-ok)

(defipc-command "nn::account::IAccountServiceForApplication" 140 "InitializeApplicationInfo"
  :args ((pid pid))
  :stub t)

(defipc-command "nn::account::IAccountServiceForApplication" 141 "ListQualifiedUsers"
  :buffers ((users #xA (bytes #x10)))
  (acc-list users users-size 1) rc-ok)

(defipc-command "nn::account::IAccountServiceForApplication" 150 "IsUserAccountSwitchLocked"
  :outs ((locked b8))
  (setq locked 0) rc-ok)

(defipc-command "nn::account::IAccountServiceForApplication" 160 "InitializeApplicationInfoV2"
  :args ((pid pid))
  :stub t)

(defipc-command "nn::account::IAccountServiceForSystemService" 0 "GetUserCount"
  :outs ((count i32))
  (setq count 1) rc-ok)

(defipc-command "nn::account::IAccountServiceForSystemService" 1 "GetUserExistence"
  :args ((uid "nn::account::Uid"))
  :outs ((exists b8))
  (setq exists (if (acc-user-at-p uid) 1 0)) rc-ok)

(defipc-command "nn::account::IAccountServiceForSystemService" 2 "ListAllUsers"
  :buffers ((users #xA (bytes #x10)))
  (acc-list users users-size 1) rc-ok)

(defipc-command "nn::account::IAccountServiceForSystemService" 3 "ListOpenUsers"
  :buffers ((users #xA (bytes #x10)))
  (acc-list users users-size 1) rc-ok)

(defipc-command "nn::account::IAccountServiceForSystemService" 4 "GetLastOpenedUser"
  :outs ((uid "nn::account::Uid"))
  (acc-put-uid uid) rc-ok)

(defipc-command "nn::account::IAccountServiceForSystemService" 5 "GetProfile"
  :args ((uid "nn::account::Uid"))
  :out-objects ((profile "nn::account::profile::IProfile"))
  (acc-give profile uid "nn::account::profile::IProfile"))

(defipc-command "nn::account::IAccountServiceForSystemService" 6 "GetProfileDigest"
  :args ((uid "nn::account::Uid"))
  :outs ((digest "nn::account::ProfileDigest"))
  :stub t)

(defipc-command "nn::account::IAccountServiceForSystemService" 50 "IsUserRegistrationRequestPermitted"
  :args ((pid pid))
  :outs ((permitted b8))
  (setq permitted 1) rc-ok)

(defipc-command "nn::account::IAccountServiceForSystemService" 51 "TrySelectUserWithoutInteractionDeprecated"
  :args ((is-network-service-account-required b8))
  :outs ((uid "nn::account::Uid"))
  (acc-put-uid uid) rc-ok)

(defipc-command "nn::account::IAccountServiceForSystemService" 52 "TrySelectUserWithoutInteraction"
  :args ((is-network-service-account-required b8))
  :outs ((uid "nn::account::Uid"))
  (acc-put-uid uid) rc-ok)

(defipc-command "nn::account::IAccountServiceForSystemService" 60 "ListOpenContextStoredUsersOld"
  :buffers ((users #xA (bytes #x10)))
  (acc-list users users-size *acc-context-stored*) rc-ok)

(defipc-command "nn::account::IAccountServiceForSystemService" 102 "GetBaasAccountManagerForSystemService"
  :args ((uid "nn::account::Uid"))
  :out-objects ((manager "nn::account::baas::IManagerForSystemService"))
  (acc-give manager uid "nn::account::baas::IManagerForSystemService"))

(defipc-command "nn::account::IAccountServiceForSystemService" 110 "StoreSaveDataThumbnail"
  :args ((uid "nn::account::Uid"))
  :buffers ((image #x5))
  (acc-thumbnail uid image-size))

(defipc-command "nn::account::IAccountServiceForSystemService" 140 "ListQualifiedUsers"
  :buffers ((users #xA (bytes #x10)))
  (acc-list users users-size 1) rc-ok)

(defipc-command "nn::account::IAccountServiceForSystemService" 401 "GetPinCodeLength"
  :outs ((length u32))
  (setq length 0) rc-ok)

(defipc-command "nn::account::IAccountServiceForAdministrator" 0 "GetUserCount"
  :outs ((count i32))
  (setq count 1) rc-ok)

(defipc-command "nn::account::IAccountServiceForAdministrator" 1 "GetUserExistence"
  :args ((uid "nn::account::Uid"))
  :outs ((exists b8))
  (setq exists (if (acc-user-at-p uid) 1 0)) rc-ok)

(defipc-command "nn::account::IAccountServiceForAdministrator" 2 "ListAllUsers"
  :buffers ((users #xA (bytes #x10)))
  (acc-list users users-size 1) rc-ok)

(defipc-command "nn::account::IAccountServiceForAdministrator" 3 "ListOpenUsers"
  :buffers ((users #xA (bytes #x10)))
  (acc-list users users-size 1) rc-ok)

(defipc-command "nn::account::IAccountServiceForAdministrator" 4 "GetLastOpenedUser"
  :outs ((uid "nn::account::Uid"))
  (acc-put-uid uid) rc-ok)

(defipc-command "nn::account::IAccountServiceForAdministrator" 5 "GetProfile"
  :args ((uid "nn::account::Uid"))
  :out-objects ((profile "nn::account::profile::IProfile"))
  (acc-give profile uid "nn::account::profile::IProfile"))

(defipc-command "nn::account::IAccountServiceForAdministrator" 6 "GetProfileDigest"
  :args ((uid "nn::account::Uid"))
  :outs ((digest "nn::account::ProfileDigest"))
  :stub t)

(defipc-command "nn::account::IAccountServiceForAdministrator" 50 "IsUserRegistrationRequestPermitted"
  :args ((pid pid))
  :outs ((permitted b8))
  (setq permitted 1) rc-ok)

(defipc-command "nn::account::IAccountServiceForAdministrator" 51 "TrySelectUserWithoutInteractionDeprecated"
  :args ((is-network-service-account-required b8))
  :outs ((uid "nn::account::Uid"))
  (acc-put-uid uid) rc-ok)

(defipc-command "nn::account::IAccountServiceForAdministrator" 52 "TrySelectUserWithoutInteraction"
  :args ((is-network-service-account-required b8))
  :outs ((uid "nn::account::Uid"))
  (acc-put-uid uid) rc-ok)

(defipc-command "nn::account::IAccountServiceForAdministrator" 60 "ListOpenContextStoredUsersOld"
  :buffers ((users #xA (bytes #x10)))
  (acc-list users users-size *acc-context-stored*) rc-ok)

(defipc-command "nn::account::IAccountServiceForAdministrator" 102 "GetBaasAccountManagerForSystemService"
  :args ((uid "nn::account::Uid"))
  :out-objects ((manager "nn::account::baas::IManagerForSystemService"))
  (acc-give manager uid "nn::account::baas::IManagerForSystemService"))

(defipc-command "nn::account::IAccountServiceForAdministrator" 110 "StoreSaveDataThumbnail"
  :args ((uid "nn::account::Uid") (application-id "nn::ApplicationId"))
  :buffers ((image #x5))
  (acc-thumbnail uid image-size))

(defipc-command "nn::account::IAccountServiceForAdministrator" 140 "ListQualifiedUsers"
  :buffers ((users #xA (bytes #x10)))
  (acc-list users users-size 1) rc-ok)

(defipc-command "nn::account::IAccountServiceForAdministrator" 200 "BeginUserRegistration"
  :outs ((uid "nn::account::Uid")))

(defipc-command "nn::account::IAccountServiceForAdministrator" 201 "CompleteUserRegistration"
  :args ((uid "nn::account::Uid")))

(defipc-command "nn::account::IAccountServiceForAdministrator" 203 "DeleteUser"
  :args ((uid "nn::account::Uid")))

(defipc-command "nn::account::IAccountServiceForAdministrator" 204 "SetUserPosition"
  :args ((position u64) (uid "nn::account::Uid")))

(defipc-command "nn::account::IAccountServiceForAdministrator" 205 "GetProfileEditor"
  :args ((uid "nn::account::Uid"))
  :out-objects ((editor "nn::account::profile::IProfileEditor")))

(defipc-command "nn::account::IAccountServiceForAdministrator" 250 "GetBaasAccountAdministrator"
  :args ((uid "nn::account::Uid"))
  :out-objects ((administrator "nn::account::baas::IAdministrator"))
  (acc-give administrator uid "nn::account::baas::IAdministrator"))

(defipc-command "nn::account::IAccountServiceForAdministrator" 401 "GetPinCodeLength"
  :outs ((length u32))
  (setq length 0) rc-ok)

(defun acc-load-picture (image image-size)
  "the picture at IMAGE, as much as IMAGE-SIZE bytes hold -> its whole size"
  (declare (type (unsigned-byte 64) image image-size))
  (dotimes (i (min image-size acc-picture-size))
    (ww8 (+ image i) (aref *acc-picture* i)))
  acc-picture-size)

(defipc-command "nn::account::profile::IProfile" 0 "Get"
  :buffers ((user-data #x1A (bytes #x80)))
  :outs ((base "nn::account::profile::ProfileBase"))
  (dotimes (i (min user-data-size #x80)) (ww8 (+ user-data i) 0)) (acc-put-base base) rc-ok)

(defipc-command "nn::account::profile::IProfile" 1 "GetBase"
  :outs ((base "nn::account::profile::ProfileBase"))
  (acc-put-base base) rc-ok)

(defipc-command "nn::account::profile::IProfile" 10 "GetImageSize"
  :outs ((size u32))
  (setq size acc-picture-size) rc-ok)

(defipc-command "nn::account::profile::IProfile" 11 "LoadImage"
  :buffers ((image #x6))
  :outs ((size u32))
  (setq size (acc-load-picture image image-size)) rc-ok)

(defipc-command "nn::account::profile::IProfile" 20 "GetLargeImageSize"
  :outs ((size u32))
  :stub t)

(defipc-command "nn::account::profile::IProfile" 21 "LoadLargeImage"
  :buffers ((image #x6))
  :outs ((size u32))
  :stub t)

(defipc-command "nn::account::profile::IProfile" 30 "GetImageId"
  :outs ((id (bytes #x10 1)))
  :stub t)

;; the network service account, for the application and for the system
(defipc-command "nn::account::baas::IManagerForApplication" 0 "CheckAvailability"
  :stub t)

(defipc-command "nn::account::baas::IManagerForApplication" 1 "GetAccountId"
  :outs ((id "nn::account::NetworkServiceAccountId"))
  (setq id (acc-account-id)) rc-ok)

(defipc-command "nn::account::baas::IManagerForApplication" 2 "EnsureIdTokenCacheAsync"
  :out-objects ((context "nn::account::detail::IAsyncContext"))
  (acc-async context))

(defipc-command "nn::account::baas::IManagerForApplication" 3 "LoadIdTokenCacheDeprecated"
  :buffers ((token #x6))
  :outs ((size u32))
  (setq size (acc-token token token-size 0)) rc-ok)

(defipc-command "nn::account::baas::IManagerForApplication" 4 "LoadIdTokenCache"
  :buffers ((token #x6))
  :outs ((size u32))
  (setq size (acc-token token token-size 1)) rc-ok)

;; the online account's cached user resource: none of it is known, zeros; its id the account's
(defipc-command "nn::account::baas::IManagerForApplication" 130 "GetNintendoAccountUserResourceCacheForApplication"
  :buffers ((base #x1A (bytes #x68)) (extra #x6))
  :outs ((id u64))
  (dotimes (i base-size) (ww8 (+ base i) 0))
  (dotimes (i extra-size) (ww8 (+ extra i) 0))
  (setq id (acc-account-id))
  rc-ok)

;; what a program does before ExecuteProgram: the open user kept for the next one
(defipc-command "nn::account::baas::IManagerForApplication" 160 "StoreOpenContext"
  (setq *acc-context-stored* 1) rc-ok)

(defipc-command "nn::account::baas::IManagerForSystemService" 0 "CheckAvailability"
  :stub t)

(defipc-command "nn::account::baas::IManagerForSystemService" 1 "GetAccountId"
  :outs ((id "nn::account::NetworkServiceAccountId"))
  (setq id (acc-account-id)) rc-ok)

(defipc-command "nn::account::baas::IManagerForSystemService" 2 "EnsureIdTokenCacheAsync"
  :out-objects ((context "nn::account::detail::IAsyncContext"))
  (acc-async context))

(defipc-command "nn::account::baas::IManagerForSystemService" 3 "LoadIdTokenCacheDeprecated"
  :buffers ((token #x6))
  :outs ((size u32))
  (setq size (acc-token token token-size 0)) rc-ok)

(defipc-command "nn::account::baas::IManagerForSystemService" 4 "LoadIdTokenCache"
  :buffers ((token #x6))
  :outs ((size u32))
  (setq size (acc-token token token-size 1)) rc-ok)

(defipc-command "nn::account::baas::IManagerForSystemService" 141 "RefreshNetworkServiceLicenseCacheAsync"
  :out-objects ((context "nn::account::detail::IAsyncContext"))
  (acc-async context))

(defipc-command "nn::account::baas::IManagerForSystemService" 143 "GetNetworkServiceLicenseCacheEx"
  :outs ((license u32) (expiration i64))
  (setq license 0 expiration 0) rc-ok)

(defipc-command "nn::account::baas::IAdministrator" 141 "RefreshNetworkServiceLicenseCacheAsync"
  :out-objects ((context "nn::account::detail::IAsyncContext"))
  (acc-async context))

(defipc-command "nn::account::baas::IAdministrator" 143 "GetNetworkServiceLicenseCacheEx"
  :outs ((license u32) (expiration i64))
  (setq license 0 expiration 0) rc-ok)

(defipc-command "nn::account::baas::IAdministrator" 250 "IsLinkedWithNintendoAccount"
  :outs ((linked b8))
  (setq linked 0) rc-ok)

(defipc-command "nn::account::detail::IAsyncContext" 0 "GetSystemEvent"
  :out-handles ((event copy))
  (setq event (event-give 1)) (if (= event 0) rc-out-of-handles rc-ok))

(defipc-command "nn::account::detail::IAsyncContext" 1 "Cancel"
  :stub t)

(defipc-command "nn::account::detail::IAsyncContext" 2 "HasDone"
  :outs ((done b8))
  (setq done 1) rc-ok)

(defipc-command "nn::account::detail::IAsyncContext" 3 "GetResult"
  rc-ok)

;; the online account's caches (IManagerForSystemService 130 and 133) and page (IAdministrator 290): no online
;; account service, which the system's pages show as not available now; the other commands as stub_ok
(defun acc-system-manager-other (o)
  (declare (type (unsigned-byte 32) o))
  (if (or (= *rq-cmd* 130) (= *rq-cmd* 133)) rc-acc-under-maintenance (ipc-stub-ok o)))
(defun acc-administrator-other (o)
  (declare (type (unsigned-byte 32) o))
  (if (= *rq-cmd* 290) rc-acc-under-maintenance (ipc-stub-ok o)))

(defipc-fallback "acc_system_manager_other" acc-system-manager-other)
(defipc-fallback "acc_administrator_other" acc-administrator-other)

;;; the commands with no body here

(defipc-command "nn::account::profile::IProfileEditor" 0 "Get"
  :buffers ((user-data #x1A (bytes #x80)))
  :outs ((base "nn::account::profile::ProfileBase")))

(defipc-command "nn::account::profile::IProfileEditor" 1 "GetBase"
  :outs ((base "nn::account::profile::ProfileBase")))

(defipc-command "nn::account::profile::IProfileEditor" 10 "GetImageSize"
  :outs ((size u32)))

(defipc-command "nn::account::profile::IProfileEditor" 11 "LoadImage"
  :buffers ((image #x6))
  :outs ((size u32)))

(defipc-command "nn::account::profile::IProfileEditor" 20 "GetLargeImageSize"
  :outs ((size u32))
  :stub t)

(defipc-command "nn::account::profile::IProfileEditor" 21 "LoadLargeImage"
  :buffers ((image #x6))
  :outs ((size u32))
  :stub t)

(defipc-command "nn::account::profile::IProfileEditor" 30 "GetImageId"
  :outs ((id (bytes #x10 1)))
  :stub t)

(defipc-command "nn::account::profile::IProfileEditor" 100 "Store"
  :args ((base "nn::account::profile::ProfileBase"))
  :buffers ((user-data #x19 (bytes #x80))))

(defipc-command "nn::account::profile::IProfileEditor" 101 "StoreWithImage"
  :args ((base "nn::account::profile::ProfileBase"))
  :buffers ((user-data #x19 (bytes #x80)) (image #x5)))
