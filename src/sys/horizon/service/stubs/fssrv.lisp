;;;; fssrv.lisp - the IPC declarations of fssrv's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::fssrv::sf::ISaveDataChunkExporter" :fallback "stub_ok")
(defipc-interface "nn::fssrv::sf::ISaveDataChunkImporter" :fallback "stub_ok")
(defipc-interface "nn::fssrv::sf::ISaveDataChunkIterator" :fallback "stub_ok")
(defipc-interface "nn::fssrv::sf::ISaveDataDivisionExporter" :fallback "stub_ok")
(defipc-interface "nn::fssrv::sf::ISaveDataDivisionImporter" :fallback "stub_ok")
(defipc-interface "nn::fssrv::sf::ISaveDataExporter" :fallback "stub_ok")
(defipc-interface "nn::fssrv::sf::ISaveDataImporter" :fallback "stub_ok")
(defipc-interface "nn::fssrv::sf::ISaveDataMover" :fallback "stub_ok")
(defipc-interface "nn::fssrv::sf::ISaveDataTransferManager" :fallback "stub_ok")
(defipc-interface "nn::fssrv::sf::ISaveDataTransferManagerForRepair" :fallback "stub_ok")
(defipc-interface "nn::fssrv::sf::ISaveDataTransferManagerForSaveDataRepair" :fallback "stub_ok")
(defipc-interface "nn::fssrv::sf::ISaveDataTransferManagerWithDivision" :fallback "stub_ok")
(defipc-interface "nn::fssrv::sf::IWiper" :fallback "stub_ok")
(defipc-interface "nn::fssrv::storage::sf::IStorageDevice" :fallback "stub_ok")
(defipc-interface "nn::fssrv::storage::sf::IStorageDeviceManager" :fallback "stub_ok")
(defipc-interface "nn::fssrv::storage::sf::IStorageDeviceOperator" :fallback "stub_ok")

