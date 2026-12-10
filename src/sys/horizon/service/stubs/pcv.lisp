;;;; pcv.lisp - the IPC declarations of pcv's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::pcv::IArbitrationManager" :services ("pcv:arb") :fallback "stub_ok")
(defipc-interface "nn::pcv::IImmediateManager" :services ("pcv:imm") :fallback "stub_ok")
(defipc-interface "nn::pcv::detail::IPcvService" :fallback "stub_ok")

(defipc-command "nn::pcv::IArbitrationManager" 0 "ReleaseControl"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::pcv::IImmediateManager" 0 "SetClockRate"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::pcv::detail::IPcvService" 26 "GetFuseInfo"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #xA))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pcv::detail::IPcvService" 27 "GetDramId"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")
