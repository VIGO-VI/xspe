;;;; rtc.lisp - the IPC declarations of rtc's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::rtc::IRtcManager" :fallback "stub_ok")

(defipc-command "nn::rtc::IRtcManager" 0 "GetTimeInSeconds"
  :args ((in-raw (bytes #x4 4)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::rtc::IRtcManager" 1 "SetTimeInSeconds"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::rtc::IRtcManager" 2 "SetResetOnShutdown"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::rtc::IRtcManager" 3 "GetResetDetected"
  :args ((in-raw (bytes #x4 4)))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::rtc::IRtcManager" 4 "ClearResetDetected"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::rtc::IRtcManager" 10 "EnableAlarm"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "10.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::rtc::IRtcManager" 11 "DisableRtcAlarm"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "10.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::rtc::IRtcManager" 12 "Cmd12"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "18.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::rtc::IRtcManager" 13 "Cmd13"
  :args ((in-raw (bytes #x4 4)))
  :outs ((out-raw (bytes #x2 2)))
  :unserved t :firmware "18.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::rtc::IRtcManager" 14 "Cmd14"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x22))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "21.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::rtc::IRtcManager" 15 "Cmd15"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "21.0.0+" :layout "ns1/23.0.1")
