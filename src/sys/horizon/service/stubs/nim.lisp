;;;; nim.lisp - the IPC declarations of nim's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::nim::detail::IAsyncData" :fallback "stub_ok")
(defipc-interface "nn::nim::detail::IAsyncProgressResult" :fallback "stub_ok")
(defipc-interface "nn::nim::detail::IAsyncResult" :fallback "stub_ok")
(defipc-interface "nn::nim::detail::IAsyncValue" :fallback "stub_ok")
(defipc-interface "nn::nim::detail::INetworkInstallManager" :fallback "stub_ok")
(defipc-interface "nn::nim::detail::IShopServiceAccessSystemInterface" :services ("nim:ecas") :fallback "stub_ok")
(defipc-interface "nn::nim::detail::IShopServiceAsync" :fallback "stub_ok")
(defipc-interface "nn::nim::detail::IShopServiceManager" :services ("nim:shp") :fallback "stub_ok")

(defipc-command "nn::nim::detail::IAsyncData" 0 "Get"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::IAsyncData" 1 "Cancel"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::IAsyncData" 2 "GetSize"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::IAsyncData" 3 "Read"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::IAsyncData" 4 "GetETag"
  :outs ((out-raw (bytes #x48 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::IAsyncData" 5 "GetErrorContext"
  :buffers ((buf0 #x16))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::IAsyncProgressResult" 0 "Get"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::IAsyncProgressResult" 1 "Cancel"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::IAsyncProgressResult" 2 "GetProgress"
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::IAsyncProgressResult" 3 "GetErrorContext"
  :buffers ((buf0 #x16))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::IAsyncResult" 0 "Get"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::IAsyncResult" 1 "Cancel"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::IAsyncResult" 2 "GetErrorContext"
  :buffers ((buf0 #x16))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::IAsyncValue" 0 "GetSize"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::IAsyncValue" 1 "Get"
  :buffers ((buf0 #x6))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::IAsyncValue" 2 "Cancel"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::IAsyncValue" 3 "GetErrorContext"
  :buffers ((buf0 #x16))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 0 "CreateSystemUpdateTask"
  :args ((in-raw (bytes #x18 8)))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 1 "DestroySystemUpdateTask"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 2 "ListSystemUpdateTask"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 3 "RequestSystemUpdateTaskRun"
  :args ((in-raw (bytes #x10 8)))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncResult"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 4 "GetSystemUpdateTaskInfo"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x40 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 5 "CommitSystemUpdateTask"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 6 "CreateNetworkInstallTaskDeprecated"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x5))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 7 "DestroyNetworkInstallTask"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 8 "ListNetworkInstallTask"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 9 "RequestNetworkInstallTaskRun"
  :args ((in-raw (bytes #x11 1)))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncResult"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 10 "GetNetworkInstallTaskInfo"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x60 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 11 "CommitNetworkInstallTask"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 12 "RequestLatestSystemUpdateMeta"
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncValue"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 14 "ListApplicationNetworkInstallTask"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 15 "ListNetworkInstallTaskContentMeta"
  :args ((in-raw (bytes #x14 4)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 16 "RequestLatestVersion"
  :args ((in-raw (bytes #x8 8)))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncValue"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 17 "SetNetworkInstallTaskAttribute"
  :args ((in-raw (bytes #x18 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 18 "AddNetworkInstallTaskContentMeta"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x5))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 19 "GetDownloadedSystemDataPath"
  :args ((in-raw (bytes #x18 8)))
  :buffers ((buf0 #x16))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 20 "CalculateNetworkInstallTaskRequiredSize"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 21 "IsExFatDriverIncluded"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 22 "GetBackgroundDownloadStressTaskInfo"
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 23 "RequestDeviceAuthenticationToken"
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncValue"))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 24 "RequestGameCardRegistrationStatus"
  :buffers ((buf0 #x5) (buf1 #x5) (buf2 #x5))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncValue"))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 25 "RequestRegisterGameCard"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x5) (buf1 #x5) (buf2 #x5))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncResult"))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 26 "RequestRegisterNotificationToken"
  :args ((in-raw (bytes #x28 8)))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncResult"))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 27 "RequestDownloadTaskList"
  :args ((in-raw (bytes #x48 8)))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncData"))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 28 "RequestApplicationControl"
  :args ((in-raw (bytes #x10 8)))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncValue"))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 29 "RequestLatestApplicationControl"
  :args ((in-raw (bytes #x8 8)))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncValue"))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 30 "RequestVersionList"
  :args ((in-raw (bytes #x48 8)))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncData"))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 31 "CreateApplyDeltaTask"
  :args ((in-raw (bytes #x20 8)))
  :buffers ((buf0 #x5))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 32 "DestroyApplyDeltaTask"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 33 "ListApplicationApplyDeltaTask"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 34 "RequestApplyDeltaTaskRun"
  :args ((in-raw (bytes #x10 8)))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncResult"))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 35 "GetApplyDeltaTaskInfo"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x30 8)))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 36 "ListApplyDeltaTaskContentMeta"
  :args ((in-raw (bytes #x14 4)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 37 "CommitApplyDeltaTask"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 38 "CalculateApplyDeltaTaskRequiredSize"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 39 "PrepareShutdown"
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 40 "ListApplyDeltaTask"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 41 "ClearNotEnoughSpaceStateOfApplyDeltaTask"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 42 "CreateApplyDeltaTaskFromDownloadTask"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 43 "GetBackgroundApplyDeltaStressTaskInfo"
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 44 "GetApplyDeltaTaskRequiredStorage"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 45 "CalculateNetworkInstallTaskContentsSize"
  :args ((in-raw (bytes #x28 8)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 46 "PrepareShutdownForSystemUpdate"
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 47 "FindMaxRequiredApplicationVersionOfTask"
  :unserved t :nosig t :firmware "4.0.0-9.2.0")

(defipc-command "nn::nim::detail::INetworkInstallManager" 48 "CommitNetworkInstallTaskPartially"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x5))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 49 "ListNetworkInstallTaskCommittedContentMeta"
  :args ((in-raw (bytes #x14 4)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 50 "ListNetworkInstallTaskNotCommittedContentMeta"
  :args ((in-raw (bytes #x14 4)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 51 "FindMaxRequiredSystemVersionOfTask"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 52 "GetNetworkInstallTaskErrorContext"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x16))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 53 "CreateLocalCommunicationReceiveApplicationTask"
  :args ((in-raw (bytes #x18 8)))
  :buffers ((buf0 #x5))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 54 "DestroyLocalCommunicationReceiveApplicationTask"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 55 "ListLocalCommunicationReceiveApplicationTask"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 56 "RequestLocalCommunicationReceiveApplicationTaskRun"
  :args ((in-raw (bytes #x10 8)))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncResult"))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 57 "GetLocalCommunicationReceiveApplicationTaskInfo"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x38 8)))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 58 "CommitLocalCommunicationReceiveApplicationTask"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 59 "ListLocalCommunicationReceiveApplicationTaskContentMeta"
  :args ((in-raw (bytes #x14 4)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 60 "CreateLocalCommunicationSendApplicationTask"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x5))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 61 "RequestLocalCommunicationSendApplicationTaskRun"
  :args ((in-raw (bytes #x10 8)))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncResult"))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 62 "GetLocalCommunicationReceiveApplicationTaskErrorContext"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x16))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 63 "GetLocalCommunicationSendApplicationTaskInfo"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x20 8)))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 64 "DestroyLocalCommunicationSendApplicationTask"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 65 "GetLocalCommunicationSendApplicationTaskErrorContext"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x16))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 66 "CalculateLocalCommunicationReceiveApplicationTaskRequiredSize"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 67 "ListApplicationLocalCommunicationReceiveApplicationTask"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 68 "ListApplicationLocalCommunicationSendApplicationTask"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 69 "CreateLocalCommunicationReceiveSystemUpdateTask"
  :args ((in-raw (bytes #x20 8)))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 70 "DestroyLocalCommunicationReceiveSystemUpdateTask"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 71 "ListLocalCommunicationReceiveSystemUpdateTask"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 72 "RequestLocalCommunicationReceiveSystemUpdateTaskRun"
  :args ((in-raw (bytes #x10 8)))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncResult"))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 73 "GetLocalCommunicationReceiveSystemUpdateTaskInfo"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x38 8)))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 74 "CommitLocalCommunicationReceiveSystemUpdateTask"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 75 "GetLocalCommunicationReceiveSystemUpdateTaskErrorContext"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x16))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 76 "CreateLocalCommunicationSendSystemUpdateTask"
  :args ((in-raw (bytes #x20 8)))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 77 "RequestLocalCommunicationSendSystemUpdateTaskRun"
  :args ((in-raw (bytes #x10 8)))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncResult"))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 78 "GetLocalCommunicationSendSystemUpdateTaskInfo"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x20 8)))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 79 "DestroyLocalCommunicationSendSystemUpdateTask"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 80 "GetLocalCommunicationSendSystemUpdateTaskErrorContext"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x16))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 81 "ListLocalCommunicationSendSystemUpdateTask"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 82 "GetReceivedSystemDataPath"
  :args ((in-raw (bytes #x18 8)))
  :buffers ((buf0 #x16))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 83 "CalculateApplyDeltaTaskOccupiedSize"
  :args ((in-raw (bytes #x11 1)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 84 "ReloadErrorSimulation"
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 85 "ListNetworkInstallTaskContentMetaFromInstallMeta"
  :args ((in-raw (bytes #x14 4)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 86 "ListNetworkInstallTaskOccupiedSize"
  :args ((in-raw (bytes #x14 4)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 87 "RequestQueryAvailableELicenses"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x5))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncData"))
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 88 "RequestAssignELicenses"
  :args ((in-raw (bytes #x18 8)))
  :buffers ((buf0 #x5))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncData"))
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 89 "RequestExtendELicenses"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x5))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncData"))
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 90 "RequestSyncELicenses"
  :args ((in-raw (bytes #x8 8)))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncResult"))
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 91 "Cmd91"
  :unserved t :nosig t :firmware "6.0.0-14.1.2")

(defipc-command "nn::nim::detail::INetworkInstallManager" 92 "RequestQueryRevokeReason"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x5))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncData"))
  :unserved t :firmware "RequestQueryRevokeReason 6.0.0-19.0.1; Cmd92 21.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 93 "RequestReportActiveELicenses"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x5) (buf1 #x5))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncResult"))
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 94 "RequestReportActiveELicensesPassively"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x5) (buf1 #x5))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncResult"))
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 95 "RequestRegisterDynamicRightsNotificationToken"
  :args ((in-raw (bytes #x28 8)))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncResult"))
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 96 "RequestAssignAllDeviceLinkedELicenses"
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncData"))
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 97 "RequestRevokeAllELicenses"
  :args ((in-raw (bytes #x8 8)))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncResult"))
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 98 "RequestPrefetchForDynamicRights"
  :args ((in-raw (bytes #x10 8)))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncResult"))
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 99 "CreateNetworkInstallTask"
  :args ((in-raw (bytes #x50 8)))
  :buffers ((buf0 #x5))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "7.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 100 "ListNetworkInstallTaskRightsIds"
  :args ((in-raw (bytes #x28 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "9.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 101 "RequestDownloadETickets"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x5) (buf1 #x5))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncResult"))
  :unserved t :firmware "9.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 102 "RequestQueryDownloadableContents"
  :args ((in-raw (bytes #x1 1)))
  :buffers ((buf0 #x5))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncData"))
  :unserved t :firmware "9.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 103 "DeleteNetworkInstallTaskContentMeta"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x5))
  :unserved t :firmware "9.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 104 "RequestIssueEdgeTokenForDebug"
  :args ((in-raw (bytes #x1 1)))
  :buffers ((buf0 #x5) (buf1 #x5))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncData"))
  :unserved t :firmware "9.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 105 "RequestQueryAvailableELicenses2"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x5))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncData"))
  :unserved t :firmware "9.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 106 "RequestAssignELicenses2"
  :args ((in-raw (bytes #x18 8)))
  :buffers ((buf0 #x5))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncData"))
  :unserved t :firmware "9.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 107 "GetNetworkInstallTaskStateCounter"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "10.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 108 "InvalidateDynamicRightsNaIdTokenCacheForDebug"
  :unserved t :firmware "10.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 109 "ListNetworkInstallTaskPartialInstallContentMeta"
  :args ((in-raw (bytes #x14 4)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "10.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 110 "ListNetworkInstallTaskRightsIdsFromIndex"
  :args ((in-raw (bytes #x18 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "10.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 111 "AddNetworkInstallTaskContentMetaForUser"
  :args ((in-raw (bytes #x18 8)))
  :buffers ((buf0 #x5))
  :unserved t :firmware "10.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 112 "RequestAssignELicensesAndDownloadETickets"
  :args ((in-raw (bytes #x18 8)))
  :buffers ((buf0 #x5))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncData"))
  :unserved t :firmware "10.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 113 "RequestQueryAvailableCommonELicenses"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x5))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncData"))
  :unserved t :firmware "10.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 114 "SetNetworkInstallTaskExtendedAttribute"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x5))
  :unserved t :firmware "10.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 115 "GetNetworkInstallTaskExtendedAttribute"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "10.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 116 "GetAllocatorInfo"
  :outs ((out-raw (bytes #x20 8)))
  :unserved t :firmware "10.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 117 "RequestQueryDownloadableContentsByApplicationId"
  :args ((in-raw (bytes #x1 1)))
  :buffers ((buf0 #x5))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncData"))
  :unserved t :firmware "11.0.0+" :layout "ns1/22.5.0")

(defipc-command "nn::nim::detail::INetworkInstallManager" 118 "MarkNoDownloadRightsErrorResolved"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "10.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 119 "GetApplyDeltaTaskAllAppliedContentMeta"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "11.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 120 "PrioritizeNetworkInstallTask"
  :buffers ((buf0 #x5))
  :unserved t :firmware "11.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 121 "RequestQueryAvailableCommonELicenses2"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x5) (buf1 #x5))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncData"))
  :unserved t :firmware "10.1.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 122 "RequestAssignCommonELicenses"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x5))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncData"))
  :unserved t :firmware "10.1.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 123 "RequestAssignCommonELicenses2"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x5) (buf1 #x5))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncData"))
  :unserved t :firmware "10.1.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 124 "IsNetworkInstallTaskFrontOfQueue"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "11.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 125 "PrioritizeApplyDeltaTask"
  :buffers ((buf0 #x5))
  :unserved t :firmware "11.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 126 "RerouteDownloadingPatch"
  :args ((in-raw (bytes #x14 4)))
  :unserved t :firmware "12.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 127 "UnmarkNoDownloadRightsErrorResolved"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "12.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 128 "RequestContentsSize"
  :args ((in-raw (bytes #x10 8)))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncValue"))
  :unserved t :firmware "12.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 129 "RequestContentsAuthorizationToken"
  :args ((in-raw (bytes #x50 8)))
  :buffers ((buf0 #x5) (buf1 #x5) (buf2 #x5) (buf3 #x5))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncData"))
  :unserved t :firmware "12.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 130 "RequestCdnVendorDiscovery"
  :args ((in-raw (bytes #x8 8)))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncData"))
  :unserved t :firmware "13.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 131 "RefreshDebugAvailability"
  :unserved t :firmware "13.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 132 "ClearResponseSimulationEntry"
  :unserved t :firmware "13.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 133 "RegisterResponseSimulationEntry"
  :args ((in-raw (bytes #xC 4)))
  :buffers ((buf0 #x5) (buf1 #x5))
  :unserved t :firmware "13.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 134 "GetProcessedCdnVendors"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "13.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 135 "RefreshRuntimeBehaviorsForDebug"
  :unserved t :firmware "14.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 136 "RequestOnlineSubscriptionFreeTrialAvailability"
  :args ((in-raw (bytes #x10 8)))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncValue"))
  :unserved t :firmware "14.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 137 "GetNetworkInstallTaskContentMetaCount"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "14.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 138 "RequestRevokeELicenses"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x5))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncResult"))
  :unserved t :firmware "15.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 139 "EnableNetworkConnectionToUseApplicationCore"
  :unserved t :firmware "15.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 140 "DisableNetworkConnectionToUseApplicationCore"
  :unserved t :firmware "15.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 141 "IsNetworkConnectionEnabledToUseApplicationCore"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "15.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 142 "RequestCheckSafeSystemVersion"
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncResult"))
  :unserved t :firmware "17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 143 "RequestApplicationIcon"
  :args ((in-raw (bytes #x20 8)))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncData"))
  :unserved t :firmware "17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 144 "RequestDownloadIdbeIconFile"
  :args ((in-raw (bytes #x18 8)))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncData"))
  :unserved t :firmware "17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 147 "Cmd147"
  :buffers ((buf0 #x5))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncResult"))
  :unserved t :firmware "18.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 148 "Cmd148"
  :buffers ((buf0 #x5))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncResult"))
  :unserved t :firmware "18.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 150 "Cmd150"
  :args ((in-raw (bytes #x20 8)))
  :buffers ((buf0 #x16))
  :unserved t :firmware "19.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 151 "Cmd151"
  :args ((in-raw (bytes #x18 8)))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncResult"))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 152 "Cmd152"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 153 "Cmd153"
  :args ((in-raw (bytes #x18 8)))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncResult"))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 154 "Cmd154"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 155 "Cmd155"
  :args ((in-raw (bytes #x22 2)))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncResult"))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 156 "Cmd156"
  :args ((in-raw (bytes #x22 2)))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncResult"))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 157 "Cmd157"
  :args ((in-raw (bytes #x6A 2)))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncData"))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 158 "Cmd158"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 159 "Cmd159"
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 160 "Cmd160"
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 161 "Cmd161"
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncResult"))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 162 "Cmd162"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x5) (buf1 #x5))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncResult"))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 163 "Cmd163"
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncValue"))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 164 "Cmd164"
  :args ((in-raw (bytes #x18 8)))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncResult"))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 165 "Cmd165"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x5) (buf1 #x5))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 166 "Cmd166"
  :args ((in-raw (bytes #x50 8)))
  :buffers ((buf0 #x5))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 167 "Cmd167"
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncResult"))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 168 "Cmd168"
  :args ((in-raw (bytes #x14 4)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 169 "Cmd169"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 170 "Cmd170"
  :buffers ((buf0 #x5) (buf1 #x5))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 171 "Cmd171"
  :args ((in-raw (bytes #x11 1)))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 172 "Cmd172"
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncValue"))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 173 "Cmd173"
  :buffers ((buf0 #x5))
  :unserved t :firmware "20.1.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 174 "Cmd174"
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncValue"))
  :unserved t :firmware "21.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 175 "Cmd175"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "21.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 176 "Cmd176"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "21.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 177 "Cmd177"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "21.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 2000 "Cmd2000"
  :args ((in-raw (bytes #x10 8)))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncData"))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 2001 "Cmd2001"
  :args ((in-raw (bytes #x10 8)))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncResult"))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 2002 "Cmd2002"
  :args ((in-raw (bytes #x10 8)))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncResult"))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 2003 "Cmd2003"
  :args ((in-raw (bytes #x18 8)))
  :buffers ((buf0 #x5) (buf1 #x5))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncData"))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 2004 "Cmd2004"
  :args ((in-raw (bytes #x28 8)))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncResult"))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 2007 "Cmd2007"
  :args ((in-raw (bytes #x10 8)))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncData"))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 2011 "Cmd2011"
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncData"))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 2012 "Cmd2012"
  :args ((in-raw (bytes #x18 8)))
  :buffers ((buf0 #x5))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncResult"))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 2013 "Cmd2013"
  :args ((in-raw (bytes #x10 8)))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncData"))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 2014 "Cmd2014"
  :args ((in-raw (bytes #x18 8)))
  :buffers ((buf0 #x5))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncResult"))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 2015 "Cmd2015"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x5))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncData"))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 2016 "Cmd2016"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x5))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncData"))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 2017 "Cmd2017"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x5))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncResult"))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 2018 "Cmd2018"
  :args ((in-raw (bytes #x18 8)))
  :buffers ((buf0 #x5))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncData"))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 2019 "Cmd2019"
  :args ((in-raw (bytes #x18 8)))
  :buffers ((buf0 #x5))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncData"))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 2020 "Cmd2020"
  :args ((in-raw (bytes #x1 1)))
  :buffers ((buf0 #x5))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncData"))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 2021 "Cmd2021"
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncData"))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 2022 "Cmd2022"
  :args ((in-raw (bytes #x20 8)))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncData"))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 2023 "Cmd2023"
  :args ((in-raw (bytes #x25 1)))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncData"))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 2024 "Cmd2024"
  :args ((in-raw (bytes #x25 1)))
  :buffers ((buf0 #x15) (buf1 #x15))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncResult"))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 2025 "Cmd2025"
  :args ((in-raw (bytes #x10 8)))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncData"))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 2026 "Cmd2026"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x5))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncResult"))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 2027 "Cmd2027"
  :args ((in-raw (bytes #x40 8)))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncData"))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 2028 "Cmd2028"
  :args ((in-raw (bytes #x40 8)))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncData"))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 2029 "Cmd2029"
  :args ((in-raw (bytes #x20 8)))
  :buffers ((buf0 #x5))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncData"))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 2030 "Cmd2030"
  :args ((in-raw (bytes #x22 2)))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncResult"))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 2031 "Cmd2031"
  :args ((in-raw (bytes #x25 1)))
  :buffers ((buf0 #x5))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncData"))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 2032 "Cmd2032"
  :args ((in-raw (bytes #x25 1)))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncData"))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 2033 "Cmd2033"
  :args ((in-raw (bytes #x18 8)))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncResult"))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 2034 "Cmd2034"
  :args ((in-raw (bytes #x25 1)))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncData"))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 2035 "Cmd2035"
  :args ((in-raw (bytes #x10 8)))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncResult"))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 2036 "Cmd2036"
  :args ((in-raw (bytes #x20 8)))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncResult"))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 2037 "Cmd2037"
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncResult"))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 2038 "Cmd2038"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x5))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncData"))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 2039 "Cmd2039"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x5))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncData"))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 2040 "Cmd2040"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x5))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncResult"))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 2041 "Cmd2041"
  :args ((in-raw (bytes #x10 8)))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncData"))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 2042 "Cmd2042"
  :args ((in-raw (bytes #x10 8)))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncResult"))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 2043 "Cmd2043"
  :args ((in-raw (bytes #x20 8)))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncResult"))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 2044 "Cmd2044"
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncResult"))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 2045 "Cmd2045"
  :args ((in-raw (bytes #x10 8)))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncResult"))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 2046 "Cmd2046"
  :args ((in-raw (bytes #x10 8)))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncResult"))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 2047 "Cmd2047"
  :args ((in-raw (bytes #x18 8)))
  :buffers ((buf0 #x5))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncResult"))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 2048 "Cmd2048"
  :args ((in-raw (bytes #x18 8)))
  :buffers ((buf0 #x5))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncResult"))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 2049 "Cmd2049"
  :args ((in-raw (bytes #x18 8)))
  :buffers ((buf0 #x5))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncResult"))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 2050 "Cmd2050"
  :args ((in-raw (bytes #x10 8)))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncResult"))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 2051 "Cmd2051"
  :args ((in-raw (bytes #x28 8)))
  :buffers ((buf0 #x5) (buf1 #x5))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncData"))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 3000 "RequestLatestApplicationIcon"
  :args ((in-raw (bytes #x10 8)))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncData"))
  :unserved t :firmware "17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::INetworkInstallManager" 3001 "RequestDownloadIdbeLatestIconFile"
  :args ((in-raw (bytes #x8 8)))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncData"))
  :unserved t :firmware "17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::IShopServiceAccessServerInterface" 1 "RefreshDebugAvailability"
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::IShopServiceAccessServerInterface" 2 "ClearDebugResponse"
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::IShopServiceAccessServerInterface" 3 "RegisterDebugResponse"
  :args ((in-raw (bytes #xC 4)))
  :buffers ((buf0 #x5) (buf1 #x5))
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::IShopServiceAccessSystemInterface" 0 "RegisterSpecialClient"
  :args ((pid pid) (in-raw (bytes #x10 8)))
  :unserved t :unsorted t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::IShopServiceAccessSystemInterface" 1 "UnregisterSpecialClient"
  :args ((pid pid))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::IShopServiceAccessor" 0 "CreateAsyncInterface"
  :args ((in-raw (bytes #x20 8)))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IShopServiceAsync"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::IShopServiceAsync" 0 "Cancel"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::IShopServiceAsync" 1 "GetSize"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::IShopServiceAsync" 2 "Read"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::IShopServiceAsync" 3 "GetErrorCode"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::IShopServiceAsync" 4 "Request"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::IShopServiceAsync" 5 "Prepare"
  :buffers ((buf0 #x5) (buf1 #x5))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::IShopServiceManager" 0 "RequestDeviceAuthenticationToken"
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncValue"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::IShopServiceManager" 1 "RequestCachedDeviceAuthenticationToken"
  :args ((in-raw (bytes #x8 8)))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncValue"))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::IShopServiceManager" 2 "RequestEdgeToken"
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncValue"))
  :unserved t :firmware "10.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::IShopServiceManager" 3 "RequestCachedEdgeToken"
  :args ((in-raw (bytes #x8 8)))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncValue"))
  :unserved t :firmware "10.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::IShopServiceManager" 100 "RequestRegisterDeviceAccount"
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncResult"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::IShopServiceManager" 101 "RequestUnregisterDeviceAccount"
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncResult"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::IShopServiceManager" 102 "RequestDeviceAccountStatus"
  :unserved t :nosig t :firmware "1.0.0-14.1.2")

(defipc-command "nn::nim::detail::IShopServiceManager" 103 "GetDeviceAccountInfo"
  :unserved t :nosig t :firmware "1.0.0-14.1.2")

(defipc-command "nn::nim::detail::IShopServiceManager" 104 "RequestDeviceRegistrationInfo"
  :unserved t :nosig t :firmware "1.0.0-14.1.2")

(defipc-command "nn::nim::detail::IShopServiceManager" 105 "RequestTransferDeviceAccount"
  :unserved t :nosig t :firmware "1.0.0-14.1.2")

(defipc-command "nn::nim::detail::IShopServiceManager" 106 "RequestSyncRegistration"
  :unserved t :nosig t :firmware "3.0.0-14.1.2")

(defipc-command "nn::nim::detail::IShopServiceManager" 107 "IsOwnDeviceId"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1" :note "ns2/23.0.1 differs: in 0x10 out 0x1")

(defipc-command "nn::nim::detail::IShopServiceManager" 108 "RevertSystemSaveDataOfDeviceAccountForDebug"
  :buffers ((buf0 #x5))
  :unserved t :firmware "14.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::IShopServiceManager" 200 "RequestRegisterNotificationToken"
  :args ((in-raw (bytes #x28 8)))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncResult"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::IShopServiceManager" 300 "RequestUnlinkDevice"
  :args ((in-raw (bytes #x8 8)))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncResult"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::IShopServiceManager" 301 "RequestUnlinkDeviceIntegrated"
  :args ((in-raw (bytes #x10 8)))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncResult"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::IShopServiceManager" 302 "RequestLinkDevice"
  :args ((in-raw (bytes #x10 8)))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncResult"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::IShopServiceManager" 303 "HasDeviceLink"
  :unserved t :nosig t :firmware "1.0.0-13.2.1")

(defipc-command "nn::nim::detail::IShopServiceManager" 304 "RequestUnlinkDeviceAll"
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncResult"))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::IShopServiceManager" 305 "RequestCreateVirtualAccount"
  :unserved t :nosig t :firmware "4.0.0-13.2.1")

(defipc-command "nn::nim::detail::IShopServiceManager" 306 "RequestDeviceLinkStatus"
  :args ((in-raw (bytes #x10 8)))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncValue"))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::IShopServiceManager" 400 "GetAccountByVirtualAccount"
  :unserved t :nosig t :firmware "1.0.0-13.2.1")

(defipc-command "nn::nim::detail::IShopServiceManager" 401 "GetVirtualAccount"
  :unserved t :nosig t :firmware "6.0.0-13.2.1")

(defipc-command "nn::nim::detail::IShopServiceManager" 500 "RequestSyncTicketLegacy"
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncProgressResult"))
  :unserved t :firmware "RequestSyncTicketLegacy 0.0.0+; RequestSyncTicket 1.0.0-8.1.0" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::IShopServiceManager" 501 "RequestDownloadTicket"
  :unserved t :nosig t :firmware "1.0.0-14.1.2")

(defipc-command "nn::nim::detail::IShopServiceManager" 502 "RequestDownloadTicketForPrepurchasedContents"
  :args ((in-raw (bytes #x14 4)))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncValue"))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::IShopServiceManager" 503 "RequestSyncTicket"
  :args ((in-raw (bytes #x1 1)))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncProgressResult"))
  :unserved t :firmware "9.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::IShopServiceManager" 504 "RequestDownloadTicketForPrepurchasedContents2"
  :args ((in-raw (bytes #x10 8)))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncValue"))
  :unserved t :firmware "9.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::IShopServiceManager" 505 "RequestDownloadTicketForPrepurchasedContentsForAccount"
  :args ((in-raw (bytes #x28 8)))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::nim::detail::IAsyncValue"))
  :unserved t :firmware "13.1.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::IShopServiceManager" 600 "IsInitialLaunchFinished"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "14.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nim::detail::IShopServiceManager" 601 "NotifyFinishInitialLaunch"
  :unserved t :firmware "14.0.0+" :layout "ns1/23.0.1")
