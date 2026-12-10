;;;; nfc.lisp - the IPC declarations of nfc's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::nfc::am::detail::IAm" :fallback "stub_ok")
(defipc-interface "nn::nfc::am::detail::IAmManager" :fallback "stub_ok")
(defipc-interface "nn::nfc::detail::ISystem" :fallback "stub_ok")
(defipc-interface "nn::nfc::detail::ISystemManager" :services ("nfc:sys") :fallback "stub_ok")
(defipc-interface "nn::nfc::mifare::detail::IUser" :fallback "stub_ok")
(defipc-interface "nn::nfc::mifare::detail::IUserManager" :services ("nfc:mf:u") :fallback "stub_ok")

(defipc-command "nn::nfc::am::detail::IAm" 0 "Initialize"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfc::am::detail::IAm" 1 "Finalize"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfc::am::detail::IAm" 2 "NotifyForegroundApplet"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfc::am::detail::IAmManager" 0 "CreateAmInterface"
  :out-objects ((out-obj0 "nn::nfc::am::detail::IAm"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfc::detail::ISystem" 0 "Initialize"
  :args ((pid pid) (in-raw (bytes #x8 8)))
  :buffers ((buf0 #x5))
  :unserved t :unsorted t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfc::detail::ISystem" 1 "Finalize"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfc::detail::ISystem" 2 "GetStateOld"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfc::detail::ISystem" 3 "IsNfcEnabledOld"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfc::detail::ISystem" 100 "SetNfcEnabledOld"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfc::detail::ISystem" 400 "Initialize_400"
  :args ((pid pid) (in-raw (bytes #x8 8)))
  :buffers ((buf0 #x5))
  :unserved t :unsorted t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfc::detail::ISystem" 401 "Finalize_401"
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfc::detail::ISystem" 402 "GetState"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfc::detail::ISystem" 403 "IsNfcEnabled"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfc::detail::ISystem" 404 "ListDevices"
  :buffers ((buf0 #xA))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfc::detail::ISystem" 405 "GetDeviceState"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfc::detail::ISystem" 406 "GetNpadId"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfc::detail::ISystem" 407 "AttachAvailabilityChangeEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfc::detail::ISystem" 408 "StartDetection"
  :args ((in-raw (bytes #xC 4)))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfc::detail::ISystem" 409 "StopDetection"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfc::detail::ISystem" 410 "GetTagInfo"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x1A))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfc::detail::ISystem" 411 "AttachActivateEvent"
  :args ((in-raw (bytes #x8 8)))
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfc::detail::ISystem" 412 "AttachDeactivateEvent"
  :args ((in-raw (bytes #x8 8)))
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfc::detail::ISystem" 500 "SetNfcEnabled"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfc::detail::ISystem" 510 "OutputTestWave"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "7.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfc::detail::ISystem" 1000 "ReadMifare"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x6) (buf1 #x5))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfc::detail::ISystem" 1001 "WriteMifare"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x5))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfc::detail::ISystem" 1300 "SendCommandByPassThrough"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x6) (buf1 #x5))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfc::detail::ISystem" 1301 "KeepPassThroughSession"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfc::detail::ISystem" 1302 "ReleasePassThroughSession"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfc::detail::ISystemManager" 0 "CreateSystemInterface"
  :out-objects ((out-obj0 "nn::nfc::detail::ISystem"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfc::detail::IUser" 1000 "ReadMifare"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x6) (buf1 #x5))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfc::detail::IUser" 1001 "WriteMifare"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x5))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfc::detail::IUser" 1300 "SendCommandByPassThrough"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x6) (buf1 #x5))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfc::detail::IUser" 1301 "KeepPassThroughSession"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfc::detail::IUser" 1302 "ReleasePassThroughSession"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfc::mifare::detail::IUser" 0 "Initialize"
  :args ((pid pid) (in-raw (bytes #x8 8)))
  :buffers ((buf0 #x5))
  :unserved t :unsorted t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfc::mifare::detail::IUser" 1 "Finalize"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfc::mifare::detail::IUser" 2 "ListDevices"
  :buffers ((buf0 #xA))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfc::mifare::detail::IUser" 3 "StartDetection_2"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfc::mifare::detail::IUser" 4 "StopDetection"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfc::mifare::detail::IUser" 5 "ReadMifare"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x6) (buf1 #x5))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfc::mifare::detail::IUser" 6 "WriteMifare"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x5))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfc::mifare::detail::IUser" 7 "GetTagInfo"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x1A))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfc::mifare::detail::IUser" 8 "AttachActivateEvent"
  :args ((in-raw (bytes #x8 8)))
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfc::mifare::detail::IUser" 9 "AttachDeactivateEvent"
  :args ((in-raw (bytes #x8 8)))
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfc::mifare::detail::IUser" 10 "GetState"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfc::mifare::detail::IUser" 11 "GetDeviceState"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfc::mifare::detail::IUser" 12 "GetNpadId"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfc::mifare::detail::IUser" 13 "AttachAvailabilityChangeEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::nfc::mifare::detail::IUserManager" 0 "CreateUserInterface"
  :out-objects ((out-obj0 "nn::nfc::mifare::detail::IUser"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")
