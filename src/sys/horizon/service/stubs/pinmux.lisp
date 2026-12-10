;;;; pinmux.lisp - the IPC declarations of pinmux's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::pinmux::IManager" :fallback "stub_ok")
(defipc-interface "nn::pinmux::ISession" :fallback "stub_ok")

(defipc-command "nn::pinmux::IManager" 0 "OpenSession_3"
  :args ((in-raw (bytes #x4 4)))
  :out-objects ((out-obj0 "nn::pinmux::ISession"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pinmux::ISession" 0 "SetPinAssignment"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pinmux::ISession" 1 "GetPinAssignment"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pinmux::ISession" 2 "SetPinAssignmentForHardwareTest"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pinmux::ISession" 3 "SetSfioConfiguration"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pinmux::ISession" 4 "GetSfioConfiguration"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pinmux::ISession" 5 "SetInputEnableConfiguration"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pinmux::ISession" 6 "GetInputEnableConfiguration"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pinmux::ISession" 7 "SetPullConfiguration"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pinmux::ISession" 8 "GetPullConfiguration"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pinmux::ISession" 9 "SetPmConfiguration"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pinmux::ISession" 10 "GetPmConfiguration"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pinmux::ISession" 11 "Cmd11"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "21.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pinmux::ISession" 12 "Cmd12"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "21.0.0+" :layout "ns1/23.0.1")
