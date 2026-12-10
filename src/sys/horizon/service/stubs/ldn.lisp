;;;; ldn.lisp - the IPC declarations of ldn's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::ldn::detail::IMonitorService" :fallback "stub_ok")
(defipc-interface "nn::ldn::detail::IMonitorServiceCreator" :services ("ldn:m") :fallback "stub_ok")
(defipc-interface "nn::ldn::detail::ISystemLocalCommunicationService" :fallback "stub_ok")
(defipc-interface "nn::ldn::detail::ISystemServiceCreator" :services ("ldn:s") :fallback "stub_ok")

(defipc-command "nn::ldn::detail::IMonitorService" 0 "GetState"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ldn::detail::IMonitorService" 1 "GetNetworkInfo"
  :buffers ((buf0 #x1A))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ldn::detail::IMonitorService" 2 "GetIpv4Address"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ldn::detail::IMonitorService" 3 "GetDisconnectReason"
  :outs ((out-raw (bytes #x2 2)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ldn::detail::IMonitorService" 4 "GetSecurityParameter"
  :outs ((out-raw (bytes #x20 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ldn::detail::IMonitorService" 5 "GetNetworkConfig"
  :outs ((out-raw (bytes #x20 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ldn::detail::IMonitorService" 100 "Initialize"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ldn::detail::IMonitorService" 101 "Finalize"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ldn::detail::IMonitorServiceCreator" 0 "CreateMonitorService"
  :out-objects ((out-obj0 "nn::ldn::detail::IMonitorService"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ldn::detail::ISystemLocalCommunicationService" 0 "GetState_2"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ldn::detail::ISystemLocalCommunicationService" 1 "GetNetworkInfo_2"
  :buffers ((buf0 #x1A))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ldn::detail::ISystemLocalCommunicationService" 2 "GetIpv4Address_2"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ldn::detail::ISystemLocalCommunicationService" 3 "GetDisconnectReason_2"
  :outs ((out-raw (bytes #x2 2)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ldn::detail::ISystemLocalCommunicationService" 4 "GetSecurityParameter_2"
  :outs ((out-raw (bytes #x20 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ldn::detail::ISystemLocalCommunicationService" 5 "GetNetworkConfig_2"
  :outs ((out-raw (bytes #x20 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ldn::detail::ISystemLocalCommunicationService" 100 "GetStateChangeEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ldn::detail::ISystemLocalCommunicationService" 101 "GetNetworkInfoAndHistory"
  :buffers ((buf0 #x1A) (buf1 #xA))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ldn::detail::ISystemLocalCommunicationService" 102 "Scan"
  :args ((in-raw (bytes #x68 8)))
  :buffers ((buf0 #x22))
  :outs ((out-raw (bytes #x2 2)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ldn::detail::ISystemLocalCommunicationService" 103 "ScanPrivate"
  :args ((in-raw (bytes #x68 8)))
  :buffers ((buf0 #x22))
  :outs ((out-raw (bytes #x2 2)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ldn::detail::ISystemLocalCommunicationService" 104 "SetWirelessControllerPolicy"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ldn::detail::ISystemLocalCommunicationService" 105 "SetWirelessAudioPolicy"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "13.1.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ldn::detail::ISystemLocalCommunicationService" 106 "SetProtocol"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "18.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ldn::detail::ISystemLocalCommunicationService" 200 "OpenAccessPoint"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ldn::detail::ISystemLocalCommunicationService" 201 "CloseAccessPoint"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ldn::detail::ISystemLocalCommunicationService" 202 "CreateNetwork"
  :args ((in-raw (bytes #x98 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ldn::detail::ISystemLocalCommunicationService" 203 "CreateNetworkPrivate"
  :args ((in-raw (bytes #xB8 8)))
  :buffers ((buf0 #x9))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ldn::detail::ISystemLocalCommunicationService" 204 "DestroyNetwork"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ldn::detail::ISystemLocalCommunicationService" 205 "Reject"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ldn::detail::ISystemLocalCommunicationService" 206 "SetAdvertiseData"
  :buffers ((buf0 #x21))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ldn::detail::ISystemLocalCommunicationService" 207 "SetStationAcceptPolicy"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ldn::detail::ISystemLocalCommunicationService" 208 "AddAcceptFilterEntry"
  :args ((in-raw (bytes #x6 2)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ldn::detail::ISystemLocalCommunicationService" 209 "ClearAcceptFilter"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ldn::detail::ISystemLocalCommunicationService" 300 "OpenStation"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ldn::detail::ISystemLocalCommunicationService" 301 "CloseStation"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ldn::detail::ISystemLocalCommunicationService" 302 "Connect"
  :args ((in-raw (bytes #x7C 4)))
  :buffers ((buf0 #x19 u8 #x301))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ldn::detail::ISystemLocalCommunicationService" 303 "ConnectPrivate"
  :args ((in-raw (bytes #xC0 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ldn::detail::ISystemLocalCommunicationService" 304 "Disconnect"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ldn::detail::ISystemLocalCommunicationService" 400 "Initialize_2"
  :args ((pid pid))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ldn::detail::ISystemLocalCommunicationService" 401 "Finalize_2"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ldn::detail::ISystemLocalCommunicationService" 402 "SetOperationMode"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ldn::detail::ISystemLocalCommunicationService" 403 "InitializeWithVersion"
  :args ((pid pid) (in-raw (bytes #x8 8)))
  :unserved t :unsorted t :firmware "7.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ldn::detail::ISystemLocalCommunicationService" 404 "InitializeWithPriority"
  :args ((pid pid) (in-raw (bytes #x8 8)))
  :unserved t :unsorted t :firmware "19.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ldn::detail::ISystemLocalCommunicationService" 500 "EnableActionFrame"
  :args ((in-raw (bytes #x80 8)))
  :unserved t :firmware "18.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ldn::detail::ISystemLocalCommunicationService" 501 "DisableActionFrame"
  :unserved t :firmware "18.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ldn::detail::ISystemLocalCommunicationService" 502 "SendActionFrame"
  :args ((in-raw (bytes #x14 4)))
  :buffers ((buf0 #x21))
  :unserved t :firmware "18.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ldn::detail::ISystemLocalCommunicationService" 503 "RecvActionFrame"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x22))
  :outs ((out-raw (bytes #x18 8)))
  :unserved t :firmware "18.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ldn::detail::ISystemLocalCommunicationService" 505 "SetHomeChannel"
  :args ((in-raw (bytes #x2 2)))
  :unserved t :firmware "18.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ldn::detail::ISystemLocalCommunicationService" 600 "SetTxPower"
  :args ((in-raw (bytes #x2 2)))
  :unserved t :firmware "18.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ldn::detail::ISystemLocalCommunicationService" 601 "ResetTxPower"
  :unserved t :firmware "18.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ldn::detail::ISystemServiceCreator" 0 "CreateSystemLocalCommunicationService"
  :out-objects ((out-obj0 "nn::ldn::detail::ISystemLocalCommunicationService"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ldn::detail::ISystemServiceCreator" 1 "CreateClientProcessMonitor"
  :out-objects ((out-obj0 "nn::ldn::detail::IClientProcessMonitor"))
  :unserved t :firmware "18.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ldn::detail::IUserLocalCommunicationService" 105 "SetWirelessAudioPolicy"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "13.1.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ldn::detail::IUserLocalCommunicationService" 205 "Reject"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ldn::detail::IUserLocalCommunicationService" 209 "ClearAcceptFilter"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ldn::detail::IUserLocalCommunicationService" 303 "ConnectPrivate"
  :args ((in-raw (bytes #xC0 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ldn::detail::IUserLocalCommunicationService" 403 "SetOperationMode"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "19.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ldn::detail::IUserLocalCommunicationService" 500 "EnableActionFrame"
  :args ((in-raw (bytes #x80 8)))
  :unserved t :firmware "18.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ldn::detail::IUserLocalCommunicationService" 501 "DisableActionFrame"
  :unserved t :firmware "18.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ldn::detail::IUserLocalCommunicationService" 502 "SendActionFrame"
  :args ((in-raw (bytes #x14 4)))
  :buffers ((buf0 #x21))
  :unserved t :firmware "18.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ldn::detail::IUserLocalCommunicationService" 503 "RecvActionFrame"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x22))
  :outs ((out-raw (bytes #x18 8)))
  :unserved t :firmware "18.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ldn::detail::IUserLocalCommunicationService" 505 "SetHomeChannel"
  :args ((in-raw (bytes #x2 2)))
  :unserved t :firmware "18.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ldn::detail::IUserLocalCommunicationService" 600 "SetTxPower"
  :args ((in-raw (bytes #x2 2)))
  :unserved t :firmware "18.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ldn::detail::IUserLocalCommunicationService" 601 "ResetTxPower"
  :unserved t :firmware "18.0.0+" :layout "ns1/23.0.1")
