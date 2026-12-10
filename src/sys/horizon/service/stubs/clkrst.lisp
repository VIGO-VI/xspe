;;;; clkrst.lisp - the IPC declarations of clkrst's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::clkrst::IArbitrationManager" :services ("clkrst:a") :fallback "stub_ok")
(defipc-interface "nn::clkrst::IClkrstManager" :fallback "stub_ok")
(defipc-interface "nn::clkrst::IClkrstSession" :fallback "stub_ok")
(defipc-interface "nn::clkrst::IImmediateManager" :fallback "stub_ok")

(defipc-command "nn::clkrst::IArbitrationManager" 0 "ReleaseControl_2"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::clkrst::IClkrstManager" 0 "OpenSession"
  :args ((in-raw (bytes #x8 8)))
  :out-objects ((out-obj0 "nn::clkrst::IClkrstSession"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::clkrst::IClkrstManager" 1 "GetTemperatureThresholds"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x22))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::clkrst::IClkrstManager" 2 "NotifyTemperature"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::clkrst::IClkrstManager" 3 "GetClkrstStateTable"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x22))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::clkrst::IClkrstManager" 4 "GetClkrstStateTableUpdateEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::clkrst::IClkrstManager" 5 "GetClkrstStateTableCount"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::clkrst::IClkrstManager" 6 "PrintClockTree"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::clkrst::IClkrstSession" 0 "EnableClock"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::clkrst::IClkrstSession" 1 "DisableClock"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::clkrst::IClkrstSession" 2 "AssertReset"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::clkrst::IClkrstSession" 3 "DeassertReset"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::clkrst::IClkrstSession" 4 "EnablePower"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::clkrst::IClkrstSession" 5 "DisablePower"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::clkrst::IClkrstSession" 6 "GetModuleState"
  :outs ((out-raw (bytes #xC 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::clkrst::IClkrstSession" 7 "SetClockRate"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::clkrst::IClkrstSession" 8 "GetClockRate"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::clkrst::IClkrstSession" 9 "SetMinimumVoltageClockRate"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::clkrst::IClkrstSession" 10 "GetPossibleClockRates"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x22))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::clkrst::IClkrstSession" 11 "GetDvfsTable"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x22) (buf1 #x22))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::clkrst::IClkrstSession" 12 "IsParentClock"
  :args ((in-raw (bytes #x4 4)))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "14.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::clkrst::IClkrstSession" 13 "SetParentClock"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "14.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::clkrst::IClkrstSession" 14 "Cmd14"
  :unserved t :firmware "18.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::clkrst::IClkrstSession" 15 "Cmd15"
  :unserved t :firmware "18.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::clkrst::IImmediateManager" 0 "OpenSession"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::clkrst::IImmediateManager" 1 "GetTemperatureThresholds"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::clkrst::IImmediateManager" 2 "NotifyTemperature"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::clkrst::IImmediateManager" 3 "GetClkrstStateTable"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::clkrst::IImmediateManager" 4 "GetClkrstStateTableUpdateEvent"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::clkrst::IImmediateManager" 5 "GetClkrstStateTableCount"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::clkrst::IImmediateManager" 6 "PrintClockTree"
  :unserved t :nosig t :firmware "0.0.0+")
