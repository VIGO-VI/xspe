;;;; capmtp.lisp - the IPC declarations of capmtp's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::capmtp::ICapmtpInterface" :fallback "stub_ok")
(defipc-interface "nn::capmtp::ICapmtpRootSession" :fallback "stub_ok")

(defipc-command "nn::capmtp::ICapmtpInterface" 0 "Initialize"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x5))
  :handles ((handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capmtp::ICapmtpInterface" 1 "Finalize"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capmtp::ICapmtpInterface" 2 "Enable"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capmtp::ICapmtpInterface" 3 "Disable"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capmtp::ICapmtpInterface" 4 "GetConnectionStateChangeEvent"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capmtp::ICapmtpInterface" 5 "IsEnabled"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capmtp::ICapmtpInterface" 6 "IsConnected"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capmtp::ICapmtpInterface" 7 "GetUpdatedErrorEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capmtp::ICapmtpInterface" 8 "GetLastError"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capmtp::ICapmtpRootSession" 0 "CreateInterface"
  :out-objects ((out-obj0 "nn::capmtp::ICapmtpInterface"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")
