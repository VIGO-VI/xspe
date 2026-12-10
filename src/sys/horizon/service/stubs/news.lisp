;;;; news.lisp - the IPC declarations of news's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::news::detail::ipc::INewsService" :fallback "stub_ok")

(defipc-command "nn::news::detail::ipc::INewsService" 10100 "PostLocalNews"
  :buffers ((buf0 #x5))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::news::detail::ipc::INewsService" 20100 "SetPassphrase"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x9))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::news::detail::ipc::INewsService" 30100 "GetSubscriptionStatus"
  :buffers ((buf0 #x9))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::news::detail::ipc::INewsService" 30101 "GetTopicList"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::news::detail::ipc::INewsService" 30110 "Cmd30110"
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::news::detail::ipc::INewsService" 30200 "IsSystemUpdateRequired"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::news::detail::ipc::INewsService" 30201 "CMd30201"
  :args ((in-raw (bytes #x2 2)))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "8.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::news::detail::ipc::INewsService" 30210 "Cmd30210"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "10.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::news::detail::ipc::INewsService" 30300 "RequestImmediateReception"
  :buffers ((buf0 #x9))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::news::detail::ipc::INewsService" 30400 "DecodeArchiveFile"
  :unserved t :nosig t :firmware "3.0.0-18.1.0")

(defipc-command "nn::news::detail::ipc::INewsService" 30500 "Cmd30500"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x9))
  :handles ((handle0 copy))
  :out-objects ((out-obj0 "xspe::stub::IObject"))
  :unserved t :firmware "8.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::news::detail::ipc::INewsService" 30900 "Cmd30900"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::news::detail::ipc::INewsService" 30901 "Cmd30901"
  :unserved t :nosig t :firmware "8.0.0+")

(defipc-command "nn::news::detail::ipc::INewsService" 30902 "Cmd30902"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::news::detail::ipc::INewsService" 40100 "SetSubscriptionStatus"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x9))
  :unserved t :firmware "8.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::news::detail::ipc::INewsService" 40101 "RequestAutoSubscription"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::news::detail::ipc::INewsService" 40200 "ClearStorage"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::news::detail::ipc::INewsService" 40201 "ClearSubscriptionStatusAll"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::news::detail::ipc::INewsService" 90100 "GetNewsDatabaseDump"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")
