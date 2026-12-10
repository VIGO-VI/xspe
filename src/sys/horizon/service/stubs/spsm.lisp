;;;; spsm.lisp - the IPC declarations of spsm's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::spsm::detail::IPowerStateInterface" :fallback "stub_ok")

(defipc-command "nn::spsm::detail::IPowerStateInterface" 0 "GetCurrentState"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "GetCurrentState 0.0.0+; GetCurrentState 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spsm::detail::IPowerStateInterface" 1 "EnterSleep"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "EnterSleep 0.0.0+; EnterSleep 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spsm::detail::IPowerStateInterface" 2 "GetLastWakeReason"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "GetLastWakeReason 0.0.0+; GetLastWakeReason 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spsm::detail::IPowerStateInterface" 3 "Shutdown"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "Shutdown 0.0.0+; Shutdown 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spsm::detail::IPowerStateInterface" 4 "GetNotificationMessageEventHandle"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "GetNotificationMessageEventHandle 0.0.0+; GetNotificationMessageEventHandle 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spsm::detail::IPowerStateInterface" 5 "ReceiveNotificationMessage"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "ReceiveNotificationMessage 0.0.0+; ReceiveNotificationMessage 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spsm::detail::IPowerStateInterface" 6 "AnalyzeLogForLastSleepWakeSequence"
  :outs ((out-raw (bytes #x50 8)))
  :unserved t :firmware "AnalyzeLogForLastSleepWakeSequence 0.0.0+; AnalyzeLogForLastSleepWakeSequence 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spsm::detail::IPowerStateInterface" 7 "ResetEventLog"
  :unserved t :firmware "ResetEventLog 0.0.0+; ResetEventLog 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spsm::detail::IPowerStateInterface" 8 "AnalyzePerformanceLogForLastSleepWakeSequence"
  :buffers ((buf0 #x6))
  :unserved t :firmware "AnalyzePerformanceLogForLastSleepWakeSequence 0.0.0+; AnalyzePerformanceLogForLastSleepWakeSequence 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spsm::detail::IPowerStateInterface" 9 "ChangeHomeButtonLongPressingTime"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "ChangeHomeButtonLongPressingTime 0.0.0+; ChangeHomeButtonLongPressingTime 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spsm::detail::IPowerStateInterface" 10 "PutErrorState"
  :unserved t :firmware "PutErrorState 0.0.0+; PutErrorState 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spsm::detail::IPowerStateInterface" 11 "InvalidateCurrentHomeButtonPressing"
  :unserved t :nosig t :firmware "InvalidateCurrentHomeButtonPressing 1.0.0-3.0.2; InvalidateCurrentHomeButtonPressing 1.0.0-3.0.2")

(defipc-command "nn::spsm::detail::IPowerStateInterface" 12 "EmulatePowerButtonPressedBriefly"
  :unserved t :firmware "17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spsm::detail::IPowerStateInterface" 13 "EmulatePowerButtonPressedFor7Sec"
  :unserved t :firmware "17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spsm::detail::IPowerStateInterface" 14 "SetAlwaysRebootFlag"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spsm::detail::IPowerStateInterface" 15 "SetWakeReasonOverride"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "18.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spsm::detail::IPowerStateInterface" 16 "SetWakeupAlarm"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "18.0.0+" :layout "ns1/23.0.1")
