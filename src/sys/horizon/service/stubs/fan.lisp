;;;; fan.lisp - the IPC declarations of fan's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::fan::detail::IController" :fallback "stub_ok")
(defipc-interface "nn::fan::detail::IManager" :fallback "stub_ok")

(defipc-command "nn::fan::detail::IController" 0 "SetRotationSpeedLevel"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fan::detail::IController" 1 "GetRotationSpeedLevel"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "SetRotationSpeedLevelByDiff 1.0.0-6.2.0; GetRotationSpeedLevel 7.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fan::detail::IController" 2 "GetActualRotationSpeedLevel"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "GetRotationSpeedLevel 1.0.0-6.2.0; GetActualRotationSpeedLevel 7.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fan::detail::IController" 3 "EnableFan"
  :unserved t :firmware "SetRotationRate 1.0.0-6.2.0; EnableFan 7.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fan::detail::IController" 4 "DisableFan"
  :unserved t :firmware "GetRotationRate 1.0.0-6.2.0; DisableFan 7.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fan::detail::IController" 5 "EnableFan_5"
  :unserved t :nosig t :firmware "1.0.0-6.2.0")

(defipc-command "nn::fan::detail::IController" 6 "DisableFan_6"
  :unserved t :nosig t :firmware "1.0.0-6.2.0")

(defipc-command "nn::fan::detail::IController" 7 "GetActualRotationSpeedLevel_7"
  :unserved t :nosig t :firmware "1.0.0-6.2.0")

(defipc-command "nn::fan::detail::IManager" 0 "OpenController"
  :args ((in-raw (bytes #x4 4)))
  :out-objects ((out-obj0 "nn::fan::detail::IController"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fan::detail::IManager" 1 "GetRpm"
  :args ((in-raw (bytes #x4 4)))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "16.0.0+" :layout "ns1/23.0.1")
