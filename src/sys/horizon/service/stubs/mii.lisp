;;;; mii.lisp - the IPC declarations of mii's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::mii::detail::IImageDatabaseService" :fallback "stub_ok")

(defipc-command "nn::mii::detail::IDatabaseService" 10 "UpdateLatest1"
  :args ((in-raw (bytes #x48 8)))
  :outs ((out-raw (bytes #x44 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::mii::detail::IDatabaseService" 11 "FindIndex"
  :args ((in-raw (bytes #x11 1)))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::mii::detail::IDatabaseService" 12 "Move"
  :args ((in-raw (bytes #x14 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::mii::detail::IDatabaseService" 13 "AddOrReplace"
  :args ((in-raw (bytes #x44 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::mii::detail::IDatabaseService" 14 "Delete"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::mii::detail::IDatabaseService" 15 "DestroyFile"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::mii::detail::IDatabaseService" 16 "DeleteFile"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::mii::detail::IDatabaseService" 17 "Format"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::mii::detail::IDatabaseService" 18 "Import"
  :buffers ((buf0 #x5))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::mii::detail::IDatabaseService" 19 "Export"
  :buffers ((buf0 #x6))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::mii::detail::IDatabaseService" 20 "IsBrokenDatabaseWithClearFlag"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::mii::detail::IDatabaseService" 23 "Convert"
  :args ((in-raw (bytes #x60 8)))
  :outs ((out-raw (bytes #x58 8)))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::mii::detail::IDatabaseService" 24 "ConvertCoreDataToCharInfo"
  :args ((in-raw (bytes #x30 8)))
  :outs ((out-raw (bytes #x58 8)))
  :unserved t :firmware "7.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::mii::detail::IDatabaseService" 25 "ConvertCharInfoToCoreData"
  :args ((in-raw (bytes #x58 8)))
  :outs ((out-raw (bytes #x30 8)))
  :unserved t :firmware "7.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::mii::detail::IDatabaseService" 26 "Append"
  :args ((in-raw (bytes #x58 8)))
  :unserved t :firmware "10.2.0+" :layout "ns1/23.0.1")

(defipc-command "nn::mii::detail::IDatabaseService" 27 "ImportMigrationData"
  :args ((in-raw (bytes #x44 4)))
  :buffers ((buf0 #x22))
  :unserved t :firmware "19.0.0-19.0.1" :layout "ns1/23.0.1")

(defipc-command "nn::mii::detail::IImageDatabaseService" 0 "Initialize"
  :args ((in-raw (bytes #x1 1)))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::mii::detail::IImageDatabaseService" 10 "Reload"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::mii::detail::IImageDatabaseService" 11 "GetCount"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::mii::detail::IImageDatabaseService" 12 "IsEmpty"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::mii::detail::IImageDatabaseService" 13 "IsFull"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::mii::detail::IImageDatabaseService" 14 "GetAttribute"
  :args ((in-raw (bytes #x4 4)))
  :outs ((out-raw (bytes #x3A 2)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::mii::detail::IImageDatabaseService" 15 "LoadImage"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x6))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::mii::detail::IImageDatabaseService" 16 "AddOrUpdateImage"
  :args ((in-raw (bytes #x3A 2)))
  :buffers ((buf0 #x5) (buf1 #x5))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::mii::detail::IImageDatabaseService" 17 "DeleteImages"
  :buffers ((buf0 #x5))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::mii::detail::IImageDatabaseService" 18 "AddImageForMigration"
  :args ((in-raw (bytes #x3A 2)))
  :buffers ((buf0 #x5))
  :unserved t :firmware "19.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::mii::detail::IImageDatabaseService" 19 "ClearHeaderForMigration"
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::mii::detail::IImageDatabaseService" 20 "SaveHeaderForMigration"
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::mii::detail::IImageDatabaseService" 100 "DeleteFile"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::mii::detail::IImageDatabaseService" 101 "DestroyFile"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::mii::detail::IImageDatabaseService" 102 "ImportFile"
  :buffers ((buf0 #x5))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::mii::detail::IImageDatabaseService" 103 "ExportFile"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::mii::detail::IImageDatabaseService" 104 "ForceInitialize"
  :args ((in-raw (bytes #x1 1)))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")
