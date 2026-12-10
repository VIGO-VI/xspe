;;;; wlan.lisp - the IPC declarations of wlan's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::wlan::detail::IDetectManager" :services ("wlan:dtc") :fallback "stub_ok")
(defipc-interface "nn::wlan::detail::IGeneralServiceCreator" :fallback "stub_ok")
(defipc-interface "nn::wlan::detail::IInfraManager" :fallback "stub_ok")
(defipc-interface "nn::wlan::detail::ILocalGetActionFrame" :services ("wlan:lga") :fallback "stub_ok")
(defipc-interface "nn::wlan::detail::ILocalGetFrame" :services ("wlan:lg") :fallback "stub_ok")
(defipc-interface "nn::wlan::detail::ILocalManager" :services ("wlan:lcl") :fallback "stub_ok")
(defipc-interface "nn::wlan::detail::IPrivateServiceCreator" :services ("wlan:p") :fallback "stub_ok")
(defipc-interface "nn::wlan::detail::IPrivateWirelessCommunicationService" :fallback "stub_ok")
(defipc-interface "nn::wlan::detail::ISocketGetFrame" :services ("wlan:sg") :fallback "stub_ok")
(defipc-interface "nn::wlan::detail::ISocketManager" :services ("wlan:soc") :fallback "stub_ok")
(defipc-interface "nn::wlan::detail::IWirelessCommunicationService" :fallback "stub_ok")

