;;;; sasbus.lisp - the IPC declarations of sasbus's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::sasbus::IManager" :fallback "stub_ok")
(defipc-interface "nn::sasbus::ISession" :fallback "stub_ok")

(defipc-command "nn::sasbus::IManager" 0 "OpenSession_4"
  :args ((in-raw (bytes #x4 4)))
  :out-objects ((out-obj0 "nn::sasbus::ISession"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::sasbus::ISession" 0 "Send_3"
  :args ((in-raw (bytes #x1 1)))
  :buffers ((buf0 #x21))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::sasbus::ISession" 1 "Receive_3"
  :args ((in-raw (bytes #x1 1)))
  :buffers ((buf0 #x22))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::sasbus::ISession" 2 "StartPeriodicReceiveMode"
  :args ((in-raw (bytes #x18 8)))
  :handles ((handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::sasbus::ISession" 3 "StopPeriodicReceiveMode"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::sasbus::ISession" 4 "Cmd4"
  :args ((in-raw (bytes #x10 8)))
  :handles ((handle0 copy))
  :unserved t :firmware "19.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::sasbus::ISession" 5 "Cmd5"
  :unserved t :firmware "19.0.0+" :layout "ns1/23.0.1")
