;;;; fgm.lisp - the IPC declarations of fgm's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::fgm::sf::IDebugger" :services ("fgm:dbg") :fallback "stub_ok")
(defipc-interface "nn::fgm::sf::IRequest" :fallback "stub_ok")
(defipc-interface "nn::fgm::sf::ISession" :services ("fgm") :fallback "stub_ok")

(defipc-command "nn::fgm::sf::IDebugger" 0 "Initialize_3"
  :unserved t :nosig t :firmware "Initialize 0.0.0+; Initialize_3 0.0.0+")

(defipc-command "nn::fgm::sf::IDebugger" 1 "Read"
  :unserved t :nosig t :firmware "Read 0.0.0+; Read 0.0.0+")

(defipc-command "nn::fgm::sf::IDebugger" 2 "Cancel_2"
  :unserved t :nosig t :firmware "Cancel 0.0.0+; Cancel_2 0.0.0+")

(defipc-command "nn::fgm::sf::IRequest" 0 "Initialize_2"
  :unserved t :nosig t :firmware "Initialize 0.0.0+; Initialize_2 0.0.0+")

(defipc-command "nn::fgm::sf::IRequest" 1 "Set"
  :unserved t :nosig t :firmware "Set 0.0.0+; Set 0.0.0+")

(defipc-command "nn::fgm::sf::IRequest" 2 "Get"
  :unserved t :nosig t :firmware "Get 0.0.0+; Get 0.0.0+")

(defipc-command "nn::fgm::sf::IRequest" 3 "Cancel"
  :unserved t :nosig t :firmware "Cancel 0.0.0+; Cancel 0.0.0+")

(defipc-command "nn::fgm::sf::ISession" 0 "Initialize"
  :unserved t :nosig t :firmware "0.0.0+")