(defipc-command "nn::wlan::detail::IDetectManager" 0 "Cmd0"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::wlan::detail::IDetectManager" 1 "Cmd1"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::wlan::detail::IDetectManager" 2 "Cmd2"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::wlan::detail::IDetectManager" 3 "Cmd3"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::wlan::detail::IDetectManager" 4 "Cmd4"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::wlan::detail::IDetectManager" 5 "Cmd5"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::wlan::detail::IDetectManager" 6 "Cmd6"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::wlan::detail::IDetectManager" 7 "Cmd7"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::wlan::detail::IDetectManager" 8 "Cmd8"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::wlan::detail::IDetectManager" 9 "Cmd9"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::wlan::detail::IDetectManager" 10 "Cmd10"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::wlan::detail::IDetectManager" 11 "Cmd11"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::wlan::detail::IDetectManager" 12 "Cmd12"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::wlan::detail::IDetectManager" 13 "Cmd13"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::wlan::detail::IDetectManager" 14 "Cmd14"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::wlan::detail::IDetectManager" 15 "Cmd15"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::wlan::detail::IDetectManager" 16 "Cmd16"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::wlan::detail::IDetectManager" 17 "Cmd17"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::wlan::detail::IDetectManager" 18 "Cmd18"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::wlan::detail::IDetectManager" 19 "Cmd19"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::wlan::detail::IDetectManager" 20 "Cmd20"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::wlan::detail::IDetectManager" 21 "Cmd21"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::wlan::detail::IDetectManager" 22 "Cmd22"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::wlan::detail::IDetectManager" 23 "Cmd23"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::wlan::detail::IDetectManager" 24 "Cmd24"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::wlan::detail::IDetectManager" 25 "Cmd25"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::wlan::detail::IDetectManager" 26 "Cmd26"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::wlan::detail::IDetectManager" 27 "Cmd27"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::wlan::detail::IGeneralServiceCreator" 0 "CreateWirelessCommunicationService"
  :out-objects ((out-obj0 "nn::wlan::detail::IWirelessCommunicationService"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IInfraManager" 0 "OpenMode"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::wlan::detail::IInfraManager" 1 "CloseMode"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::wlan::detail::IInfraManager" 2 "GetMacAddress"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::wlan::detail::IInfraManager" 3 "StartScan"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::wlan::detail::IInfraManager" 4 "StopScan"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::wlan::detail::IInfraManager" 5 "Connect"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::wlan::detail::IInfraManager" 6 "CancelConnect"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::wlan::detail::IInfraManager" 7 "Disconnect"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::wlan::detail::IInfraManager" 8 "GetConnectionEvent"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::wlan::detail::IInfraManager" 9 "GetConnectionStatus"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::wlan::detail::IInfraManager" 10 "GetState"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::wlan::detail::IInfraManager" 11 "GetScanResult"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::wlan::detail::IInfraManager" 12 "GetRssi"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::wlan::detail::IInfraManager" 13 "ChangeRxAntenna"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::wlan::detail::IInfraManager" 14 "GetFwVersion"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::wlan::detail::IInfraManager" 15 "RequestSleep"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::wlan::detail::IInfraManager" 16 "RequestWakeUp"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::wlan::detail::IInfraManager" 17 "ConnectWithWps"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::wlan::detail::IInfraManager" 18 "GetWakeupReason"
  :unserved t :nosig t :firmware "3.0.0+")

(defipc-command "nn::wlan::detail::IInfraManager" 19 "SetTcpSessionInformation"
  :unserved t :nosig t :firmware "3.0.0+")

(defipc-command "nn::wlan::detail::IInfraManager" 20 "RemoveTcpSessionInformation"
  :unserved t :nosig t :firmware "3.0.0+")

(defipc-command "nn::wlan::detail::IInfraManager" 21 "GetWakeupReasonRaw"
  :unserved t :nosig t :firmware "3.0.0+")

(defipc-command "nn::wlan::detail::IInfraManager" 22 "SetWakeupReasonRaw"
  :unserved t :nosig t :firmware "3.0.0+")

(defipc-command "nn::wlan::detail::IInfraManager" 23 "EnableWowlFeatures"
  :unserved t :nosig t :firmware "3.0.0+")

(defipc-command "nn::wlan::detail::IInfraManager" 24 "GetWowlStats"
  :unserved t :nosig t :firmware "3.0.0+")

(defipc-command "nn::wlan::detail::IInfraManager" 25 "ClearWowlStats"
  :unserved t :nosig t :firmware "3.0.0+")

(defipc-command "nn::wlan::detail::IInfraManager" 26 "EmulateDriverInitFail"
  :unserved t :nosig t :firmware "4.0.0+")

(defipc-command "nn::wlan::detail::IInfraManager" 27 "GetAllowedChannels"
  :unserved t :nosig t :firmware "4.0.0+")

(defipc-command "nn::wlan::detail::IInfraManager" 28 "InitializeWlan"
  :unserved t :nosig t :firmware "5.0.0+")

(defipc-command "nn::wlan::detail::IInfraManager" 29 "FinalizeWlan"
  :unserved t :nosig t :firmware "7.0.0+")

(defipc-command "nn::wlan::detail::IInfraManager" 30 "SetWowlDelayedWakeTime"
  :unserved t :nosig t :firmware "8.0.0+")

(defipc-command "nn::wlan::detail::IInfraManager" 31 "StartConcurrentCommunication"
  :unserved t :nosig t :firmware "11.0.0+")

(defipc-command "nn::wlan::detail::IInfraManager" 32 "StopConcurrentCommunication"
  :unserved t :nosig t :firmware "11.0.0+")

(defipc-command "nn::wlan::detail::IInfraManager" 33 "SendConcurrentData"
  :unserved t :nosig t :firmware "11.0.0+")

(defipc-command "nn::wlan::detail::IInfraManager" 34 "RecvConcurrentData"
  :unserved t :nosig t :firmware "11.0.0+")

(defipc-command "nn::wlan::detail::IInfraManager" 35 "CancelRecvConcurrentData"
  :unserved t :nosig t :firmware "11.0.0+")

(defipc-command "nn::wlan::detail::IInfraManager" 36 "SetConcurrentCycle"
  :unserved t :nosig t :firmware "11.0.0+")

(defipc-command "nn::wlan::detail::IInfraManager" 37 "SetConcurrentDataRate"
  :unserved t :nosig t :firmware "11.0.0+")

(defipc-command "nn::wlan::detail::IInfraManager" 38 "SetPowerSaveMode"
  :unserved t :nosig t :firmware "13.0.0+")

(defipc-command "nn::wlan::detail::ILocalGetActionFrame" 0 "GetActionFrame"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::wlan::detail::ILocalGetFrame" 0 "GetFrameRaw"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::wlan::detail::ILocalManager" 0 "OpenMode_2"
  :unserved t :nosig t :firmware "OpenMasterMode 1.0.0-8.1.0; OpenMode_2 9.0.0+")

(defipc-command "nn::wlan::detail::ILocalManager" 1 "CloseMode_2"
  :unserved t :nosig t :firmware "CloseMasterMode 1.0.0-8.1.0; CloseMode_2 9.0.0+")

(defipc-command "nn::wlan::detail::ILocalManager" 2 "GetMacAddress_2"
  :unserved t :nosig t :firmware "OpenClientMode 1.0.0-8.1.0; GetMacAddress_2 9.0.0+")

(defipc-command "nn::wlan::detail::ILocalManager" 3 "CreateBss"
  :unserved t :nosig t :firmware "CloseClientMode 1.0.0-8.1.0; CreateBss 9.0.0+")

(defipc-command "nn::wlan::detail::ILocalManager" 4 "DestroyBss"
  :unserved t :nosig t :firmware "OpenSpectatorMode 1.0.0-8.1.0; DestroyBss 9.0.0+")

(defipc-command "nn::wlan::detail::ILocalManager" 5 "StartScan_2"
  :unserved t :nosig t :firmware "CloseSpectatorMode 1.0.0-8.1.0; StartScan_2 9.0.0+")

(defipc-command "nn::wlan::detail::ILocalManager" 6 "StopScan_2"
  :unserved t :nosig t :firmware "GetMacAddress_2 1.0.0-8.1.0; StopScan_2 9.0.0+")

(defipc-command "nn::wlan::detail::ILocalManager" 7 "Connect_2"
  :unserved t :nosig t :firmware "CreateBss 1.0.0-8.1.0; Connect_2 9.0.0+")

(defipc-command "nn::wlan::detail::ILocalManager" 8 "CancelConnect_2"
  :unserved t :nosig t :firmware "DestroyBss 1.0.0-8.1.0; CancelConnect_2 9.0.0+")

(defipc-command "nn::wlan::detail::ILocalManager" 9 "Join"
  :unserved t :nosig t :firmware "StartScan_2 1.0.0-8.1.0; Join 9.0.0+")

(defipc-command "nn::wlan::detail::ILocalManager" 10 "CancelJoin"
  :unserved t :nosig t :firmware "StopScan_2 1.0.0-8.1.0; CancelJoin 9.0.0+")

(defipc-command "nn::wlan::detail::ILocalManager" 11 "Disconnect_2"
  :unserved t :nosig t :firmware "Connect_2 1.0.0-8.1.0; Disconnect_2 9.0.0+")

(defipc-command "nn::wlan::detail::ILocalManager" 12 "SetBeaconLostCount"
  :unserved t :nosig t :firmware "CancelConnect_2 1.0.0-8.1.0; SetBeaconLostCount 9.0.0+")

(defipc-command "nn::wlan::detail::ILocalManager" 13 "GetSystemEvent_2"
  :unserved t :nosig t :firmware "Join 1.0.0-8.1.0; GetSystemEvent_2 9.0.0+")

(defipc-command "nn::wlan::detail::ILocalManager" 14 "GetConnectionStatus_2"
  :unserved t :nosig t :firmware "CancelJoin 1.0.0-8.1.0; GetConnectionStatus_2 9.0.0+")

(defipc-command "nn::wlan::detail::ILocalManager" 15 "GetClientStatus"
  :unserved t :nosig t :firmware "Disconnect_2 1.0.0-8.1.0; GetClientStatus 9.0.0+")

(defipc-command "nn::wlan::detail::ILocalManager" 16 "GetBssIndicationEvent"
  :unserved t :nosig t :firmware "SetBeaconLostCount 1.0.0-8.1.0; GetBssIndicationEvent 9.0.0+")

(defipc-command "nn::wlan::detail::ILocalManager" 17 "GetBssIndicationInfo"
  :unserved t :nosig t :firmware "GetSystemEvent_2 1.0.0-8.1.0; GetBssIndicationInfo 9.0.0+")

(defipc-command "nn::wlan::detail::ILocalManager" 18 "GetState_2"
  :unserved t :nosig t :firmware "GetConnectionStatus_2 1.0.0-8.1.0; GetState_2 9.0.0+")

(defipc-command "nn::wlan::detail::ILocalManager" 19 "GetAllowedChannels"
  :unserved t :nosig t :firmware "GetClientStatus 1.0.0-8.1.0; GetAllowedChannels 9.0.0+")

(defipc-command "nn::wlan::detail::ILocalManager" 20 "AddIe"
  :unserved t :nosig t :firmware "GetBssIndicationEvent 1.0.0-8.1.0; AddIe 9.0.0+")

(defipc-command "nn::wlan::detail::ILocalManager" 21 "DeleteIe"
  :unserved t :nosig t :firmware "GetBssIndicationInfo 1.0.0-8.1.0; DeleteIe 9.0.0+")

(defipc-command "nn::wlan::detail::ILocalManager" 22 "PutFrameRaw"
  :unserved t :nosig t :firmware "GetState_2 1.0.0-8.1.0; PutFrameRaw 9.0.0+")

(defipc-command "nn::wlan::detail::ILocalManager" 23 "CancelGetFrame"
  :unserved t :nosig t :firmware "GetAllowedChannels 1.0.0-8.1.0; CancelGetFrame 9.0.0+")

(defipc-command "nn::wlan::detail::ILocalManager" 24 "CreateRxEntry"
  :unserved t :nosig t :firmware "AddIe 1.0.0-8.1.0; CreateRxEntry 9.0.0+")

(defipc-command "nn::wlan::detail::ILocalManager" 25 "DeleteRxEntry"
  :unserved t :nosig t :firmware "DeleteIe 1.0.0-8.1.0; DeleteRxEntry 9.0.0+")

(defipc-command "nn::wlan::detail::ILocalManager" 26 "AddEthertypeToRxEntry"
  :unserved t :nosig t :firmware "PutFrameRaw 1.0.0-8.1.0; AddEthertypeToRxEntry 9.0.0+")

(defipc-command "nn::wlan::detail::ILocalManager" 27 "DeleteEthertypeFromRxEntry"
  :unserved t :nosig t :firmware "CancelGetFrame 1.0.0-8.1.0; DeleteEthertypeFromRxEntry 9.0.0+")

(defipc-command "nn::wlan::detail::ILocalManager" 28 "AddMatchingDataToRxEntry"
  :unserved t :nosig t :firmware "CreateRxEntry 1.0.0-8.1.0; AddMatchingDataToRxEntry 9.0.0+")

(defipc-command "nn::wlan::detail::ILocalManager" 29 "RemoveMatchingDataFromRxEntry"
  :unserved t :nosig t :firmware "DeleteRxEntry 1.0.0-8.1.0; RemoveMatchingDataFromRxEntry 9.0.0+")

(defipc-command "nn::wlan::detail::ILocalManager" 30 "GetScanResult_2"
  :unserved t :nosig t :firmware "AddEthertypeToRxEntry 1.0.0-8.1.0; GetScanResult_2 9.0.0+")

(defipc-command "nn::wlan::detail::ILocalManager" 31 "PutActionFrameOneShot"
  :unserved t :nosig t :firmware "DeleteEthertypeFromRxEntry 1.0.0-8.1.0; PutActionFrameOneShot 9.0.0+")

(defipc-command "nn::wlan::detail::ILocalManager" 32 "SetActionFrameWithBeacon"
  :unserved t :nosig t :firmware "AddMatchingDataToRxEntry 1.0.0-8.1.0; SetActionFrameWithBeacon 9.0.0+")

(defipc-command "nn::wlan::detail::ILocalManager" 33 "CancelActionFrameWithBeacon"
  :unserved t :nosig t :firmware "RemoveMatchingDataFromRxEntry 1.0.0-8.1.0; CancelActionFrameWithBeacon 9.0.0+")

(defipc-command "nn::wlan::detail::ILocalManager" 34 "CreateRxEntryForActionFrame"
  :unserved t :nosig t :firmware "GetScanResult_2 1.0.0-8.1.0; CreateRxEntryForActionFrame 9.0.0+")

(defipc-command "nn::wlan::detail::ILocalManager" 35 "DeleteRxEntryForActionFrame"
  :unserved t :nosig t :firmware "PutActionFrameOneShot 1.0.0-8.1.0; DeleteRxEntryForActionFrame 9.0.0+")

(defipc-command "nn::wlan::detail::ILocalManager" 36 "AddSubtypeToRxEntryForActionFrame"
  :unserved t :nosig t :firmware "SetActionFrameWithBeacon 1.0.0-8.1.0; AddSubtypeToRxEntryForActionFrame 9.0.0+")

(defipc-command "nn::wlan::detail::ILocalManager" 37 "DeleteSubtypeFromRxEntryForActionFrame"
  :unserved t :nosig t :firmware "CancelActionFrameWithBeacon 1.0.0-8.1.0; DeleteSubtypeFromRxEntryForActionFrame 9.0.0+")

(defipc-command "nn::wlan::detail::ILocalManager" 38 "CancelGetActionFrame"
  :unserved t :nosig t :firmware "CreateRxEntryForActionFrame 1.0.0-8.1.0; CancelGetActionFrame 9.0.0+")

(defipc-command "nn::wlan::detail::ILocalManager" 39 "GetRssi_2"
  :unserved t :nosig t :firmware "DeleteRxEntryForActionFrame 1.0.0-8.1.0; GetRssi_2 9.0.0+")

(defipc-command "nn::wlan::detail::ILocalManager" 40 "SetMaxAssociationNumber"
  :unserved t :nosig t :firmware "AddSubtypeToRxEntryForActionFrame 1.0.0-8.1.0; SetMaxAssociationNumber 9.0.0+")

(defipc-command "nn::wlan::detail::ILocalManager" 41 "Cmd41"
  :unserved t :nosig t :firmware "DeleteSubtypeFromRxEntryForActionFrame 1.0.0-8.1.0; Cmd41 9.0.0+")

(defipc-command "nn::wlan::detail::ILocalManager" 42 "Cmd42"
  :unserved t :nosig t :firmware "CancelGetActionFrame 1.0.0-8.1.0; Cmd42 9.0.0+")

(defipc-command "nn::wlan::detail::ILocalManager" 43 "Cmd43"
  :unserved t :nosig t :firmware "GetRssi_2 1.0.0-8.1.0; Cmd43 9.0.0+")

(defipc-command "nn::wlan::detail::ILocalManager" 44 "SetMaxAssociationNumber_44"
  :unserved t :nosig t :firmware "1.0.0-8.1.0")

(defipc-command "nn::wlan::detail::ILocalManager" 45 "OpenLcsMasterMode"
  :unserved t :nosig t :firmware "9.0.0+")

(defipc-command "nn::wlan::detail::ILocalManager" 46 "CloseLcsMasterMode"
  :unserved t :nosig t :firmware "9.0.0+")

(defipc-command "nn::wlan::detail::ILocalManager" 47 "OpenLcsClientMode"
  :unserved t :nosig t :firmware "9.0.0+")

(defipc-command "nn::wlan::detail::ILocalManager" 48 "CloseLcsClientMode"
  :unserved t :nosig t :firmware "10.0.0+")

(defipc-command "nn::wlan::detail::ILocalManager" 49 "GetChannelStats"
  :unserved t :nosig t :firmware "13.0.0+")

(defipc-command "nn::wlan::detail::ILocalManager" 50 "Cmd50"
  :unserved t :nosig t :firmware "13.0.0+")

(defipc-command "nn::wlan::detail::ILocalManager" 51 "Cmd51"
  :unserved t :nosig t :firmware "13.0.0+")

(defipc-command "nn::wlan::detail::ILocalManager" 52 "Cmd52"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::wlan::detail::IPrivateServiceCreator" 0 "CreateWirelessCommunicationService"
  :out-objects ((out-obj0 "nn::wlan::detail::IWirelessCommunicationService"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IPrivateServiceCreator" 1 "CreatePrivateWirelessCommunicationService"
  :out-objects ((out-obj0 "nn::wlan::detail::IPrivateWirelessCommunicationService"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IPrivateWirelessCommunicationService" 0 "GetFwVersion"
  :buffers ((buf0 #xA))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IPrivateWirelessCommunicationService" 1 "ChangeRxAntenna"
  :unserved t :nosig t :firmware "15.0.0-16.1.0")

(defipc-command "nn::wlan::detail::IPrivateWirelessCommunicationService" 2 "ScanWithScanTime"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x19 u8 #x301))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IPrivateWirelessCommunicationService" 3 "GetWakeupReasonRaw"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IPrivateWirelessCommunicationService" 4 "SetWakeupReasonRaw"
  :unserved t :nosig t :firmware "15.0.0-20.5.0")

(defipc-command "nn::wlan::detail::IPrivateWirelessCommunicationService" 5 "EnableWowlFeatures"
  :unserved t :nosig t :firmware "15.0.0-20.5.0")

(defipc-command "nn::wlan::detail::IPrivateWirelessCommunicationService" 6 "GetWowlStats"
  :outs ((out-raw (bytes #x5C 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IPrivateWirelessCommunicationService" 7 "ClearWowlStats"
  :args ((in-raw (bytes #x2 2)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IPrivateWirelessCommunicationService" 8 "EmulateDriverInitFail"
  :unserved t :nosig t :firmware "15.0.0-19.0.1")

(defipc-command "nn::wlan::detail::IPrivateWirelessCommunicationService" 9 "GetChannelStats"
  :buffers ((buf0 #xA))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IPrivateWirelessCommunicationService" 10 "SetCalibrationTriggerOnScan"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IPrivateWirelessCommunicationService" 11 "SetMacAddress"
  :args ((in-raw (bytes #x6 2)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IPrivateWirelessCommunicationService" 12 "CreateBssNoChannelLimit"
  :buffers ((buf0 #x19 u8 #x301))
  :outs ((out-raw (bytes #x32 2)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IPrivateWirelessCommunicationService" 13 "EnableTsfTimerFunction"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IPrivateWirelessCommunicationService" 14 "DisableTsfTimerFunction"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IPrivateWirelessCommunicationService" 15 "GetDeltaTimeBetweenSystemAndTsf"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IPrivateWirelessCommunicationService" 16 "InitializeWlanProcess"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IPrivateWirelessCommunicationService" 17 "FinalizeWlanProcess"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IPrivateWirelessCommunicationService" 18 "ExecWpaCommand"
  :buffers ((buf0 #x9))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IPrivateWirelessCommunicationService" 19 "SwitchWlanDevice"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IPrivateWirelessCommunicationService" 20 "Cmd20"
  :unserved t :nosig t :firmware "15.0.0-16.1.0")

(defipc-command "nn::wlan::detail::IPrivateWirelessCommunicationService" 21 "Cmd21"
  :unserved t :nosig t :firmware "15.0.0-16.1.0")

(defipc-command "nn::wlan::detail::IPrivateWirelessCommunicationService" 22 "Cmd22"
  :unserved t :nosig t :firmware "15.0.0-16.1.0")

(defipc-command "nn::wlan::detail::ISocketGetFrame" 0 "GetFrameRaw_2"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::wlan::detail::ISocketManager" 0 "PutFrameRaw_2"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::wlan::detail::ISocketManager" 1 "CancelGetFrame_2"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::wlan::detail::ISocketManager" 2 "CreateRxEntry_2"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::wlan::detail::ISocketManager" 3 "DeleteRxEntry_2"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::wlan::detail::ISocketManager" 4 "AddEthertypeToRxEntry_2"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::wlan::detail::ISocketManager" 5 "DeleteEthertypeFromRxEntry_2"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::wlan::detail::ISocketManager" 6 "GetMacAddress_3"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::wlan::detail::ISocketManager" 7 "SwitchTsfTimerFunction"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::wlan::detail::ISocketManager" 8 "GetDeltaTimeBetweenSystemAndTsf"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::wlan::detail::ISocketManager" 9 "RegisterSharedMemory"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::wlan::detail::ISocketManager" 10 "UnregisterSharedMemory"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::wlan::detail::ISocketManager" 11 "EnableSharedMemory"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::wlan::detail::ISocketManager" 12 "SetMulticastFilter"
  :unserved t :nosig t :firmware "6.0.0+")

(defipc-command "nn::wlan::detail::IWirelessCommunicationService" 0 "OpenCommunication"
  :args ((in-raw (bytes #x3 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IWirelessCommunicationService" 1 "CloseCommunication"
  :args ((in-raw (bytes #x3 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IWirelessCommunicationService" 10 "PutActionFrame"
  :args ((in-raw (bytes #x14 4)))
  :buffers ((buf0 #x21))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IWirelessCommunicationService" 11 "GetActionFrame"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IWirelessCommunicationService" 12 "CancelGetActionFrame"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IWirelessCommunicationService" 13 "CreateRxEntryForActionFrame"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x9))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IWirelessCommunicationService" 14 "DeleteRxEntryForActionFrame"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IWirelessCommunicationService" 20 "SetActionFrameBssidFilter"
  :args ((in-raw (bytes #x6 2)))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IWirelessCommunicationService" 21 "DeleteActionFrameBssidFilter"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IWirelessCommunicationService" 30 "GetState"
  :outs ((out-raw (bytes #x2 2)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IWirelessCommunicationService" 31 "GetCommunicationSetting"
  :outs ((out-raw (bytes #x3 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IWirelessCommunicationService" 32 "GetStationStatus"
  :buffers ((buf0 #xA))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IWirelessCommunicationService" 33 "GetMacAddress"
  :outs ((out-raw (bytes #x6 2)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IWirelessCommunicationService" 40 "PutFrame"
  :buffers ((buf0 #x21))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IWirelessCommunicationService" 41 "GetFrame"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IWirelessCommunicationService" 42 "CancelGetFrame"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IWirelessCommunicationService" 43 "CreateRxEntry"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x9))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IWirelessCommunicationService" 44 "DeleteRxEntry"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IWirelessCommunicationService" 45 "AddEthertypeToRxEntry"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IWirelessCommunicationService" 46 "DeleteEthertypeFromRxEntry"
  :args ((in-raw (bytes #x2 2)))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IWirelessCommunicationService" 47 "AddMatchingDataToRxEntry"
  :args ((in-raw (bytes #x1C 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IWirelessCommunicationService" 48 "DeleteMatchingDataFromRxEntry"
  :args ((in-raw (bytes #x1C 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IWirelessCommunicationService" 50 "AddVendorSpecificIe"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x5))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IWirelessCommunicationService" 51 "DeleteVendorSpecificIe"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IWirelessCommunicationService" 60 "Scan"
  :buffers ((buf0 #x19 u8 #x301))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IWirelessCommunicationService" 61 "StopScan"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IWirelessCommunicationService" 62 "GetScanCompleteEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IWirelessCommunicationService" 63 "GetScanResults"
  :buffers ((buf0 #x6))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IWirelessCommunicationService" 70 "RegisterSharedMemory"
  :args ((in-raw (bytes #x4 4)))
  :handles ((handle0 copy) (handle1 copy) (handle2 copy) (handle3 copy) (handle4 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/22.5.0")

(defipc-command "nn::wlan::detail::IWirelessCommunicationService" 71 "UnregisterSharedMemory"
  :unserved t :firmware "0.0.0+" :layout "ns1/22.5.0")

(defipc-command "nn::wlan::detail::IWirelessCommunicationService" 72 "EnableSharedMemory"
  :unserved t :firmware "0.0.0+" :layout "ns1/22.5.0")

(defipc-command "nn::wlan::detail::IWirelessCommunicationService" 80 "RequestSleep"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IWirelessCommunicationService" 81 "RequestWakeUp"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IWirelessCommunicationService" 90 "CreateBss"
  :buffers ((buf0 #x19 u8 #x301))
  :outs ((out-raw (bytes #x32 2)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IWirelessCommunicationService" 91 "DestroyBss"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IWirelessCommunicationService" 92 "Deauthenticate"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IWirelessCommunicationService" 93 "GetStationConnectionEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IWirelessCommunicationService" 94 "GetAllowedChannels"
  :buffers ((buf0 #xA))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IWirelessCommunicationService" 95 "SetActionFrameWithBeacon"
  :buffers ((buf0 #x21))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IWirelessCommunicationService" 96 "StopActionFrameWithBeacon"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IWirelessCommunicationService" 97 "SetMaxAssociationNumber"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IWirelessCommunicationService" 98 "SetShortGiSupport"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IWirelessCommunicationService" 100 "Connect"
  :args ((in-raw (bytes #x7C 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IWirelessCommunicationService" 101 "GetConnectionEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IWirelessCommunicationService" 102 "CancelConnect"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IWirelessCommunicationService" 103 "Disconnect"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IWirelessCommunicationService" 104 "GetConnectionCompleteEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IWirelessCommunicationService" 105 "GetConnectionStatus"
  :outs ((out-raw (bytes #x32 2)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IWirelessCommunicationService" 106 "GetRssiAndSignalLevel"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IWirelessCommunicationService" 107 "SetMulticastFilter"
  :args ((in-raw (bytes #x31 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IWirelessCommunicationService" 108 "SetPowerSaveMode"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IWirelessCommunicationService" 109 "Cmd109"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "19.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IWirelessCommunicationService" 110 "GetWakeupReason"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IWirelessCommunicationService" 111 "SetTcpSessionInformation"
  :args ((in-raw (bytes #x40 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IWirelessCommunicationService" 112 "RemoveTcpSessionInformation"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IWirelessCommunicationService" 113 "SetWowlDelayedWakeTime"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IWirelessCommunicationService" 120 "Cmd120"
  :outs ((out-raw (bytes #x2C 4)))
  :unserved t :firmware "19.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IWirelessCommunicationService" 130 "Cmd130"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "20.0.0+" :layout "ns1/22.5.0")

(defipc-command "nn::wlan::detail::IWirelessCommunicationService" 140 "Cmd140"
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IWirelessCommunicationService" 200 "SetTxPower"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IWirelessCommunicationService" 201 "ResetTxPower"
  :unserved t :firmware "17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IWirelessCommunicationService" 202 "GetTxPower"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IWirelessCommunicationService" 203 "RequestIfUpDown"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IWirelessCommunicationService" 204 "Cmd204"
  :args ((in-raw (bytes #x1 1)))
  :buffers ((buf0 #x21))
  :unserved t :firmware "19.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::wlan::detail::IWirelessCommunicationService" 900 "Cmd900"
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")
