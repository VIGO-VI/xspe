;;;; account.lisp - the IPC declarations of account's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::account::IAccountEntityServiceForAccountPolicy" :services ("acc:e") :fallback "stub_ok")
(defipc-interface "nn::account::IAccountEntityServiceForApplication" :fallback "stub_ok")
(defipc-interface "nn::account::IAccountServiceForSystemServiceWithProfileEditor" :services ("acc:e:u2") :fallback "stub_ok")
(defipc-interface "nn::account::IBaasAccessTokenAccessor" :services ("acc:aa") :fallback "stub_ok")
(defipc-interface "nn::account::baas::IAsyncContextForLoginForOnlinePlay" :fallback "stub_ok")
(defipc-interface "nn::account::baas::IFloatingRegistrationRequest" :fallback "stub_ok")
(defipc-interface "nn::account::baas::IGuestLoginRequest" :fallback "stub_ok")
(defipc-interface "nn::account::detail::IAsyncNetworkServiceLicenseKindContext" :fallback "stub_ok")
(defipc-interface "nn::account::detail::INotifier" :fallback "stub_ok")
(defipc-interface "nn::account::detail::ISessionObject" :fallback "stub_ok")
(defipc-interface "nn::account::detail::IUserStateManager" :fallback "stub_ok")
(defipc-interface "nn::account::http::IOAuthProcedure" :fallback "stub_ok")
(defipc-interface "nn::account::nas::IAuthorizationRequest" :fallback "stub_ok")
(defipc-interface "nn::account::nas::IOAuthProcedureForExternalNsa" :fallback "stub_ok")
(defipc-interface "nn::account::nas::IOAuthProcedureForNintendoAccountLinkage" :fallback "stub_ok")
(defipc-interface "nn::account::nas::IOAuthProcedureForUserRegistration" :fallback "stub_ok")

(defipc-alias "acc:e:u1" "nn::account::IAccountServiceForSystemService")

