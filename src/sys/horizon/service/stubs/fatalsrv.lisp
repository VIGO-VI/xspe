;;;; fatalsrv.lisp - the IPC declarations of fatalsrv's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::fatalsrv::IPrivateService" :services ("fatal:p") :fallback "stub_ok")

(defipc-command "nn::fatalsrv::IPrivateService" 0 "GetFatalEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fatalsrv::IPrivateService" 10 "GetFatalContext"
  :buffers ((buf0 #x16))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "14.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fatalsrv::IService" 3 "Cmd3"
  :args ((in-raw (bytes #x38 8)))
  :unserved t :firmware "21.0.0+" :layout "ns1/23.0.1")
