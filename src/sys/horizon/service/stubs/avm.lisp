;;;; avm.lisp - the IPC declarations of avm's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::avm::srv::IAvmService" :fallback "stub_ok")
(defipc-interface "nn::avm::srv::IVersionListImporter" :fallback "stub_ok")

(defipc-command "nn::avm::srv::IAvmService" 100 "GetHighestAvailableVersion"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::avm::srv::IAvmService" 101 "GetHighestRequiredVersion"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::avm::srv::IAvmService" 102 "GetVersionListEntry"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::avm::srv::IAvmService" 103 "GetVersionListImporter"
  :out-objects ((out-obj0 "nn::avm::srv::IVersionListImporter"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::avm::srv::IAvmService" 200 "GetLaunchRequiredVersion"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::avm::srv::IAvmService" 202 "UpgradeLaunchRequiredVersion"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::avm::srv::IAvmService" 203 "Cmd203"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "22.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::avm::srv::IAvmService" 1000 "PushLaunchVersion"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::avm::srv::IAvmService" 1001 "ListVersionList"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::avm::srv::IAvmService" 1002 "ListRequiredVersion"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::avm::srv::IAvmService" 1003 "Cmd1003"
  :unserved t :firmware "22.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::avm::srv::IVersionListImporter" 0 "SetTimestamp"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::avm::srv::IVersionListImporter" 1 "PushEntries"
  :buffers ((buf0 #x5))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::avm::srv::IVersionListImporter" 2 "Flush"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")
