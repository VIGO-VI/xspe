;;;; pctl.lisp - the IPC declarations of pctl's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1003 "ConfirmResumeApplicationPermission"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x9))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1005 "ConfirmSystemSettingsPermission"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1006 "IsRestrictionTemporaryUnlocked"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1007 "RevertRestrictionTemporaryUnlocked"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1008 "EnterRestrictedSystemSettings"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1009 "LeaveRestrictedSystemSettings"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1010 "IsRestrictedSystemSettingsEntered"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1011 "RevertRestrictedSystemSettingsEntered"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1012 "GetRestrictedFeatures"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1013 "ConfirmStereoVisionPermission"
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1014 "ConfirmPlayableApplicationVideoOld"
  :buffers ((buf0 #x9))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1015 "ConfirmPlayableApplicationVideo"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x9))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1016 "ConfirmShowNewsPermission"
  :buffers ((buf0 #x9))
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1017 "EndFreeCommunication"
  :unserved t :firmware "10.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1019 "ConfirmLaunchApplicationPermission_1019"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x9))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1020 "ConfirmLaunchSharedApplicationPermission"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x9))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1021 "TryBeginFreeCommunicationForStreamPlay"
  :unserved t :firmware "21.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1022 "EndFreeCommunicationForStreamPlay"
  :unserved t :firmware "21.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1033 "SetSafetyLevel"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1034 "GetSafetyLevelSettings"
  :args ((in-raw (bytes #x4 4)))
  :outs ((out-raw (bytes #x3 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1035 "GetCurrentSettings"
  :outs ((out-raw (bytes #x3 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1036 "SetCustomSafetyLevelSettings"
  :args ((in-raw (bytes #x3 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1037 "GetDefaultRatingOrganization"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1038 "SetDefaultRatingOrganization"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1042 "AddToFreeCommunicationApplicationList"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1043 "DeleteSettings"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1044 "GetFreeCommunicationApplicationList"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1045 "UpdateFreeCommunicationApplicationList"
  :buffers ((buf0 #x5))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1046 "DisableFeaturesForReset"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1047 "NotifyApplicationDownloadStartedOld"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "NotifyApplicationDownloadStarted 3.0.0-19.0.1; NotifyApplicationDownloadStartedOld 20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1048 "NotifyNetworkProfileCreated"
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1049 "ResetFreeCommunicationApplicationList"
  :unserved t :firmware "11.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1050 "AddToFreeCommunicationApplicationList_1050"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1051 "NotifyApplicationDownloadStarted"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1061 "ConfirmStereoVisionRestrictionConfigurable"
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1062 "GetStereoVisionRestriction"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1063 "SetStereoVisionRestriction"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1064 "ResetConfirmedStereoVisionPermission"
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1201 "UnlockRestrictionTemporarily"
  :buffers ((buf0 #x9))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1202 "UnlockSystemSettingsRestriction"
  :buffers ((buf0 #x9))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1203 "SetPinCode"
  :buffers ((buf0 #x9))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1204 "GenerateInquiryCode"
  :outs ((out-raw (bytes #x20 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1205 "CheckMasterKey"
  :args ((in-raw (bytes #x20 8)))
  :buffers ((buf0 #x9))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1206 "GetPinCodeLength"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1207 "GetPinCodeChangedEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1208 "GetPinCode"
  :buffers ((buf0 #xA))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1406 "GetSettingsLastUpdated"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1411 "GetPairingAccountInfo"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1421 "GetAccountNickname"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #xA))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1424 "GetAccountState"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1425 "RequestPostEvents"
  :unserved t :nosig t :firmware "6.0.0-19.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1426 "GetPostEventInterval"
  :unserved t :nosig t :firmware "11.0.0-19.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1427 "SetPostEventInterval"
  :unserved t :nosig t :firmware "11.0.0-19.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1451 "StartPlayTimer"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1452 "StopPlayTimer"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1454 "GetPlayTimerRemainingTime"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1455 "IsRestrictedByPlayTimer"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1456 "GetPlayTimerSettingsOld"
  :unserved t :nosig t :firmware "GetPlayTimerSettings 1.0.0-17.0.1; GetPlayTimerSettingsOld 18.0.0-20.5.0")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1458 "IsPlayTimerAlarmDisabled"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1471 "NotifyWrongPinCodeInputManyTimes"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1472 "CancelNetworkRequest"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1474 "ClearUnlinkedEvent"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1475 "GetExtendedPlayTimerEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "18.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1501 "SetTimerEventEnabled"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1601 "DisableAllFeatures"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1602 "PostEnableAllFeatures"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1603 "IsAllFeaturesDisabled"
  :outs ((out-raw (bytes #x2 2)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1901 "DeleteFromFreeCommunicationApplicationListForDebug"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1902 "ClearFreeCommunicationApplicationListForDebug"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1903 "GetExemptApplicationListCountForDebug"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1904 "GetExemptApplicationListForDebug"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1905 "UpdateExemptApplicationListForDebug"
  :buffers ((buf0 #x5))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1906 "AddToExemptApplicationListForDebug"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1907 "DeleteFromExemptApplicationListForDebug"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1908 "ClearExemptApplicationListForDebug"
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1941 "DeletePairing"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1951 "SetPlayTimerSettingsForDebugOld"
  :unserved t :nosig t :firmware "SetPlayTimerSettingsForDebug 1.0.0-17.0.1; SetPlayTimerSettingsForDebugOld 18.0.0-20.5.0")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1952 "GetPlayTimerSpentTimeForTest"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1953 "SetPlayTimerAlarmDisabledForDebug"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1954 "IsBedtimeAlarmEnabled"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "18.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1955 "GetBedtimeAlarmTime"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "18.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1956 "GetBedtimeAlarmTimeHour"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "18.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1957 "GetBedtimeAlarmTimeMinute"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "18.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1958 "GetBedtimeAlarmResetTimeHour"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1959 "GetBedtimeAlarmResetTimeMinute"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 1960 "GetExtraPlayingTimeForDebug"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 2001 "RequestPairingAsync"
  :buffers ((buf0 #x9))
  :outs ((out-raw (bytes #x8 8)))
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 2002 "FinishRequestPairing"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 2003 "AuthorizePairingAsyncOld"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x8 8)))
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "AuthorizePairingAsync 1.0.0-18.1.0; AuthorizePairingAsyncOld 19.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 2004 "FinishAuthorizePairing"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 2005 "RetrievePairingInfoAsync"
  :outs ((out-raw (bytes #x8 8)))
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 2006 "FinishRetrievePairingInfo"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 2007 "UnlinkPairingAsync"
  :args ((in-raw (bytes #x1 1)))
  :outs ((out-raw (bytes #x8 8)))
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 2008 "FinishUnlinkPairing"
  :args ((in-raw (bytes #xC 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 2009 "GetAccountMiiImageAsync"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #xC 4)))
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 2010 "FinishGetAccountMiiImage"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 2011 "GetAccountMiiImageContentTypeAsync"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #xA))
  :outs ((out-raw (bytes #xC 4)))
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 2012 "FinishGetAccountMiiImageContentType"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #xA))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 2013 "SynchronizeParentalControlSettingsAsync"
  :outs ((out-raw (bytes #x8 8)))
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 2014 "FinishSynchronizeParentalControlSettings"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 2015 "FinishSynchronizeParentalControlSettingsWithLastUpdated"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 2016 "RequestUpdateExemptionListAsync"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x8 8)))
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 2017 "AuthorizePairingAsync"
  :args ((in-raw (bytes #x20 8)))
  :outs ((out-raw (bytes #x8 8)))
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "19.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 2019 "RequestUpdateDeviceUsersBackground"
  :unserved t :firmware "19.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 2021 "RequestCopyPairingAsync"
  :outs ((out-raw (bytes #x8 8)))
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 2022 "FinishRequestCopyPairing"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 2023 "IsFromPairingActiveDevice"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 2024 "RollbackCopyPairing"
  :unserved t :firmware "21.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 3001 "GetErrorContextChangedEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 9401 "GetEvents"
  :args ((in-raw (bytes #x2 2)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 9402 "GetEventsWithJson"
  :buffers ((buf0 #x6) (buf1 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 9403 "RequestPostEvents_9403"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 9404 "GetPostEventInterval_9404"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 9405 "SetPostEventInterval_9405"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 145601 "GetPlayTimerSettings"
  :outs ((out-raw (bytes #x44 4)))
  :unserved t :firmware "18.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pctl::detail::ipc::IParentalControlService" 195101 "SetPlayTimerSettingsForDebug"
  :args ((in-raw (bytes #x44 4)))
  :unserved t :firmware "18.0.0+" :layout "ns1/23.0.1")
