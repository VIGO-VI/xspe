;;;; sf.lisp - the IPC declarations of sf's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::sf::hipc::detail::IHipcManager" :fallback "stub_ok")

(defipc-command "nn::sf::hipc::detail::IHipcManager" 0 "ConvertCurrentObjectToDomain"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::sf::hipc::detail::IHipcManager" 1 "CopyFromCurrentDomain"
  :args ((in-raw (bytes #x4 4)))
  :out-handles ((out-handle0 move))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::sf::hipc::detail::IHipcManager" 2 "CloneCurrentObject"
  :out-handles ((out-handle0 move))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::sf::hipc::detail::IHipcManager" 3 "QueryPointerBufferSize"
  :outs ((out-raw (bytes #x2 2)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::sf::hipc::detail::IHipcManager" 4 "CloneCurrentObjectEx"
  :args ((in-raw (bytes #x4 4)))
  :out-handles ((out-handle0 move))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")
