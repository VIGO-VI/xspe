;;;; chat.lisp - the IPC declarations of chat's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::chat::IWebUserService" :services ("chat:wu") :fallback "stub_ok") ; ounceOnly
(defipc-interface "nn::chat::IWebUserShimScopedObject" :fallback "stub_ok") ; ounceOnly

(defipc-command "nn::chat::IWebUserService" 1 "Cmd1"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::chat::IWebUserShimScopedObject" 1 "Cmd1"
  :buffers ((buf0 #x32))
  :outs ((out-raw (bytes #x43 1)))
  :unserved t :firmware "0.0.0+" :layout "ns2/23.0.1")

(defipc-command "nn::chat::IWebUserShimScopedObject" 2 "Cmd2"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns2/23.0.1")

(defipc-command "nn::chat::IWebUserShimScopedObject" 3 "Cmd3"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns2/23.0.1")
