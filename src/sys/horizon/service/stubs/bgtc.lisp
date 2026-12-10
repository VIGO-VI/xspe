;;;; bgtc.lisp - the IPC declarations of bgtc's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::bgtc::IStateControlService" :services ("bgtc:sc") :fallback "stub_ok")
(defipc-interface "nn::bgtc::ITaskService" :services ("bgtc:t") :fallback "stub_ok")

(defipc-command "nn::bgtc::IStateControlService" 1 "GetState"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bgtc::IStateControlService" 2 "GetStateChangedEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bgtc::IStateControlService" 3 "NotifyEnteringHalfAwake"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bgtc::IStateControlService" 4 "NotifyLeavingHalfAwake"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bgtc::IStateControlService" 5 "SetIsUsingSleepUnsupportedDevices"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bgtc::ITaskService" 1 "NotifyTaskStarting"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bgtc::ITaskService" 2 "NotifyTaskFinished"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bgtc::ITaskService" 3 "GetTriggerEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bgtc::ITaskService" 4 "IsInHalfAwake"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bgtc::ITaskService" 5 "NotifyClientName"
  :buffers ((buf0 #x9))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bgtc::ITaskService" 6 "IsInFullAwake"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bgtc::ITaskService" 11 "ScheduleTask"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bgtc::ITaskService" 12 "GetScheduledTaskInterval"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bgtc::ITaskService" 13 "UnscheduleTask"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bgtc::ITaskService" 14 "GetScheduleEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bgtc::ITaskService" 15 "SchedulePeriodicTask"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bgtc::ITaskService" 16 "ScheduleStrictTask"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "9.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bgtc::ITaskService" 100 "CreateTaskService"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::bgtc::ITaskService" 101 "GetOperationMode"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bgtc::ITaskService" 102 "WillDisconnectNetworkWhenEnteringSleep"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bgtc::ITaskService" 103 "WillStayHalfAwakeInsteadSleep"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bgtc::ITaskService" 200 "EnableStayHalfAwake"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "12.0.0+" :layout "ns1/23.0.1")
