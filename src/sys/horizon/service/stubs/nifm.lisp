;;;; nifm.lisp - the IPC declarations of nifm's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::nifm::detail::INetworkProfile" :fallback "stub_ok")

(defipc-command "nn::nifm::detail::IGeneralService" 6 "EnumerateNetworkInterfaces"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #xA))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nifm::detail::IGeneralService" 7 "EnumerateNetworkProfiles"
  :args ((in-raw (bytes #x1 1)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nifm::detail::IGeneralService" 8 "GetNetworkProfile"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x1A))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nifm::detail::IGeneralService" 9 "SetNetworkProfile"
  :buffers ((buf0 #x19 u8 #x301))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nifm::detail::IGeneralService" 10 "RemoveNetworkProfile"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nifm::detail::IGeneralService" 11 "GetScanDataOld"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "GetScanDataOld 0.0.0+; GetScanData 1.0.0-3.0.2" :layout "ns1/23.0.1")

(defipc-command "nn::nifm::detail::IGeneralService" 13 "GetCurrentAccessPointOld"
  :buffers ((buf0 #x1A))
  :unserved t :firmware "GetCurrentAccessPointOld 0.0.0+; GetCurrentAccessPoint 1.0.0-3.0.2" :layout "ns1/23.0.1")

(defipc-command "nn::nifm::detail::IGeneralService" 14 "CreateTemporaryNetworkProfile"
  :buffers ((buf0 #x19 u8 #x301))
  :outs ((out-raw (bytes #x10 8)))
  :out-objects ((out-obj0 "nn::nifm::detail::INetworkProfile"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nifm::detail::IGeneralService" 23 "PutToSleep"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nifm::detail::IGeneralService" 24 "WakeUp"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nifm::detail::IGeneralService" 25 "GetSsidListVersion"
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nifm::detail::IGeneralService" 26 "SetExclusiveClient"
  :buffers ((buf0 #x19 u8 #x301))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nifm::detail::IGeneralService" 27 "GetDefaultIpSetting"
  :buffers ((buf0 #x1A))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nifm::detail::IGeneralService" 28 "SetDefaultIpSetting"
  :buffers ((buf0 #x19 u8 #x301))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nifm::detail::IGeneralService" 29 "SetWirelessCommunicationEnabledForTest"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nifm::detail::IGeneralService" 30 "SetEthernetCommunicationEnabledForTest"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nifm::detail::IGeneralService" 31 "GetTelemetorySystemEventReadableHandle"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nifm::detail::IGeneralService" 32 "GetTelemetryInfo"
  :buffers ((buf0 #x16))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nifm::detail::IGeneralService" 35 "GetScanData"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nifm::detail::IGeneralService" 36 "GetCurrentAccessPoint"
  :buffers ((buf0 #x1A))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nifm::detail::IGeneralService" 37 "Shutdown"
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nifm::detail::IGeneralService" 38 "GetAllowedChannels"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nifm::detail::IGeneralService" 39 "NotifyApplicationSuspended"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "8.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nifm::detail::IGeneralService" 40 "SetAcceptableNetworkTypeFlag"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "8.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nifm::detail::IGeneralService" 41 "GetAcceptableNetworkTypeFlag"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "8.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nifm::detail::IGeneralService" 42 "NotifyConnectionStateChanged"
  :unserved t :firmware "8.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nifm::detail::IGeneralService" 43 "SetWowlDelayedWakeTime"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "9.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nifm::detail::IGeneralService" 44 "IsWiredConnectionAvailable"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "18.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nifm::detail::IGeneralService" 45 "IsNetworkEmulationFeatureEnabled"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "18.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nifm::detail::IGeneralService" 46 "SelectActiveNetworkEmulationProfileIdForDebug"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "18.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nifm::detail::IGeneralService" 47 "GetScanData_47"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "19.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nifm::detail::IGeneralService" 48 "ResetActiveNetworkEmulationProfileId"
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nifm::detail::IGeneralService" 49 "GetActiveNetworkEmulationProfileId"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "18.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nifm::detail::IGeneralService" 50 "IsRewriteFeatureEnabled"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "18.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nifm::detail::IGeneralService" 51 "CreateRewriteRule"
  :args ((in-raw (bytes #x1 1)))
  :buffers ((buf0 #x15))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "18.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nifm::detail::IGeneralService" 52 "DestroyRewriteRule"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "18.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nifm::detail::IGeneralService" 53 "IsActiveNetworkEmulationProfileIdSelected"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nifm::detail::IGeneralService" 54 "SelectDefaultNetworkEmulationProfileId"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nifm::detail::IGeneralService" 55 "GetDefaultNetworkEmulationProfileId"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nifm::detail::IGeneralService" 56 "GetNetworkEmulationProfile"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x32))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nifm::detail::IGeneralService" 57 "SetWowlTcpKeepAliveTimeout"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nifm::detail::INetworkProfile" 0 "Update"
  :buffers ((buf0 #x19 u8 #x301))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nifm::detail::INetworkProfile" 1 "PersistOld"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "PersistOld 0.0.0+; Persist 1.0.0-2.3.0" :layout "ns1/23.0.1")

(defipc-command "nn::nifm::detail::INetworkProfile" 2 "Persist"
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nifm::detail::IRequest" 8 "SetPriority"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nifm::detail::IRequest" 9 "SetNetworkProfileId"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nifm::detail::IRequest" 10 "SetRejectable"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nifm::detail::IRequest" 12 "SetPersistent"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nifm::detail::IRequest" 13 "SetInstant"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nifm::detail::IRequest" 14 "SetSustainable"
  :args ((in-raw (bytes #x2 2)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nifm::detail::IRequest" 15 "SetRawPriority"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nifm::detail::IRequest" 16 "SetGreedy"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nifm::detail::IRequest" 17 "SetSharable"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nifm::detail::IRequest" 18 "SetRequirementByRevision"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nifm::detail::IRequest" 19 "GetRequirement"
  :outs ((out-raw (bytes #x24 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nifm::detail::IRequest" 20 "GetRevision"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nifm::detail::IRequest" 22 "GetAdditionalInfo"
  :buffers ((buf0 #x16))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nifm::detail::IRequest" 23 "SetKeptInSleep"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nifm::detail::IRequest" 24 "RegisterSocketDescriptor"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nifm::detail::IRequest" 25 "UnregisterSocketDescriptor"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nifm::detail::IRequest" 26 "GetNetworkAccessStatus"
  :buffers ((buf0 #x1A))
  :unserved t :firmware "21.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nifm::detail::IScanRequest" 4 "SetChannels"
  :buffers ((buf0 #x9))
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")
