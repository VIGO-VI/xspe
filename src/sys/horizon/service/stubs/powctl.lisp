;;;; powctl.lisp - the IPC declarations of powctl's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::powctl::IPowctlManager" :fallback "stub_ok")
(defipc-interface "nn::powctl::IPowctlSession" :fallback "stub_ok")

(defipc-command "nn::powctl::IPowctlManager" 0 "OpenSession_3"
  :args ((in-raw (bytes #x8 8)))
  :out-objects ((out-obj0 "nn::powctl::IPowctlSession"))
  :unserved t :firmware "0.0.0+" :layout "ns2/23.0.1")

(defipc-command "nn::powctl::IPowctlSession" 0 "GetAlertEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns2/23.0.1")

(defipc-command "nn::powctl::IPowctlSession" 1 "SetAlertEnabled"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns2/23.0.1")

(defipc-command "nn::powctl::IPowctlSession" 2 "GetAlertStatus"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns2/23.0.1")

(defipc-command "nn::powctl::IPowctlSession" 3 "ClearAlertStatus"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns2/23.0.1")

(defipc-command "nn::powctl::IPowctlSession" 4 "Cmd4"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns2/23.0.1")

(defipc-command "nn::powctl::IPowctlSession" 5 "Cmd5"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns2/23.0.1")

(defipc-command "nn::powctl::IPowctlSession" 6 "Cmd6"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns2/23.0.1")

(defipc-command "nn::powctl::IPowctlSession" 7 "Cmd7"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns2/23.0.1")

(defipc-command "nn::powctl::IPowctlSession" 8 "Cmd8"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns2/23.0.1")

(defipc-command "nn::powctl::IPowctlSession" 9 "Cmd9"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns2/23.0.1")

(defipc-command "nn::powctl::IPowctlSession" 10 "Cmd10"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns2/23.0.1")

(defipc-command "nn::powctl::IPowctlSession" 11 "GetChargeType"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns2/23.0.1")

(defipc-command "nn::powctl::IPowctlSession" 12 "SetChargeType"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns2/23.0.1")

(defipc-command "nn::powctl::IPowctlSession" 13 "SetChargeCurrentLimitInMilliAmpere"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns2/23.0.1")

(defipc-command "nn::powctl::IPowctlSession" 14 "GetChargeVoltageLimitInMilliVolt"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns2/23.0.1")

(defipc-command "nn::powctl::IPowctlSession" 15 "SetChargeVoltageLimitInMilliVolt"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns2/23.0.1")

(defipc-command "nn::powctl::IPowctlSession" 16 "SetChargeConfig"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns2/23.0.1")

(defipc-command "nn::powctl::IPowctlSession" 17 "GetHiZ"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns2/23.0.1")

(defipc-command "nn::powctl::IPowctlSession" 18 "SetHiZ"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns2/23.0.1")

(defipc-command "nn::powctl::IPowctlSession" 19 "GetAverageChargeCurrentInMilliAmpere"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns2/23.0.1")

(defipc-command "nn::powctl::IPowctlSession" 20 "GetChargeCurrentInMilliAmpere"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns2/23.0.1")

(defipc-command "nn::powctl::IPowctlSession" 21 "Cmd21"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns2/23.0.1")

(defipc-command "nn::powctl::IPowctlSession" 22 "Cmd22"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns2/23.0.1")

(defipc-command "nn::powctl::IPowctlSession" 23 "Cmd23"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns2/23.0.1")

(defipc-command "nn::powctl::IPowctlSession" 24 "Cmd24"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns2/23.0.1")

(defipc-command "nn::powctl::IPowctlSession" 25 "GetParameter"
  :buffers ((buf0 #x22))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns2/23.0.1")

(defipc-command "nn::powctl::IPowctlSession" 26 "SetParameter"
  :buffers ((buf0 #x21))
  :unserved t :firmware "0.0.0+" :layout "ns2/23.0.1")

(defipc-command "nn::powctl::IPowctlSession" 27 "Cmd27"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns2/23.0.1")

(defipc-command "nn::powctl::IPowctlSession" 28 "Cmd28"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns2/23.0.1")

(defipc-command "nn::powctl::IPowctlSession" 29 "Cmd29"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns2/23.0.1")

(defipc-command "nn::powctl::IPowctlSession" 30 "Cmd30"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns2/23.0.1")

(defipc-command "nn::powctl::IPowctlSession" 31 "Cmd31"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns2/23.0.1")

(defipc-command "nn::powctl::IPowctlSession" 32 "Cmd32"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns2/23.0.1")

(defipc-command "nn::powctl::IPowctlSession" 33 "Cmd33"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns2/23.0.1")

(defipc-command "nn::powctl::IPowctlSession" 34 "Cmd34"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns2/23.0.1")

(defipc-command "nn::powctl::IPowctlSession" 35 "Cmd35"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns2/23.0.1")

(defipc-command "nn::powctl::IPowctlSession" 36 "Cmd36"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns2/23.0.1")

(defipc-command "nn::powctl::IPowctlSession" 37 "Cmd37"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns2/23.0.1")

(defipc-command "nn::powctl::IPowctlSession" 38 "Cmd38"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns2/23.0.1")

(defipc-command "nn::powctl::IPowctlSession" 39 "Cmd39"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns2/23.0.1")

(defipc-command "nn::powctl::IPowctlSession" 40 "GetAverageBatteryVoltageInMilliVolt"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns2/23.0.1")

(defipc-command "nn::powctl::IPowctlSession" 41 "SetBatteryVoltageAlertMinInMilliVolt"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns2/23.0.1")

(defipc-command "nn::powctl::IPowctlSession" 42 "SetBatteryVoltageAlertMaxInMilliVolt"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns2/23.0.1")

(defipc-command "nn::powctl::IPowctlSession" 43 "GetWatchdogTimerEnabled"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns2/23.0.1")

(defipc-command "nn::powctl::IPowctlSession" 44 "SetWatchdogTimerEnabled"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns2/23.0.1")

(defipc-command "nn::powctl::IPowctlSession" 45 "SetWatchdogTimerPeriod"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns2/23.0.1")

(defipc-command "nn::powctl::IPowctlSession" 46 "ResetWatchdogTimer"
  :unserved t :firmware "0.0.0+" :layout "ns2/23.0.1")

(defipc-command "nn::powctl::IPowctlSession" 47 "Cmd47"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns2/23.0.1")

(defipc-command "nn::powctl::IPowctlSession" 48 "Cmd48"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns2/23.0.1")

(defipc-command "nn::powctl::IPowctlSession" 49 "GetBatteryVoltageInMilliVolt"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns2/23.0.1")

(defipc-command "nn::powctl::IPowctlSession" 50 "GetAverageVoltageTimeConstant"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns2/23.0.1")

(defipc-command "nn::powctl::IPowctlSession" 51 "GetChargeCurrentLimitInMilliAmpere"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns2/23.0.1")

(defipc-command "nn::powctl::IPowctlSession" 52 "Cmd52"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns2/23.0.1")

(defipc-command "nn::powctl::IPowctlSession" 53 "Cmd53"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns2/23.0.1")

(defipc-command "nn::powctl::IPowctlSession" 54 "GetVfOcvInMilliVolt"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns2/23.0.1")

(defipc-command "nn::powctl::IPowctlSession" 55 "Cmd55"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns2/23.0.1")

(defipc-command "nn::powctl::IPowctlSession" 56 "Cmd56"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns2/23.0.1")
