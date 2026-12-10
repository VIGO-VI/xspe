;;;; ns.lisp - the IPC declarations of ns's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::ns::detail::ISystemUpdateControl" :fallback "stub_ok")
(defipc-interface "nn::ns::detail::ISystemUpdateInterface" :fallback "stub_ok")

(defipc-command "nn::ns::detail::ISystemUpdateControl" 0 "HasDownloaded"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ns::detail::ISystemUpdateControl" 1 "RequestCheckLatestUpdate"
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "xspe::stub::IObject"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ns::detail::ISystemUpdateControl" 2 "RequestDownloadLatestUpdate"
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "xspe::stub::IObject"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ns::detail::ISystemUpdateControl" 3 "GetDownloadProgress"
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ns::detail::ISystemUpdateControl" 4 "ApplyDownloadedUpdate"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ns::detail::ISystemUpdateControl" 5 "RequestPrepareCardUpdate"
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "xspe::stub::IObject"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ns::detail::ISystemUpdateControl" 6 "GetPrepareCardUpdateProgress"
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ns::detail::ISystemUpdateControl" 7 "HasPreparedCardUpdate"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ns::detail::ISystemUpdateControl" 8 "ApplyCardUpdate"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ns::detail::ISystemUpdateControl" 9 "GetDownloadedEulaDataSize"
  :buffers ((buf0 #x15))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ns::detail::ISystemUpdateControl" 10 "GetDownloadedEulaData"
  :buffers ((buf0 #x15) (buf1 #x6))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ns::detail::ISystemUpdateControl" 11 "SetupCardUpdate"
  :args ((in-raw (bytes #x8 8)))
  :handles ((handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ns::detail::ISystemUpdateControl" 12 "GetPreparedCardUpdateEulaDataSize"
  :buffers ((buf0 #x15))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ns::detail::ISystemUpdateControl" 13 "GetPreparedCardUpdateEulaData"
  :buffers ((buf0 #x15) (buf1 #x6))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ns::detail::ISystemUpdateControl" 14 "SetupCardUpdateViaSystemUpdater"
  :args ((in-raw (bytes #x8 8)))
  :handles ((handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ns::detail::ISystemUpdateControl" 15 "HasReceived"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ns::detail::ISystemUpdateControl" 16 "RequestReceiveSystemUpdate"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x15))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "xspe::stub::IObject"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ns::detail::ISystemUpdateControl" 17 "GetReceiveProgress"
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ns::detail::ISystemUpdateControl" 18 "ApplyReceivedUpdate"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ns::detail::ISystemUpdateControl" 19 "GetReceivedEulaDataSize"
  :buffers ((buf0 #x15))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ns::detail::ISystemUpdateControl" 20 "GetReceivedEulaData"
  :buffers ((buf0 #x15) (buf1 #x6))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ns::detail::ISystemUpdateControl" 21 "SetupToReceiveSystemUpdate"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ns::detail::ISystemUpdateControl" 22 "RequestCheckLatestUpdateIncludesRebootlessUpdate"
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "xspe::stub::IObject"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ns::detail::ISystemUpdateInterface" 0 "GetBackgroundNetworkUpdateState"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ns::detail::ISystemUpdateInterface" 1 "OpenSystemUpdateControl"
  :out-objects ((out-obj0 "nn::ns::detail::ISystemUpdateControl"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ns::detail::ISystemUpdateInterface" 2 "NotifyExFatDriverRequired"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ns::detail::ISystemUpdateInterface" 3 "ClearExFatDriverStatusForDebug"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ns::detail::ISystemUpdateInterface" 4 "RequestBackgroundNetworkUpdate"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ns::detail::ISystemUpdateInterface" 5 "NotifyBackgroundNetworkUpdate"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ns::detail::ISystemUpdateInterface" 6 "NotifyExFatDriverDownloadedForDebug"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ns::detail::ISystemUpdateInterface" 9 "GetSystemUpdateNotificationEventForContentDelivery"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ns::detail::ISystemUpdateInterface" 10 "NotifySystemUpdateForContentDelivery"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ns::detail::ISystemUpdateInterface" 11 "PrepareShutdown"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ns::detail::ISystemUpdateInterface" 16 "DestroySystemUpdateTask"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ns::detail::ISystemUpdateInterface" 17 "RequestSendSystemUpdate"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x15))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "xspe::stub::IObject"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ns::detail::ISystemUpdateInterface" 18 "GetSendSystemUpdateProgress"
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")
