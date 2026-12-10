;;;; lp2p.lisp - the IPC declarations of lp2p's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::lp2p::detail::ISfService" :fallback "stub_ok")
(defipc-interface "nn::lp2p::detail::ISfServiceCreator" :fallback "stub_ok")
(defipc-interface "nn::lp2p::detail::ISfServiceMonitor" :fallback "stub_ok")
(defipc-interface "nn::lp2p::monitor::detail::ISfMonitorService" :fallback "stub_ok")
(defipc-interface "nn::lp2p::monitor::detail::ISfMonitorServiceCreator" :services ("lp2p:m") :fallback "stub_ok")

(defipc-command "nn::lp2p::detail::ISfService" 0 "Initialize_4"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lp2p::detail::ISfService" 256 "AttachNetworkInterfaceStateChangeEvent"
  :unserved t :nosig t :firmware "9.0.0-9.0.1")

(defipc-command "nn::lp2p::detail::ISfService" 264 "GetNetworkInterfaceLastError"
  :unserved t :nosig t :firmware "9.0.0-9.0.1")

(defipc-command "nn::lp2p::detail::ISfService" 272 "GetRole"
  :unserved t :nosig t :firmware "9.0.0-9.0.1")

(defipc-command "nn::lp2p::detail::ISfService" 280 "GetAdvertiseData"
  :unserved t :nosig t :firmware "9.0.0-9.0.1")

(defipc-command "nn::lp2p::detail::ISfService" 288 "GetGroupInfo"
  :unserved t :nosig t :firmware "9.0.0-9.0.1")

(defipc-command "nn::lp2p::detail::ISfService" 296 "GetGroupInfo2"
  :unserved t :nosig t :firmware "9.0.0-9.0.1")

(defipc-command "nn::lp2p::detail::ISfService" 304 "GetGroupOwner"
  :unserved t :nosig t :firmware "9.0.0-9.0.1")

(defipc-command "nn::lp2p::detail::ISfService" 312 "GetIpConfig"
  :unserved t :nosig t :firmware "9.0.0-9.0.1")

(defipc-command "nn::lp2p::detail::ISfService" 320 "GetLinkLevel"
  :unserved t :nosig t :firmware "9.0.0-9.0.1")

(defipc-command "nn::lp2p::detail::ISfService" 512 "Scan_2"
  :buffers ((buf0 #x19 u8 #x301) (buf1 #x22))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lp2p::detail::ISfService" 768 "CreateGroup"
  :buffers ((buf0 #x31))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lp2p::detail::ISfService" 776 "DestroyGroup"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lp2p::detail::ISfService" 784 "SetAdvertiseData"
  :buffers ((buf0 #x21))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lp2p::detail::ISfService" 1536 "SendToOtherGroup"
  :args ((in-raw (bytes #x14 4)))
  :buffers ((buf0 #x21))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lp2p::detail::ISfService" 1544 "RecvFromOtherGroup"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x22))
  :outs ((out-raw (bytes #x14 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lp2p::detail::ISfService" 1552 "AddAcceptableGroupId"
  :args ((in-raw (bytes #x6 2)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lp2p::detail::ISfService" 1560 "ClearAcceptableGroupId"
  :unserved t :firmware "9.1.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lp2p::detail::ISfServiceCreator" 0 "CreateNetworkService"
  :args ((pid pid) (in-raw (bytes #x8 8)))
  :out-objects ((out-obj0 "nn::lp2p::detail::ISfService"))
  :unserved t :unsorted t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lp2p::detail::ISfServiceCreator" 8 "CreateNetworkServiceMonitor"
  :args ((pid pid))
  :out-objects ((out-obj0 "nn::lp2p::detail::ISfServiceMonitor"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lp2p::detail::ISfServiceMonitor" 0 "Initialize_5"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lp2p::detail::ISfServiceMonitor" 256 "AttachNetworkInterfaceStateChangeEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lp2p::detail::ISfServiceMonitor" 264 "GetNetworkInterfaceLastError"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lp2p::detail::ISfServiceMonitor" 272 "GetRole"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lp2p::detail::ISfServiceMonitor" 280 "GetAdvertiseData"
  :buffers ((buf0 #x22))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lp2p::detail::ISfServiceMonitor" 281 "GetAdvertiseData2"
  :buffers ((buf0 #x22))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lp2p::detail::ISfServiceMonitor" 288 "GetGroupInfo"
  :buffers ((buf0 #x32))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lp2p::detail::ISfServiceMonitor" 296 "GetGroupInfo2"
  :buffers ((buf0 #x32) (buf1 #x31))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lp2p::detail::ISfServiceMonitor" 304 "GetGroupOwner"
  :outs ((out-raw (bytes #x80 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lp2p::detail::ISfServiceMonitor" 312 "GetIpConfig"
  :buffers ((buf0 #x1A))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lp2p::detail::ISfServiceMonitor" 320 "GetLinkLevel"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lp2p::detail::ISfServiceMonitor" 328 "AttachJoinEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lp2p::detail::ISfServiceMonitor" 336 "GetMembers"
  :buffers ((buf0 #x22))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lp2p::monitor::detail::ISfMonitorService" 0 "Initialize_6"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lp2p::monitor::detail::ISfMonitorService" 288 "GetGroupInfo"
  :buffers ((buf0 #x32))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lp2p::monitor::detail::ISfMonitorService" 320 "GetLinkLevel"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lp2p::monitor::detail::ISfMonitorServiceCreator" 0 "CreateMonitorService"
  :args ((pid pid) (in-raw (bytes #x8 8)))
  :out-objects ((out-obj0 "nn::lp2p::monitor::detail::ISfMonitorService"))
  :unserved t :unsorted t :firmware "0.0.0+" :layout "ns1/23.0.1")
