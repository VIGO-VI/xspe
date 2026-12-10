;;;; anif.lisp - the IPC declarations of anif's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::anif::detail::ISfAssignedNetworkInterfaceService" :fallback "stub_ok")
(defipc-interface "nn::anif::detail::ISfDriverService" :fallback "stub_ok")
(defipc-interface "nn::anif::detail::ISfDriverServiceCreator" :services ("eth:nd" "wlan:nd") :fallback "stub_ok")
(defipc-interface "nn::anif::detail::ISfNetworkInterfaceService" :fallback "stub_ok")
(defipc-interface "nn::anif::detail::ISfUserService" :fallback "stub_ok")
(defipc-interface "nn::anif::detail::ISfUserServiceCreator" :services ("bsd:nu") :fallback "stub_ok")

(defipc-command "nn::anif::detail::ISfAssignedNetworkInterfaceService" 0 "AddSession"
  :handles ((handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::anif::detail::ISfDriverService" 0 "OpenNetworkInterface"
  :buffers ((buf0 #x21))
  :out-objects ((out-obj0 "nn::anif::detail::ISfNetworkInterfaceService"))
  :unserved t :firmware "OpenNetworkInterface 0.0.0+; OpenNetworkInterface 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::anif::detail::ISfDriverService" 128 "GetDriverInfo"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "GetDriverInfo 0.0.0+; GetDriverInfo 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::anif::detail::ISfDriverService" 129 "GetNetworkInterfaceList"
  :buffers ((buf0 #x22))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "GetNetworkInterfaceList 0.0.0+; GetNetworkInterfaceList 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::anif::detail::ISfDriverService" 130 "GetStateChangedEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "GetStateChangedEvent 0.0.0+; GetStateChangedEvent 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::anif::detail::ISfDriverService" 131 "GetNetworkInterfaceListUpdatedEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "GetNetworkInterfaceListUpdatedEvent 0.0.0+; GetNetworkInterfaceListUpdatedEvent 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::anif::detail::ISfDriverService" 384 "Ioctl"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "Ioctl 0.0.0+; Ioctl 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::anif::detail::ISfDriverService" 385 "IoctlRead"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x22))
  :unserved t :firmware "IoctlRead 0.0.0+; IoctlRead 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::anif::detail::ISfDriverService" 386 "IoctlWrite"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x21))
  :unserved t :firmware "IoctlWrite 0.0.0+; IoctlWrite 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::anif::detail::ISfDriverService" 387 "IoctlReadWrite"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x21) (buf1 #x22))
  :unserved t :firmware "IoctlReadWrite 0.0.0+; IoctlReadWrite 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::anif::detail::ISfDriverService" 388 "IoctlSetHandle"
  :args ((in-raw (bytes #x4 4)))
  :handles ((handle0 copy))
  :unserved t :firmware "IoctlSetHandle 0.0.0+; IoctlSetHandle 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::anif::detail::ISfDriverService" 389 "IoctlGetHandle"
  :args ((in-raw (bytes #x4 4)))
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "IoctlGetHandle 0.0.0+; IoctlGetHandle 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::anif::detail::ISfDriverServiceCreator" 0 "CreateDriverService"
  :out-objects ((out-obj0 "nn::anif::detail::ISfDriverService"))
  :unserved t :firmware "CreateDriverService 0.0.0+; CreateDriverService 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::anif::detail::ISfNetworkInterfaceService" 0 "Duplicate"
  :args ((in-raw (bytes #x1 1)))
  :out-objects ((out-obj0 "nn::anif::detail::ISfNetworkInterfaceService"))
  :unserved t :firmware "Duplicate 0.0.0+; Duplicate 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::anif::detail::ISfNetworkInterfaceService" 1 "BringUp"
  :unserved t :firmware "BringUp 0.0.0+; BringUp 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::anif::detail::ISfNetworkInterfaceService" 2 "BringDown"
  :unserved t :firmware "BringDown 0.0.0+; BringDown 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::anif::detail::ISfNetworkInterfaceService" 3 "StartCommunication"
  :unserved t :firmware "StartCommunication 0.0.0+; StartCommunication 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::anif::detail::ISfNetworkInterfaceService" 4 "StopCommunication"
  :unserved t :firmware "StopCommunication 0.0.0+; StopCommunication 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::anif::detail::ISfNetworkInterfaceService" 5 "CreateSharedMemory"
  :unserved t :firmware "CreateSharedMemory 0.0.0+; CreateSharedMemory 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::anif::detail::ISfNetworkInterfaceService" 6 "DestroySharedMemory"
  :unserved t :firmware "DestroySharedMemory 0.0.0+; DestroySharedMemory 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::anif::detail::ISfNetworkInterfaceService" 128 "GetNetworkInterfaceInfo"
  :outs ((out-raw (bytes #xB0 8)))
  :unserved t :firmware "GetNetworkInterfaceInfo 0.0.0+; GetNetworkInterfaceInfo 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::anif::detail::ISfNetworkInterfaceService" 129 "GetStateChangedEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "GetStateChangedEvent 0.0.0+; GetStateChangedEvent 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::anif::detail::ISfNetworkInterfaceService" 130 "GetRxQueue"
  :outs ((out-raw (bytes #x4 4)))
  :out-handles ((out-handle0 copy) (out-handle1 copy) (out-handle2 copy))
  :unserved t :firmware "GetRxQueue 0.0.0+; GetRxQueue 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::anif::detail::ISfNetworkInterfaceService" 131 "GetTxQueue"
  :outs ((out-raw (bytes #x4 4)))
  :out-handles ((out-handle0 copy) (out-handle1 copy) (out-handle2 copy))
  :unserved t :firmware "GetTxQueue 0.0.0+; GetTxQueue 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::anif::detail::ISfNetworkInterfaceService" 256 "SetMacAddress"
  :args ((in-raw (bytes #x6 2)))
  :unserved t :firmware "SetMacAddress 0.0.0+; SetMacAddress 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::anif::detail::ISfNetworkInterfaceService" 257 "SetMru"
  :args ((in-raw (bytes #x2 2)))
  :unserved t :firmware "SetMru 0.0.0+; SetMru 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::anif::detail::ISfNetworkInterfaceService" 258 "SetMtu"
  :args ((in-raw (bytes #x2 2)))
  :unserved t :firmware "SetMtu 0.0.0+; SetMtu 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::anif::detail::ISfNetworkInterfaceService" 259 "SetFeatures"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "SetFeatures 0.0.0+; SetFeatures 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::anif::detail::ISfNetworkInterfaceService" 260 "SetMulticastFilter"
  :buffers ((buf0 #x21))
  :unserved t :firmware "SetMulticastFilter 0.0.0+; SetMulticastFilter 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::anif::detail::ISfNetworkInterfaceService" 261 "SetRxBufferSize"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "SetRxBufferSize 0.0.0+; SetRxBufferSize 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::anif::detail::ISfNetworkInterfaceService" 262 "SetTxBufferSize"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "SetTxBufferSize 0.0.0+; SetTxBufferSize 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::anif::detail::ISfNetworkInterfaceService" 384 "Ioctl"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "Ioctl 0.0.0+; Ioctl 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::anif::detail::ISfNetworkInterfaceService" 385 "IoctlRead"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x22))
  :unserved t :firmware "IoctlRead 0.0.0+; IoctlRead 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::anif::detail::ISfNetworkInterfaceService" 386 "IoctlWrite"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x21))
  :unserved t :firmware "IoctlWrite 0.0.0+; IoctlWrite 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::anif::detail::ISfNetworkInterfaceService" 387 "IoctlReadWrite"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x21) (buf1 #x22))
  :unserved t :firmware "IoctlReadWrite 0.0.0+; IoctlReadWrite 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::anif::detail::ISfNetworkInterfaceService" 388 "IoctlSetHandle"
  :args ((in-raw (bytes #x4 4)))
  :handles ((handle0 copy))
  :unserved t :firmware "IoctlSetHandle 0.0.0+; IoctlSetHandle 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::anif::detail::ISfNetworkInterfaceService" 389 "IoctlGetHandle"
  :args ((in-raw (bytes #x4 4)))
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "IoctlGetHandle 0.0.0+; IoctlGetHandle 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::anif::detail::ISfUserService" 0 "Assign"
  :handles ((handle0 copy))
  :out-objects ((out-obj0 "nn::anif::detail::ISfAssignedNetworkInterfaceService"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::anif::detail::ISfUserService" 128 "GetUserInfo"
  :outs ((out-raw (bytes #x9 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::anif::detail::ISfUserService" 129 "GetStateChangedEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::anif::detail::ISfUserServiceCreator" 0 "CreateUserService"
  :out-objects ((out-obj0 "nn::anif::detail::ISfUserService"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")
