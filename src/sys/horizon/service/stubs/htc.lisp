;;;; htc.lisp - the IPC declarations of htc's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::htc::tenv::IService" :fallback "stub_ok")
(defipc-interface "nn::htc::tenv::IServiceManager" :services ("htc:tenv") :fallback "stub_ok")

(defipc-command "nn::htc::tenv::IService" 0 "GetVariable"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::htc::tenv::IService" 1 "GetVariableLength"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::htc::tenv::IService" 2 "WaitUntilVariableAvailable"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::htc::tenv::IServiceManager" 0 "GetServiceInterface"
  :unserved t :nosig t :firmware "0.0.0+")
