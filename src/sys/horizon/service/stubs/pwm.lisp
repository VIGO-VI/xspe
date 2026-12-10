;;;; pwm.lisp - the IPC declarations of pwm's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::pwm::IChannelSession" :fallback "stub_ok")
(defipc-interface "nn::pwm::IManager" :fallback "stub_ok")

(defipc-command "nn::pwm::IChannelSession" 0 "SetPeriod"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pwm::IChannelSession" 1 "GetPeriod"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pwm::IChannelSession" 2 "SetDuty"
  :unserved t :nosig t :firmware "1.0.0-13.2.1")

(defipc-command "nn::pwm::IChannelSession" 3 "GetDuty"
  :unserved t :nosig t :firmware "1.0.0-13.2.1")

(defipc-command "nn::pwm::IChannelSession" 4 "SetEnabled"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pwm::IChannelSession" 5 "GetEnabled"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pwm::IChannelSession" 6 "SetDutyCycle"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pwm::IChannelSession" 7 "GetDutyCycle"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pwm::IManager" 0 "OpenSessionForDev"
  :args ((in-raw (bytes #x4 4)))
  :out-objects ((out-obj0 "nn::pwm::IChannelSession"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pwm::IManager" 1 "OpenSession"
  :args ((in-raw (bytes #x4 4)))
  :out-objects ((out-obj0 "nn::pwm::IChannelSession"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pwm::IManager" 2 "OpenSession2_3"
  :args ((in-raw (bytes #x4 4)))
  :out-objects ((out-obj0 "nn::pwm::IChannelSession"))
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")
