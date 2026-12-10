;;;; ins.lisp - the IPC declarations of ins's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::ins::IReceiverManager" :services ("ins:r") :fallback "stub_ok")
(defipc-interface "nn::ins::ISenderManager" :services ("ins:s") :fallback "stub_ok")

(defipc-command "nn::ins::IReceiverManager" 0 "GetInputSourceState"
  :args ((in-raw (bytes #x4 4)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ins::IReceiverManager" 1 "GetTriggerTargetEvent"
  :args ((in-raw (bytes #x10 8)))
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ins::ISenderManager" 0 "GetNotifyEvent"
  :args ((in-raw (bytes #x10 8)))
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")