(defipc-command "nn::account::IAccountEntityServiceForAccountPolicy" 0 "GetUserCount"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForAccountPolicy" 1 "GetUserExistence"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForAccountPolicy" 2 "ListAllUsers"
  :buffers ((buf0 #xA))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForAccountPolicy" 3 "ListOpenUsers"
  :buffers ((buf0 #xA))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForAccountPolicy" 4 "GetLastOpenedUser"
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForAccountPolicy" 5 "GetProfile"
  :args ((in-raw (bytes #x10 8)))
  :out-objects ((out-obj0 "nn::account::profile::IProfile"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForAccountPolicy" 6 "GetProfileDigest"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForAccountPolicy" 50 "IsUserRegistrationRequestPermitted"
  :args ((pid pid))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForAccountPolicy" 51 "TrySelectUserWithoutInteractionDeprecated"
  :args ((in-raw (bytes #x1 1)))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "TrySelectUserWithoutInteractionDeprecated 0.0.0+; TrySelectUserWithoutInteraction 1.0.0-18.1.0" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForAccountPolicy" 52 "TrySelectUserWithoutInteraction"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "19.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForAccountPolicy" 99 "DebugActivateOpenContextRetention"
  :out-objects ((out-obj0 "nn::account::detail::ISessionObject"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForAccountPolicy" 100 "GetUserRegistrationNotifier"
  :out-objects ((out-obj0 "nn::account::detail::INotifier"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForAccountPolicy" 101 "GetUserStateChangeNotifier"
  :out-objects ((out-obj0 "nn::account::detail::INotifier"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForAccountPolicy" 102 "GetBaasAccountManagerForSystemService"
  :args ((in-raw (bytes #x10 8)))
  :out-objects ((out-obj0 "nn::account::baas::IManagerForSystemService"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForAccountPolicy" 103 "GetBaasUserAvailabilityChangeNotifier"
  :out-objects ((out-obj0 "nn::account::detail::INotifier"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForAccountPolicy" 104 "GetProfileUpdateNotifier"
  :out-objects ((out-obj0 "nn::account::detail::INotifier"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForAccountPolicy" 105 "CheckNetworkServiceAvailabilityAsync"
  :args ((pid pid))
  :buffers ((buf0 #x19 u8 #x301))
  :out-objects ((out-obj0 "nn::account::detail::IAsyncContext"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForAccountPolicy" 106 "GetProfileSyncNotifier"
  :out-objects ((out-obj0 "nn::account::detail::INotifier"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForAccountPolicy" 110 "StoreSaveDataThumbnail"
  :args ((in-raw (bytes #x18 8)))
  :buffers ((buf0 #x5))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForAccountPolicy" 111 "ClearSaveDataThumbnail"
  :args ((in-raw (bytes #x18 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForAccountPolicy" 112 "LoadSaveDataThumbnail"
  :args ((in-raw (bytes #x18 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForAccountPolicy" 113 "GetSaveDataThumbnailExistence"
  :args ((in-raw (bytes #x18 8)))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForAccountPolicy" 120 "ListOpenUsersInApplication"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #xA))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForAccountPolicy" 130 "ActivateOpenContextRetention"
  :args ((in-raw (bytes #x8 8)))
  :out-objects ((out-obj0 "nn::account::detail::ISessionObject"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForAccountPolicy" 140 "ListQualifiedUsers"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #xA))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForAccountPolicy" 151 "EnsureSignedDeviceIdentifierCacheForNintendoAccountAsync"
  :out-objects ((out-obj0 "nn::account::detail::IAsyncContext"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForAccountPolicy" 152 "LoadSignedDeviceIdentifierCacheForNintendoAccount"
  :buffers ((buf0 #x1A))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForAccountPolicy" 170 "GetNasOp2MembershipStateChangeNotifier"
  :out-objects ((out-obj0 "nn::account::detail::INotifier"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForAccountPolicy" 191 "UpdateNotificationReceiverInfo"
  :unserved t :nosig t :firmware "13.0.0-19.0.1")

(defipc-command "nn::account::IAccountEntityServiceForAccountPolicy" 200 "BeginUserRegistration"
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForAccountPolicy" 201 "CompleteUserRegistration"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForAccountPolicy" 202 "CancelUserRegistration"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForAccountPolicy" 203 "DeleteUser"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForAccountPolicy" 204 "SetUserPosition"
  :args ((in-raw (bytes #x18 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForAccountPolicy" 205 "GetProfileEditor"
  :args ((in-raw (bytes #x10 8)))
  :out-objects ((out-obj0 "nn::account::profile::IProfileEditor"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForAccountPolicy" 206 "CompleteUserRegistrationForcibly"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForAccountPolicy" 210 "CreateFloatingRegistrationRequest"
  :args ((in-raw (bytes #x4 4)))
  :handles ((handle0 copy))
  :out-objects ((out-obj0 "nn::account::baas::IFloatingRegistrationRequest"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForAccountPolicy" 211 "CreateProcedureToRegisterUserWithNintendoAccount"
  :args ((in-raw (bytes #x4 4)))
  :handles ((handle0 copy))
  :out-objects ((out-obj0 "nn::account::nas::IOAuthProcedureForUserRegistration"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForAccountPolicy" 212 "ResumeProcedureToRegisterUserWithNintendoAccount"
  :args ((in-raw (bytes #x14 4)))
  :handles ((handle0 copy))
  :out-objects ((out-obj0 "nn::account::nas::IOAuthProcedureForUserRegistration"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForAccountPolicy" 213 "CreateProcedureToCreateUserWithNintendoAccount"
  :args ((in-raw (bytes #x4 4)))
  :handles ((handle0 copy))
  :out-objects ((out-obj0 "nn::account::nas::IOAuthProcedureForUserRegistration"))
  :unserved t :firmware "17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForAccountPolicy" 214 "ResumeProcedureToCreateUserWithNintendoAccount"
  :args ((in-raw (bytes #x14 4)))
  :handles ((handle0 copy))
  :out-objects ((out-obj0 "nn::account::nas::IOAuthProcedureForUserRegistration"))
  :unserved t :firmware "17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForAccountPolicy" 215 "ResumeProcedureToCreateUserWithNintendoAccountAfterApplyResponse"
  :args ((in-raw (bytes #x14 4)))
  :handles ((handle0 copy))
  :out-objects ((out-obj0 "nn::account::nas::IOAuthProcedureForUserRegistration"))
  :unserved t :firmware "17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForAccountPolicy" 230 "AuthenticateServiceAsync"
  :out-objects ((out-obj0 "nn::account::detail::IAsyncContext"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForAccountPolicy" 250 "GetBaasAccountAdministrator"
  :args ((in-raw (bytes #x10 8)))
  :out-objects ((out-obj0 "nn::account::baas::IAdministrator"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForAccountPolicy" 251 "SynchronizeNetworkServiceAccountsSnapshotAsync"
  :out-objects ((out-obj0 "nn::account::detail::IAsyncContext"))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForAccountPolicy" 290 "ProxyProcedureForGuestLoginWithNintendoAccount"
  :args ((in-raw (bytes #x10 8)))
  :out-objects ((out-obj0 "nn::account::nas::IOAuthProcedureForExternalNsa"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForAccountPolicy" 291 "ProxyProcedureForFloatingRegistrationWithNintendoAccount"
  :args ((in-raw (bytes #x10 8)))
  :out-objects ((out-obj0 "nn::account::nas::IOAuthProcedureForExternalNsa"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForAccountPolicy" 292 "ProxyProcedureForDeviceMigrationAuthenticatingOperatingUser"
  :args ((in-raw (bytes #x10 8)))
  :out-objects ((out-obj0 "xspe::stub::IObject"))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForAccountPolicy" 293 "ProxyProcedureForDeviceMigrationDownload"
  :args ((in-raw (bytes #x10 8)))
  :out-objects ((out-obj0 "xspe::stub::IObject"))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForAccountPolicy" 299 "SuspendBackgroundDaemon"
  :out-objects ((out-obj0 "nn::account::detail::ISessionObject"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForAccountPolicy" 350 "CreateDeviceMigrationUserExportRequest"
  :args ((in-raw (bytes #x1 1)))
  :out-objects ((out-obj0 "xspe::stub::IObject"))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForAccountPolicy" 351 "UploadNasCredential"
  :args ((in-raw (bytes #x18 8)))
  :out-objects ((out-obj0 "nn::account::detail::IAsyncContext"))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForAccountPolicy" 352 "CreateDeviceMigrationUserImportRequest"
  :args ((in-raw (bytes #x4 4)))
  :handles ((handle0 copy))
  :out-objects ((out-obj0 "xspe::stub::IObject"))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForAccountPolicy" 353 "DeleteUserMigrationSaveData"
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForAccountPolicy" 400 "SetPinCode"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x5))
  :unserved t :firmware "18.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForAccountPolicy" 401 "GetPinCodeLength"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "18.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForAccountPolicy" 402 "GetPinCode"
  :unserved t :nosig t :firmware "18.0.0-19.0.1")

(defipc-command "nn::account::IAccountEntityServiceForAccountPolicy" 403 "GetPinCodeParity"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #xA))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForAccountPolicy" 404 "VerifyPinCode"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x5))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForAccountPolicy" 405 "IsPinCodeVerificationForbidden"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForAccountPolicy" 410 "GetPinCodeErrorCount"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "18.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForAccountPolicy" 411 "ResetPinCodeErrorCount"
  :unserved t :nosig t :firmware "18.0.0-19.0.1")

(defipc-command "nn::account::IAccountEntityServiceForAccountPolicy" 412 "IncrementPinCodeErrorCount"
  :unserved t :nosig t :firmware "18.0.0-19.0.1")

(defipc-command "nn::account::IAccountEntityServiceForAccountPolicy" 413 "SetPinCodeErrorCount"
  :args ((in-raw (bytes #x18 8)))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForAccountPolicy" 420 "SetStartPenaltyTime"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x19 u8 #x301))
  :unserved t :firmware "19.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForAccountPolicy" 421 "GetStartPenaltyTime"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x1A))
  :unserved t :firmware "19.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForAccountPolicy" 900 "SetUserUnqualifiedForDebug"
  :args ((in-raw (bytes #x18 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForAccountPolicy" 901 "UnsetUserUnqualifiedForDebug"
  :args ((in-raw (bytes #x18 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForAccountPolicy" 902 "ListUsersUnqualifiedForDebug"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #xA))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForAccountPolicy" 910 "RefreshFirmwareSettingsForDebug"
  :unserved t :firmware "16.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForAccountPolicy" 997 "DebugInvalidateTokenCacheForUser"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForAccountPolicy" 998 "DebugSetUserStateClose"
  :args ((in-raw (bytes #x18 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForAccountPolicy" 999 "DebugSetUserStateOpen"
  :args ((in-raw (bytes #x18 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForAccountPolicy" 1000 "CreateIAccountEntityServiceForApplication"
  :out-objects ((out-obj0 "nn::account::IAccountEntityServiceForApplication"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForAccountPolicy" 1100 "CreateIUserStateManager"
  :out-objects ((out-obj0 "nn::account::detail::IUserStateManager"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForAccountPolicy" 10050 "IsUserRegistrationRequestPermittedForAccountPolicy"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForAccountPolicy" 10105 "CheckNetworkServiceAvailabilityAsyncForAccountPolicy"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x19 u8 #x301))
  :out-objects ((out-obj0 "nn::account::detail::IAsyncContext"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForApplication" 0 "GetUserCount"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForApplication" 1 "GetUserExistence"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForApplication" 2 "ListAllUsers"
  :buffers ((buf0 #xA))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForApplication" 3 "ListOpenUsers"
  :buffers ((buf0 #xA))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForApplication" 4 "GetLastOpenedUser"
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForApplication" 5 "GetProfile"
  :args ((in-raw (bytes #x10 8)))
  :out-objects ((out-obj0 "nn::account::profile::IProfile"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForApplication" 6 "GetProfileDigest"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForApplication" 50 "IsUserRegistrationRequestPermitted"
  :args ((pid pid))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForApplication" 51 "TrySelectUserWithoutInteractionDeprecated"
  :args ((in-raw (bytes #x1 1)))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "TrySelectUserWithoutInteractionDeprecated 0.0.0+; TrySelectUserWithoutInteraction 1.0.0-18.1.0" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForApplication" 52 "TrySelectUserWithoutInteraction"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "19.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForApplication" 99 "DebugActivateOpenContextRetention"
  :out-objects ((out-obj0 "nn::account::detail::ISessionObject"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForApplication" 100 "InitializeApplicationInfoV0"
  :args ((pid pid))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForApplication" 101 "GetBaasAccountManagerForApplication"
  :args ((in-raw (bytes #x10 8)))
  :out-objects ((out-obj0 "nn::account::baas::IManagerForApplication"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForApplication" 102 "AuthenticateApplicationAsync"
  :out-objects ((out-obj0 "nn::account::detail::IAsyncContext"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForApplication" 103 "CheckNetworkServiceAvailabilityAsync"
  :out-objects ((out-obj0 "nn::account::detail::IAsyncContext"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForApplication" 110 "StoreSaveDataThumbnail"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x5))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForApplication" 111 "ClearSaveDataThumbnail"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForApplication" 120 "CreateGuestLoginRequest"
  :args ((in-raw (bytes #x4 4)))
  :handles ((handle0 copy))
  :out-objects ((out-obj0 "nn::account::baas::IGuestLoginRequest"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForApplication" 130 "LoadOpenContext"
  :args ((in-raw (bytes #x10 8)))
  :out-objects ((out-obj0 "nn::account::baas::IManagerForApplication"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForApplication" 131 "ListOpenContextStoredUsers"
  :buffers ((buf0 #xA))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForApplication" 140 "InitializeApplicationInfoV1"
  :args ((pid pid))
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForApplication" 141 "ListQualifiedUsers"
  :buffers ((buf0 #xA))
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForApplication" 150 "IsUserAccountSwitchLocked"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForApplication" 160 "InitializeApplicationInfoV2"
  :args ((pid pid))
  :unserved t :firmware "13.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForApplication" 10050 "IsUserRegistrationRequestPermittedForAccountPolicy"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForApplication" 10100 "InitializeApplicationInfoV0ForAccountPolicy"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForApplication" 10140 "InitializeApplicationInfoV1ForAccountPolicy"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountEntityServiceForApplication" 10160 "InitializeApplicationInfoV2ForAccountPolicy"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForAdministrator" 99 "DebugActivateOpenContextRetention"
  :out-objects ((out-obj0 "nn::account::detail::ISessionObject"))
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForAdministrator" 100 "GetUserRegistrationNotifier"
  :out-objects ((out-obj0 "nn::account::detail::INotifier"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForAdministrator" 101 "GetUserStateChangeNotifier"
  :out-objects ((out-obj0 "nn::account::detail::INotifier"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForAdministrator" 103 "GetBaasUserAvailabilityChangeNotifier"
  :out-objects ((out-obj0 "nn::account::detail::INotifier"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForAdministrator" 104 "GetProfileUpdateNotifier"
  :out-objects ((out-obj0 "nn::account::detail::INotifier"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForAdministrator" 105 "CheckNetworkServiceAvailabilityAsync"
  :args ((pid pid))
  :buffers ((buf0 #x19 u8 #x301))
  :out-objects ((out-obj0 "nn::account::detail::IAsyncContext"))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForAdministrator" 106 "GetProfileSyncNotifier"
  :out-objects ((out-obj0 "nn::account::detail::INotifier"))
  :unserved t :firmware "9.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForAdministrator" 111 "ClearSaveDataThumbnail"
  :args ((in-raw (bytes #x18 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForAdministrator" 112 "LoadSaveDataThumbnail"
  :args ((in-raw (bytes #x18 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForAdministrator" 113 "GetSaveDataThumbnailExistence"
  :args ((in-raw (bytes #x18 8)))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForAdministrator" 120 "ListOpenUsersInApplication"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #xA))
  :unserved t :firmware "10.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForAdministrator" 130 "ActivateOpenContextRetention"
  :args ((in-raw (bytes #x8 8)))
  :out-objects ((out-obj0 "nn::account::detail::ISessionObject"))
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForAdministrator" 150 "AuthenticateApplicationAsync"
  :unserved t :nosig t :firmware "10.0.0-10.2.0")

(defipc-command "nn::account::IAccountServiceForAdministrator" 151 "EnsureSignedDeviceIdentifierCacheForNintendoAccountAsync"
  :out-objects ((out-obj0 "nn::account::detail::IAsyncContext"))
  :unserved t :firmware "12.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForAdministrator" 152 "LoadSignedDeviceIdentifierCacheForNintendoAccount"
  :buffers ((buf0 #x1A))
  :unserved t :firmware "12.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForAdministrator" 170 "GetNasOp2MembershipStateChangeNotifier"
  :out-objects ((out-obj0 "nn::account::detail::INotifier"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForAdministrator" 190 "GetUserLastOpenedApplication"
  :unserved t :nosig t :firmware "1.0.0-9.2.0")

(defipc-command "nn::account::IAccountServiceForAdministrator" 191 "UpdateNotificationReceiverInfo"
  :unserved t :nosig t :firmware "ActivateOpenContextHolder 5.0.0-5.1.0; UpdateNotificationReceiverInfo 7.0.0-19.0.1")

(defipc-command "nn::account::IAccountServiceForAdministrator" 202 "CancelUserRegistration"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForAdministrator" 206 "CompleteUserRegistrationForcibly"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForAdministrator" 210 "CreateFloatingRegistrationRequest"
  :args ((in-raw (bytes #x4 4)))
  :handles ((handle0 copy))
  :out-objects ((out-obj0 "nn::account::baas::IFloatingRegistrationRequest"))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForAdministrator" 211 "CreateProcedureToRegisterUserWithNintendoAccount"
  :args ((in-raw (bytes #x4 4)))
  :handles ((handle0 copy))
  :out-objects ((out-obj0 "nn::account::nas::IOAuthProcedureForUserRegistration"))
  :unserved t :firmware "8.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForAdministrator" 212 "ResumeProcedureToRegisterUserWithNintendoAccount"
  :args ((in-raw (bytes #x14 4)))
  :handles ((handle0 copy))
  :out-objects ((out-obj0 "nn::account::nas::IOAuthProcedureForUserRegistration"))
  :unserved t :firmware "8.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForAdministrator" 213 "CreateProcedureToCreateUserWithNintendoAccount"
  :args ((in-raw (bytes #x4 4)))
  :handles ((handle0 copy))
  :out-objects ((out-obj0 "nn::account::nas::IOAuthProcedureForUserRegistration"))
  :unserved t :firmware "17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForAdministrator" 214 "ResumeProcedureToCreateUserWithNintendoAccount"
  :args ((in-raw (bytes #x14 4)))
  :handles ((handle0 copy))
  :out-objects ((out-obj0 "nn::account::nas::IOAuthProcedureForUserRegistration"))
  :unserved t :firmware "17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForAdministrator" 215 "ResumeProcedureToCreateUserWithNintendoAccountAfterApplyResponse"
  :args ((in-raw (bytes #x14 4)))
  :handles ((handle0 copy))
  :out-objects ((out-obj0 "nn::account::nas::IOAuthProcedureForUserRegistration"))
  :unserved t :firmware "17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForAdministrator" 230 "AuthenticateServiceAsync"
  :out-objects ((out-obj0 "nn::account::detail::IAsyncContext"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForAdministrator" 251 "SynchronizeNetworkServiceAccountsSnapshotAsync"
  :out-objects ((out-obj0 "nn::account::detail::IAsyncContext"))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForAdministrator" 290 "ProxyProcedureForGuestLoginWithNintendoAccount"
  :args ((in-raw (bytes #x10 8)))
  :out-objects ((out-obj0 "nn::account::nas::IOAuthProcedureForExternalNsa"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForAdministrator" 291 "ProxyProcedureForFloatingRegistrationWithNintendoAccount"
  :args ((in-raw (bytes #x10 8)))
  :out-objects ((out-obj0 "nn::account::nas::IOAuthProcedureForExternalNsa"))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForAdministrator" 292 "ProxyProcedureForDeviceMigrationAuthenticatingOperatingUser"
  :args ((in-raw (bytes #x10 8)))
  :out-objects ((out-obj0 "xspe::stub::IObject"))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForAdministrator" 293 "ProxyProcedureForDeviceMigrationDownload"
  :args ((in-raw (bytes #x10 8)))
  :out-objects ((out-obj0 "xspe::stub::IObject"))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForAdministrator" 299 "SuspendBackgroundDaemon"
  :out-objects ((out-obj0 "nn::account::detail::ISessionObject"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForAdministrator" 350 "CreateDeviceMigrationUserExportRequest"
  :args ((in-raw (bytes #x1 1)))
  :out-objects ((out-obj0 "xspe::stub::IObject"))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForAdministrator" 351 "UploadNasCredential"
  :args ((in-raw (bytes #x18 8)))
  :out-objects ((out-obj0 "nn::account::detail::IAsyncContext"))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForAdministrator" 352 "CreateDeviceMigrationUserImportRequest"
  :args ((in-raw (bytes #x4 4)))
  :handles ((handle0 copy))
  :out-objects ((out-obj0 "xspe::stub::IObject"))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForAdministrator" 353 "DeleteUserMigrationSaveData"
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForAdministrator" 400 "SetPinCode"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x5))
  :unserved t :firmware "18.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForAdministrator" 402 "GetPinCode"
  :unserved t :nosig t :firmware "18.0.0-19.0.1")

(defipc-command "nn::account::IAccountServiceForAdministrator" 403 "GetPinCodeParity"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #xA))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForAdministrator" 404 "VerifyPinCode"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x5))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForAdministrator" 405 "IsPinCodeVerificationForbidden"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForAdministrator" 410 "GetPinCodeErrorCount"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "18.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForAdministrator" 411 "ResetPinCodeErrorCount"
  :unserved t :nosig t :firmware "18.0.0-19.0.1")

(defipc-command "nn::account::IAccountServiceForAdministrator" 412 "IncrementPinCodeErrorCount"
  :unserved t :nosig t :firmware "18.0.0-19.0.1")

(defipc-command "nn::account::IAccountServiceForAdministrator" 413 "SetPinCodeErrorCount"
  :args ((in-raw (bytes #x18 8)))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForAdministrator" 420 "SetStartPenaltyTime"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x19 u8 #x301))
  :unserved t :firmware "19.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForAdministrator" 421 "GetStartPenaltyTime"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x1A))
  :unserved t :firmware "19.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForAdministrator" 900 "SetUserUnqualifiedForDebug"
  :args ((in-raw (bytes #x18 8)))
  :unserved t :firmware "13.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForAdministrator" 901 "UnsetUserUnqualifiedForDebug"
  :args ((in-raw (bytes #x18 8)))
  :unserved t :firmware "13.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForAdministrator" 902 "ListUsersUnqualifiedForDebug"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #xA))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "13.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForAdministrator" 910 "RefreshFirmwareSettingsForDebug"
  :unserved t :firmware "16.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForAdministrator" 997 "DebugInvalidateTokenCacheForUser"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForAdministrator" 998 "DebugSetUserStateClose"
  :args ((in-raw (bytes #x18 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForAdministrator" 999 "DebugSetUserStateOpen"
  :args ((in-raw (bytes #x18 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForApplication" 99 "DebugActivateOpenContextRetention"
  :out-objects ((out-obj0 "nn::account::detail::ISessionObject"))
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForApplication" 102 "AuthenticateApplicationAsync"
  :out-objects ((out-obj0 "nn::account::detail::IAsyncContext"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForApplication" 103 "CheckNetworkServiceAvailabilityAsync"
  :out-objects ((out-obj0 "nn::account::detail::IAsyncContext"))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForApplication" 120 "CreateGuestLoginRequest"
  :args ((in-raw (bytes #x4 4)))
  :handles ((handle0 copy))
  :out-objects ((out-obj0 "nn::account::baas::IGuestLoginRequest"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForSystemService" 99 "DebugActivateOpenContextRetention"
  :out-objects ((out-obj0 "nn::account::detail::ISessionObject"))
  :unserved t :firmware "DebugActivateOpenContextRetention 0.0.0+; DebugActivateOpenContextRetention 6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForSystemService" 100 "GetUserRegistrationNotifier"
  :out-objects ((out-obj0 "nn::account::detail::INotifier"))
  :unserved t :firmware "GetUserRegistrationNotifier 0.0.0+; GetUserRegistrationNotifier 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForSystemService" 101 "GetUserStateChangeNotifier"
  :out-objects ((out-obj0 "nn::account::detail::INotifier"))
  :unserved t :firmware "GetUserStateChangeNotifier 0.0.0+; GetUserStateChangeNotifier 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForSystemService" 103 "GetBaasUserAvailabilityChangeNotifier"
  :out-objects ((out-obj0 "nn::account::detail::INotifier"))
  :unserved t :firmware "GetBaasUserAvailabilityChangeNotifier 0.0.0+; GetBaasUserAvailabilityChangeNotifier 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForSystemService" 104 "GetProfileUpdateNotifier"
  :out-objects ((out-obj0 "nn::account::detail::INotifier"))
  :unserved t :firmware "GetProfileUpdateNotifier 0.0.0+; GetProfileUpdateNotifier 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForSystemService" 105 "CheckNetworkServiceAvailabilityAsync"
  :args ((pid pid))
  :buffers ((buf0 #x19 u8 #x301))
  :out-objects ((out-obj0 "nn::account::detail::IAsyncContext"))
  :unserved t :firmware "CheckNetworkServiceAvailabilityAsync 0.0.0+; CheckNetworkServiceAvailabilityAsync 4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForSystemService" 106 "GetProfileSyncNotifier"
  :out-objects ((out-obj0 "nn::account::detail::INotifier"))
  :unserved t :firmware "GetProfileSyncNotifier 0.0.0+; GetProfileSyncNotifier 9.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForSystemService" 111 "ClearSaveDataThumbnail"
  :args ((in-raw (bytes #x18 8)))
  :unserved t :firmware "ClearSaveDataThumbnail 0.0.0+; ClearSaveDataThumbnail 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForSystemService" 112 "LoadSaveDataThumbnail"
  :args ((in-raw (bytes #x18 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "LoadSaveDataThumbnail 0.0.0+; LoadSaveDataThumbnail 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForSystemService" 113 "GetSaveDataThumbnailExistence"
  :args ((in-raw (bytes #x18 8)))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "GetSaveDataThumbnailExistence 0.0.0+; GetSaveDataThumbnailExistence 5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForSystemService" 120 "ListOpenUsersInApplication"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #xA))
  :unserved t :firmware "ListOpenUsersInApplication 0.0.0+; ListOpenUsersInApplication 10.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForSystemService" 130 "ActivateOpenContextRetention"
  :args ((in-raw (bytes #x8 8)))
  :out-objects ((out-obj0 "nn::account::detail::ISessionObject"))
  :unserved t :firmware "ActivateOpenContextRetention 0.0.0+; ActivateOpenContextRetention 6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForSystemService" 150 "AuthenticateApplicationAsync"
  :unserved t :nosig t :firmware "10.0.0-10.2.0")

(defipc-command "nn::account::IAccountServiceForSystemService" 151 "EnsureSignedDeviceIdentifierCacheForNintendoAccountAsync"
  :out-objects ((out-obj0 "nn::account::detail::IAsyncContext"))
  :unserved t :firmware "EnsureSignedDeviceIdentifierCacheForNintendoAccountAsync 0.0.0+; EnsureSignedDeviceIdentifierCacheForNintendoAccountAsync 12.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForSystemService" 152 "LoadSignedDeviceIdentifierCacheForNintendoAccount"
  :buffers ((buf0 #x1A))
  :unserved t :firmware "LoadSignedDeviceIdentifierCacheForNintendoAccount 0.0.0+; LoadSignedDeviceIdentifierCacheForNintendoAccount 12.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForSystemService" 170 "GetNasOp2MembershipStateChangeNotifier"
  :out-objects ((out-obj0 "nn::account::detail::INotifier"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForSystemService" 190 "GetUserLastOpenedApplication"
  :unserved t :nosig t :firmware "1.0.0-9.2.0")

(defipc-command "nn::account::IAccountServiceForSystemService" 191 "UpdateNotificationReceiverInfo"
  :unserved t :nosig t :firmware "UpdateNotificationReceiverInfo 0.0.0+; ActivateOpenContextHolder 5.0.0-5.1.0; UpdateNotificationReceiverInfo 7.0.0-19.0.1")

(defipc-command "nn::account::IAccountServiceForSystemService" 402 "GetPinCode"
  :unserved t :nosig t :firmware "18.0.0-19.0.1")

(defipc-command "nn::account::IAccountServiceForSystemService" 403 "GetPinCodeParity"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #xA))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForSystemService" 404 "VerifyPinCode"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x5))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForSystemService" 405 "IsPinCodeVerificationForbidden"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForSystemService" 997 "DebugInvalidateTokenCacheForUser"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "DebugInvalidateTokenCacheForUser 0.0.0+; DebugInvalidateTokenCacheForUser 3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForSystemService" 998 "DebugSetUserStateClose"
  :args ((in-raw (bytes #x18 8)))
  :unserved t :firmware "DebugSetUserStateClose 0.0.0+; DebugSetUserStateClose 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForSystemService" 999 "DebugSetUserStateOpen"
  :args ((in-raw (bytes #x18 8)))
  :unserved t :firmware "DebugSetUserStateOpen 0.0.0+; DebugSetUserStateOpen 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForSystemServiceWithProfileEditor" 0 "GetUserCount"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForSystemServiceWithProfileEditor" 1 "GetUserExistence"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForSystemServiceWithProfileEditor" 2 "ListAllUsers"
  :buffers ((buf0 #xA))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForSystemServiceWithProfileEditor" 3 "ListOpenUsers"
  :buffers ((buf0 #xA))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForSystemServiceWithProfileEditor" 4 "GetLastOpenedUser"
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForSystemServiceWithProfileEditor" 5 "GetProfile"
  :args ((in-raw (bytes #x10 8)))
  :out-objects ((out-obj0 "nn::account::profile::IProfile"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForSystemServiceWithProfileEditor" 6 "GetProfileDigest"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForSystemServiceWithProfileEditor" 50 "IsUserRegistrationRequestPermitted"
  :args ((pid pid))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForSystemServiceWithProfileEditor" 51 "TrySelectUserWithoutInteractionDeprecated"
  :args ((in-raw (bytes #x1 1)))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "TrySelectUserWithoutInteractionDeprecated 0.0.0+; TrySelectUserWithoutInteraction 1.0.0-18.1.0" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForSystemServiceWithProfileEditor" 52 "TrySelectUserWithoutInteraction"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "19.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForSystemServiceWithProfileEditor" 99 "DebugActivateOpenContextRetention"
  :out-objects ((out-obj0 "nn::account::detail::ISessionObject"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForSystemServiceWithProfileEditor" 100 "GetUserRegistrationNotifier"
  :out-objects ((out-obj0 "nn::account::detail::INotifier"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForSystemServiceWithProfileEditor" 101 "GetUserStateChangeNotifier"
  :out-objects ((out-obj0 "nn::account::detail::INotifier"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForSystemServiceWithProfileEditor" 102 "GetBaasAccountManagerForSystemService"
  :args ((in-raw (bytes #x10 8)))
  :out-objects ((out-obj0 "nn::account::baas::IManagerForSystemService"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForSystemServiceWithProfileEditor" 103 "GetBaasUserAvailabilityChangeNotifier"
  :out-objects ((out-obj0 "nn::account::detail::INotifier"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForSystemServiceWithProfileEditor" 104 "GetProfileUpdateNotifier"
  :out-objects ((out-obj0 "nn::account::detail::INotifier"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForSystemServiceWithProfileEditor" 105 "CheckNetworkServiceAvailabilityAsync"
  :args ((pid pid))
  :buffers ((buf0 #x19 u8 #x301))
  :out-objects ((out-obj0 "nn::account::detail::IAsyncContext"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForSystemServiceWithProfileEditor" 106 "GetProfileSyncNotifier"
  :out-objects ((out-obj0 "nn::account::detail::INotifier"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForSystemServiceWithProfileEditor" 110 "StoreSaveDataThumbnail"
  :args ((in-raw (bytes #x18 8)))
  :buffers ((buf0 #x5))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForSystemServiceWithProfileEditor" 111 "ClearSaveDataThumbnail"
  :args ((in-raw (bytes #x18 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForSystemServiceWithProfileEditor" 112 "LoadSaveDataThumbnail"
  :args ((in-raw (bytes #x18 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForSystemServiceWithProfileEditor" 113 "GetSaveDataThumbnailExistence"
  :args ((in-raw (bytes #x18 8)))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForSystemServiceWithProfileEditor" 120 "ListOpenUsersInApplication"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #xA))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForSystemServiceWithProfileEditor" 130 "ActivateOpenContextRetention"
  :args ((in-raw (bytes #x8 8)))
  :out-objects ((out-obj0 "nn::account::detail::ISessionObject"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForSystemServiceWithProfileEditor" 140 "ListQualifiedUsers"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #xA))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForSystemServiceWithProfileEditor" 151 "EnsureSignedDeviceIdentifierCacheForNintendoAccountAsync"
  :out-objects ((out-obj0 "nn::account::detail::IAsyncContext"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForSystemServiceWithProfileEditor" 152 "LoadSignedDeviceIdentifierCacheForNintendoAccount"
  :buffers ((buf0 #x1A))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForSystemServiceWithProfileEditor" 170 "GetNasOp2MembershipStateChangeNotifier"
  :out-objects ((out-obj0 "nn::account::detail::INotifier"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForSystemServiceWithProfileEditor" 191 "UpdateNotificationReceiverInfo"
  :unserved t :nosig t :firmware "13.0.0-19.0.1")

(defipc-command "nn::account::IAccountServiceForSystemServiceWithProfileEditor" 205 "GetProfileEditor"
  :args ((in-raw (bytes #x10 8)))
  :out-objects ((out-obj0 "nn::account::profile::IProfileEditor"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForSystemServiceWithProfileEditor" 401 "GetPinCodeLength"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "18.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForSystemServiceWithProfileEditor" 402 "GetPinCode"
  :unserved t :nosig t :firmware "18.0.0-19.0.1")

(defipc-command "nn::account::IAccountServiceForSystemServiceWithProfileEditor" 403 "GetPinCodeParity"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #xA))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForSystemServiceWithProfileEditor" 404 "VerifyPinCode"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x5))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForSystemServiceWithProfileEditor" 405 "IsPinCodeVerificationForbidden"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForSystemServiceWithProfileEditor" 997 "DebugInvalidateTokenCacheForUser"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForSystemServiceWithProfileEditor" 998 "DebugSetUserStateClose"
  :args ((in-raw (bytes #x18 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IAccountServiceForSystemServiceWithProfileEditor" 999 "DebugSetUserStateOpen"
  :args ((in-raw (bytes #x18 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IBaasAccessTokenAccessor" 0 "EnsureCacheAsync"
  :args ((in-raw (bytes #x10 8)))
  :out-objects ((out-obj0 "nn::account::detail::IAsyncContext"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IBaasAccessTokenAccessor" 1 "LoadCache"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IBaasAccessTokenAccessor" 2 "GetDeviceAccountId"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::IBaasAccessTokenAccessor" 50 "RegisterNotificationTokenAsync"
  :unserved t :nosig t :firmware "1.0.0-6.2.0")

(defipc-command "nn::account::IBaasAccessTokenAccessor" 51 "UnregisterNotificationTokenAsync"
  :unserved t :nosig t :firmware "1.0.0-6.2.0")

(defipc-command "nn::account::baas::IAdministrator" 0 "CheckAvailability"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IAdministrator" 1 "GetAccountId"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IAdministrator" 2 "EnsureIdTokenCacheAsync"
  :out-objects ((out-obj0 "nn::account::detail::IAsyncContext"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IAdministrator" 3 "LoadIdTokenCacheDeprecated"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "LoadIdTokenCache 1.0.0-18.1.0; LoadIdTokenCacheDeprecated 19.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IAdministrator" 4 "LoadIdTokenCache"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "19.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IAdministrator" 100 "SetSystemProgramIdentification"
  :args ((pid pid))
  :buffers ((buf0 #x19 u8 #x301))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IAdministrator" 101 "RefreshNotificationTokenAsync"
  :out-objects ((out-obj0 "nn::account::detail::IAsyncContext"))
  :unserved t :firmware "7.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IAdministrator" 110 "GetServiceEntryRequirementCache"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IAdministrator" 111 "InvalidateServiceEntryRequirementCache"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IAdministrator" 112 "InvalidateTokenCache"
  :unserved t :nosig t :firmware "4.0.0-6.2.0")

(defipc-command "nn::account::baas::IAdministrator" 113 "GetServiceEntryRequirementCacheForOnlinePlay"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "6.1.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IAdministrator" 120 "GetNintendoAccountId"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IAdministrator" 121 "CalculateNintendoAccountAuthenticationFingerprint"
  :outs ((out-raw (bytes #x20 8)))
  :unserved t :firmware "9.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IAdministrator" 130 "GetNintendoAccountUserResourceCache"
  :buffers ((buf0 #x1A) (buf1 #x6))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IAdministrator" 131 "RefreshNintendoAccountUserResourceCacheAsync"
  :out-objects ((out-obj0 "nn::account::detail::IAsyncContext"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IAdministrator" 132 "RefreshNintendoAccountUserResourceCacheAsyncIfSecondsElapsed"
  :args ((in-raw (bytes #x4 4)))
  :outs ((out-raw (bytes #x1 1)))
  :out-objects ((out-obj0 "nn::account::detail::IAsyncContext"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IAdministrator" 133 "GetNintendoAccountVerificationUrlCache"
  :buffers ((buf0 #xA))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "9.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IAdministrator" 134 "RefreshNintendoAccountVerificationUrlCacheAsync"
  :out-objects ((out-obj0 "nn::account::detail::IAsyncContext"))
  :unserved t :firmware "9.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IAdministrator" 135 "RefreshNintendoAccountVerificationUrlCacheAsyncIfSecondsElapsed"
  :args ((in-raw (bytes #x4 4)))
  :outs ((out-raw (bytes #x1 1)))
  :out-objects ((out-obj0 "nn::account::detail::IAsyncContext"))
  :unserved t :firmware "9.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IAdministrator" 136 "GetNintendoAccountUserResourceCache_136"
  :buffers ((buf0 #x1A) (buf1 #x6))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "19.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IAdministrator" 140 "GetNetworkServiceLicenseCache"
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IAdministrator" 142 "RefreshNetworkServiceLicenseCacheAsyncIfSecondsElapsed"
  :args ((in-raw (bytes #x4 4)))
  :outs ((out-raw (bytes #x1 1)))
  :out-objects ((out-obj0 "nn::account::detail::IAsyncContext"))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IAdministrator" 150 "CreateAuthorizationRequest"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x19 u8 #x301) (buf1 #x19 u8 #x301))
  :handles ((handle0 copy))
  :out-objects ((out-obj0 "nn::account::nas::IAuthorizationRequest"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IAdministrator" 160 "RequiresUpdateNetworkServiceAccountIdTokenCache"
  :unserved t :firmware "15.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IAdministrator" 161 "RequireReauthenticationOfNetworkServiceAccount"
  :unserved t :firmware "16.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IAdministrator" 180 "GetRequestForNintendoAccountReauthentication"
  :unserved t :nosig t :firmware "18.0.0-19.0.1")

(defipc-command "nn::account::baas::IAdministrator" 181 "CreateProcedureToReauthenticateNintendoAccount"
  :out-objects ((out-obj0 "xspe::stub::IObject"))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IAdministrator" 182 "ResumeProcedureToReauthenticateNintendoAccount"
  :args ((in-raw (bytes #x10 8)))
  :out-objects ((out-obj0 "xspe::stub::IObject"))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IAdministrator" 200 "IsRegistered"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IAdministrator" 201 "RegisterAsync"
  :out-objects ((out-obj0 "nn::account::detail::IAsyncContext"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IAdministrator" 202 "UnregisterAsync"
  :out-objects ((out-obj0 "nn::account::detail::IAsyncContext"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IAdministrator" 203 "DeleteRegistrationInfoLocally"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IAdministrator" 204 "UnregisterDeviceAsync"
  :unserved t :nosig t :firmware "19.0.0-19.0.1")

(defipc-command "nn::account::baas::IAdministrator" 220 "SynchronizeProfileAsync"
  :out-objects ((out-obj0 "nn::account::detail::IAsyncContext"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IAdministrator" 221 "UploadProfileAsync"
  :out-objects ((out-obj0 "nn::account::detail::IAsyncContext"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IAdministrator" 222 "SynchronizeProfileAsyncIfSecondsElapsed"
  :args ((in-raw (bytes #x4 4)))
  :outs ((out-raw (bytes #x1 1)))
  :out-objects ((out-obj0 "nn::account::detail::IAsyncContext"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IAdministrator" 223 "DownloadProfileAsync"
  :out-objects ((out-obj0 "nn::account::detail::IAsyncContext"))
  :unserved t :firmware "19.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IAdministrator" 251 "CreateProcedureToLinkWithNintendoAccount"
  :out-objects ((out-obj0 "nn::account::nas::IOAuthProcedureForNintendoAccountLinkage"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IAdministrator" 252 "ResumeProcedureToLinkWithNintendoAccount"
  :args ((in-raw (bytes #x10 8)))
  :out-objects ((out-obj0 "nn::account::nas::IOAuthProcedureForNintendoAccountLinkage"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IAdministrator" 255 "CreateProcedureToUpdateLinkageStateOfNintendoAccount"
  :out-objects ((out-obj0 "nn::account::http::IOAuthProcedure"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IAdministrator" 256 "ResumeProcedureToUpdateLinkageStateOfNintendoAccount"
  :args ((in-raw (bytes #x10 8)))
  :out-objects ((out-obj0 "nn::account::http::IOAuthProcedure"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IAdministrator" 260 "CreateProcedureToLinkNnidWithNintendoAccount"
  :out-objects ((out-obj0 "nn::account::http::IOAuthProcedure"))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IAdministrator" 261 "ResumeProcedureToLinkNnidWithNintendoAccount"
  :args ((in-raw (bytes #x10 8)))
  :out-objects ((out-obj0 "nn::account::http::IOAuthProcedure"))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IAdministrator" 280 "ProxyProcedureToAcquireApplicationAuthorizationForNintendoAccount"
  :args ((in-raw (bytes #x10 8)))
  :out-objects ((out-obj0 "nn::account::http::IOAuthProcedure"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IAdministrator" 290 "GetRequestForNintendoAccountUserResourceView"
  :buffers ((buf0 #x1A))
  :unserved t :firmware "8.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IAdministrator" 291 "GetRequestForAnalyticsOptIn"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x1A))
  :unserved t :firmware "21.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IAdministrator" 300 "TryRecoverNintendoAccountUserStateAsync"
  :out-objects ((out-obj0 "nn::account::detail::IAsyncContext"))
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IAdministrator" 400 "IsServiceEntryRequirementCacheRefreshRequiredForOnlinePlay"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "6.1.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IAdministrator" 401 "RefreshServiceEntryRequirementCacheForOnlinePlayAsync"
  :args ((in-raw (bytes #x8 8)))
  :out-objects ((out-obj0 "nn::account::detail::IAsyncContext"))
  :unserved t :firmware "6.1.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IAdministrator" 900 "GetAuthenticationInfoForWin"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "9.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IAdministrator" 901 "ImportAsyncForWin"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x5))
  :out-objects ((out-obj0 "nn::account::detail::IAsyncContext"))
  :unserved t :firmware "9.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IAdministrator" 997 "DebugUnlinkNintendoAccountAsync"
  :out-objects ((out-obj0 "nn::account::detail::IAsyncContext"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IAdministrator" 998 "DebugSetAvailabilityErrorDetail"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IAsyncContextForLoginForOnlinePlay" 0 "GetSystemEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IAsyncContextForLoginForOnlinePlay" 1 "Cancel"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IAsyncContextForLoginForOnlinePlay" 2 "HasDone"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IAsyncContextForLoginForOnlinePlay" 3 "GetResult"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IAsyncContextForLoginForOnlinePlay" 100 "GetNetworkServiceLicenseInfoForOnlinePlay"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IFloatingRegistrationRequest" 0 "GetSessionId"
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IFloatingRegistrationRequest" 12 "GetAccountId"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IFloatingRegistrationRequest" 13 "GetLinkedNintendoAccountId"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IFloatingRegistrationRequest" 14 "GetNickname"
  :buffers ((buf0 #xA))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IFloatingRegistrationRequest" 15 "GetProfileImage"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IFloatingRegistrationRequest" 21 "LoadIdTokenCache"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IFloatingRegistrationRequest" 100 "RegisterUser"
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "RegisterUser 0.0.0+; RegisterAsync 1.0.0-3.0.2" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IFloatingRegistrationRequest" 101 "RegisterUserWithUid"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "RegisterUserWithUid 0.0.0+; RegisterWithUidAsync 1.0.0-3.0.2" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IFloatingRegistrationRequest" 102 "RegisterNetworkServiceAccountAsync"
  :out-objects ((out-obj0 "nn::account::detail::IAsyncContext"))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IFloatingRegistrationRequest" 103 "RegisterNetworkServiceAccountWithUidAsync"
  :args ((in-raw (bytes #x10 8)))
  :out-objects ((out-obj0 "nn::account::detail::IAsyncContext"))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IFloatingRegistrationRequest" 110 "SetSystemProgramIdentification"
  :args ((pid pid))
  :buffers ((buf0 #x19 u8 #x301))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IFloatingRegistrationRequest" 111 "EnsureIdTokenCacheAsync"
  :out-objects ((out-obj0 "nn::account::detail::IAsyncContext"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IGuestLoginRequest" 0 "GetSessionId"
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "GetSessionId 0.0.0+; GetSessionId 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IGuestLoginRequest" 12 "GetAccountId"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "GetAccountId 0.0.0+; GetAccountId 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IGuestLoginRequest" 13 "GetLinkedNintendoAccountId"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "GetLinkedNintendoAccountId 0.0.0+; GetLinkedNintendoAccountId 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IGuestLoginRequest" 14 "GetNickname"
  :buffers ((buf0 #xA))
  :unserved t :firmware "GetNickname 0.0.0+; GetNickname 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IGuestLoginRequest" 15 "GetProfileImage"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "GetProfileImage 0.0.0+; GetProfileImage 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IGuestLoginRequest" 16 "GetProfileLargeImage"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "18.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IGuestLoginRequest" 21 "LoadIdTokenCache"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "LoadIdTokenCache 0.0.0+; LoadIdTokenCache 3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IManagerForApplication" 150 "CreateAuthorizationRequest"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x19 u8 #x301))
  :handles ((handle0 copy))
  :out-objects ((out-obj0 "nn::account::nas::IAuthorizationRequest"))
  :unserved t :firmware "CreateAuthorizationRequest 0.0.0+; CreateAuthorizationRequest 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IManagerForApplication" 170 "LoadNetworkServiceLicenseKindAsync"
  :out-objects ((out-obj0 "nn::account::baas::IAsyncContextForLoginForOnlinePlay"))
  :unserved t :firmware "EnsureIdTokenCacheForOnlinePlayAsync 0.0.0+; LoadNetworkServiceLicenseKindAsync 6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IManagerForSystemService" 100 "SetSystemProgramIdentification"
  :args ((pid pid))
  :buffers ((buf0 #x19 u8 #x301))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IManagerForSystemService" 101 "RefreshNotificationTokenAsync"
  :out-objects ((out-obj0 "nn::account::detail::IAsyncContext"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IManagerForSystemService" 110 "GetServiceEntryRequirementCacheForLogin"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IManagerForSystemService" 111 "InvalidateServiceEntryRequirementCache"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IManagerForSystemService" 113 "GetServiceEntryRequirementCacheForOnlinePlay"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IManagerForSystemService" 120 "GetNintendoAccountId"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IManagerForSystemService" 121 "CalculateNintendoAccountAuthenticationFingerprint"
  :outs ((out-raw (bytes #x20 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IManagerForSystemService" 130 "GetNintendoAccountUserResourceCache"
  :buffers ((buf0 #x1A) (buf1 #x6))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IManagerForSystemService" 131 "RefreshNintendoAccountUserResourceCacheAsync"
  :out-objects ((out-obj0 "nn::account::detail::IAsyncContext"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IManagerForSystemService" 132 "RefreshNintendoAccountUserResourceCacheAsyncIfSecondsElapsed"
  :args ((in-raw (bytes #x4 4)))
  :outs ((out-raw (bytes #x1 1)))
  :out-objects ((out-obj0 "nn::account::detail::IAsyncContext"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IManagerForSystemService" 133 "GetNintendoAccountVerificationUrlCache"
  :buffers ((buf0 #xA))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IManagerForSystemService" 134 "RefreshNintendoAccountVerificationUrlCacheAsync"
  :out-objects ((out-obj0 "nn::account::detail::IAsyncContext"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IManagerForSystemService" 135 "RefreshNintendoAccountVerificationUrlCacheAsyncIfSecondsElapsed"
  :args ((in-raw (bytes #x4 4)))
  :outs ((out-raw (bytes #x1 1)))
  :out-objects ((out-obj0 "nn::account::detail::IAsyncContext"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IManagerForSystemService" 136 "GetNintendoAccountUserResourceCache_136"
  :buffers ((buf0 #x1A) (buf1 #x6))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "19.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IManagerForSystemService" 140 "GetNetworkServiceLicenseCache"
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IManagerForSystemService" 142 "RefreshNetworkServiceLicenseCacheAsyncIfSecondsElapsed"
  :args ((in-raw (bytes #x4 4)))
  :outs ((out-raw (bytes #x1 1)))
  :out-objects ((out-obj0 "nn::account::detail::IAsyncContext"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IManagerForSystemService" 150 "CreateAuthorizationRequest"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x19 u8 #x301) (buf1 #x19 u8 #x301))
  :handles ((handle0 copy))
  :out-objects ((out-obj0 "nn::account::nas::IAuthorizationRequest"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IManagerForSystemService" 160 "RequiresUpdateNetworkServiceAccountIdTokenCache"
  :unserved t :firmware "15.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IManagerForSystemService" 161 "RequireReauthenticationOfNetworkServiceAccount"
  :unserved t :firmware "16.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IManagerForSystemService" 180 "GetRequestForNintendoAccountReauthentication"
  :unserved t :nosig t :firmware "18.0.0-19.0.1")

(defipc-command "nn::account::baas::IManagerForSystemService" 181 "CreateProcedureToReauthenticateNintendoAccount"
  :out-objects ((out-obj0 "xspe::stub::IObject"))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::baas::IManagerForSystemService" 182 "ResumeProcedureToReauthenticateNintendoAccount"
  :args ((in-raw (bytes #x10 8)))
  :out-objects ((out-obj0 "xspe::stub::IObject"))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::detail::IAsyncNetworkServiceLicenseKindContext" 0 "GetSystemEvent"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::account::detail::IAsyncNetworkServiceLicenseKindContext" 1 "Cancel"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::account::detail::IAsyncNetworkServiceLicenseKindContext" 2 "HasDone"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::account::detail::IAsyncNetworkServiceLicenseKindContext" 3 "GetResult"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::account::detail::IAsyncNetworkServiceLicenseKindContext" 100 "GetNetworkServiceLicenseKind"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::account::detail::INotifier" 0 "GetSystemEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "GetSystemEvent 0.0.0+; GetSystemEvent 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::detail::ISessionObject" 999 "Dummy"
  :unserved t :firmware "Dummy 0.0.0+; Dummy 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::detail::IUserStateManager" 100 "EnableQualificationLimitation"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x9))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::detail::IUserStateManager" 101 "DisableQualificationLimitation"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::detail::IUserStateManager" 110 "SelectQualifiedUsers"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #xA) (buf1 #x9))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::detail::IUserStateManager" 900 "SetUserUnqualifiedForDebug"
  :args ((in-raw (bytes #x18 8)))
  :unserved t :firmware "14.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::detail::IUserStateManager" 901 "UnsetUserUnqualifiedForDebug"
  :args ((in-raw (bytes #x18 8)))
  :unserved t :firmware "14.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::detail::IUserStateManager" 902 "ListUsersUnqualifiedForDebug"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #xA))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "14.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::http::IOAuthProcedure" 0 "PrepareAsync"
  :out-objects ((out-obj0 "nn::account::detail::IAsyncContext"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::http::IOAuthProcedure" 1 "GetRequest"
  :buffers ((buf0 #x1A) (buf1 #x1A))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::http::IOAuthProcedure" 2 "ApplyResponse"
  :buffers ((buf0 #x9))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::http::IOAuthProcedure" 3 "ApplyResponseAsync"
  :buffers ((buf0 #x9))
  :out-objects ((out-obj0 "nn::account::detail::IAsyncContext"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::http::IOAuthProcedure" 10 "Suspend"
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::nas::IAuthorizationRequest" 0 "GetSessionId"
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::nas::IAuthorizationRequest" 10 "InvokeWithoutInteractionAsync"
  :out-objects ((out-obj0 "nn::account::detail::IAsyncContext"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::nas::IAuthorizationRequest" 19 "IsAuthorized"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::nas::IAuthorizationRequest" 20 "GetAuthorizationCode"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::nas::IAuthorizationRequest" 21 "GetIdToken"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::nas::IAuthorizationRequest" 22 "GetState"
  :buffers ((buf0 #x1A))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::nas::IOAuthProcedureForExternalNsa" 0 "PrepareAsync"
  :out-objects ((out-obj0 "nn::account::detail::IAsyncContext"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::nas::IOAuthProcedureForExternalNsa" 1 "GetRequest"
  :buffers ((buf0 #x1A) (buf1 #x1A))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::nas::IOAuthProcedureForExternalNsa" 2 "ApplyResponse"
  :buffers ((buf0 #x9))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::nas::IOAuthProcedureForExternalNsa" 3 "ApplyResponseAsync"
  :buffers ((buf0 #x9))
  :out-objects ((out-obj0 "nn::account::detail::IAsyncContext"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::nas::IOAuthProcedureForExternalNsa" 10 "Suspend"
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::nas::IOAuthProcedureForExternalNsa" 100 "GetAccountId"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::nas::IOAuthProcedureForExternalNsa" 101 "GetLinkedNintendoAccountId"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::nas::IOAuthProcedureForExternalNsa" 102 "GetNickname"
  :buffers ((buf0 #xA))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::nas::IOAuthProcedureForExternalNsa" 103 "GetProfileImage"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::nas::IOAuthProcedureForExternalNsa" 104 "GetProfileLargeImage"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "18.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::nas::IOAuthProcedureForExternalNsa" 1000 "GetRequestForMoving"
  :buffers ((buf0 #x1A) (buf1 #x1A))
  :unserved t :firmware "19.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::nas::IOAuthProcedureForNintendoAccountLinkage" 0 "PrepareAsync"
  :out-objects ((out-obj0 "nn::account::detail::IAsyncContext"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::nas::IOAuthProcedureForNintendoAccountLinkage" 1 "GetRequest"
  :buffers ((buf0 #x1A) (buf1 #x1A))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::nas::IOAuthProcedureForNintendoAccountLinkage" 2 "ApplyResponse"
  :buffers ((buf0 #x9))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::nas::IOAuthProcedureForNintendoAccountLinkage" 3 "ApplyResponseAsync"
  :buffers ((buf0 #x9))
  :out-objects ((out-obj0 "nn::account::detail::IAsyncContext"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::nas::IOAuthProcedureForNintendoAccountLinkage" 10 "Suspend"
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::nas::IOAuthProcedureForNintendoAccountLinkage" 100 "GetRequestWithTheme"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x1A) (buf1 #x1A))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::nas::IOAuthProcedureForNintendoAccountLinkage" 101 "IsNetworkServiceAccountReplaced"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::nas::IOAuthProcedureForNintendoAccountLinkage" 200 "ApplyAsyncWithAuthorizedToken"
  :buffers ((buf0 #x9) (buf1 #x9) (buf2 #x9))
  :out-objects ((out-obj0 "nn::account::detail::IAsyncContext"))
  :unserved t :firmware "16.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::nas::IOAuthProcedureForUserRegistration" 0 "PrepareAsync"
  :out-objects ((out-obj0 "nn::account::detail::IAsyncContext"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::nas::IOAuthProcedureForUserRegistration" 1 "GetRequest"
  :buffers ((buf0 #x1A) (buf1 #x1A))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::nas::IOAuthProcedureForUserRegistration" 2 "ApplyResponse"
  :buffers ((buf0 #x9))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::nas::IOAuthProcedureForUserRegistration" 3 "ApplyResponseAsync"
  :buffers ((buf0 #x9))
  :out-objects ((out-obj0 "nn::account::detail::IAsyncContext"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::nas::IOAuthProcedureForUserRegistration" 10 "Suspend"
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::nas::IOAuthProcedureForUserRegistration" 100 "GetAccountId"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::nas::IOAuthProcedureForUserRegistration" 101 "GetLinkedNintendoAccountId"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::nas::IOAuthProcedureForUserRegistration" 102 "GetNickname"
  :buffers ((buf0 #xA))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::nas::IOAuthProcedureForUserRegistration" 103 "GetProfileImage"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::nas::IOAuthProcedureForUserRegistration" 104 "GetProfileLargeImage"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "18.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::nas::IOAuthProcedureForUserRegistration" 110 "RegisterUserAsync"
  :out-objects ((out-obj0 "nn::account::detail::IAsyncContext"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::nas::IOAuthProcedureForUserRegistration" 111 "GetUid"
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::nas::IOAuthProcedureForUserRegistration" 200 "ApplyResponseForUserCreationAsync"
  :buffers ((buf0 #x9))
  :out-objects ((out-obj0 "nn::account::detail::IAsyncContext"))
  :unserved t :firmware "17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::nas::IOAuthProcedureForUserRegistration" 205 "SuspendAfterApplyResponse"
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::nas::IOAuthProcedureForUserRegistration" 210 "IsProfileAvailable"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::nas::IOAuthProcedureForUserRegistration" 220 "RegisterUserAsyncWithoutProfile"
  :out-objects ((out-obj0 "nn::account::detail::IAsyncContext"))
  :unserved t :firmware "17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::nas::IOAuthProcedureForUserRegistration" 221 "RegisterUserWithProfileAsync"
  :args ((in-raw (bytes #x21 1)))
  :buffers ((buf0 #x5))
  :out-objects ((out-obj0 "nn::account::detail::IAsyncContext"))
  :unserved t :firmware "17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::nas::IOAuthProcedureForUserRegistration" 230 "RegisterUserWithLargeImageProfileAsync"
  :args ((in-raw (bytes #x21 1)))
  :buffers ((buf0 #x5))
  :out-objects ((out-obj0 "nn::account::detail::IAsyncContext"))
  :unserved t :firmware "18.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::profile::IProfile" 40 "GetStableUserId"
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "19.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::profile::IProfileEditor" 40 "GetStableUserId"
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "19.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::account::profile::IProfileEditor" 110 "StoreWithLargeImage"
  :args ((in-raw (bytes #x38 8)))
  :buffers ((buf0 #x19 u8 #x301) (buf1 #x5))
  :unserved t :firmware "18.0.0+" :layout "ns1/23.0.1")
