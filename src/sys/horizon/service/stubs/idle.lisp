;;;; idle.lisp - the IPC declarations of idle's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::idle::detail::IPolicyManagerSystem" :services ("idle:sys") :fallback "stub_ok")

(defipc-command "nn::idle::detail::IPolicyManagerSystem" 0 "GetAutoPowerDownEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "GetAutoPowerDownEvent 0.0.0+; GetAutoPowerDownEvent 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::idle::detail::IPolicyManagerSystem" 1 "IsAutoPowerDownRequested100302"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "IsAutoPowerDownRequested ([1.0.0-3.0.2] ) 7.0.0+; IsAutoPowerDownRequested ([1.0.0-3.0.2]) 7.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::idle::detail::IPolicyManagerSystem" 2 "Cmd2"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "Cmd2 1.0.0-3.0.2; Cmd2 1.0.0-3.0.2" :layout "ns1/23.0.1")

(defipc-command "nn::idle::detail::IPolicyManagerSystem" 3 "SetHandlingContext"
  :args ((in-raw (bytes #x30 8)))
  :unserved t :firmware "SetHandlingContext 0.0.0+; SetHandlingContext 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::idle::detail::IPolicyManagerSystem" 4 "LoadAndApplySettings"
  :unserved t :firmware "LoadAndApplySettings 0.0.0+; LoadAndApplySettings 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::idle::detail::IPolicyManagerSystem" 5 "ReportUserIsActive"
  :unserved t :firmware "ReportUserIsActive 0.0.0+; ReportUserIsActive 0.0.0+" :layout "ns1/23.0.1")
