;;;; bluetoot.lisp - the IPC declarations of bluetooth's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::bluetooth::IBluetoothDriver" :fallback "stub_ok")
(defipc-interface "nn::bluetooth::IBluetoothUser" :fallback "stub_ok")

(defipc-command "nn::bluetooth::IBluetoothDriver" 0 "InitializeBluetoothDriver"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 1 "InitializeBluetooth"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 2 "EnableBluetooth"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 3 "DisableBluetooth"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 4 "FinalizeBluetooth"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 5 "GetAdapterProperties"
  :buffers ((buf0 #x1A))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 6 "GetAdapterProperty"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x1A))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 7 "SetAdapterProperty"
  :buffers ((buf0 #x19 u8 #x301))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 8 "StartInquiry"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 9 "StopInquiry"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 10 "CreateBond"
  :args ((in-raw (bytes #xC 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 11 "RemoveBond"
  :args ((in-raw (bytes #x6 2)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 12 "CancelBond"
  :args ((in-raw (bytes #x6 2)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 13 "RespondToPinRequest"
  :args ((in-raw (bytes #x17 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 14 "RespondToSspRequest"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 15 "GetEventInfo"
  :buffers ((buf0 #xA))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 16 "InitializeHid"
  :args ((in-raw (bytes #x2 2)))
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 17 "OpenHidConnection"
  :args ((in-raw (bytes #x6 2)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 18 "CloseHidConnection"
  :args ((in-raw (bytes #x6 2)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 19 "WriteHidData"
  :args ((in-raw (bytes #x6 2)))
  :buffers ((buf0 #x19 u8 #x301))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 20 "WriteHidData2"
  :args ((in-raw (bytes #x6 2)))
  :buffers ((buf0 #x9))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 21 "SetHidReport"
  :args ((in-raw (bytes #xC 4)))
  :buffers ((buf0 #x19 u8 #x301))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 22 "GetHidReport"
  :args ((in-raw (bytes #xC 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 23 "TriggerConnection"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 24 "AddPairedDeviceInfo"
  :buffers ((buf0 #x19 u8 #x301))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 25 "GetPairedDeviceInfo"
  :args ((in-raw (bytes #x6 2)))
  :buffers ((buf0 #x1A))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 26 "FinalizeHid"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 27 "GetHidEventInfo"
  :buffers ((buf0 #xA))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 28 "SetTsi"
  :args ((in-raw (bytes #x7 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 29 "EnableBurstMode"
  :args ((in-raw (bytes #x7 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 30 "SetZeroRetransmission"
  :args ((in-raw (bytes #x6 2)))
  :buffers ((buf0 #x9))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 31 "EnableMcMode"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 32 "EnableLlrScan"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 33 "DisableLlrScan"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 34 "EnableRadio"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 35 "SetVisibility"
  :args ((in-raw (bytes #x2 2)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 36 "EnableTbfcScan"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "EnableTbfcScan 4.0.0-8.1.1; EnableTbfcScan 4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 37 "RegisterHidReportEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 38 "GetHidReportEventInfo"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 39 "GetLatestPlr"
  :buffers ((buf0 #xA))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 40 "GetPendingConnections"
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 41 "GetChannelMap"
  :buffers ((buf0 #xA) (buf1 #xA))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 42 "EnableTxPowerBoostSetting"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 43 "IsTxPowerBoostSettingEnabled"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 44 "EnableAfhSetting"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 45 "IsAfhSettingEnabled"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 46 "InitializeBle"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "InitializeBle 5.0.0-8.1.1; InitializeBle 5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 47 "EnableBle"
  :unserved t :firmware "EnableBle 5.0.0-8.1.1; EnableBle 5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 48 "DisableBle"
  :unserved t :firmware "DisableBle 5.0.0-8.1.1; DisableBle 5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 49 "FinalizeBle"
  :unserved t :firmware "FinalizeBle 5.0.0-8.1.1; FinalizeBle 5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 50 "SetBleVisibility"
  :args ((in-raw (bytes #x2 2)))
  :unserved t :firmware "SetBleVisibility 5.0.0-8.1.1; SetBleVisibility 5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 51 "SetBleConnectionParameter"
  :args ((in-raw (bytes #x14 4)))
  :unserved t :firmware "SetBleConnectionParameter 5.0.0+; SetLeConnectionParameter 5.0.0-8.1.1" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 52 "SetBleDefaultConnectionParameter"
  :args ((in-raw (bytes #xC 4)))
  :unserved t :firmware "SetBleDefaultConnectionParameter 5.0.0+; SetLeDefaultConnectionParameter 5.0.0-8.1.1" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 53 "SetBleAdvertiseData"
  :buffers ((buf0 #x19 u8 #x301))
  :unserved t :firmware "SetBleAdvertiseData 5.0.0-8.1.1; SetBleAdvertiseData 5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 54 "SetBleAdvertiseParameter"
  :args ((in-raw (bytes #xA 2)))
  :unserved t :firmware "SetBleAdvertiseParameter 5.0.0-8.1.1; SetBleAdvertiseParameter 5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 55 "StartBleScan"
  :unserved t :firmware "StartBleScan 5.0.0-8.1.1; StartBleScan 5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 56 "StopBleScan"
  :unserved t :firmware "StopBleScan 5.0.0-8.1.1; StopBleScan 5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 57 "AddBleScanFilterCondition"
  :buffers ((buf0 #x19 u8 #x301))
  :unserved t :firmware "AddBleScanFilterCondition 5.0.0-8.1.1; AddBleScanFilterCondition 5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 58 "DeleteBleScanFilterCondition"
  :buffers ((buf0 #x19 u8 #x301))
  :unserved t :firmware "DeleteBleScanFilterCondition 5.0.0-8.1.1; DeleteBleScanFilterCondition 5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 59 "DeleteBleScanFilter"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "DeleteBleScanFilter 5.0.0-8.1.1; DeleteBleScanFilter 5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 60 "ClearBleScanFilters"
  :unserved t :firmware "ClearBleScanFilters 5.0.0-8.1.1; ClearBleScanFilters 5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 61 "EnableBleScanFilter"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "EnableBleScanFilter 5.0.0-8.1.1; EnableBleScanFilter 5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 62 "RegisterGattClient"
  :args ((in-raw (bytes #x14 4)))
  :unserved t :firmware "RegisterGattClient 5.0.0-8.1.1; RegisterGattClient 5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 63 "UnregisterGattClient"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "UnregisterGattClient 5.0.0-8.1.1; UnregisterGattClient 5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 64 "UnregisterAllGattClients"
  :unserved t :firmware "UnregisterAllGattClients 5.0.0-8.1.1; UnregisterAllGattClients 5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 65 "ConnectGattServer"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "ConnectGattServer 5.0.0-8.1.1; ConnectGattServer 5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 66 "CancelConnectGattServer"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "CancelConnectGattServer 5.1.0-8.1.1; CancelConnectGattServer 5.1.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 67 "DisconnectGattServer"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 68 "GetGattAttribute"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "GetGattAttribute 5.0.0-8.1.1; GetGattAttribute 5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 69 "GetGattService"
  :args ((in-raw (bytes #x18 8)))
  :unserved t :firmware "GetGattService 5.0.0-8.1.1; GetGattService 5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 70 "ConfigureAttMtu"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "ConfigureAttMtu 5.0.0-8.1.1; ConfigureAttMtu 5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 71 "RegisterGattServer"
  :args ((in-raw (bytes #x14 4)))
  :unserved t :firmware "RegisterGattServer 5.0.0-8.1.1; RegisterGattServer 5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 72 "UnregisterGattServer"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "UnregisterGattServer 5.0.0-8.1.1; UnregisterGattServer 5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 73 "ConnectGattClient"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "ConnectGattClient 5.0.0-8.1.1; ConnectGattClient 5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 74 "DisconnectGattClient"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "DisconnectGattClient 5.0.0+; LeServerDisconnect 5.0.0-8.1.1" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 75 "AddGattService"
  :args ((in-raw (bytes #x18 8)))
  :unserved t :firmware "AddGattService 5.0.0-8.1.1; AddGattService 5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 76 "EnableGattService"
  :args ((in-raw (bytes #x18 8)))
  :unserved t :firmware "EnableGattService 5.0.0-8.1.1; EnableGattService 5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 77 "AddGattCharacteristic"
  :args ((in-raw (bytes #x2C 4)))
  :unserved t :firmware "AddGattCharacteristic 5.0.0-8.1.1; AddGattCharacteristic 5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 78 "AddGattDescriptor"
  :args ((in-raw (bytes #x2C 4)))
  :unserved t :firmware "AddGattDescriptor 5.0.0-8.1.1; AddGattDescriptor 5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 79 "GetBleManagedEventInfo"
  :buffers ((buf0 #xA))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "GetBleManagedEventInfo 5.0.0-8.1.1; GetBleManagedEventInfo 5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 80 "GetGattFirstCharacteristic"
  :args ((in-raw (bytes #x34 4)))
  :outs ((out-raw (bytes #x1C 4)))
  :unserved t :firmware "GetGattFirstCharacteristic 5.0.0-8.1.1; GetGattFirstCharacteristic 5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 81 "GetGattNextCharacteristic"
  :args ((in-raw (bytes #x4C 4)))
  :outs ((out-raw (bytes #x1C 4)))
  :unserved t :firmware "GetGattNextCharacteristic 5.0.0-8.1.1; GetGattNextCharacteristic 5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 82 "GetGattFirstDescriptor"
  :args ((in-raw (bytes #x4C 4)))
  :outs ((out-raw (bytes #x18 8)))
  :unserved t :firmware "GetGattFirstDescriptor 5.0.0-8.1.1; GetGattFirstDescriptor 5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 83 "GetGattNextDescriptor"
  :args ((in-raw (bytes #x64 4)))
  :outs ((out-raw (bytes #x18 8)))
  :unserved t :firmware "GetGattNextDescriptor 5.0.0-8.1.1; GetGattNextDescriptor 5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 84 "RegisterGattManagedDataPath"
  :args ((in-raw (bytes #x14 4)))
  :unserved t :firmware "RegisterGattManagedDataPath 5.0.0-8.1.1; RegisterGattManagedDataPath 5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 85 "UnregisterGattManagedDataPath"
  :args ((in-raw (bytes #x14 4)))
  :unserved t :firmware "UnregisterGattManagedDataPath 5.0.0-8.1.1; UnregisterGattManagedDataPath 5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 86 "RegisterGattHidDataPath"
  :args ((in-raw (bytes #x14 4)))
  :unserved t :firmware "RegisterGattHidDataPath 5.0.0-8.1.1; RegisterGattHidDataPath 5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 87 "UnregisterGattHidDataPath"
  :args ((in-raw (bytes #x14 4)))
  :unserved t :firmware "UnregisterGattHidDataPath 5.0.0-8.1.1; UnregisterGattHidDataPath 5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 88 "RegisterGattDataPath"
  :args ((in-raw (bytes #x14 4)))
  :unserved t :firmware "RegisterGattDataPath 5.0.0-8.1.1; RegisterGattDataPath 5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 89 "UnregisterGattDataPath"
  :args ((in-raw (bytes #x14 4)))
  :unserved t :firmware "UnregisterGattDataPath 5.0.0-8.1.1; UnregisterGattDataPath 5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 90 "ReadGattCharacteristic"
  :args ((in-raw (bytes #x38 8)))
  :unserved t :firmware "ReadGattCharacteristic 5.0.0-8.1.1; ReadGattCharacteristic 5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 91 "ReadGattDescriptor"
  :args ((in-raw (bytes #x50 8)))
  :unserved t :firmware "ReadGattDescriptor 5.0.0-8.1.1; ReadGattDescriptor 5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 92 "WriteGattCharacteristic"
  :args ((in-raw (bytes #x38 8)))
  :buffers ((buf0 #x9))
  :unserved t :firmware "WriteGattCharacteristic 5.0.0-8.1.1; WriteGattCharacteristic 5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 93 "WriteGattDescriptor"
  :args ((in-raw (bytes #x50 8)))
  :buffers ((buf0 #x9))
  :unserved t :firmware "WriteGattDescriptor 5.0.0-8.1.1; WriteGattDescriptor 5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 94 "RegisterGattNotification"
  :args ((in-raw (bytes #x38 8)))
  :unserved t :firmware "RegisterGattNotification 5.0.0-8.1.1; RegisterGattNotification 5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 95 "UnregisterGattNotification"
  :args ((in-raw (bytes #x38 8)))
  :unserved t :firmware "UnregisterGattNotification 5.0.0-8.1.1; UnregisterGattNotification 5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 96 "GetLeHidEventInfo"
  :buffers ((buf0 #xA))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 97 "RegisterBleHidEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 98 "SetBleScanParameter"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "SetBleScanParameter 5.1.0-8.1.1; SetBleScanParameter 5.1.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 99 "MoveToSecondaryPiconet"
  :args ((in-raw (bytes #x6 2)))
  :unserved t :firmware "10.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 100 "IsBluetoothEnabled"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "12.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 101 "ForceEnableBluetooth"
  :unserved t :firmware "15.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 102 "EnableBluetoothStub"
  :unserved t :firmware "15.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 128 "AcquireAudioEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "12.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 129 "GetAudioEventInfo"
  :buffers ((buf0 #xA))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "12.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 130 "OpenAudioConnection"
  :args ((in-raw (bytes #x6 2)))
  :unserved t :firmware "12.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 131 "CloseAudioConnection"
  :args ((in-raw (bytes #x6 2)))
  :unserved t :firmware "12.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 132 "OpenAudioOut"
  :args ((in-raw (bytes #x6 2)))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "12.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 133 "CloseAudioOut"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "12.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 134 "AcquireAudioOutStateChangedEvent"
  :args ((in-raw (bytes #x4 4)))
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "12.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 135 "StartAudioOut"
  :args ((in-raw (bytes #x18 8)))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "12.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 136 "StopAudioOut"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "12.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 137 "GetAudioOutState"
  :args ((in-raw (bytes #x4 4)))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "12.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 138 "GetAudioOutFeedingCodec"
  :args ((in-raw (bytes #x4 4)))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "12.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 139 "GetAudioOutFeedingParameter"
  :args ((in-raw (bytes #x4 4)))
  :outs ((out-raw (bytes #xC 4)))
  :unserved t :firmware "12.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 140 "AcquireAudioOutBufferAvailableEvent"
  :args ((in-raw (bytes #x4 4)))
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "12.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 141 "SendAudioData"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x9))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "12.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 142 "AcquireAudioControlInputStateChangedEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "12.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 143 "GetAudioControlInputState"
  :buffers ((buf0 #xA))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "12.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 144 "AcquireAudioConnectionStateChangedEvent"
  :unserved t :nosig t :firmware "12.0.0-13.2.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 145 "GetConnectedAudioDevice"
  :unserved t :nosig t :firmware "12.0.0-13.2.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 146 "CloseAudioControlInput"
  :args ((in-raw (bytes #x6 2)))
  :unserved t :firmware "13.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 147 "RegisterAudioControlNotification"
  :args ((in-raw (bytes #xC 4)))
  :unserved t :firmware "13.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 148 "SendAudioControlPassthroughCommand"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "13.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 149 "SendAudioControlSetAbsoluteVolumeCommand"
  :args ((in-raw (bytes #xC 4)))
  :unserved t :firmware "13.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 150 "AcquireAudioSinkVolumeLocallyChangedEvent"
  :args ((in-raw (bytes #x4 4)))
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "14.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 151 "AcquireAudioSinkVolumeUpdateRequestCompletedEvent"
  :args ((in-raw (bytes #x4 4)))
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "14.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 152 "GetAudioSinkVolume"
  :args ((in-raw (bytes #x4 4)))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "14.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 153 "RequestUpdateAudioSinkVolume"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "14.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 154 "IsAudioSinkVolumeSupported"
  :args ((in-raw (bytes #x4 4)))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "14.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 155 "IsAudioSinkVolumeSupported2"
  :args ((in-raw (bytes #x6 2)))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "15.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 256 "IsManufacturingMode"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 257 "EmulateBluetoothCrash"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "7.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothDriver" 258 "GetBleChannelMap"
  :buffers ((buf0 #xA) (buf1 #xA))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "9.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothUser" 0 "LeClientReadCharacteristic"
  :args ((pid pid) (in-raw (bytes #x38 8)))
  :unserved t :unsorted t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothUser" 1 "LeClientReadDescriptor"
  :args ((pid pid) (in-raw (bytes #x50 8)))
  :unserved t :unsorted t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothUser" 2 "LeClientWriteCharacteristic"
  :args ((pid pid) (in-raw (bytes #x38 8)))
  :buffers ((buf0 #x9))
  :unserved t :unsorted t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothUser" 3 "LeClientWriteDescriptor"
  :args ((pid pid) (in-raw (bytes #x50 8)))
  :buffers ((buf0 #x9))
  :unserved t :unsorted t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothUser" 4 "LeClientRegisterNotification"
  :args ((pid pid) (in-raw (bytes #x38 8)))
  :unserved t :unsorted t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothUser" 5 "LeClientDeregisterNotification"
  :args ((pid pid) (in-raw (bytes #x38 8)))
  :unserved t :unsorted t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothUser" 6 "SetLeResponse"
  :args ((pid pid) (in-raw (bytes #x30 8)))
  :buffers ((buf0 #x9))
  :unserved t :unsorted t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothUser" 7 "LeSendIndication"
  :args ((pid pid) (in-raw (bytes #x30 8)))
  :buffers ((buf0 #x9))
  :unserved t :unsorted t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothUser" 8 "GetLeEventInfo"
  :args ((pid pid))
  :buffers ((buf0 #xA))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bluetooth::IBluetoothUser" 9 "RegisterBleEvent"
  :args ((pid pid))
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")
