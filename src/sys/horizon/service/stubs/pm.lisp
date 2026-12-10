;;;; pm.lisp - the IPC declarations of pm's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::pm::detail::IBootModeInterface" :services ("pm:bm") :fallback "stub_ok")
(defipc-interface "nn::pm::detail::IDebugMonitorInterface" :services ("pm:dmnt") :fallback "stub_ok")
(defipc-interface "nn::pm::detail::IInformationInterface" :services ("pm:info") :fallback "stub_ok")
(defipc-interface "nn::pm::detail::IShellInterface" :services ("pm:shell") :fallback "stub_ok")

(defipc-command "nn::pm::detail::IBootModeInterface" 0 "GetBootMode"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pm::detail::IBootModeInterface" 1 "SetMaintenanceBoot"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pm::detail::IBootModeInterface" 2 "Cmd2"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "19.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pm::detail::IBootModeInterface" 3 "Cmd3"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "19.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pm::detail::IDebugMonitorInterface" 0 "GetJitDebugProcessIdList"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pm::detail::IDebugMonitorInterface" 1 "StartProcess"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pm::detail::IDebugMonitorInterface" 2 "GetProcessId"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pm::detail::IDebugMonitorInterface" 3 "HookToCreateProcess"
  :args ((in-raw (bytes #x8 8)))
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pm::detail::IDebugMonitorInterface" 4 "GetApplicationProcessId"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pm::detail::IDebugMonitorInterface" 5 "HookToCreateApplicationProcess"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pm::detail::IInformationInterface" 0 "GetProgramId"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pm::detail::IInformationInterface" 1 "GetAppletCurrentResourceLimitValues"
  :outs ((out-raw (bytes #x18 8)))
  :unserved t :firmware "14.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pm::detail::IInformationInterface" 2 "GetAppletPeakResourceLimitValues"
  :outs ((out-raw (bytes #x18 8)))
  :unserved t :firmware "14.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pm::detail::IShellInterface" 0 "LaunchProgram"
  :args ((in-raw (bytes #x18 8)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pm::detail::IShellInterface" 1 "TerminateProcess"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pm::detail::IShellInterface" 2 "TerminateProgram"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pm::detail::IShellInterface" 3 "GetProcessEventHandle"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pm::detail::IShellInterface" 4 "GetProcessEventInfo"
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pm::detail::IShellInterface" 5 "NotifyBootFinished"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pm::detail::IShellInterface" 6 "GetApplicationProcessIdForShell"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pm::detail::IShellInterface" 7 "BoostSystemMemoryResourceLimit"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pm::detail::IShellInterface" 8 "BoostApplicationThreadResourceLimit"
  :unserved t :firmware "7.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pm::detail::IShellInterface" 9 "GetBootFinishedEventHandle"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "8.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pm::detail::IShellInterface" 10 "BoostSystemThreadResourceLimit"
  :unserved t :firmware "14.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pm::detail::IShellInterface" 12 "GetProcessId"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "19.0.0+" :layout "ns1/23.0.1")
