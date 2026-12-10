;;;; jitsrv.lisp - the IPC declarations of jitsrv's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::jitsrv::IJitEnvironment" :fallback "stub_ok") ; nxOnly
(defipc-interface "nn::jitsrv::IJitService" :services ("jit:u") :fallback "stub_ok") ; nxOnly

(defipc-command "nn::jitsrv::IJitEnvironment" 0 "GenerateCode"
  :args ((in-raw (bytes #x50 8)))
  :buffers ((buf0 #x5) (buf1 #x6))
  :outs ((out-raw (bytes #x28 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::jitsrv::IJitEnvironment" 1 "Control"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x5) (buf1 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::jitsrv::IJitEnvironment" 1000 "LoadPlugin"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x5) (buf1 #x5))
  :handles ((handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::jitsrv::IJitEnvironment" 1001 "GetCodeAddress"
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::jitsrv::IJitService" 0 "CreateJitEnvironment"
  :args ((in-raw (bytes #x10 8)))
  :handles ((handle0 copy) (handle1 copy) (handle2 copy))
  :out-objects ((out-obj0 "nn::jitsrv::IJitEnvironment"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")
