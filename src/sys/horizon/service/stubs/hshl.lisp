;;;; hshl.lisp - the IPC declarations of hshl's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::hshl::IBridgeSession" :fallback "stub_ok")
(defipc-interface "nn::hshl::IChargeSession" :fallback "stub_ok")
(defipc-interface "nn::hshl::IChargeSetterSession" :fallback "stub_ok")
(defipc-interface "nn::hshl::IClockSession" :fallback "stub_ok")
(defipc-interface "nn::hshl::IManager" :services ("hshl:sys") :fallback "stub_ok")
(defipc-interface "nn::hshl::ISetterManager" :services ("hshl:set") :fallback "stub_ok")
(defipc-interface "nn::hshl::IThermalSession" :fallback "stub_ok")
(defipc-interface "nn::hshl::IThermalSetterSession" :fallback "stub_ok")
(defipc-interface "nn::hshl::IVsysVoltageSession" :fallback "stub_ok")

(defipc-command "nn::hshl::IBridgeSession" 0 "GetStateChangeEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::hshl::IChargeSession" 0 "GetStateChangeEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::hshl::IChargeSession" 1 "SetStateChangeSet"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::hshl::IChargeSetterSession" 0 "SetBatteryPercentage"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::hshl::IChargeSetterSession" 1 "SetRawBatteryPercentage"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::hshl::IChargeSetterSession" 2 "SetChargerType"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::hshl::IChargeSetterSession" 3 "SetBatteryVoltageLevel"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::hshl::IChargeSetterSession" 4 "Cmd4"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "18.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::hshl::IChargeSetterSession" 5 "Cmd5"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "19.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::hshl::IChargeSetterSession" 6 "Cmd6"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::hshl::IChargeSetterSession" 7 "Cmd7"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::hshl::IClockSession" 0 "GetStateChangeEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::hshl::IManager" 0 "GetBatteryPercentage"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::hshl::IManager" 1 "GetChargerType"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::hshl::IManager" 2 "OpenChargeSession"
  :out-objects ((out-obj0 "nn::hshl::IChargeSession"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::hshl::IManager" 3 "GetRawBatteryPercentage"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::hshl::IManager" 4 "GetBatteryVoltageLevel"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::hshl::IManager" 5 "OpenThermalSession"
  :out-objects ((out-obj0 "nn::hshl::IThermalSession"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::hshl::IManager" 6 "GetAbnormalTemperatureSet"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::hshl::IManager" 7 "OpenClockSession"
  :args ((in-raw (bytes #x4 4)))
  :out-objects ((out-obj0 "nn::hshl::IClockSession"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::hshl::IManager" 8 "GetClockRate"
  :args ((in-raw (bytes #x4 4)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::hshl::IManager" 9 "OpenBridgeSession"
  :out-objects ((out-obj0 "nn::hshl::IBridgeSession"))
  :unserved t :firmware "17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::hshl::IManager" 10 "GetBridgePowerSupply"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::hshl::IManager" 11 "OpenVsysVoltageSession"
  :out-objects ((out-obj0 "nn::hshl::IVsysVoltageSession"))
  :unserved t :firmware "18.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::hshl::IManager" 12 "GetIsBatteryEnoughForFullAwake"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "18.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::hshl::IManager" 13 "GetIsCharging"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "19.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::hshl::IManager" 14 "Cmd14"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::hshl::IManager" 15 "Cmd15"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::hshl::ISetterManager" 0 "OpenChargeSession_2"
  :args ((in-raw (bytes #x4 4)))
  :out-objects ((out-obj0 "nn::hshl::IChargeSetterSession"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::hshl::ISetterManager" 1 "OpenThermalSession_2"
  :args ((in-raw (bytes #x4 4)))
  :out-objects ((out-obj0 "nn::hshl::IThermalSetterSession"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::hshl::ISetterManager" 2 "SetClockRate"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::hshl::ISetterManager" 3 "SetBridgePowerSupply"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::hshl::ISetterManager" 4 "Cmd4"
  :unserved t :firmware "18.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::hshl::ISetterManager" 5 "Cmd5"
  :unserved t :firmware "18.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::hshl::IThermalSession" 0 "GetAbnormalTemperatureEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::hshl::IThermalSession" 1 "SetAbnormalTemperatureEventMask"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::hshl::IThermalSetterSession" 0 "SetAbnormalTemperatureSet"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::hshl::IVsysVoltageSession" 0 "GetStateChangeEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")
