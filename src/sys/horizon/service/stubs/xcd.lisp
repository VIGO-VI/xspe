;;;; xcd.lisp - the IPC declarations of xcd's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::xcd::detail::ISystemServer" :services ("xcd:sys") :fallback "stub_ok")

(defipc-command "nn::xcd::detail::ISystemServer" 0 "GetDataFormat"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::xcd::detail::ISystemServer" 1 "SetDataFormat"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::xcd::detail::ISystemServer" 2 "GetMcuState"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::xcd::detail::ISystemServer" 3 "SetMcuState"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::xcd::detail::ISystemServer" 4 "GetMcuVersionForNfc"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::xcd::detail::ISystemServer" 5 "CheckNfcDevicePower"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::xcd::detail::ISystemServer" 6 "SetMcuStateImmediate"
  :unserved t :nosig t :firmware "5.0.0+")

(defipc-command "nn::xcd::detail::ISystemServer" 10 "SetNfcEvent"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::xcd::detail::ISystemServer" 11 "GetNfcInfo"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::xcd::detail::ISystemServer" 12 "StartNfcDiscovery"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::xcd::detail::ISystemServer" 13 "StopNfcDiscovery"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::xcd::detail::ISystemServer" 14 "StartNtagRead"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::xcd::detail::ISystemServer" 15 "StartNtagWrite"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::xcd::detail::ISystemServer" 16 "SendNfcRawData"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::xcd::detail::ISystemServer" 17 "RegisterMifareKey"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::xcd::detail::ISystemServer" 18 "ClearMifareKey"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::xcd::detail::ISystemServer" 19 "StartMifareRead"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::xcd::detail::ISystemServer" 20 "StartMifareWrite"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::xcd::detail::ISystemServer" 101 "GetAwakeTriggerReasonForLeftRail"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::xcd::detail::ISystemServer" 102 "GetAwakeTriggerReasonForRightRail"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::xcd::detail::ISystemServer" 103 "GetAwakeTriggerBatteryLevelTransitionForLeftRail"
  :outs ((out-raw (bytes #x3 1)))
  :unserved t :firmware "10.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::xcd::detail::ISystemServer" 104 "GetAwakeTriggerBatteryLevelTransitionForRightRail"
  :outs ((out-raw (bytes #x3 1)))
  :unserved t :firmware "10.0.0+" :layout "ns1/23.0.1")
