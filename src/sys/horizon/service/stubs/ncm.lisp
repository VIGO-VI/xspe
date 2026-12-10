;;;; ncm.lisp - the IPC declarations of ncm's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::ncm::IContentManager" :fallback "stub_ok")
(defipc-interface "nn::ncm::IContentMetaDatabase" :fallback "stub_ok")
(defipc-interface "nn::ncm::IContentStorage" :fallback "stub_ok")
(defipc-interface "nn::ncm::ISystemVersionManager" :services ("ncm:v") :fallback "stub_ok")

(defipc-command "nn::ncm::IContentManager" 0 "CreateContentStorage"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ncm::IContentManager" 1 "CreateContentMetaDatabase"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ncm::IContentManager" 2 "VerifyContentStorage"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ncm::IContentManager" 3 "VerifyContentMetaDatabase"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ncm::IContentManager" 4 "OpenContentStorage"
  :args ((in-raw (bytes #x1 1)))
  :out-objects ((out-obj0 "nn::ncm::IContentStorage"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ncm::IContentManager" 5 "OpenContentMetaDatabase"
  :args ((in-raw (bytes #x1 1)))
  :out-objects ((out-obj0 "nn::ncm::IContentMetaDatabase"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ncm::IContentManager" 6 "CloseContentStorageForcibly"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::ncm::IContentManager" 7 "CloseContentMetaDatabaseForcibly"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::ncm::IContentManager" 8 "CleanupContentMetaDatabase"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ncm::IContentManager" 9 "ActivateContentStorage"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ncm::IContentManager" 10 "InactivateContentStorage"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ncm::IContentManager" 11 "ActivateContentMetaDatabase"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ncm::IContentManager" 12 "InactivateContentMetaDatabase"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ncm::IContentManager" 13 "InvalidateRightsIdCache"
  :unserved t :firmware "9.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ncm::IContentManager" 14 "GetMemoryReport"
  :outs ((out-raw (bytes #x80 8)))
  :unserved t :firmware "10.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ncm::IContentManager" 15 "ActivateFsContentStorage"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "16.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ncm::IContentMetaDatabase" 0 "Set"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x5))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ncm::IContentMetaDatabase" 1 "Get"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ncm::IContentMetaDatabase" 2 "Remove"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ncm::IContentMetaDatabase" 3 "GetContentIdByType"
  :args ((in-raw (bytes #x18 8)))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ncm::IContentMetaDatabase" 4 "ListContentInfo"
  :args ((in-raw (bytes #x18 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ncm::IContentMetaDatabase" 5 "List"
  :args ((in-raw (bytes #x20 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ncm::IContentMetaDatabase" 6 "GetLatestContentMetaKey"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ncm::IContentMetaDatabase" 7 "ListApplication"
  :args ((in-raw (bytes #x1 1)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ncm::IContentMetaDatabase" 8 "Has"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ncm::IContentMetaDatabase" 9 "HasAll"
  :buffers ((buf0 #x5))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ncm::IContentMetaDatabase" 10 "GetSize"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ncm::IContentMetaDatabase" 11 "GetRequiredSystemVersion"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ncm::IContentMetaDatabase" 12 "GetPatchId"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ncm::IContentMetaDatabase" 13 "DisableForcibly"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ncm::IContentMetaDatabase" 14 "LookupOrphanContent"
  :buffers ((buf0 #x6) (buf1 #x5))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ncm::IContentMetaDatabase" 15 "Commit"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ncm::IContentMetaDatabase" 16 "HasContent"
  :args ((in-raw (bytes #x20 8)))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ncm::IContentMetaDatabase" 17 "ListContentMetaInfo"
  :args ((in-raw (bytes #x18 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ncm::IContentMetaDatabase" 18 "GetAttributes"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ncm::IContentMetaDatabase" 19 "GetRequiredApplicationVersion"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ncm::IContentMetaDatabase" 20 "GetContentIdByTypeAndIdOffset"
  :args ((in-raw (bytes #x18 8)))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ncm::IContentMetaDatabase" 21 "GetCount"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "10.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ncm::IContentMetaDatabase" 22 "GetOwnerApplicationId"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "10.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ncm::IContentMetaDatabase" 23 "GetContentAccessibilities"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "15.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ncm::IContentMetaDatabase" 24 "GetContentInfoByType"
  :args ((in-raw (bytes #x18 8)))
  :outs ((out-raw (bytes #x18 8)))
  :unserved t :firmware "15.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ncm::IContentMetaDatabase" 25 "GetContentInfoByTypeAndIdOffset"
  :args ((in-raw (bytes #x18 8)))
  :outs ((out-raw (bytes #x18 8)))
  :unserved t :firmware "15.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ncm::IContentMetaDatabase" 26 "GetPlatform"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ncm::IContentMetaDatabase" 27 "Cmd27"
  :args ((in-raw (bytes #x1 1)))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ncm::IContentStorage" 0 "GeneratePlaceHolderId"
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ncm::IContentStorage" 1 "CreatePlaceHolder"
  :args ((in-raw (bytes #x28 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ncm::IContentStorage" 2 "DeletePlaceHolder"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ncm::IContentStorage" 3 "HasPlaceHolder"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ncm::IContentStorage" 4 "WritePlaceHolder"
  :args ((in-raw (bytes #x18 8)))
  :buffers ((buf0 #x5))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ncm::IContentStorage" 5 "Register"
  :args ((in-raw (bytes #x20 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ncm::IContentStorage" 6 "Delete"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ncm::IContentStorage" 7 "Has"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ncm::IContentStorage" 8 "GetPath"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x1A))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ncm::IContentStorage" 9 "GetPlaceHolderPath"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x1A))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ncm::IContentStorage" 10 "CleanupAllPlaceHolder"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ncm::IContentStorage" 11 "ListPlaceHolder"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ncm::IContentStorage" 12 "GetContentCount"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ncm::IContentStorage" 13 "ListContentId"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ncm::IContentStorage" 14 "GetSizeFromContentId"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ncm::IContentStorage" 15 "DisableForcibly"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ncm::IContentStorage" 16 "RevertToPlaceHolder"
  :args ((in-raw (bytes #x30 8)))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ncm::IContentStorage" 17 "SetPlaceHolderSize"
  :args ((in-raw (bytes #x18 8)))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ncm::IContentStorage" 18 "ReadContentIdFile"
  :args ((in-raw (bytes #x18 8)))
  :buffers ((buf0 #x6))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ncm::IContentStorage" 19 "GetRightsIdFromPlaceHolderId"
  :args ((in-raw (bytes #x11 1)))
  :outs ((out-raw (bytes #x18 8)))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ncm::IContentStorage" 20 "GetRightsIdFromContentId"
  :args ((in-raw (bytes #x11 1)))
  :outs ((out-raw (bytes #x18 8)))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ncm::IContentStorage" 21 "WriteContentForDebug"
  :args ((in-raw (bytes #x18 8)))
  :buffers ((buf0 #x5))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ncm::IContentStorage" 22 "GetFreeSpaceSize"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ncm::IContentStorage" 23 "GetTotalSpaceSize"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ncm::IContentStorage" 24 "FlushPlaceHolder"
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ncm::IContentStorage" 25 "GetSizeFromPlaceHolderId"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ncm::IContentStorage" 26 "RepairInvalidFileAttribute"
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ncm::IContentStorage" 27 "GetRightsIdFromPlaceHolderIdWithCache"
  :args ((in-raw (bytes #x21 1)))
  :outs ((out-raw (bytes #x18 8)))
  :unserved t :firmware "8.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ncm::IContentStorage" 28 "RegisterPath"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x19 u8 #x301))
  :unserved t :firmware "13.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ncm::IContentStorage" 29 "ClearRegisteredPath"
  :unserved t :firmware "13.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ncm::IContentStorage" 30 "GetProgramId"
  :args ((in-raw (bytes #x11 1)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ncm::ISystemVersionManager" 0 "GetSystemVersion"
  :unserved t :nosig t :firmware "0.0.0+")
