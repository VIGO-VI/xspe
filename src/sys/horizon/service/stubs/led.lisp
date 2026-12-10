;;;; led.lisp - the IPC declarations of led's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::led::detail::IController" :fallback "stub_ok")
(defipc-interface "nn::led::detail::IManager" :fallback "stub_ok")

(defipc-command "nn::led::detail::IController" 0 "StartLighting"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::led::detail::IController" 1 "StopLighting"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::led::detail::IController" 2 "SetLightingMode"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::led::detail::IController" 3 "GetLightingMode"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::led::detail::IController" 4 "IsLighting"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::led::detail::IController" 5 "SetRisingTime"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::led::detail::IController" 6 "GetRisingTime"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::led::detail::IController" 7 "SetFallingTime"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::led::detail::IController" 8 "GetFallingTime"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::led::detail::IController" 9 "SetPeakTime"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::led::detail::IController" 10 "GetPeakTime"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::led::detail::IController" 11 "SetPulseInterval"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::led::detail::IController" 12 "GetPulseInterval"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::led::detail::IController" 13 "SetPulseCount"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::led::detail::IController" 14 "GetPulseCount"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::led::detail::IController" 15 "GetMaxPulseCount"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::led::detail::IController" 16 "SetBreathInterval"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::led::detail::IController" 17 "GetBreathInterval"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::led::detail::IController" 18 "SetConstantBrightness"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::led::detail::IController" 19 "GetConstantBrightness"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::led::detail::IController" 20 "GetBreathingStatus"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "RegisterPwmChannel 8.1.1-9.2.0; GetBreathingStatus 10.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::led::detail::IController" 21 "UnregisterPwmChannel"
  :unserved t :firmware "8.1.1-9.2.0" :layout "ns1/23.0.1")

(defipc-command "nn::led::detail::IManager" 0 "OpenController"
  :args ((in-raw (bytes #x4 4)))
  :out-objects ((out-obj0 "nn::led::detail::IController"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")
