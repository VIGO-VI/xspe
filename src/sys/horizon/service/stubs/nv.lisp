;;;; nv.lisp - the IPC declarations of nv's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nv::MemoryProfiler::IMemoryProfiler" :fallback "stub_ok")
(defipc-interface "nv::gemcontrol::INvGemControl" :services ("nvgem:c") :fallback "stub_ok")
(defipc-interface "nv::gemcoredump::INvGemCoreDump" :services ("nvgem:cd") :fallback "stub_ok")

(defipc-command "nv::MemoryProfiler::IMemoryProfiler" 0 "Open_2"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nv::MemoryProfiler::IMemoryProfiler" 1 "GetPid"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nv::gemcontrol::INvGemControl" 0 "Initialize_2"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nv::gemcontrol::INvGemControl" 1 "GetEventHandle"
  :outs ((out-raw (bytes #x4 4)))
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nv::gemcontrol::INvGemControl" 2 "ControlNotification"
  :args ((in-raw (bytes #x1 1)))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nv::gemcontrol::INvGemControl" 3 "SetNotificationPerm"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nv::gemcontrol::INvGemControl" 4 "SetCoreDumpPerm"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nv::gemcontrol::INvGemControl" 5 "GetAruid"
  :unserved t :nosig t :firmware "1.0.0-4.1.0")

(defipc-command "nv::gemcontrol::INvGemControl" 6 "Reset"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nv::gemcontrol::INvGemControl" 7 "GetAruid2"
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nv::gemcoredump::INvGemCoreDump" 0 "Initialize_3"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nv::gemcoredump::INvGemCoreDump" 1 "GetAruid_2"
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nv::gemcoredump::INvGemCoreDump" 2 "ReadNextBlock"
  :unserved t :nosig t :firmware "1.0.0-8.1.0")

(defipc-command "nv::gemcoredump::INvGemCoreDump" 3 "GetNextBlockSize"
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "8.0.0+" :layout "ns1/23.0.1")

(defipc-command "nv::gemcoredump::INvGemCoreDump" 4 "ReadNextBlock2"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x22))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "8.0.0+" :layout "ns1/23.0.1")
