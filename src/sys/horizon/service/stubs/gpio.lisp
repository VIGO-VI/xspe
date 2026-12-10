;;;; gpio.lisp - the IPC declarations of gpio's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::gpio::IManager" :fallback "stub_ok")
(defipc-interface "nn::gpio::IPadSession" :fallback "stub_ok")

(defipc-command "nn::gpio::IManager" 0 "OpenSessionForDevDeprecated"
  :args ((in-raw (bytes #x4 4)))
  :out-objects ((out-obj0 "nn::gpio::IPadSession"))
  :unserved t :firmware "OpenSessionForDev 1.0.0-4.1.0; OpenSessionForDevDeprecated 5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::gpio::IManager" 1 "OpenSessionDeprecated"
  :args ((in-raw (bytes #x4 4)))
  :out-objects ((out-obj0 "nn::gpio::IPadSession"))
  :unserved t :firmware "OpenSession 1.0.0-4.1.0; OpenSessionDeprecated 5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::gpio::IManager" 2 "OpenSessionForTestDeprecated"
  :args ((in-raw (bytes #x4 4)))
  :out-objects ((out-obj0 "nn::gpio::IPadSession"))
  :unserved t :firmware "OpenSessionForTest 1.0.0-4.1.0; OpenSessionForTestDeprecated 5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::gpio::IManager" 3 "IsWakeEventActiveDeprecated"
  :unserved t :nosig t :firmware "IsWakeEventActive 1.0.0-4.1.0; IsWakeEventActiveDeprecated 5.0.0-6.2.0")

(defipc-command "nn::gpio::IManager" 4 "GetWakeEventActiveFlagSetDeprecated"
  :unserved t :nosig t :firmware "GetWakeEventActiveFlagSet 1.0.0-4.1.0; GetWakeEventActiveFlagSetDeprecated 5.0.0-6.2.0")

(defipc-command "nn::gpio::IManager" 5 "SetWakeEventActiveFlagSetForDebugDeprecated"
  :unserved t :nosig t :firmware "SetWakeEventActiveFlagSetForDebug 1.0.0-4.1.0; SetWakeEventActiveFlagSetForDebugDeprecated 5.0.0-6.2.0")

(defipc-command "nn::gpio::IManager" 6 "SetWakePinDebugMode"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::gpio::IManager" 7 "OpenSession"
  :args ((in-raw (bytes #x8 8)))
  :out-objects ((out-obj0 "nn::gpio::IPadSession"))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::gpio::IManager" 8 "IsWakeEventActive"
  :args ((in-raw (bytes #x4 4)))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::gpio::IManager" 9 "SetWakeEventActiveFlagSetForDebug"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::gpio::IManager" 10 "DumpStateForDebug"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::gpio::IPadSession" 0 "SetDirectionDeprecated"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "SetDirection 1.0.0-11.0.1; SetDirectionDeprecated 12.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::gpio::IPadSession" 1 "GetDirection"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::gpio::IPadSession" 2 "SetInterruptMode"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::gpio::IPadSession" 3 "GetInterruptMode"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::gpio::IPadSession" 4 "SetInterruptEnable"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::gpio::IPadSession" 5 "GetInterruptEnable"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::gpio::IPadSession" 6 "GetInterruptStatus"
  :unserved t :nosig t :firmware "1.0.0-16.1.0")

(defipc-command "nn::gpio::IPadSession" 7 "ClearInterruptStatus"
  :unserved t :nosig t :firmware "1.0.0-16.1.0")

(defipc-command "nn::gpio::IPadSession" 8 "SetValue"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::gpio::IPadSession" 9 "GetValue"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::gpio::IPadSession" 10 "BindInterrupt"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::gpio::IPadSession" 11 "UnbindInterrupt"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::gpio::IPadSession" 12 "SetDebounceEnabled"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::gpio::IPadSession" 13 "GetDebounceEnabled"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::gpio::IPadSession" 14 "SetDebounceTime"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::gpio::IPadSession" 15 "GetDebounceTime"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::gpio::IPadSession" 16 "SetValueForSleepState"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::gpio::IPadSession" 17 "GetMaxDebounceTime"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::gpio::IPadSession" 18 "SetDirectionInput"
  :unserved t :firmware "12.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::gpio::IPadSession" 19 "SetDirectionOutput"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "12.0.0+" :layout "ns1/23.0.1")
