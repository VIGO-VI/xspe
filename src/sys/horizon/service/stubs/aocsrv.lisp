;;;; aocsrv.lisp - the IPC declarations of aocsrv's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-command "nn::aocsrv::detail::IAddOnContentManager" 300 "SetupHostAddOnContent"
  :args ((pid pid))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::aocsrv::detail::IAddOnContentManager" 301 "GetRegisteredAddOnContentPath"
  :args ((pid pid) (in-raw (bytes #x8 8)))
  :buffers ((buf0 #x6))
  :unserved t :unsorted t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::aocsrv::detail::IAddOnContentManager" 302 "UpdateCachedList"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")
