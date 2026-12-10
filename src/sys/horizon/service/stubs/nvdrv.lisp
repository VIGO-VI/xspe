;;;; nvdrv.lisp - the IPC declarations of nvdrv's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nns::nvdrv::INvDrvDebugFSServices" :fallback "stub_ok")
(defipc-interface "nns::nvdrv::INvDrvDebugSvcServices" :services ("nvdbg:d") :fallback "stub_ok")

(defipc-command "nns::nvdrv::INvDrvDebugFSServices" 0 "DebugFSOpen"
  :handles ((handle0 copy))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nns::nvdrv::INvDrvDebugFSServices" 1 "DebugFSClose"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nns::nvdrv::INvDrvDebugFSServices" 2 "GetDebugFSKeys"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nns::nvdrv::INvDrvDebugFSServices" 3 "GetDebugFSValue"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x5) (buf1 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nns::nvdrv::INvDrvDebugFSServices" 4 "SetDebugFSValue"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x5) (buf1 #x5))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nns::nvdrv::INvDrvDebugSvcServices" 0 "Open"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nns::nvdrv::INvDrvDebugSvcServices" 1 "Ioctl"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nns::nvdrv::INvDrvDebugSvcServices" 2 "Close"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nns::nvdrv::INvDrvDebugSvcServices" 4 "QueryEvent"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nns::nvdrv::INvDrvDebugSvcServices" 9 "DumpStatus"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nns::nvdrv::INvDrvDebugSvcServices" 10 "InitializeDevtools"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nns::nvdrv::INvDrvDebugSvcServices" 11 "Ioctl2"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nns::nvdrv::INvDrvDebugSvcServices" 12 "Ioctl3"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nns::nvdrv::INvDrvDebugSvcServices" 13 "SetConfiguration"
  :unserved t :nosig t :firmware "0.0.0+")
