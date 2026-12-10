;;;; lm.lisp - the IPC declarations of lm's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::lm::IDevNotificationReceiver" :fallback "stub_ok")
(defipc-interface "nn::lm::ILogGetter" :services ("lm:get") :fallback "stub_ok")

(defipc-command "nn::lm::IDevNotificationReceiver" 0 "GetReceiveEvent"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::lm::IDevNotificationReceiver" 1 "Receive"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::lm::ILogGetter" 0 "StartLogging"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::lm::ILogGetter" 1 "StopLogging"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::lm::ILogGetter" 2 "GetLog"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::lm::ILogGetter" 100 "CreateDevNotificationReceiver"
  :unserved t :nosig t :firmware "20.0.0+")

(defipc-command "nn::lm::ILogger" 1 "SetDestination"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lm::ILogger" 2 "TransmitHashedLog"
  :buffers ((buf0 #x21))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lm::ILogger" 3 "DevNotify"
  :args ((in-raw (bytes #x28 8)))
  :buffers ((buf0 #x21))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")
