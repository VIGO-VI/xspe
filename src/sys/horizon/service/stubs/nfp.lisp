;;;; nfp.lisp - the IPC declarations of nfp's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::nfp::detail::IDebug" :fallback "stub_ok")
(defipc-interface "nn::nfp::detail::IDebugManager" :fallback "stub_ok")
(defipc-interface "nn::nfp::detail::ISystem" :fallback "stub_ok")
(defipc-interface "nn::nfp::detail::ISystemManager" :fallback "stub_ok")

(defipc-command "nn::nfp::detail::IDebug" 0 "Initialize"
  :args ((pid pid) (in-raw (bytes #x8 8)))
  :buffers ((buf0 #x5))
  :unserved t :unsorted t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfp::detail::IDebug" 1 "Finalize"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfp::detail::IDebug" 2 "ListDevices"
  :buffers ((buf0 #xA))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfp::detail::IDebug" 3 "StartDetection"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfp::detail::IDebug" 4 "StopDetection"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfp::detail::IDebug" 5 "Mount"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfp::detail::IDebug" 6 "Unmount"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfp::detail::IDebug" 7 "OpenApplicationArea"
  :args ((in-raw (bytes #xC 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfp::detail::IDebug" 8 "GetApplicationArea"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfp::detail::IDebug" 9 "SetApplicationArea"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x5))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfp::detail::IDebug" 10 "Flush"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfp::detail::IDebug" 11 "Restore"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfp::detail::IDebug" 12 "CreateApplicationArea"
  :args ((in-raw (bytes #xC 4)))
  :buffers ((buf0 #x5))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfp::detail::IDebug" 13 "GetTagInfo"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x1A))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfp::detail::IDebug" 14 "GetRegisterInfo"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x1A))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfp::detail::IDebug" 15 "GetCommonInfo"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x1A))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfp::detail::IDebug" 16 "GetModelInfo"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x1A))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfp::detail::IDebug" 17 "AttachActivateEvent"
  :args ((in-raw (bytes #x8 8)))
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfp::detail::IDebug" 18 "AttachDeactivateEvent"
  :args ((in-raw (bytes #x8 8)))
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfp::detail::IDebug" 19 "GetState"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfp::detail::IDebug" 20 "GetDeviceState"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfp::detail::IDebug" 21 "GetNpadId"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfp::detail::IDebug" 22 "GetApplicationAreaSize"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfp::detail::IDebug" 23 "AttachAvailabilityChangeEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfp::detail::IDebug" 24 "RecreateApplicationArea"
  :args ((in-raw (bytes #xC 4)))
  :buffers ((buf0 #x5))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfp::detail::IDebug" 100 "Format"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfp::detail::IDebug" 101 "GetAdminInfo"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x1A))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfp::detail::IDebug" 102 "GetRegisterInfoPrivate"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x1A))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfp::detail::IDebug" 103 "SetRegisterInfoPrivate"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x19 u8 #x301))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfp::detail::IDebug" 104 "DeleteRegisterInfo"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfp::detail::IDebug" 105 "DeleteApplicationArea"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfp::detail::IDebug" 106 "ExistsApplicationArea"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfp::detail::IDebug" 200 "GetAll"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x1A))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfp::detail::IDebug" 201 "SetAll"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x19 u8 #x301))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfp::detail::IDebug" 202 "FlushDebug"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfp::detail::IDebug" 203 "BreakTag"
  :args ((in-raw (bytes #xC 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfp::detail::IDebug" 204 "ReadBackupData"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfp::detail::IDebug" 205 "WriteBackupData"
  :buffers ((buf0 #x5))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfp::detail::IDebug" 206 "WriteNtf"
  :args ((in-raw (bytes #xC 4)))
  :buffers ((buf0 #x5))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfp::detail::IDebug" 300 "InitializeWithExtendedApplicationArea"
  :args ((pid pid) (in-raw (bytes #x10 8)))
  :buffers ((buf0 #x5))
  :unserved t :unsorted t :firmware "3.0.0-3.0.2" :layout "ns2/23.0.1")

(defipc-command "nn::nfp::detail::IDebug" 301 "GetExtendedApplicationAreaInfo"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x1A))
  :unserved t :firmware "3.0.0-3.0.2" :layout "ns2/23.0.1")

(defipc-command "nn::nfp::detail::IDebug" 302 "GetExtendedApplicationArea"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "3.0.0-3.0.2" :layout "ns2/23.0.1")

(defipc-command "nn::nfp::detail::IDebug" 303 "SetExtendedApplicationArea"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x5))
  :unserved t :firmware "3.0.0-3.0.2" :layout "ns2/23.0.1")

(defipc-command "nn::nfp::detail::IDebug" 304 "Cmd304"
  :unserved t :nosig t :firmware "3.0.0-3.0.2")

(defipc-command "nn::nfp::detail::IDebug" 305 "Cmd305"
  :unserved t :nosig t :firmware "3.0.0-3.0.2")

(defipc-command "nn::nfp::detail::IDebug" 306 "Cmd306"
  :unserved t :nosig t :firmware "3.0.0-3.0.2")

(defipc-command "nn::nfp::detail::IDebug" 307 "Cmd307"
  :unserved t :nosig t :firmware "3.0.0-3.0.2")

(defipc-command "nn::nfp::detail::IDebug" 308 "Cmd308"
  :unserved t :nosig t :firmware "3.0.0-3.0.2")

(defipc-command "nn::nfp::detail::IDebug" 309 "Cmd309"
  :unserved t :nosig t :firmware "3.0.0-3.0.2")

(defipc-command "nn::nfp::detail::IDebug" 310 "Cmd310"
  :unserved t :nosig t :firmware "3.0.0-3.0.2")

(defipc-command "nn::nfp::detail::IDebug" 311 "Cmd311"
  :unserved t :nosig t :firmware "3.0.0-3.0.2")

(defipc-command "nn::nfp::detail::IDebug" 312 "Cmd312"
  :unserved t :nosig t :firmware "3.0.0-3.0.2")

(defipc-command "nn::nfp::detail::IDebug" 313 "Cmd313"
  :unserved t :nosig t :firmware "3.0.0-3.0.2")

(defipc-command "nn::nfp::detail::IDebug" 314 "Cmd314"
  :unserved t :nosig t :firmware "3.0.0-3.0.2")

(defipc-command "nn::nfp::detail::IDebugManager" 0 "CreateInterface"
  :out-objects ((out-obj0 "nn::nfp::detail::IDebug"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfp::detail::ISystem" 0 "Initialize"
  :args ((pid pid) (in-raw (bytes #x8 8)))
  :buffers ((buf0 #x5))
  :unserved t :unsorted t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfp::detail::ISystem" 1 "Finalize"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfp::detail::ISystem" 2 "ListDevices"
  :buffers ((buf0 #xA))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfp::detail::ISystem" 3 "StartDetection"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfp::detail::ISystem" 4 "StopDetection"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfp::detail::ISystem" 5 "Mount"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfp::detail::ISystem" 6 "Unmount"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfp::detail::ISystem" 10 "Flush"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfp::detail::ISystem" 11 "Restore"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfp::detail::ISystem" 13 "GetTagInfo"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x1A))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfp::detail::ISystem" 14 "GetRegisterInfo"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x1A))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfp::detail::ISystem" 15 "GetCommonInfo"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x1A))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfp::detail::ISystem" 16 "GetModelInfo"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x1A))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfp::detail::ISystem" 17 "AttachActivateEvent"
  :args ((in-raw (bytes #x8 8)))
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfp::detail::ISystem" 18 "AttachDeactivateEvent"
  :args ((in-raw (bytes #x8 8)))
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfp::detail::ISystem" 19 "GetState"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfp::detail::ISystem" 20 "GetDeviceState"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfp::detail::ISystem" 21 "GetNpadId"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfp::detail::ISystem" 23 "AttachAvailabilityChangeEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfp::detail::ISystem" 100 "Format"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfp::detail::ISystem" 101 "GetAdminInfo"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x1A))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfp::detail::ISystem" 102 "GetRegisterInfoPrivate"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x1A))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfp::detail::ISystem" 103 "SetRegisterInfoPrivate"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x19 u8 #x301))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfp::detail::ISystem" 104 "DeleteRegisterInfo"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfp::detail::ISystem" 105 "DeleteApplicationArea"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfp::detail::ISystem" 106 "ExistsApplicationArea"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfp::detail::ISystemManager" 0 "CreateInterface"
  :out-objects ((out-obj0 "nn::nfp::detail::ISystem"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")
