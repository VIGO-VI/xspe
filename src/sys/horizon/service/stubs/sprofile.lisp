;;;; sprofile.lisp - the IPC declarations of sprofile's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::sprofile::srv::IBgAgentContoller" :fallback "stub_ok")
(defipc-interface "nn::sprofile::srv::IProfileControllerForDebug" :fallback "stub_ok")
(defipc-interface "nn::sprofile::srv::IProfileImporter" :fallback "stub_ok")
(defipc-interface "nn::sprofile::srv::IProfileReader" :fallback "stub_ok")
(defipc-interface "nn::sprofile::srv::IProfileUpdateObserver" :fallback "stub_ok")
(defipc-interface "nn::sprofile::srv::ISProfileBgAgentForSystemProcess" :services ("spbg:sp") :fallback "stub_ok")
(defipc-interface "nn::sprofile::srv::ISprofileServiceForBgAgent" :fallback "stub_ok")
(defipc-interface "nn::sprofile::srv::ISprofileServiceForSystemProcess" :fallback "stub_ok")

(defipc-command "nn::sprofile::srv::IBgAgentContoller" 100 "RequestDefaultProfileDownload"
  :unserved t :firmware "0.0.0+" :layout "ns1/22.5.0")

(defipc-command "nn::sprofile::srv::IProfileControllerForDebug" 2000 "Reset"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::sprofile::srv::IProfileControllerForDebug" 2001 "GetRaw"
  :args ((in-raw (bytes #xE 2)))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::sprofile::srv::IProfileImporter" 0 "ImportData"
  :buffers ((buf0 #x15))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::sprofile::srv::IProfileImporter" 1 "Commit"
  :unserved t :firmware "0.0.0+" :layout "ns1/22.5.0")

(defipc-command "nn::sprofile::srv::IProfileImporter" 2 "ImportMetadata"
  :buffers ((buf0 #x15))
  :unserved t :firmware "0.0.0+" :layout "ns1/22.5.0")

(defipc-command "nn::sprofile::srv::IProfileReader" 0 "GetSigned64"
  :args ((in-raw (bytes #xE 2)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::sprofile::srv::IProfileReader" 1 "GetUnsigned64"
  :args ((in-raw (bytes #xE 2)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::sprofile::srv::IProfileReader" 2 "GetSigned32"
  :args ((in-raw (bytes #xE 2)))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::sprofile::srv::IProfileReader" 3 "GetUnsigned32"
  :args ((in-raw (bytes #xE 2)))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::sprofile::srv::IProfileReader" 4 "GetByte"
  :args ((in-raw (bytes #xE 2)))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::sprofile::srv::IProfileUpdateObserver" 0 "Listen"
  :args ((in-raw (bytes #x7 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::sprofile::srv::IProfileUpdateObserver" 1 "Unlisten"
  :args ((in-raw (bytes #x7 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::sprofile::srv::IProfileUpdateObserver" 2 "GetEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::sprofile::srv::ISProfileBgAgentForSystemProcess" 100 "OpenBgAgentController"
  :out-objects ((out-obj0 "nn::sprofile::srv::IBgAgentContoller"))
  :unserved t :firmware "0.0.0+" :layout "ns1/22.5.0")

(defipc-command "nn::sprofile::srv::ISprofileServiceForBgAgent" 100 "OpenProfileImporter"
  :out-objects ((out-obj0 "nn::sprofile::srv::IProfileImporter"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::sprofile::srv::ISprofileServiceForBgAgent" 200 "ReadMetadata"
  :buffers ((buf0 #x15) (buf1 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/22.5.0")

(defipc-command "nn::sprofile::srv::ISprofileServiceForBgAgent" 201 "IsUpdateNeeded"
  :args ((in-raw (bytes #x7 1)))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/22.5.0")

(defipc-command "nn::sprofile::srv::ISprofileServiceForBgAgent" 2000 "Reset"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::sprofile::srv::ISprofileServiceForSystemProcess" 100 "OpenProfileReader"
  :out-objects ((out-obj0 "nn::sprofile::srv::IProfileReader"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::sprofile::srv::ISprofileServiceForSystemProcess" 101 "OpenProfileUpdateObserver"
  :out-objects ((out-obj0 "nn::sprofile::srv::IProfileUpdateObserver"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::sprofile::srv::ISprofileServiceForSystemProcess" 900 "OpenProfileControllerForDebug"
  :out-objects ((out-obj0 "nn::sprofile::srv::IProfileControllerForDebug"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")
