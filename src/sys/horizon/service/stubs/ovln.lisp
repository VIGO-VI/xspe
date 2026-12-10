;;;; ovln.lisp - the IPC declarations of ovln's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::ovln::IReceiver" :fallback "stub_ok")
(defipc-interface "nn::ovln::IReceiverService" :services ("ovln:rcv") :fallback "stub_ok")
(defipc-interface "nn::ovln::ISender" :fallback "stub_ok")
(defipc-interface "nn::ovln::ISenderService" :services ("ovln:snd") :fallback "stub_ok")

(defipc-command "nn::ovln::IReceiver" 0 "AddSource"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ovln::IReceiver" 1 "RemoveSource"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ovln::IReceiver" 2 "GetReceiveEventHandle"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ovln::IReceiver" 3 "Receive"
  :outs ((out-raw (bytes #x80 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ovln::IReceiver" 4 "ReceiveWithTick"
  :outs ((out-raw (bytes #x88 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ovln::IReceiverService" 0 "OpenReceiver"
  :out-objects ((out-obj0 "nn::ovln::IReceiver"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ovln::ISender" 0 "Send"
  :args ((in-raw (bytes #x88 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ovln::ISender" 1 "GetUnreceivedMessageCount"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ovln::ISenderService" 0 "OpenSender"
  :args ((in-raw (bytes #x18 8)))
  :out-objects ((out-obj0 "nn::ovln::ISender"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")
