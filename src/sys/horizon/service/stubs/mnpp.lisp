;;;; mnpp.lisp - the IPC declarations of mnpp's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::mnpp::detail::ipc::IServiceForApplication" :services ("mnpp:app") :fallback "stub_ok")
(defipc-interface "nn::mnpp::detail::ipc::IServiceForSystem" :services ("mnpp:sys") :fallback "stub_ok")
(defipc-interface "nn::mnpp::detail::ipc::IServiceForWebBrowser" :services ("mnpp:web") :fallback "stub_ok")

(defipc-command "nn::mnpp::detail::ipc::IServiceForApplication" 0 "Initialize"
  :args ((pid pid))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::mnpp::detail::ipc::IServiceForApplication" 1 "SubmitEvent"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x5))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::mnpp::detail::ipc::IServiceForSystem" 0 "Cmd0"
  :args ((in-raw (bytes #x18 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::mnpp::detail::ipc::IServiceForSystem" 10 "Cmd10"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x5) (buf1 #x5))
  :unserved t :firmware "22.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::mnpp::detail::ipc::IServiceForSystem" 100 "Cmd100"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::mnpp::detail::ipc::IServiceForSystem" 200 "Cmd200"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x16))
  :unserved t :firmware "21.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::mnpp::detail::ipc::IServiceForSystem" 300 "Cmd300"
  :unserved t :nosig t :firmware "13.1.0-14.1.2")

(defipc-command "nn::mnpp::detail::ipc::IServiceForSystem" 400 "Cmd400"
  :unserved t :nosig t :firmware "14.0.0-14.1.2")

(defipc-command "nn::mnpp::detail::ipc::IServiceForWebBrowser" 0 "Cmd0"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x5) (buf1 #x6))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::mnpp::detail::ipc::IServiceForWebBrowser" 1 "Cmd1"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x5) (buf1 #x5) (buf2 #x6))
  :unserved t :firmware "14.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::mnpp::detail::ipc::IServiceForWebBrowser" 10 "Cmd10"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "14.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::mnpp::detail::ipc::IServiceForWebBrowser" 20 "Cmd20"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "14.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::mnpp::detail::ipc::IServiceForWebBrowser" 100 "Cmd100"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x5) (buf1 #x5) (buf2 #x6))
  :unserved t :firmware "16.1.0+" :layout "ns1/23.0.1")
