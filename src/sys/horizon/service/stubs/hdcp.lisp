;;;; hdcp.lisp - the IPC declarations of hdcp's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::hdcp::detail::IHdcpController" :fallback "stub_ok")

(defipc-command "nn::hdcp::detail::IHdcpController" 0 "GetHdcpStateTransitionEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::hdcp::detail::IHdcpController" 1 "GetHdcpAuthenticationState"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::hdcp::detail::IHdcpController" 2 "SetCurrentHdcpMode"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::hdcp::detail::IHdcpController" 3 "GetCurrentHdcpMode"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")
