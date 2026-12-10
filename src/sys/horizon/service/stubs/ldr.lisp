;;;; ldr.lisp - the IPC declarations of ldr's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::ldr::detail::IDebugMonitorInterface" :services ("ldr:dmnt") :fallback "stub_ok")
(defipc-interface "nn::ldr::detail::IProcessManagerInterface" :services ("ldr:pm") :fallback "stub_ok")
(defipc-interface "nn::ldr::detail::IShellInterface" :fallback "stub_ok")

(defipc-command "nn::ldr::detail::IDebugMonitorInterface" 0 "SetProgramArgument2"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x5))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ldr::detail::IDebugMonitorInterface" 1 "FlushArguments2"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ldr::detail::IDebugMonitorInterface" 2 "GetProcessModuleInfo"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #xA))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ldr::detail::IProcessManagerInterface" 0 "CreateProcess"
  :args ((in-raw (bytes #x10 8)))
  :handles ((handle0 copy))
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ldr::detail::IProcessManagerInterface" 1 "GetProgramInfo"
  :args ((in-raw (bytes #x18 8)))
  :buffers ((buf0 #x1A))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ldr::detail::IProcessManagerInterface" 2 "PinProgram"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ldr::detail::IProcessManagerInterface" 3 "UnpinProgram"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ldr::detail::IProcessManagerInterface" 4 "SetEnabledProgramVerification"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "10.0.0+" :layout "ns1/22.5.0")

(defipc-command "nn::ldr::detail::IShellInterface" 0 "SetProgramArgument"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x5))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ldr::detail::IShellInterface" 1 "FlushArguments"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")
