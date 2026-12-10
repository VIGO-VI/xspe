;;;; pcm.lisp - the IPC declarations of pcm's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::pcm::IManager" :fallback "stub_ok")

(defipc-command "nn::pcm::IManager" 0 "IsSupported"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::pcm::IManager" 1 "ReadCurrentPower"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::pcm::IManager" 2 "IsServiceEnabled"
  :unserved t :nosig t :firmware "4.0.0+")

(defipc-command "nn::pcm::IManager" 3 "ReadCurrentVoltage"
  :unserved t :nosig t :firmware "4.0.0+")
