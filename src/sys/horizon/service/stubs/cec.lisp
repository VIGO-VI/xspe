;;;; cec.lisp - the IPC declarations of cec's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::cec::ICecManager" :fallback "stub_ok")

(defipc-command "nn::cec::ICecManager" 0 "RegisterCallback"
  :outs ((out-raw (bytes #x8 8)))
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::cec::ICecManager" 1 "UnregisterCallback"
  :args ((in-raw (bytes #x4 4)))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::cec::ICecManager" 2 "TriggerSystemEvent"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::cec::ICecManager" 3 "PerformAction"
  :args ((in-raw (bytes #x18 8)))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::cec::ICecManager" 4 "QueryState"
  :args ((in-raw (bytes #x4 4)))
  :outs ((out-raw (bytes #x18 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::cec::ICecManager" 5 "OnSystemEvent"
  :outs ((out-raw (bytes #x20 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::cec::ICecManager" 6 "CancelCurrentCall"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::cec::ICecManager" 100 "GetHdcpServiceObject"
  :out-objects ((out-obj0 "nn::hdcp::detail::IHdcpController"))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")
