;;;; regulato.lisp - the IPC declarations of regulator's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::regulator::IRegulatorManager" :fallback "stub_ok")
(defipc-interface "nn::regulator::IRegulatorSession" :fallback "stub_ok")

(defipc-command "nn::regulator::IRegulatorManager" 0 "OpenSession_2"
  :args ((in-raw (bytes #x4 4)))
  :out-objects ((out-obj0 "nn::regulator::IRegulatorSession"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::regulator::IRegulatorManager" 1 "GetRegulatorStateTable"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x22))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::regulator::IRegulatorManager" 2 "GetRegulatorStateTableUpdateEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::regulator::IRegulatorManager" 3 "GetRegulatorStateTableCount"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::regulator::IRegulatorSession" 0 "RequestOutput"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::regulator::IRegulatorSession" 1 "CancelOutputRequest"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::regulator::IRegulatorSession" 2 "IsOutputEnabled"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::regulator::IRegulatorSession" 3 "GetVoltageRangeInMicroVolt"
  :outs ((out-raw (bytes #xC 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::regulator::IRegulatorSession" 4 "GetVoltageInMicroVolt"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::regulator::IRegulatorSession" 5 "RequestVoltageInMicroVolt"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::regulator::IRegulatorSession" 6 "CancelVoltageRequest"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::regulator::IRegulatorSession" 7 "GetMinimumOffStateHoldTime"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "13.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::regulator::IRegulatorSession" 8 "RequestMinimumOffStateHoldTime"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "13.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::regulator::IRegulatorSession" 9 "CancelMinimumOffStateHoldTimeRequest"
  :unserved t :firmware "13.0.0+" :layout "ns1/23.0.1")
