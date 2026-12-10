;;;; btm.lisp - the IPC declarations of btm's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::btm::IBtm" :fallback "stub_ok")
(defipc-interface "nn::btm::IBtmDebug" :services ("btm:dbg") :fallback "stub_ok")
(defipc-interface "nn::btm::IBtmSystem" :services ("btm:sys") :fallback "stub_ok")
(defipc-interface "nn::btm::IBtmSystemCore" :fallback "stub_ok")

(defipc-command "nn::btm::IBtm" 0 "GetState"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 1 "GetHostDeviceProperty"
  :buffers ((buf0 #x1A))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 2 "AcquireDeviceConditionEvent"
  :outs ((out-raw (bytes #x1 1)))
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 3 "GetDeviceCondition"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #xA))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 4 "SetBurstMode"
  :args ((in-raw (bytes #x7 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 5 "SetSlotMode"
  :buffers ((buf0 #x19 u8 #x301))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 6 "SetBluetoothMode"
  :unserved t :nosig t :firmware "1.0.0-8.1.1")

(defipc-command "nn::btm::IBtm" 7 "SetWlanMode"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 8 "AcquireDeviceInfoEvent"
  :outs ((out-raw (bytes #x1 1)))
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 9 "GetDeviceInfo"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #xA))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 10 "AddDeviceInfo"
  :buffers ((buf0 #x19 u8 #x301))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 11 "RemoveDeviceInfo"
  :args ((in-raw (bytes #x6 2)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 12 "IncreaseDeviceInfoOrder"
  :args ((in-raw (bytes #x6 2)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 13 "TriggerConnection"
  :args ((in-raw (bytes #xC 4)))
  :unserved t :firmware "LlrNotify 1.0.0-8.1.1; TriggerConnection 9.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 14 "EnableRadio"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 15 "DisableRadio"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 16 "HidDisconnect"
  :args ((in-raw (bytes #x6 2)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 17 "HidSetRetransmissionMode"
  :args ((in-raw (bytes #x6 2)))
  :buffers ((buf0 #x19 u8 #x301))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 18 "AcquireAwakeReqEvent"
  :outs ((out-raw (bytes #x1 1)))
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 19 "AcquireConnectionTriggerEvent"
  :outs ((out-raw (bytes #x1 1)))
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "AcquireLlrStateEvent 4.0.0-8.1.1; AcquireConnectionTriggerEvent 9.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 20 "IsConnectionTriggered"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "IsLlrStarted 4.0.0-8.1.1; IsConnectionTriggered 9.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 21 "EnableSlotSaving"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 22 "ProtectDeviceInfo"
  :args ((in-raw (bytes #x7 1)))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 23 "AcquireBleScanEvent"
  :outs ((out-raw (bytes #x1 1)))
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 24 "GetBleScanParameterGeneral"
  :args ((in-raw (bytes #x2 2)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "5.1.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 25 "GetBleScanParameterSmartDevice"
  :args ((in-raw (bytes #x2 2)))
  :outs ((out-raw (bytes #x14 4)))
  :unserved t :firmware "5.1.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 26 "StartBleScanForGeneral"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "5.1.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 27 "StopBleScanForGeneral"
  :unserved t :firmware "5.1.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 28 "GetBleScanResultsForGeneral"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "5.1.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 29 "StartBleScanForPairedDevice"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "5.1.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 30 "StopBleScanForPairedDevice"
  :unserved t :firmware "5.1.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 31 "StartBleScanForSmartDevice"
  :args ((in-raw (bytes #x14 4)))
  :unserved t :firmware "5.1.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 32 "StopBleScanForSmartDevice"
  :unserved t :firmware "5.1.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 33 "GetBleScanResultsForSmartDevice"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "5.1.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 34 "AcquireBleConnectionEvent"
  :outs ((out-raw (bytes #x1 1)))
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "5.1.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 35 "BleConnect"
  :args ((in-raw (bytes #x6 2)))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 36 "BleOverrideConnection"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "5.1.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 37 "BleDisconnect"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 38 "BleGetConnectionState"
  :buffers ((buf0 #xA))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 39 "BleGetGattClientConditionList"
  :buffers ((buf0 #x1A))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 40 "AcquireBlePairingEvent"
  :outs ((out-raw (bytes #x1 1)))
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 41 "BlePairDevice"
  :args ((in-raw (bytes #xC 4)))
  :unserved t :firmware "5.1.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 42 "BleUnpairDeviceOnBoth"
  :args ((in-raw (bytes #xC 4)))
  :unserved t :firmware "5.1.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 43 "BleUnpairDevice"
  :args ((in-raw (bytes #xE 2)))
  :unserved t :firmware "5.1.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 44 "BleGetPairedAddresses"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #xA))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "5.1.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 45 "AcquireBleServiceDiscoveryEvent"
  :outs ((out-raw (bytes #x1 1)))
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "5.1.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 46 "GetGattServices"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 47 "GetGattService"
  :args ((in-raw (bytes #x18 8)))
  :buffers ((buf0 #x1A))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 48 "GetGattIncludedServices"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 49 "GetBelongingService"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x1A))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 50 "GetGattCharacteristics"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 51 "GetGattDescriptors"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 52 "AcquireBleMtuConfigEvent"
  :outs ((out-raw (bytes #x1 1)))
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 53 "ConfigureBleMtu"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 54 "GetBleMtu"
  :args ((in-raw (bytes #x4 4)))
  :outs ((out-raw (bytes #x2 2)))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 55 "RegisterBleGattDataPath"
  :args ((in-raw (bytes #x18 8)))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 56 "UnregisterBleGattDataPath"
  :args ((in-raw (bytes #x18 8)))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 57 "RegisterAppletResourceUserId"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 58 "UnregisterAppletResourceUserId"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 59 "SetAppletResourceUserId"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 60 "AcquireBleConnectionParameterUpdateEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "8.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 61 "SetCeLength"
  :args ((in-raw (bytes #x44 4)))
  :unserved t :firmware "8.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 62 "EnsureSlotExpansion"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "9.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 63 "IsSlotExpansionEnsured"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "9.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 64 "CancelConnectionTrigger"
  :unserved t :firmware "10.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 65 "GetConnectionCapacity"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "13.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 66 "GetWlanMode"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "13.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 67 "IsSlotSavingEnabled"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "13.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 68 "IsSlotSavingForPairingEnabled"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "13.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 69 "AcquireAudioDeviceConnectionEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "13.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 70 "GetConnectedAudioDevices"
  :buffers ((buf0 #xA))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "13.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 71 "SetAudioSourceVolume"
  :args ((in-raw (bytes #x7 1)))
  :unserved t :firmware "13.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 72 "GetAudioSourceVolume"
  :args ((in-raw (bytes #x6 2)))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "13.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 73 "RequestAudioDeviceConnectionRejection"
  :unserved t :firmware "13.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 74 "CancelAudioDeviceConnectionRejection"
  :unserved t :firmware "13.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 75 "GetPairedAudioDevices"
  :buffers ((buf0 #xA))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "13.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 76 "SetWlanModeWithOption"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "13.1.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 100 "AcquireConnectionDisallowedEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "13.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 101 "GetUsecaseViolationFactor"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "13.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 110 "GetShortenedDeviceInfo"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #xA))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "13.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 111 "AcquirePairingCountUpdateEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "13.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 112 "Cmd112"
  :unserved t :nosig t :firmware "14.0.0-14.1.2")

(defipc-command "nn::btm::IBtm" 113 "Cmd113"
  :unserved t :nosig t :firmware "14.0.0-14.1.2")

(defipc-command "nn::btm::IBtm" 114 "IsFirstAudioControlConnection"
  :args ((in-raw (bytes #x6 2)))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "14.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 115 "GetShortenedDeviceCondition"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #xA))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "14.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 116 "SetAudioSinkVolume"
  :args ((in-raw (bytes #x7 1)))
  :unserved t :firmware "15.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtm" 117 "GetAudioSinkVolume"
  :args ((in-raw (bytes #x6 2)))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "15.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtmDebug" 0 "AcquireDiscoveryEvent"
  :outs ((out-raw (bytes #x1 1)))
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtmDebug" 1 "StartDiscovery"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtmDebug" 2 "CancelDiscovery"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtmDebug" 3 "IsDiscoveryEnabled"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "GetDeviceProperty 1.0.0-11.0.1; IsDiscoveryEnabled 12.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtmDebug" 4 "CreateBond"
  :buffers ((buf0 #xA))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtmDebug" 5 "CancelBond"
  :args ((in-raw (bytes #x6 2)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtmDebug" 6 "SetTsiMode"
  :args ((in-raw (bytes #x6 2)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtmDebug" 7 "GeneralTest"
  :args ((in-raw (bytes #xC 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtmDebug" 8 "HidConnect"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtmDebug" 9 "GeneralGet"
  :args ((in-raw (bytes #x6 2)))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtmDebug" 10 "GetGattClientDisconnectionReason"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x1A))
  :unserved t :firmware "5.1.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtmDebug" 11 "GetBleConnectionParameter"
  :args ((in-raw (bytes #xC 4)))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "5.1.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtmDebug" 12 "GetBleConnectionParameterRequest"
  :args ((in-raw (bytes #x4 4)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "5.1.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtmDebug" 13 "GetDiscoveredDevice"
  :args ((in-raw (bytes #x4 4)))
  :outs ((out-raw (bytes #xA 2)))
  :unserved t :firmware "12.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtmDebug" 14 "SleepAwakeLoopTest"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "15.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtmDebug" 15 "SleepTest"
  :unserved t :firmware "15.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtmDebug" 16 "MinimumAwakeTest"
  :unserved t :firmware "15.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtmDebug" 17 "ForceEnableBtm"
  :unserved t :firmware "15.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtmSystem" 0 "GetCore"
  :out-objects ((out-obj0 "nn::btm::IBtmSystemCore"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtmSystemCore" 0 "StartGamepadPairing"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtmSystemCore" 1 "CancelGamepadPairing"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtmSystemCore" 2 "ClearGamepadPairingDatabase"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtmSystemCore" 3 "GetPairedGamepadCount"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtmSystemCore" 4 "EnableRadio"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtmSystemCore" 5 "DisableRadio"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtmSystemCore" 6 "IsRadioEnabled"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtmSystemCore" 7 "AcquireRadioEvent"
  :outs ((out-raw (bytes #x1 1)))
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtmSystemCore" 8 "AcquireGamepadPairingEvent"
  :outs ((out-raw (bytes #x1 1)))
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtmSystemCore" 9 "IsGamepadPairingStarted"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtmSystemCore" 10 "StartAudioDeviceDiscovery"
  :unserved t :firmware "13.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtmSystemCore" 11 "StopAudioDeviceDiscovery"
  :unserved t :firmware "13.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtmSystemCore" 12 "IsDiscoveryingAudioDevice"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "13.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtmSystemCore" 13 "GetDiscoveredAudioDevice"
  :buffers ((buf0 #xA))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "13.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtmSystemCore" 14 "AcquireAudioDeviceConnectionEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "13.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtmSystemCore" 15 "ConnectAudioDevice"
  :args ((in-raw (bytes #x6 2)))
  :unserved t :firmware "13.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtmSystemCore" 16 "IsConnectingAudioDevice"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "13.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtmSystemCore" 17 "GetConnectedAudioDevices"
  :buffers ((buf0 #xA))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "13.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtmSystemCore" 18 "DisconnectAudioDevice"
  :args ((in-raw (bytes #x6 2)))
  :unserved t :firmware "13.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtmSystemCore" 19 "AcquirePairedAudioDeviceInfoChangedEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "13.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtmSystemCore" 20 "GetPairedAudioDevices"
  :buffers ((buf0 #xA))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "13.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtmSystemCore" 21 "RemoveAudioDevicePairing"
  :args ((in-raw (bytes #x6 2)))
  :unserved t :firmware "13.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtmSystemCore" 22 "RequestAudioDeviceConnectionRejection"
  :args ((pid pid))
  :unserved t :firmware "13.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtmSystemCore" 23 "CancelAudioDeviceConnectionRejection"
  :args ((pid pid))
  :unserved t :firmware "13.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtmUserCore" 1 "GetBleScanFilterParameter"
  :args ((in-raw (bytes #x2 2)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtmUserCore" 2 "GetBleScanFilterParameter2"
  :args ((in-raw (bytes #x2 2)))
  :outs ((out-raw (bytes #x14 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtmUserCore" 3 "StartBleScanForGeneral_2"
  :args ((pid pid) (in-raw (bytes #x8 8)))
  :unserved t :unsorted t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtmUserCore" 4 "StopBleScanForGeneral_2"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtmUserCore" 5 "GetBleScanResultsForGeneral_2"
  :args ((pid pid))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtmUserCore" 6 "StartBleScanForPaired_2"
  :args ((pid pid) (in-raw (bytes #x8 8)))
  :unserved t :unsorted t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtmUserCore" 7 "StopBleScanForPaired_2"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtmUserCore" 8 "StartBleScanForSmartDevice_2"
  :args ((pid pid) (in-raw (bytes #x18 8)))
  :unserved t :unsorted t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtmUserCore" 9 "StopBleScanForSmartDevice_2"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtmUserCore" 10 "GetBleScanResultsForSmartDevice_2"
  :args ((pid pid))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtmUserCore" 18 "BleConnect_2"
  :args ((pid pid) (in-raw (bytes #x8 8)))
  :unserved t :unsorted t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtmUserCore" 19 "BleDisconnect_2"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtmUserCore" 20 "BleGetConnectionState_2"
  :args ((pid pid))
  :buffers ((buf0 #xA))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtmUserCore" 22 "BlePairDevice_2"
  :args ((in-raw (bytes #xC 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtmUserCore" 23 "BleUnPairDevice_2"
  :args ((in-raw (bytes #xC 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtmUserCore" 24 "BleUnPairDevice2"
  :args ((in-raw (bytes #xE 2)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtmUserCore" 25 "BleGetPairedDevices"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #xA))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtmUserCore" 27 "GetGattServices_2"
  :args ((pid pid) (in-raw (bytes #x8 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :unsorted t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtmUserCore" 28 "GetGattService_2"
  :args ((pid pid) (in-raw (bytes #x18 8)))
  :buffers ((buf0 #x1A))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :unsorted t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtmUserCore" 29 "GetGattIncludedServices_2"
  :args ((pid pid) (in-raw (bytes #x8 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :unsorted t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtmUserCore" 30 "GetBelongingGattService"
  :args ((pid pid) (in-raw (bytes #x8 8)))
  :buffers ((buf0 #x1A))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :unsorted t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtmUserCore" 31 "GetGattCharacteristics_2"
  :args ((pid pid) (in-raw (bytes #x8 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :unsorted t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtmUserCore" 32 "GetGattDescriptors_2"
  :args ((pid pid) (in-raw (bytes #x8 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :unsorted t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtmUserCore" 34 "ConfigureBleMtu_2"
  :args ((pid pid) (in-raw (bytes #x8 8)))
  :unserved t :unsorted t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtmUserCore" 35 "GetBleMtu_2"
  :args ((pid pid) (in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x2 2)))
  :unserved t :unsorted t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtmUserCore" 36 "RegisterBleGattDataPath_2"
  :args ((pid pid) (in-raw (bytes #x18 8)))
  :unserved t :unsorted t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::btm::IBtmUserCore" 37 "UnregisterBleGattDataPath_2"
  :args ((pid pid) (in-raw (bytes #x18 8)))
  :unserved t :unsorted t :firmware "0.0.0+" :layout "ns1/23.0.1")
