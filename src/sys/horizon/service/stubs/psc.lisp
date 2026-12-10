;;;; psc.lisp - the IPC declarations of psc's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::psc::sf::IPmControl" :services ("psc:c") :fallback "stub_ok")
(defipc-interface "nn::psc::sf::IPmModule" :fallback "stub_ok")
(defipc-interface "nn::psc::sf::IPmService" :services ("psc:m") :fallback "stub_ok")
(defipc-interface "nn::psc::sf::IPmStateLock" :services ("psc:l") :fallback "stub_ok")

(defipc-command "nn::psc::sf::IPmControl" 0 "Initialize"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::psc::sf::IPmControl" 1 "DispatchRequest"
  :args ((in-raw (bytes #xC 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::psc::sf::IPmControl" 2 "GetResult"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::psc::sf::IPmControl" 3 "GetState"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::psc::sf::IPmControl" 4 "Cancel"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::psc::sf::IPmControl" 5 "PrintModuleInformation"
  :unserved t :nosig t :firmware "1.0.0-6.2.0")

(defipc-command "nn::psc::sf::IPmControl" 6 "GetModuleInformation"
  :buffers ((buf0 #x6) (buf1 #x6))
  :outs ((out-raw (bytes #x28 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::psc::sf::IPmControl" 7 "SetRandomDelay"
  :args ((in-raw (bytes #xC 4)))
  :unserved t :firmware "17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::psc::sf::IPmControl" 10 "GetStateLockUpdateEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "9.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::psc::sf::IPmControl" 11 "IsStateLocked"
  :args ((in-raw (bytes #x4 4)))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "9.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::psc::sf::IPmModule" 0 "Initialize_2"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x5))
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::psc::sf::IPmModule" 1 "GetRequest"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::psc::sf::IPmModule" 2 "Acknowledge"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::psc::sf::IPmModule" 3 "Finalize"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::psc::sf::IPmModule" 4 "AcknowledgeEx"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "5.1.0+" :layout "ns1/23.0.1")

(defipc-command "nn::psc::sf::IPmService" 0 "GetPmModule"
  :out-objects ((out-obj0 "nn::psc::sf::IPmModule"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::psc::sf::IPmStateLock" 0 "Initialize_3"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::psc::sf::IPmStateLock" 1 "Lock"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::psc::sf::IPmStateLock" 2 "Unlock"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::psc::sf::IPmStateLock" 3 "IsLocked"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::psc::sf::IPmStateLock" 4 "GetRelatedState"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")
