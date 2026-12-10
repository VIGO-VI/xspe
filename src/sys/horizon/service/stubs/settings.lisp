;;;; settings.lisp - the IPC declarations of settings's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::settings::IFactorySettingsServer" :services ("set:cal") :fallback "stub_ok")
(defipc-interface "nn::settings::IFirmwareDebugSettingsServer" :services ("set:fd") :fallback "stub_ok")
(defipc-interface "nn::settings::ISettingsItemKeyIterator" :fallback "stub_ok")

(defipc-command "nn::settings::IFactorySettingsServer" 0 "GetBluetoothBdAddress"
  :outs ((out-raw (bytes #x6 2)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::IFactorySettingsServer" 1 "GetConfigurationId1"
  :outs ((out-raw (bytes #x1E 2)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::IFactorySettingsServer" 2 "GetAccelerometerOffset"
  :outs ((out-raw (bytes #x6 2)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::IFactorySettingsServer" 3 "GetAccelerometerScale"
  :outs ((out-raw (bytes #x6 2)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::IFactorySettingsServer" 4 "GetGyroscopeOffset"
  :outs ((out-raw (bytes #x6 2)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::IFactorySettingsServer" 5 "GetGyroscopeScale"
  :outs ((out-raw (bytes #x6 2)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::IFactorySettingsServer" 6 "GetWirelessLanMacAddress"
  :outs ((out-raw (bytes #x6 2)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::IFactorySettingsServer" 7 "GetWirelessLanCountryCodeCount"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::IFactorySettingsServer" 8 "GetWirelessLanCountryCodes"
  :buffers ((buf0 #xA))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::IFactorySettingsServer" 9 "GetSerialNumber"
  :outs ((out-raw (bytes #x18 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::IFactorySettingsServer" 10 "SetInitialSystemAppletProgramId"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::IFactorySettingsServer" 11 "SetOverlayDispProgramId"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::IFactorySettingsServer" 12 "GetBatteryLot"
  :outs ((out-raw (bytes #x18 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1" :note "ns2/23.0.1 differs: in 0x0 out 0x1A")

(defipc-command "nn::settings::IFactorySettingsServer" 14 "GetEciDeviceCertificate"
  :buffers ((buf0 #x16))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::IFactorySettingsServer" 15 "GetEticketDeviceCertificate"
  :buffers ((buf0 #x16))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::IFactorySettingsServer" 16 "GetSslKey"
  :buffers ((buf0 #x16))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::IFactorySettingsServer" 17 "GetSslCertificate"
  :buffers ((buf0 #x16))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::IFactorySettingsServer" 18 "GetGameCardKey"
  :buffers ((buf0 #x16))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::IFactorySettingsServer" 19 "GetGameCardCertificate"
  :buffers ((buf0 #x16))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::IFactorySettingsServer" 20 "GetEciDeviceKey"
  :outs ((out-raw (bytes #x58 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::IFactorySettingsServer" 21 "GetEticketDeviceKey"
  :buffers ((buf0 #x16))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::IFactorySettingsServer" 22 "GetSpeakerParameter"
  :outs ((out-raw (bytes #x5A 2)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::IFactorySettingsServer" 23 "GetLcdVendorId"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::IFactorySettingsServer" 24 "GetEciDeviceCertificate2"
  :buffers ((buf0 #x16))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::IFactorySettingsServer" 25 "GetEciDeviceKey2"
  :buffers ((buf0 #x16))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::IFactorySettingsServer" 26 "GetAmiiboKey"
  :outs ((out-raw (bytes #x58 8)))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::IFactorySettingsServer" 27 "GetAmiiboEcqvCertificate"
  :outs ((out-raw (bytes #x18 8)))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::IFactorySettingsServer" 28 "GetAmiiboEcdsaCertificate"
  :outs ((out-raw (bytes #x74 4)))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::IFactorySettingsServer" 29 "GetAmiiboEcqvBlsKey"
  :outs ((out-raw (bytes #x48 8)))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::IFactorySettingsServer" 30 "GetAmiiboEcqvBlsCertificate"
  :outs ((out-raw (bytes #x24 4)))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::IFactorySettingsServer" 31 "GetAmiiboEcqvBlsRootCertificate"
  :outs ((out-raw (bytes #x94 4)))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::IFactorySettingsServer" 32 "GetUsbTypeCPowerSourceCircuitVersion"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::IFactorySettingsServer" 33 "GetAnalogStickModuleTypeL"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "8.1.1+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::IFactorySettingsServer" 34 "GetAnalogStickModelParameterL"
  :outs ((out-raw (bytes #x12 2)))
  :unserved t :firmware "8.1.1+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::IFactorySettingsServer" 35 "GetAnalogStickFactoryCalibrationL"
  :outs ((out-raw (bytes #x9 1)))
  :unserved t :firmware "8.1.1+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::IFactorySettingsServer" 36 "GetAnalogStickModuleTypeR"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "8.1.1+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::IFactorySettingsServer" 37 "GetAnalogStickModelParameterR"
  :outs ((out-raw (bytes #x12 2)))
  :unserved t :firmware "8.1.1+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::IFactorySettingsServer" 38 "GetAnalogStickFactoryCalibrationR"
  :outs ((out-raw (bytes #x9 1)))
  :unserved t :firmware "8.1.1+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::IFactorySettingsServer" 39 "GetConsoleSixAxisSensorModuleType"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "8.1.1+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::IFactorySettingsServer" 40 "GetConsoleSixAxisSensorHorizontalOffset"
  :outs ((out-raw (bytes #x6 2)))
  :unserved t :firmware "8.1.1+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::IFactorySettingsServer" 41 "GetBatteryVersion"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::IFactorySettingsServer" 42 "GetDeviceId"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "10.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::IFactorySettingsServer" 43 "GetConsoleSixAxisSensorMountType"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "10.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::IFactorySettingsServer" 119 "GetRegionCode"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "22.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::IFirmwareDebugSettingsServer" 2 "SetSettingsItemValue"
  :buffers ((buf0 #x19 u8 #x301) (buf1 #x19 u8 #x301) (buf2 #x5))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::IFirmwareDebugSettingsServer" 3 "ResetSettingsItemValue"
  :buffers ((buf0 #x19 u8 #x301) (buf1 #x19 u8 #x301))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::IFirmwareDebugSettingsServer" 4 "ISettingsItemKeyIterator"
  :buffers ((buf0 #x19 u8 #x301))
  :out-objects ((out-obj0 "nn::settings::ISettingsItemKeyIterator"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::IFirmwareDebugSettingsServer" 10 "ReadSettings"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::IFirmwareDebugSettingsServer" 11 "ResetSettings"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::IFirmwareDebugSettingsServer" 20 "SetWebInspectorFlag"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::IFirmwareDebugSettingsServer" 21 "SetAllowedSslHosts"
  :buffers ((buf0 #x5))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::IFirmwareDebugSettingsServer" 22 "SetHostFsMountPoint"
  :buffers ((buf0 #x15))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::IFirmwareDebugSettingsServer" 23 "SetMemoryUsageRateFlag"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "9.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::IFirmwareDebugSettingsServer" 24 "CommitSettings"
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::IFirmwareDebugSettingsServer" 27 "SetHttpAuthConfigs"
  :buffers ((buf0 #x5))
  :unserved t :firmware "21.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISettingsItemKeyIterator" 0 "GoNext"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISettingsItemKeyIterator" 1 "GetKeySize"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISettingsItemKeyIterator" 2 "GetKey"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISettingsServer" 10 "GetFirmwareVersionForDebug"
  :buffers ((buf0 #x16))
  :unserved t :firmware "9.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISettingsServer" 12 "GetKeyCodeMapByPort"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x16))
  :unserved t :firmware "18.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 0 "SetLanguageCode"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 1 "SetNetworkSettings"
  :buffers ((buf0 #x5))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 2 "GetNetworkSettings"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 5 "GetFirmwareVersionDigest"
  :outs ((out-raw (bytes #x40 8)))
  :unserved t :firmware "5.0.0+ nxOnly" :layout "ns1/22.5.0")

(defipc-command "nn::settings::ISystemSettingsServer" 9 "GetBacklightSettings"
  :outs ((out-raw (bytes #x28 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 10 "SetBacklightSettings"
  :args ((in-raw (bytes #x28 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 11 "SetBluetoothDevicesSettings"
  :buffers ((buf0 #x5))
  :unserved t :firmware "0.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 12 "GetBluetoothDevicesSettings"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 13 "GetExternalSteadyClockSourceId"
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 14 "SetExternalSteadyClockSourceId"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 15 "GetUserSystemClockContext"
  :outs ((out-raw (bytes #x20 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 16 "SetUserSystemClockContext"
  :args ((in-raw (bytes #x20 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 17 "GetAccountSettings"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 18 "SetAccountSettings"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 19 "GetAudioVolume"
  :args ((in-raw (bytes #x4 4)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 20 "SetAudioVolume"
  :args ((in-raw (bytes #xC 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 21 "GetEulaVersions"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 22 "SetEulaVersions"
  :buffers ((buf0 #x5))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 25 "GetConsoleInformationUploadFlag"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 26 "SetConsoleInformationUploadFlag"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 27 "GetAutomaticApplicationDownloadFlag"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 28 "SetAutomaticApplicationDownloadFlag"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 29 "GetNotificationSettings"
  :outs ((out-raw (bytes #x18 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 30 "SetNotificationSettings"
  :args ((in-raw (bytes #x18 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 31 "GetAccountNotificationSettings"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 32 "SetAccountNotificationSettings"
  :buffers ((buf0 #x5))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 39 "GetTvSettings"
  :outs ((out-raw (bytes #x20 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 40 "SetTvSettings"
  :args ((in-raw (bytes #x20 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 41 "GetEdid"
  :buffers ((buf0 #x1A))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 42 "SetEdid"
  :buffers ((buf0 #x19 u8 #x301))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 43 "GetAudioOutputMode"
  :args ((in-raw (bytes #x4 4)))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 44 "SetAudioOutputMode"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 49 "GetDataDeletionSettings"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 50 "SetDataDeletionSettings"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 51 "GetInitialSystemAppletProgramId"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 52 "GetOverlayDispProgramId"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 53 "GetDeviceTimeZoneLocationName"
  :outs ((out-raw (bytes #x24 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 54 "SetDeviceTimeZoneLocationName"
  :args ((in-raw (bytes #x24 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 55 "GetWirelessCertificationFileSize"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 56 "GetWirelessCertificationFile"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 57 "SetRegionCode"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 58 "GetNetworkSystemClockContext"
  :outs ((out-raw (bytes #x20 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 59 "SetNetworkSystemClockContext"
  :args ((in-raw (bytes #x20 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 60 "IsUserSystemClockAutomaticCorrectionEnabled"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 61 "SetUserSystemClockAutomaticCorrectionEnabled"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 63 "GetPrimaryAlbumStorage"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 64 "SetPrimaryAlbumStorage"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 65 "GetUsb30EnableFlag"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 66 "SetUsb30EnableFlag"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 67 "GetBatteryLot"
  :outs ((out-raw (bytes #x18 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1" :note "ns2/23.0.1 differs: in 0x0 out 0x1A")

(defipc-command "nn::settings::ISystemSettingsServer" 68 "GetSerialNumber"
  :outs ((out-raw (bytes #x18 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 69 "GetNfcEnableFlag"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 70 "SetNfcEnableFlag"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 71 "GetSleepSettings"
  :outs ((out-raw (bytes #xC 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 72 "SetSleepSettings"
  :args ((in-raw (bytes #xC 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 73 "GetWirelessLanEnableFlag"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 74 "SetWirelessLanEnableFlag"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 75 "GetInitialLaunchSettings"
  :outs ((out-raw (bytes #x20 8)))
  :unserved t :firmware "0.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 76 "SetInitialLaunchSettings"
  :args ((in-raw (bytes #x20 8)))
  :unserved t :firmware "0.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 77 "GetDeviceNickName"
  :buffers ((buf0 #x16))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 78 "SetDeviceNickName"
  :buffers ((buf0 #x15))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 79 "GetProductModel"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 80 "GetLdnChannel"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 81 "SetLdnChannel"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 82 "AcquireTelemetryDirtyFlagEventHandle"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 83 "GetTelemetryDirtyFlags"
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 84 "GetPtmBatteryLot"
  :outs ((out-raw (bytes #x18 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1" :note "ns2/23.0.1 differs: in 0x0 out 0x1A")

(defipc-command "nn::settings::ISystemSettingsServer" 85 "SetPtmBatteryLot"
  :args ((in-raw (bytes #x18 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1" :note "ns2/23.0.1 differs: in 0x1A out 0x0")

(defipc-command "nn::settings::ISystemSettingsServer" 86 "GetPtmFuelGaugeParameter"
  :outs ((out-raw (bytes #x18 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 87 "SetPtmFuelGaugeParameter"
  :args ((in-raw (bytes #x18 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 88 "GetBluetoothEnableFlag"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 89 "SetBluetoothEnableFlag"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 92 "GetShutdownRtcValue"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 93 "AcquireFatalDirtyFlagEventHandle"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 94 "GetFatalDirtyFlags"
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 95 "GetAutoUpdateEnableFlag"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 96 "SetAutoUpdateEnableFlag"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 97 "GetNxControllerSettings"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "2.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 98 "SetNxControllerSettings"
  :buffers ((buf0 #x5))
  :unserved t :firmware "2.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 101 "GetExternalRtcResetFlag"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "2.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 102 "SetExternalRtcResetFlag"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "2.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 103 "GetUsbFullKeyEnableFlag"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 104 "SetUsbFullKeyEnableFlag"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 105 "SetExternalSteadyClockInternalOffset"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 106 "GetExternalSteadyClockInternalOffset"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 107 "GetBacklightSettingsEx"
  :outs ((out-raw (bytes #x2C 4)))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 108 "SetBacklightSettingsEx"
  :args ((in-raw (bytes #x2C 4)))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 109 "GetHeadphoneVolumeWarningCount"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 110 "SetHeadphoneVolumeWarningCount"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 111 "GetBluetoothAfhEnableFlag"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "3.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 112 "SetBluetoothAfhEnableFlag"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "3.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 113 "GetBluetoothBoostEnableFlag"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "3.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 114 "SetBluetoothBoostEnableFlag"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "3.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 115 "GetInRepairProcessEnableFlag"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 116 "SetInRepairProcessEnableFlag"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 117 "GetHeadphoneVolumeUpdateFlag"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "3.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 118 "SetHeadphoneVolumeUpdateFlag"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "3.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 119 "NeedsToUpdateHeadphoneVolume"
  :unserved t :nosig t :firmware "3.0.0-14.1.2")

(defipc-command "nn::settings::ISystemSettingsServer" 120 "GetPushNotificationActivityModeOnSleep"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 121 "SetPushNotificationActivityModeOnSleep"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 122 "GetServiceDiscoveryControlSettings"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 123 "SetServiceDiscoveryControlSettings"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 124 "GetErrorReportSharePermission"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 125 "SetErrorReportSharePermission"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 126 "GetAppletLaunchFlags"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 127 "SetAppletLaunchFlags"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 128 "GetConsoleSixAxisSensorAccelerationBias"
  :outs ((out-raw (bytes #xC 4)))
  :unserved t :firmware "4.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 129 "SetConsoleSixAxisSensorAccelerationBias"
  :args ((in-raw (bytes #xC 4)))
  :unserved t :firmware "4.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 130 "GetConsoleSixAxisSensorAngularVelocityBias"
  :outs ((out-raw (bytes #xC 4)))
  :unserved t :firmware "4.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 131 "SetConsoleSixAxisSensorAngularVelocityBias"
  :args ((in-raw (bytes #xC 4)))
  :unserved t :firmware "4.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 132 "GetConsoleSixAxisSensorAccelerationGain"
  :outs ((out-raw (bytes #x24 4)))
  :unserved t :firmware "4.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 133 "SetConsoleSixAxisSensorAccelerationGain"
  :args ((in-raw (bytes #x24 4)))
  :unserved t :firmware "4.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 134 "GetConsoleSixAxisSensorAngularVelocityGain"
  :outs ((out-raw (bytes #x24 4)))
  :unserved t :firmware "4.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 135 "SetConsoleSixAxisSensorAngularVelocityGain"
  :args ((in-raw (bytes #x24 4)))
  :unserved t :firmware "4.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 138 "GetWebInspectorFlag"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 139 "GetAllowedSslHosts"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 140 "GetHostFsMountPoint"
  :buffers ((buf0 #x16))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 141 "GetRequiresRunRepairTimeReviser"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 142 "SetRequiresRunRepairTimeReviser"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 143 "SetBlePairingSettings"
  :buffers ((buf0 #x5))
  :unserved t :firmware "5.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 144 "GetBlePairingSettings"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "5.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 145 "GetConsoleSixAxisSensorAngularVelocityTimeBias"
  :outs ((out-raw (bytes #xC 4)))
  :unserved t :firmware "5.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 146 "SetConsoleSixAxisSensorAngularVelocityTimeBias"
  :args ((in-raw (bytes #xC 4)))
  :unserved t :firmware "5.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 147 "GetConsoleSixAxisSensorAngularAcceleration"
  :outs ((out-raw (bytes #x24 4)))
  :unserved t :firmware "5.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 148 "SetConsoleSixAxisSensorAngularAcceleration"
  :args ((in-raw (bytes #x24 4)))
  :unserved t :firmware "5.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 149 "GetRebootlessSystemUpdateVersion"
  :outs ((out-raw (bytes #x40 8)))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 150 "GetDeviceTimeZoneLocationUpdatedTime"
  :outs ((out-raw (bytes #x18 8)))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 151 "SetDeviceTimeZoneLocationUpdatedTime"
  :args ((in-raw (bytes #x18 8)))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 152 "GetUserSystemClockAutomaticCorrectionUpdatedTime"
  :outs ((out-raw (bytes #x18 8)))
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 153 "SetUserSystemClockAutomaticCorrectionUpdatedTime"
  :args ((in-raw (bytes #x18 8)))
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 154 "GetAccountOnlineStorageSettings"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "6.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 155 "SetAccountOnlineStorageSettings"
  :buffers ((buf0 #x5))
  :unserved t :firmware "6.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 156 "GetPctlReadyFlag"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "6.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 157 "SetPctlReadyFlag"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "6.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 158 "GetAnalogStickUserCalibrationL"
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "8.1.1+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 159 "SetAnalogStickUserCalibrationL"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "8.1.1+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 160 "GetAnalogStickUserCalibrationR"
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "8.1.1+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 161 "SetAnalogStickUserCalibrationR"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "8.1.1+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 162 "GetPtmBatteryVersion"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 163 "SetPtmBatteryVersion"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 164 "GetUsb30HostEnableFlag"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 165 "SetUsb30HostEnableFlag"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 166 "GetUsb30DeviceEnableFlag"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 167 "SetUsb30DeviceEnableFlag"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 168 "GetThemeId"
  :args ((in-raw (bytes #x4 4)))
  :outs ((out-raw (bytes #x80 8)))
  :unserved t :firmware "7.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 169 "SetThemeId"
  :args ((in-raw (bytes #x88 8)))
  :unserved t :firmware "7.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 170 "GetChineseTraditionalInputMethod"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "7.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 171 "SetChineseTraditionalInputMethod"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "7.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 172 "GetPtmCycleCountReliability"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "7.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 173 "SetPtmCycleCountReliability"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "7.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 174 "GetHomeMenuScheme"
  :outs ((out-raw (bytes #x14 4)))
  :unserved t :firmware "8.1.1+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 175 "GetThemeSettings"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "7.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 176 "SetThemeSettings"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "7.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 177 "GetThemeKey"
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "7.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 178 "SetThemeKey"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "7.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 179 "GetZoomFlag"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "8.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 180 "SetZoomFlag"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "8.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 181 "GetT"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "8.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 182 "SetT"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "8.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 183 "GetPlatformRegion"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "9.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 184 "SetPlatformRegion"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "9.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 185 "GetHomeMenuSchemeModel"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "9.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 186 "GetMemoryUsageRateFlag"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "9.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 187 "GetTouchScreenMode"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "9.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 188 "SetTouchScreenMode"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "9.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 189 "GetButtonConfigSettingsFull"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "10.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 190 "SetButtonConfigSettingsFull"
  :buffers ((buf0 #x5))
  :unserved t :firmware "10.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 191 "GetButtonConfigSettingsEmbedded"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "10.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 192 "SetButtonConfigSettingsEmbedded"
  :buffers ((buf0 #x5))
  :unserved t :firmware "10.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 193 "GetButtonConfigSettingsLeft"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "10.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 194 "SetButtonConfigSettingsLeft"
  :buffers ((buf0 #x5))
  :unserved t :firmware "10.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 195 "GetButtonConfigSettingsRight"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "10.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 196 "SetButtonConfigSettingsRight"
  :buffers ((buf0 #x5))
  :unserved t :firmware "10.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 197 "GetButtonConfigRegisteredSettingsEmbedded"
  :buffers ((buf0 #x16))
  :unserved t :firmware "10.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 198 "SetButtonConfigRegisteredSettingsEmbedded"
  :buffers ((buf0 #x15))
  :unserved t :firmware "10.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 199 "GetButtonConfigRegisteredSettings"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "10.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 200 "SetButtonConfigRegisteredSettings"
  :buffers ((buf0 #x5))
  :unserved t :firmware "10.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 201 "GetFieldTestingFlag"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "10.1.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 202 "SetFieldTestingFlag"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "10.1.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 203 "GetPanelCrcMode"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "11.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 204 "SetPanelCrcMode"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "11.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 205 "GetNxControllerSettingsEx"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "13.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 206 "SetNxControllerSettingsEx"
  :buffers ((buf0 #x5))
  :unserved t :firmware "13.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 207 "GetHearingProtectionSafeguardFlag"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "14.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 208 "SetHearingProtectionSafeguardFlag"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "14.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 209 "GetHearingProtectionSafeguardRemainingTime"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "14.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 210 "SetHearingProtectionSafeguardRemainingTime"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "14.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 211 "GetWirelessCertificationHtmlFileSize"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 212 "GetWirelessCertificationHtmlFile"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 213 "GetWirelessCertificationJpegFileSize"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 214 "GetWirelessCertificationJpegFile"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 215 "GetHighContrastFlag"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 216 "SetHighContrastFlag"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 217 "GetTextToSpeechFlag"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 218 "SetTextToSpeechFlag"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 219 "GetTextMagnificationRatio"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 220 "SetTextMagnificationRatio"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 221 "GetForceMonauralOutputFlag"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 222 "SetForceMonauralOutputFlag"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 223 "GetUsbAudioVolumeSettings"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 224 "SetUsbAudioVolumeSettings"
  :buffers ((buf0 #x5))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 225 "GetTitleIconKeepFlag"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 226 "SetTitleIconKeepFlag"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 227 "GetBoldTextFlag"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 228 "SetBoldTextFlag"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 229 "GetSpeechToTextFlag"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 230 "SetSpeechToTextFlag"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 235 "GetColorFilterType"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 236 "SetColorFilterType"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 237 "GetPrioritizedOutputAudioDeviceSettings"
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 238 "SetPrioritizedOutputAudioDeviceSettings"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 239 "GetPrioritizedInputAudioDeviceSettings"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 240 "SetPrioritizedInputAudioDeviceSettings"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 241 "GetTextToSpeechVoiceTypeForUi"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 242 "SetTextToSpeechVoiceTypeForUi"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 243 "GetLcdFlags"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 244 "SetLcdFlags"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 245 "GetTvHdrSettings"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 246 "SetTvHdrSettings"
  :buffers ((buf0 #x5))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 247 "IsColorInversionEnabled"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 248 "SetColorInversionEnabled"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 249 "GetKeyRemapEnableFlagOnQuickSettings"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 250 "SetKeyRemapEnableFlagOnQuickSettings"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 251 "GetAccountIdentificationSettings"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "18.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 252 "SetAccountIdentificationSettings"
  :buffers ((buf0 #x5))
  :unserved t :firmware "18.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 253 "GetDeviceLockPinCodeLength"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 254 "GetDeviceLockPinCode"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 255 "SetDeviceLockPinCode"
  :buffers ((buf0 #x5))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 256 "GetDeviceLockEnableFlag"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 257 "GetDeviceLockStartPenaltyTime"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 258 "SetDeviceLockStartPenaltyTime"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 259 "GetDeviceLockErrorCount"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 260 "SetDeviceLockErrorCount"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 261 "GetBatteryCareModeEnableFlag"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 262 "SetBatteryCareModeEnableFlag"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 263 "AcquireVphymDirtyFlagEventHandle"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 264 "GetVphymDirtyFlags"
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 265 "GetInitialLaunchSettings_265"
  :outs ((out-raw (bytes #x30 8)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 266 "SetInitialLaunchSettings_266"
  :args ((in-raw (bytes #x30 8)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 267 "GetManufacturingTimeStamp"
  :outs ((out-raw (bytes #x18 8)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 268 "SetManufacturingTimeStamp"
  :args ((in-raw (bytes #x18 8)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 269 "GetInputNoiseReductionForCommunicationFlag"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 270 "SetInputNoiseReductionForCommunicationFlag"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 271 "GetChatTranscriptionSettings"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 272 "SetChatTranscriptionSettings"
  :buffers ((buf0 #x5))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 273 "GetBuiltInMicrophoneGain"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 274 "SetBuiltInMicrophoneGain"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 275 "GetBuiltInMicrophoneJackGain"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 276 "SetBuiltInMicrophoneJackGain"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 277 "GetUsbAudioInputDeviceGainSettings"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 278 "SetUsbAudioInputDeviceGainSettings"
  :buffers ((buf0 #x5))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 279 "SetBluetoothStackFlag"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 280 "SetHidDebugOcdUsbFlag"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 281 "SetHidDebugRailFlag"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 282 "ConvertToProductModel"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 283 "ConvertToProductModelName"
  :args ((in-raw (bytes #x4 4)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 284 "GetSaveDataPurgedForRepairFlag"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 285 "SetSaveDataPurgedForRepairFlag"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 286 "GetAppletParameterSet"
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 287 "SetAppletParameterSet"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 288 "BindChatTranscriptionSettingsChangedEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 289 "GetDefaultAccountIdentificationFlagSet"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 290 "GetMouseEnableFlag"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 291 "SetMouseEnableFlag"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 292 "GetTextToSpeechVoiceVolume"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 293 "SetTextToSpeechVoiceVolume"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 294 "GetTextToSpeechVoiceSpeed"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 295 "SetTextToSpeechVoiceSpeed"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 296 "GetSleepSettingsEx"
  :outs ((out-raw (bytes #x18 8)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 297 "SetSleepSettingsEx"
  :args ((in-raw (bytes #x18 8)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 298 "GetMousePointerSpeedScale"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 299 "SetMousePointerSpeedScale"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 300 "AcquirePushNotificationDirtyFlagEventHandle"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 301 "GetPushNotificationDirtyFlags"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 302 "GetTvHdrSettingsEx"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 303 "SetTvHdrSettingsEx"
  :buffers ((buf0 #x5))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 304 "GetOunceProControllerMicrophoneJackGain"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 305 "SetOunceProControllerMicrophoneJackGain"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 306 "GetPinCodeReregistrationGuideAccounts"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 307 "SetPinCodeReregistrationGuideAccounts"
  :buffers ((buf0 #x5))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 308 "GetChatTranscriptionSettings_308"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 309 "SetChatTranscriptionSettings_309"
  :buffers ((buf0 #x5))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 310 "GetDeviceLockPinCodeLsbParity"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 311 "VerifyDeviceLockPinCode"
  :buffers ((buf0 #x5))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 312 "GetDeviceLockVeificationForbiddenFlag"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 315 "GetHttpAuthConfigs"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "21.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 319 "GetAccountUserSettings"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "21.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 320 "SetAccountUserSettings"
  :buffers ((buf0 #x5))
  :unserved t :firmware "21.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 321 "GetDefaultAccountUserSettings"
  :outs ((out-raw (bytes #x40 8)))
  :unserved t :firmware "21.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 324 "GetPtmQhClearCount"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "22.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 325 "SetPtmQhClearCount"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "22.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 326 "GetAirPlaneModeRestoreFlagSet"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "22.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 327 "SetAirPlaneModeRestoreFlagSet"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "22.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::settings::ISystemSettingsServer" 328 "DeleteSettingsPerAccount"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "22.0.0+" :layout "ns1/23.0.1")
