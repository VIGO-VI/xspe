;;;; eth.lisp - the IPC declarations of eth's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::eth::sf::IEthInterface" :services ("ethc:c") :fallback "stub_ok")
(defipc-interface "nn::eth::sf::IEthInterfaceGroup" :services ("ethc:i") :fallback "stub_ok")

(defipc-command "nn::eth::sf::IEthInterface" 0 "Initialize"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::eth::sf::IEthInterface" 1 "Cancel"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::eth::sf::IEthInterface" 2 "GetResult"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::eth::sf::IEthInterface" 3 "GetMediaList"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::eth::sf::IEthInterface" 4 "SetMediaType"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::eth::sf::IEthInterface" 5 "GetMediaType"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::eth::sf::IEthInterface" 6 "GetMacAddress"
  :unserved t :nosig t :firmware "11.0.0+")

(defipc-command "nn::eth::sf::IEthInterfaceGroup" 0 "GetReadableHandle"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::eth::sf::IEthInterfaceGroup" 1 "Cancel"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::eth::sf::IEthInterfaceGroup" 2 "GetResult"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::eth::sf::IEthInterfaceGroup" 3 "GetInterfaceList"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::eth::sf::IEthInterfaceGroup" 4 "GetInterfaceCount"
  :unserved t :nosig t :firmware "0.0.0+")
