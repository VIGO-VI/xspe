;;;; tcap.lisp - the IPC declarations of tcap's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::tcap::server::IManager" :fallback "stub_ok")

(defipc-command "nn::tcap::server::IManager" 0 "GetContinuousHighSkinTemperatureEvent"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::tcap::server::IManager" 1 "SetOperationMode"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::tcap::server::IManager" 2 "LoadAndApplySettings"
  :unserved t :nosig t :firmware "0.0.0+")
