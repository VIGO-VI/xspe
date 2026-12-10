;;;; tc.lisp - the IPC declarations of tc's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::tc::IManager" :fallback "stub_ok")

(defipc-command "nn::tc::IManager" 0 "SetOperationMode"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::tc::IManager" 1 "GetThermalEvent"
  :unserved t :nosig t :firmware "1.0.0-10.2.0")

(defipc-command "nn::tc::IManager" 2 "IsActionAllowed"
  :args ((in-raw (bytes #x4 4)))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::tc::IManager" 3 "EnableVirtualTemperature"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::tc::IManager" 4 "DisableVirtualTemperature"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::tc::IManager" 5 "SetVirtualTemperature"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::tc::IManager" 6 "EnableFanControl"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::tc::IManager" 7 "DisableFanControl"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::tc::IManager" 8 "IsFanControlEnabled"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::tc::IManager" 9 "GetSkinTemperatureMilliC"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::tc::IManager" 10 "LoadAndApplySettings"
  :unserved t :firmware "11.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::tc::IManager" 11 "Cmd11"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::tc::IManager" 12 "Cmd12"
  :outs ((out-raw (bytes #x20 8)))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::tc::IManager" 13 "Cmd13"
  :outs ((out-raw (bytes #x70 8)))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")