(defipc-command "nn::fssrv::sf::IDeviceOperator" 0 "IsSdCardInserted"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IDeviceOperator" 1 "GetSdCardSpeedMode"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IDeviceOperator" 2 "GetSdCardCid"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x6))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IDeviceOperator" 3 "GetSdCardUserAreaSize"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IDeviceOperator" 4 "GetSdCardProtectedAreaSize"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IDeviceOperator" 5 "GetAndClearSdCardErrorInfo"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x18 8)))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IDeviceOperator" 6 "GetSdCardHostControllerStatus"
  :outs ((out-raw (bytes #xC 4)))
  :unserved t :firmware "17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IDeviceOperator" 7 "SetSdCardActivationMode"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IDeviceOperator" 8 "TryGetSdCardInfo"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x6))
  :unserved t :firmware "20.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IDeviceOperator" 100 "GetMmcCid"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x6))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IDeviceOperator" 101 "GetMmcSpeedMode"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IDeviceOperator" 110 "EraseMmc"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IDeviceOperator" 111 "GetMmcPartitionSize"
  :args ((in-raw (bytes #x4 4)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IDeviceOperator" 112 "GetMmcPatrolCount"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IDeviceOperator" 113 "GetAndClearMmcErrorInfo"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x18 8)))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IDeviceOperator" 114 "GetMmcExtendedCsd"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x6))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IDeviceOperator" 115 "SuspendMmcPatrol"
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IDeviceOperator" 116 "ResumeMmcPatrol"
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IDeviceOperator" 117 "EraseMmcWithRange"
  :args ((in-raw (bytes #x18 8)))
  :unserved t :firmware "17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IDeviceOperator" 118 "MarkBeforeEraseMmcPartitionUserData"
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IDeviceOperator" 119 "CheckAfterEraseMmcPartitionUserData"
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IDeviceOperator" 200 "IsGameCardInserted"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IDeviceOperator" 201 "EraseGameCard"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IDeviceOperator" 202 "GetGameCardHandle"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IDeviceOperator" 203 "GetGameCardUpdatePartitionInfo"
  :args ((in-raw (bytes #x4 4)))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IDeviceOperator" 204 "FinalizeGameCardDriver"
  :unserved t :firmware "0.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IDeviceOperator" 205 "GetGameCardAttribute"
  :args ((in-raw (bytes #x4 4)))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IDeviceOperator" 206 "GetGameCardDeviceCertificate"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IDeviceOperator" 207 "GetGameCardAsicInfo"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x6) (buf1 #x5))
  :unserved t :firmware "0.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IDeviceOperator" 208 "GetGameCardIdSet"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x6))
  :unserved t :firmware "0.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IDeviceOperator" 209 "WriteToGameCardDirectly"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x6))
  :unserved t :firmware "0.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IDeviceOperator" 210 "SetVerifyWriteEnalbleFlag"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IDeviceOperator" 211 "GetGameCardImageHash"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x6))
  :unserved t :firmware "0.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IDeviceOperator" 212 "GetGameCardDeviceIdForProdCard"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x6) (buf1 #x5))
  :unserved t :firmware "2.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IDeviceOperator" 213 "EraseAndWriteParamDirectly"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x5))
  :unserved t :firmware "2.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IDeviceOperator" 214 "ReadParamDirectly"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x6))
  :unserved t :firmware "2.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IDeviceOperator" 215 "ForceEraseGameCard"
  :unserved t :firmware "2.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IDeviceOperator" 216 "GetGameCardErrorInfo"
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "2.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IDeviceOperator" 217 "GetGameCardErrorReportInfo"
  :outs ((out-raw (bytes #x40 8)))
  :unserved t :firmware "2.1.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IDeviceOperator" 218 "GetGameCardDeviceId"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x6))
  :unserved t :firmware "3.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IDeviceOperator" 219 "ChallengeCardExistence"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x6) (buf1 #x5) (buf2 #x5))
  :unserved t :firmware "8.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IDeviceOperator" 220 "GetGameCardCompatibilityType"
  :args ((in-raw (bytes #x4 4)))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "9.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IDeviceOperator" 221 "GetGameCardAsicCertificate"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x6))
  :unserved t :firmware "17.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IDeviceOperator" 222 "GetGameCardCardHeader"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x6))
  :unserved t :firmware "18.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IDeviceOperator" 223 "SetGameCardSessionCreationDelay"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "19.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IDeviceOperator" 224 "GetGameCardApplicationIdList"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x2 2)))
  :unserved t :firmware "19.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IDeviceOperator" 225 "RegisterGameCardConfigurationData"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x5))
  :unserved t :firmware "20.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IDeviceOperator" 226 "GetGameCardDetailedErrorReportInfo"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x6))
  :unserved t :firmware "20.0.0+ nxOnly" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IDeviceOperator" 300 "SetSpeedEmulationMode"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IDeviceOperator" 301 "GetSpeedEmulationMode"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IDeviceOperator" 302 "SetApplicationStorageSpeed"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "18.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IDeviceOperator" 303 "SetGameCardClockRateForSpeedEmulation"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IDeviceOperator" 304 "ClearGameCardClockRateForSpeedEmulation"
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IDeviceOperator" 400 "SuspendSdmmcControl"
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IDeviceOperator" 401 "ResumeSdmmcControl"
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IDeviceOperator" 402 "GetSdmmcConnectionStatus"
  :args ((in-raw (bytes #x4 4)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IDeviceOperator" 500 "SetDeviceSimulationEvent"
  :args ((in-raw (bytes #x14 4)))
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IDeviceOperator" 501 "ClearDeviceSimulationEvent"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IDeviceOperator" 800 "OpenStorageDeviceManager"
  :unserved t :nosig t :firmware "0.0.0+ ounceOnly")

(defipc-command "nn::fssrv::sf::IFile" 6 "OperateRangeWithBuffer"
  :args ((in-raw (bytes #x18 8)))
  :buffers ((buf0 #x46) (buf1 #x45))
  :unserved t :firmware "12.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 10 "OpenFileSystemWithId_10"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x19 u8 #x301))
  :out-objects ((out-obj0 "nn::fssrv::sf::IFileSystem"))
  :unserved t :firmware "16.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 13 "InvalidateBisCache"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 21 "DeleteSaveDataFileSystem"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 24 "RegisterSaveDataFileSystemAtomicDeletion"
  :buffers ((buf0 #x5))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 29 "IsInitializationMode"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "19.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 38 "DetachSdCard"
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 39 "ShutdownStorage"
  :unserved t :firmware "21.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 40 "FixSaveDataCertificate"
  :args ((in-raw (bytes #xC8 8)))
  :unserved t :firmware "21.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 57 "ReadSaveDataFileSystemExtraDataBySaveDataSpaceId"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x6))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 58 "ReadSaveDataFileSystemExtraData"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x6))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 59 "WriteSaveDataFileSystemExtraData"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x5))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 64 "OpenSaveDataInternalStorageFileSystem"
  :args ((in-raw (bytes #x10 8)))
  :out-objects ((out-obj0 "nn::fssrv::sf::IFileSystem"))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 65 "UpdateSaveDataMacForDebug"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 66 "WriteSaveDataFileSystemExtraDataWithMask"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x5) (buf1 #x5))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 67 "FindSaveDataWithFilter"
  :args ((in-raw (bytes #x50 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 68 "OpenSaveDataInfoReaderWithFilter"
  :args ((in-raw (bytes #x50 8)))
  :out-objects ((out-obj0 "nn::fssrv::sf::ISaveDataInfoReader"))
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 69 "ReadSaveDataFileSystemExtraDataBySaveDataAttribute"
  :args ((in-raw (bytes #x48 8)))
  :buffers ((buf0 #x6))
  :unserved t :firmware "8.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 70 "WriteSaveDataFileSystemExtraDataWithMaskBySaveDataAttribute"
  :args ((in-raw (bytes #x48 8)))
  :buffers ((buf0 #x5) (buf1 #x5))
  :unserved t :firmware "8.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 80 "OpenSaveDataMetaFile"
  :args ((in-raw (bytes #x48 8)))
  :out-objects ((out-obj0 "nn::fssrv::sf::IFile"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 81 "OpenSaveDataTransferManager"
  :out-objects ((out-obj0 "nn::fssrv::sf::ISaveDataTransferManager"))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 82 "OpenSaveDataTransferManagerVersion2"
  :out-objects ((out-obj0 "nn::fssrv::sf::ISaveDataTransferManagerWithDivision"))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 84 "ListAccessibleSaveDataOwnerId"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 85 "OpenSaveDataTransferManagerForSaveDataRepair"
  :out-objects ((out-obj0 "nn::fssrv::sf::ISaveDataTransferManagerForSaveDataRepair"))
  :unserved t :firmware "9.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 86 "OpenSaveDataMover"
  :args ((in-raw (bytes #x10 8)))
  :handles ((handle0 copy))
  :out-objects ((out-obj0 "nn::fssrv::sf::ISaveDataMover"))
  :unserved t :firmware "10.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 87 "OpenSaveDataTransferManagerForRepair"
  :out-objects ((out-obj0 "nn::fssrv::sf::ISaveDataTransferManagerForRepair"))
  :unserved t :firmware "11.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 88 "OpenSaveDataTransferManagerForSaveDataRepairWithPolicy"
  :args ((in-raw (bytes #x1 1)))
  :out-objects ((out-obj0 "nn::fssrv::sf::ISaveDataTransferManagerForSaveDataRepair"))
  :unserved t :firmware "21.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 101 "OpenBaseFileSystem"
  :args ((in-raw (bytes #x4 4)))
  :out-objects ((out-obj0 "nn::fssrv::sf::IFileSystem"))
  :unserved t :firmware "11.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 102 "FormatBaseFileSystem"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "12.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 120 "OpenCloudBackupWorkStorageFileSystem"
  :unserved t :nosig t :firmware "6.0.0-9.2.0")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 130 "OpenCustomStorageFileSystem"
  :args ((in-raw (bytes #x4 4)))
  :out-objects ((out-obj0 "nn::fssrv::sf::IFileSystem"))
  :unserved t :firmware "7.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 207 "OpenDataFileSystemByDataId"
  :args ((in-raw (bytes #x10 8)))
  :out-objects ((out-obj0 "nn::fssrv::sf::IFileSystem"))
  :unserved t :firmware "15.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 502 "OpenSdCardAwakenReadyEventNotifier"
  :out-objects ((out-obj0 "nn::fssrv::sf::IEventNotifier"))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 503 "OpenGameCardAwakenReadyEventNotifier"
  :out-objects ((out-obj0 "nn::fssrv::sf::IEventNotifier"))
  :unserved t :firmware "19.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 511 "NotifySystemDataUpdateEvent"
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 520 "SimulateDeviceDetectionEvent"
  :args ((in-raw (bytes #xC 4)))
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 600 "SetCurrentPosixTime"
  :unserved t :nosig t :firmware "1.0.0-3.0.2")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 601 "QuerySaveDataTotalSize"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 602 "VerifySaveDataFileSystem"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x6))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 603 "CorruptSaveDataFileSystem"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 604 "CreatePaddingFile"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 605 "DeleteAllPaddingFiles"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 606 "GetRightsId"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 607 "RegisterExternalKey"
  :args ((in-raw (bytes #x20 8)))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1" :note "ns2/23.0.1 differs: in 0x10 out 0x0 buffers 0x19")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 608 "UnregisterAllExternalKey"
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 609 "GetRightsIdByPath"
  :unserved t :nosig t :firmware "2.0.0-15.0.1")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 610 "GetRightsIdAndKeyGenerationByPath"
  :args ((in-raw (bytes #x1 1)))
  :buffers ((buf0 #x19 u8 #x301))
  :outs ((out-raw (bytes #x18 8)))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 611 "SetCurrentPosixTimeWithTimeDifference"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 612 "GetFreeSpaceSizeForSaveData"
  :args ((in-raw (bytes #x1 1)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 613 "VerifySaveDataFileSystemBySaveDataSpaceId"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x6))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 614 "CorruptSaveDataFileSystemBySaveDataSpaceId"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 615 "QuerySaveDataInternalStorageTotalSize"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 616 "GetSaveDataCommitId"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 617 "UnregisterExternalKey"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "7.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 618 "GetProgramId"
  :args ((in-raw (bytes #x1 1)))
  :buffers ((buf0 #x19 u8 #x301))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 640 "IsSignedSystemPartitionOnSdCardValid"
  :unserved t :nosig t :firmware "4.0.0-7.0.1")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 650 "Cmd650"
  :unserved t :nosig t :firmware "0.0.0+ ounceOnly")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 651 "RegisterCpDeviceUniqueKey"
  :buffers ((buf0 #x5))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 660 "GetProcessEnvironmentSource"
  :args ((in-raw (bytes #x1 1)))
  :buffers ((buf0 #x19 u8 #x301))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 700 "OpenAccessFailureDetectionEventNotifier"
  :args ((in-raw (bytes #x10 8)))
  :out-objects ((out-obj0 "nn::fssrv::sf::IEventNotifier"))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 701 "GetAccessFailureDetectionEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 702 "IsAccessFailureDetected"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 710 "ResolveAccessFailure"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 720 "AbandonAccessFailure"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 810 "RegisterProgramIndexMapInfo"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x5))
  :unserved t :firmware "7.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 820 "GetContentStorageInfoIndex"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "19.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 1000 "SetBisRootForHost"
  :unserved t :nosig t :firmware "1.0.0-9.2.0")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 1001 "SetSaveDataSize"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 1002 "SetSaveDataRootPath"
  :buffers ((buf0 #x19 u8 #x301))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 1010 "SetDataStorageRedirectTarget"
  :unserved t :nosig t :firmware "5.1.0-6.2.0")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 1014 "OutputMultiProgramTagAccessLog"
  :unserved t :nosig t :firmware "10.0.0-10.2.0")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 1016 "FlushAccessLogOnSdCard"
  :unserved t :firmware "11.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 1017 "OutputApplicationInfoAccessLog"
  :args ((in-raw (bytes #x20 8)))
  :unserved t :firmware "11.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 1018 "SetDebugOption"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "13.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 1019 "UnsetDebugOption"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "13.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 1020 "OpenMemoryStressor"
  :out-objects ((out-obj0 "xspe::stub::IObject"))
  :unserved t :firmware "18.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 1100 "OverrideSaveDataTransferTokenSignVerificationKey"
  :unserved t :nosig t :firmware "4.0.0-17.0.1")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 1101 "OverrideSaveDataTransferKeyForTest"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x5))
  :unserved t :firmware "18.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 1110 "CorruptSaveDataFileSystemByOffset"
  :args ((in-raw (bytes #x18 8)))
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 1300 "OpenBisWiper"
  :args ((in-raw (bytes #x8 8)))
  :handles ((handle0 copy))
  :out-objects ((out-obj0 "nn::fssrv::sf::IWiper"))
  :unserved t :firmware "10.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IFileSystemProxy" 1400 "NotifyErrorContextServiceReady"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "15.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IFileSystemProxyForLoader" 0 "OpenCodeFileSystem"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x6))
  :out-objects ((out-obj0 "nn::fssrv::sf::IFileSystem"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::ISaveDataChunkExporter" 0 "Pull"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::ISaveDataChunkExporter" 16 "GetRestRawDataSize"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::ISaveDataChunkImporter" 0 "Push"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x5))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::ISaveDataChunkIterator" 0 "Next"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::ISaveDataChunkIterator" 1 "IsEnd"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::ISaveDataChunkIterator" 16 "GetId"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::ISaveDataDivisionExporter" 0 "SetDivisionCount"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::ISaveDataDivisionExporter" 1 "ReadSaveDataExtraData"
  :buffers ((buf0 #x6))
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::ISaveDataDivisionExporter" 16 "OpenSaveDataDiffChunkIterator"
  :out-objects ((out-obj0 "nn::fssrv::sf::ISaveDataChunkIterator"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::ISaveDataDivisionExporter" 48 "OpenSaveDataChunkExporter"
  :args ((in-raw (bytes #x4 4)))
  :out-objects ((out-obj0 "nn::fssrv::sf::ISaveDataChunkExporter"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::ISaveDataDivisionExporter" 64 "FinalizeFullExport"
  :unserved t :nosig t :firmware "6.0.0-8.1.0")

(defipc-command "nn::fssrv::sf::ISaveDataDivisionExporter" 65 "FinalizeDiffExport"
  :unserved t :nosig t :firmware "6.0.0-8.1.0")

(defipc-command "nn::fssrv::sf::ISaveDataDivisionExporter" 66 "CancelExport"
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::ISaveDataDivisionExporter" 67 "SuspendExport"
  :buffers ((buf0 #x6))
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::ISaveDataDivisionExporter" 70 "GetKeySeed"
  :unserved t :nosig t :firmware "6.0.0-17.0.1")

(defipc-command "nn::fssrv::sf::ISaveDataDivisionExporter" 71 "GetInitialDataMac"
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::ISaveDataDivisionExporter" 72 "FinalizeExport"
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::ISaveDataDivisionExporter" 73 "GetInitialDataMacKeyGeneration"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "9.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::ISaveDataDivisionExporter" 74 "GetKeySeed_74"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "18.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::ISaveDataDivisionExporter" 75 "GetLocalKeySeedPackage"
  :buffers ((buf0 #x6))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::ISaveDataDivisionExporter" 80 "GetImportInitialDataAad"
  :outs ((out-raw (bytes #x20 8)))
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::ISaveDataDivisionExporter" 81 "SetExportInitialDataAad"
  :args ((in-raw (bytes #x20 8)))
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::ISaveDataDivisionExporter" 96 "GetReportInfo"
  :outs ((out-raw (bytes #x20 8)))
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::ISaveDataDivisionImporter" 0 "ReadSaveDataExtraData"
  :buffers ((buf0 #x6))
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::ISaveDataDivisionImporter" 16 "OpenSaveDataDiffChunkIterator"
  :out-objects ((out-obj0 "nn::fssrv::sf::ISaveDataChunkIterator"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::ISaveDataDivisionImporter" 32 "InitializeImport"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::ISaveDataDivisionImporter" 33 "FinalizeImport"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::ISaveDataDivisionImporter" 34 "CancelImport"
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::ISaveDataDivisionImporter" 35 "GetImportContext"
  :buffers ((buf0 #x6))
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::ISaveDataDivisionImporter" 36 "SuspendImport"
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::ISaveDataDivisionImporter" 37 "FinalizeImportWithoutSwap"
  :unserved t :firmware "11.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::ISaveDataDivisionImporter" 48 "OpenSaveDataChunkImporter"
  :args ((in-raw (bytes #x4 4)))
  :out-objects ((out-obj0 "nn::fssrv::sf::ISaveDataChunkImporter"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::ISaveDataDivisionImporter" 64 "GetImportInitialDataAad"
  :outs ((out-raw (bytes #x20 8)))
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::ISaveDataDivisionImporter" 80 "GetReportInfo"
  :outs ((out-raw (bytes #x20 8)))
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::ISaveDataExporter" 0 "GetSaveDataInfo"
  :buffers ((buf0 #x1A u8 #x60))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::ISaveDataExporter" 1 "GetRestSize"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::ISaveDataExporter" 16 "Pull"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::ISaveDataExporter" 17 "PullInitialData"
  :buffers ((buf0 #x6))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::ISaveDataImporter" 0 "GetSaveDataInfo"
  :buffers ((buf0 #x1A u8 #x60))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::ISaveDataImporter" 1 "GetRestSize"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::ISaveDataImporter" 16 "Push"
  :buffers ((buf0 #x5))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::ISaveDataImporter" 17 "Finalize"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::ISaveDataMover" 8 "Register"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::ISaveDataMover" 16 "Process"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::ISaveDataMover" 18 "Cancel"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::ISaveDataTransferManager" 0 "GetChallenge"
  :buffers ((buf0 #x6))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::ISaveDataTransferManager" 16 "SetToken"
  :buffers ((buf0 #x5))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::ISaveDataTransferManager" 32 "OpenSaveDataExporter"
  :args ((in-raw (bytes #x10 8)))
  :out-objects ((out-obj0 "nn::fssrv::sf::ISaveDataExporter"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::ISaveDataTransferManager" 64 "OpenSaveDataImporter"
  :args ((in-raw (bytes #x18 8)))
  :buffers ((buf0 #x5))
  :outs ((out-raw (bytes #x8 8)))
  :out-objects ((out-obj0 "nn::fssrv::sf::ISaveDataImporter"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::ISaveDataTransferManagerForRepair" 80 "OpenSaveDataExporter"
  :args ((in-raw (bytes #x10 8)))
  :out-objects ((out-obj0 "nn::fssrv::sf::ISaveDataDivisionExporter"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::ISaveDataTransferManagerForRepair" 90 "OpenSaveDataImporter"
  :args ((in-raw (bytes #x1 1)))
  :buffers ((buf0 #x5))
  :out-objects ((out-obj0 "nn::fssrv::sf::ISaveDataDivisionImporter"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::ISaveDataTransferManagerForSaveDataRepair" 0 "GetChallenge"
  :buffers ((buf0 #x6))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::ISaveDataTransferManagerForSaveDataRepair" 16 "SetKeyPackage"
  :buffers ((buf0 #x5))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::ISaveDataTransferManagerForSaveDataRepair" 80 "OpenSaveDataExporterAndGetEncryptedKey"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x6))
  :out-objects ((out-obj0 "nn::fssrv::sf::ISaveDataDivisionExporter"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::ISaveDataTransferManagerForSaveDataRepair" 81 "PrepareOpenSaveDataImporter"
  :buffers ((buf0 #x6))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::ISaveDataTransferManagerForSaveDataRepair" 90 "OpenSaveDataImporter"
  :args ((in-raw (bytes #x18 8)))
  :buffers ((buf0 #x5) (buf1 #x5))
  :out-objects ((out-obj0 "nn::fssrv::sf::ISaveDataDivisionImporter"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::ISaveDataTransferManagerForSaveDataRepair" 91 "OpenSaveDataImporter2"
  :args ((in-raw (bytes #x18 8)))
  :buffers ((buf0 #x5))
  :out-objects ((out-obj0 "nn::fssrv::sf::ISaveDataDivisionImporter"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::ISaveDataTransferManagerForSaveDataRepair" 100 "OpenSaveDataExporterWithKey"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x5))
  :out-objects ((out-obj0 "nn::fssrv::sf::ISaveDataDivisionExporter"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::ISaveDataTransferManagerForSaveDataRepair" 110 "OpenSaveDataImporterWithKey"
  :args ((in-raw (bytes #x18 8)))
  :buffers ((buf0 #x5) (buf1 #x5))
  :out-objects ((out-obj0 "nn::fssrv::sf::ISaveDataDivisionImporter"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::ISaveDataTransferManagerWithDivision" 0 "GetChallenge"
  :buffers ((buf0 #x6))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::ISaveDataTransferManagerWithDivision" 8 "SetMode"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "18.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::ISaveDataTransferManagerWithDivision" 9 "SetAttribute"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "18.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::ISaveDataTransferManagerWithDivision" 16 "SetKeySeedPackage"
  :buffers ((buf0 #x5))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::ISaveDataTransferManagerWithDivision" 17 "SetLocalKeySeedPackage"
  :buffers ((buf0 #x5))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::ISaveDataTransferManagerWithDivision" 32 "OpenSaveDataExporter"
  :args ((in-raw (bytes #x10 8)))
  :out-objects ((out-obj0 "nn::fssrv::sf::ISaveDataDivisionExporter"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::ISaveDataTransferManagerWithDivision" 33 "OpenSaveDataExporterForDiffExport"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x5))
  :out-objects ((out-obj0 "nn::fssrv::sf::ISaveDataDivisionExporter"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::ISaveDataTransferManagerWithDivision" 34 "OpenSaveDataExporterByContext"
  :buffers ((buf0 #x5))
  :out-objects ((out-obj0 "nn::fssrv::sf::ISaveDataDivisionExporter"))
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::ISaveDataTransferManagerWithDivision" 63 "OpenSaveDataImporter"
  :args ((in-raw (bytes #x1 1)))
  :buffers ((buf0 #x19 u8 #x200) (buf1 #x5))
  :out-objects ((out-obj0 "nn::fssrv::sf::ISaveDataDivisionImporter"))
  :unserved t :firmware "17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::ISaveDataTransferManagerWithDivision" 64 "OpenSaveDataImporterDeprecated"
  :unserved t :nosig t :firmware "OpenSaveDataImporter 5.0.0-5.1.0; OpenSaveDataImporterDeprecated 6.0.0-17.0.1")

(defipc-command "nn::fssrv::sf::ISaveDataTransferManagerWithDivision" 65 "OpenSaveDataImporterForDiffImport"
  :unserved t :nosig t :firmware "5.0.0-17.0.1")

(defipc-command "nn::fssrv::sf::ISaveDataTransferManagerWithDivision" 66 "OpenSaveDataImporterForDuplicateDiffImport"
  :unserved t :nosig t :firmware "6.0.0-17.0.1")

(defipc-command "nn::fssrv::sf::ISaveDataTransferManagerWithDivision" 67 "OpenSaveDataImporter_67"
  :unserved t :nosig t :firmware "6.0.0-16.1.0")

(defipc-command "nn::fssrv::sf::ISaveDataTransferManagerWithDivision" 68 "OpenSaveDataImporterByContext"
  :buffers ((buf0 #x5))
  :out-objects ((out-obj0 "nn::fssrv::sf::ISaveDataDivisionImporter"))
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::ISaveDataTransferManagerWithDivision" 69 "CancelSuspendingImport"
  :args ((in-raw (bytes #x18 8)))
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::ISaveDataTransferManagerWithDivision" 70 "CancelSuspendingImportByAttribute"
  :args ((in-raw (bytes #x40 8)))
  :unserved t :firmware "10.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::ISaveDataTransferManagerWithDivision" 80 "SwapSecondary"
  :args ((in-raw (bytes #x50 8)))
  :unserved t :firmware "11.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::ISaveDataTransferProhibiter" 1 "Add"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::fssrv::sf::ISaveDataTransferProhibiter" 2 "Commit"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::fssrv::sf::IWiper" 0 "Startup"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::sf::IWiper" 16 "Process_2"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::fssrv::storage::sf::IStorageDevice" 0 "GetHandle"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::fssrv::storage::sf::IStorageDevice" 1 "IsHandleValid"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::fssrv::storage::sf::IStorageDevice" 10 "OpenOperator"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::fssrv::storage::sf::IStorageDevice" 20 "Read"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::fssrv::storage::sf::IStorageDevice" 21 "Write"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::fssrv::storage::sf::IStorageDevice" 22 "Flush"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::fssrv::storage::sf::IStorageDevice" 23 "SetSize"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::fssrv::storage::sf::IStorageDevice" 24 "GetSize"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::fssrv::storage::sf::IStorageDevice" 25 "OperateRange"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::fssrv::storage::sf::IStorageDeviceManager" 0 "IsInserted"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::fssrv::storage::sf::IStorageDeviceManager" 1 "IsHandleValid"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::fssrv::storage::sf::IStorageDeviceManager" 2 "OpenDetectionEvent"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::fssrv::storage::sf::IStorageDeviceManager" 3 "IEventNotifier"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::fssrv::storage::sf::IStorageDeviceManager" 10 "OpenOperator"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::fssrv::storage::sf::IStorageDeviceManager" 20 "OpenDevice"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::fssrv::storage::sf::IStorageDeviceManager" 21 "OpenStorage"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::fssrv::storage::sf::IStorageDeviceManager" 34 "Invalidate"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::fssrv::storage::sf::IStorageDeviceOperator" 0 "Operate"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::fssrv::storage::sf::IStorageDeviceOperator" 1 "OperateIn"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::fssrv::storage::sf::IStorageDeviceOperator" 10 "OperateOut"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::fssrv::storage::sf::IStorageDeviceOperator" 11 "OperateOut2"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::fssrv::storage::sf::IStorageDeviceOperator" 20 "OperateInOut"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::fssrv::storage::sf::IStorageDeviceOperator" 21 "OperateIn2Out"
  :unserved t :nosig t :firmware "0.0.0+")
