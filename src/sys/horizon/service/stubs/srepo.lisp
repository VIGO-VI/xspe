;;;; srepo.lisp - the IPC declarations of srepo's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::srepo::detail::ipc::IAsyncContext" :fallback "stub_ok")
(defipc-interface "nn::srepo::detail::ipc::ISrepoService" :fallback "stub_ok")
(defipc-interface "nn::srepo::detail::ipc::ISyslogLogger" :fallback "stub_ok")

(defipc-command "nn::srepo::detail::ipc::IAsyncContext" 0 "GetSystemEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::srepo::detail::ipc::IAsyncContext" 1 "Cancel"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::srepo::detail::ipc::IAsyncContext" 2 "GetResult"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::srepo::detail::ipc::ISrepoService" 10100 "SaveReport"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x9) (buf1 #x5))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::srepo::detail::ipc::ISrepoService" 10101 "SaveReportWithUser"
  :args ((in-raw (bytes #x20 8)))
  :buffers ((buf0 #x9) (buf1 #x5))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::srepo::detail::ipc::ISrepoService" 10200 "SaveReportForAntiPiracy"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x9) (buf1 #x5))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::srepo::detail::ipc::ISrepoService" 10201 "SaveReportWithUserForAntiPiracy"
  :args ((in-raw (bytes #x18 8)))
  :buffers ((buf0 #x9) (buf1 #x5))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::srepo::detail::ipc::ISrepoService" 10300 "SendReportWithUser"
  :args ((in-raw (bytes #x28 8)))
  :buffers ((buf0 #x9))
  :handles ((handle0 copy))
  :out-objects ((out-obj0 "nn::srepo::detail::ipc::IAsyncContext"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::srepo::detail::ipc::ISrepoService" 11000 "NotifyUserList"
  :buffers ((buf0 #x9))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::srepo::detail::ipc::ISrepoService" 11001 "NotifyUserDeleted"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::srepo::detail::ipc::ISrepoService" 11002 "NotifyUserRegistered"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::srepo::detail::ipc::ISrepoService" 11003 "NotifyUserClosed"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::srepo::detail::ipc::ISrepoService" 11004 "NotifyUserOpened"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::srepo::detail::ipc::ISrepoService" 11005 "NotifyUserClosedWithApplicationId"
  :args ((in-raw (bytes #x18 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::srepo::detail::ipc::ISrepoService" 11006 "NotifyUserOpenedWithApplicationId"
  :args ((in-raw (bytes #x18 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::srepo::detail::ipc::ISrepoService" 11100 "NotifyCompletedNetworkRequestChanged"
  :args ((in-raw (bytes #x2 2)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::srepo::detail::ipc::ISrepoService" 11200 "NotifyFriendPresenceChanged"
  :args ((in-raw (bytes #x18 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::srepo::detail::ipc::ISrepoService" 11300 "NotifyNotificationConnectivityChanged"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::srepo::detail::ipc::ISrepoService" 11400 "NotifyDeviceOperationModeChanged"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::srepo::detail::ipc::ISrepoService" 11500 "NotifySystemPowerStateChanged"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::srepo::detail::ipc::ISrepoService" 11600 "NotifyAppletLaunched"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::srepo::detail::ipc::ISrepoService" 11601 "NotifyAppletExited"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::srepo::detail::ipc::ISrepoService" 11602 "NotifyForegroundAppletChanged"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::srepo::detail::ipc::ISrepoService" 11700 "NotifyControllerCountChanged"
  :args ((in-raw (bytes #x3 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::srepo::detail::ipc::ISrepoService" 11800 "NotifyAudioInStarted"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x5))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::srepo::detail::ipc::ISrepoService" 11801 "NotifyAudioInStopped"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x5))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::srepo::detail::ipc::ISrepoService" 11810 "NotifyLaunchApplicationStorage"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::srepo::detail::ipc::ISrepoService" 11811 "NotifyApplicationRightsInfo"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::srepo::detail::ipc::ISrepoService" 12000 "RegisterWatchdog"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x9))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::srepo::detail::ipc::ISrepoService" 12001 "UnregisterWatchdog"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::srepo::detail::ipc::ISrepoService" 13000 "GetSyslogLogger"
  :outs ((out-raw (bytes #xC 4)))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::srepo::detail::ipc::ISyslogLogger"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::srepo::detail::ipc::ISrepoService" 13001 "SaveSyslogReport"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::srepo::detail::ipc::ISrepoService" 20100 "PopReport"
  :buffers ((buf0 #xA) (buf1 #x6))
  :outs ((out-raw (bytes #x38 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::srepo::detail::ipc::ISrepoService" 20200 "GetPushEventReadableHandle"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::srepo::detail::ipc::ISrepoService" 20300 "Shutdown"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::srepo::detail::ipc::ISrepoService" 20400 "PopLostByBufferShortageInfo"
  :args ((in-raw (bytes #x4 4)))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::srepo::detail::ipc::ISrepoService" 20401 "GetBufferUsageInfo"
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::srepo::detail::ipc::ISrepoService" 20402 "SetDurationReportChatteringDetectionThreshold"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::srepo::detail::ipc::ISrepoService" 20500 "GetWatchdogStatistics"
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::srepo::detail::ipc::ISrepoService" 20600 "NotifyForegroundTransmissionResult"
  :args ((in-raw (bytes #x14 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::srepo::detail::ipc::ISyslogLogger" 0 "ReallocateBuffer"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")
