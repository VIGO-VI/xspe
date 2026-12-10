;;;; err.lisp - the IPC declarations of err's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::err::context::IReaderForSystem" :services ("ectx:r") :fallback "stub_ok")
(defipc-interface "nn::err::context::IWriterForSystem" :services ("ectx:w") :fallback "stub_ok")

(defipc-command "nn::err::context::IContextRegistrar" 0 "Complete"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x5))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::err::context::IReaderForSystem" 0 "GetContextInfo"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::err::context::IReaderForSystem" 1 "PullContext"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #xC 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::err::context::IReaderForSystem" 2 "ListContextDescriptorWithResultForDebug"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::err::context::IWriterForApplication" 1 "CommitContext"
  :args ((in-raw (bytes #xC 4)))
  :buffers ((buf0 #x5))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::err::context::IWriterForSystem" 0 "CreateContextRegistrar"
  :out-objects ((out-obj0 "nn::err::context::IContextRegistrar"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::err::context::IWriterForSystem" 1 "CommitContext"
  :args ((in-raw (bytes #xC 4)))
  :buffers ((buf0 #x5))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::err::context::IWriterForSystem" 2 "RemoveContext"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")
