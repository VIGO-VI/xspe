;;;; psm.lisp - the IPC declarations of psm's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::psm::IPsmManufactureServer" :services ("psm:manu") :fallback "stub_ok")

(defipc-command "nn::psm::IPsmManufactureServer" 0 "EnableVdd50StateControl"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::psm::IPsmManufactureServer" 1 "DisableVdd50StateControl"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::psm::IPsmManufactureServer" 2 "SetVdd50State"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::psm::IPsmServer" 2 "EnableBatteryCharging"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::psm::IPsmServer" 3 "DisableBatteryCharging"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::psm::IPsmServer" 6 "ReleaseControllerPowerSupply"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::psm::IPsmServer" 8 "EnableEnoughPowerChargeEmulation"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::psm::IPsmServer" 9 "DisableEnoughPowerChargeEmulation"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::psm::IPsmServer" 10 "EnableFastBatteryCharging"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::psm::IPsmServer" 11 "DisableFastBatteryCharging"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::psm::IPsmServer" 12 "GetBatteryVoltageState"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::psm::IPsmServer" 13 "GetRawBatteryChargePercentage"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::psm::IPsmServer" 14 "IsEnoughPowerSupplied"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::psm::IPsmServer" 15 "GetBatteryAgePercentage"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::psm::IPsmServer" 16 "GetBatteryChargeInfoEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::psm::IPsmServer" 17 "GetBatteryChargeInfoFields"
  :outs ((out-raw (bytes #x54 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::psm::IPsmServer" 18 "GetBatteryChargeCalibratedEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::psm::IPsmServer" 19 "Cmd19"
  :unserved t :firmware "18.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::psm::IPsmServer" 20 "Cmd20"
  :unserved t :firmware "18.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::psm::IPsmServer" 21 "Cmd21"
  :unserved t :nosig t :firmware "19.0.0-19.0.1")

(defipc-command "nn::psm::IPsmServer" 22 "Cmd22"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "19.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::psm::IPsmServer" 23 "Cmd23"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "19.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::psm::IPsmServer" 24 "Cmd24"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "20.0.0+" :layout "ns1/22.5.0")

(defipc-command "nn::psm::IPsmServer" 25 "Cmd25"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "21.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::psm::IPsmServer" 26 "Cmd26"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "21.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::psm::IPsmServer" 27 "Cmd27"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "21.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::psm::IPsmSession" 1 "UnbindStateChangeEvent"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::psm::IPsmSession" 2 "SetChargerTypeChangeEventEnabled"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::psm::IPsmSession" 3 "SetPowerSupplyChangeEventEnabled"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::psm::IPsmSession" 4 "SetBatteryVoltageStateChangeEventEnabled"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::psm::IPsmSession" 5 "Cmd5"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "20.0.0+" :layout "ns1/22.5.0")
