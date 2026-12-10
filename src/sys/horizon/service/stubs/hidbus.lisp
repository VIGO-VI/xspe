;;;; hidbus.lisp - the IPC declarations of hidbus's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::hidbus::IHidbusServer" :fallback "stub_ok")
(defipc-interface "nn::hidbus::IHidbusSystemServer" :fallback "stub_ok")

(defipc-command "nn::hidbus::IHidbusServer" 1 "GetBusHandle"
  :args ((in-raw (bytes #x18 8)))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::hidbus::IHidbusServer" 2 "IsExternalDeviceConnected"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::hidbus::IHidbusServer" 3 "Initialize"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::hidbus::IHidbusServer" 4 "Finalize"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::hidbus::IHidbusServer" 5 "EnableExternalDevice"
  :args ((in-raw (bytes #x20 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::hidbus::IHidbusServer" 6 "GetExternalDeviceId"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::hidbus::IHidbusServer" 7 "SendCommandAsync"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x21))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::hidbus::IHidbusServer" 8 "GetSendCommandAsynceResult"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x22))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::hidbus::IHidbusServer" 9 "SetEventForSendCommandAsycResult"
  :args ((in-raw (bytes #x8 8)))
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::hidbus::IHidbusServer" 10 "GetSharedMemoryHandle"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::hidbus::IHidbusServer" 11 "EnableJoyPollingReceiveMode"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x21))
  :handles ((handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::hidbus::IHidbusServer" 12 "DisableJoyPollingReceiveMode"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::hidbus::IHidbusServer" 13 "GetPollingData"
  :unserved t :nosig t :firmware "5.0.0-6.2.0")

(defipc-command "nn::hidbus::IHidbusServer" 14 "SetStatusManagerType"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::hidbus::IHidbusSystemServer" 500 "SetAppletResourceUserId"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::hidbus::IHidbusSystemServer" 501 "RegisterAppletResourceUserId"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::hidbus::IHidbusSystemServer" 502 "UnregisterAppletResourceUserId"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")
