;;;; olsc.lisp - the IPC declarations of olsc's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::olsc::srv::IAsyncDataTransferPolicyRequest" :fallback "stub_ok")
(defipc-interface "nn::olsc::srv::IAsyncListData" :fallback "stub_ok")
(defipc-interface "nn::olsc::srv::IAsyncTransferRequest" :fallback "stub_ok")
(defipc-interface "nn::olsc::srv::IDaemonController" :fallback "stub_ok")
(defipc-interface "nn::olsc::srv::IForbiddenSaveDataIndication" :fallback "stub_ok")
(defipc-interface "nn::olsc::srv::INativeHandleHolder" :fallback "stub_ok")
(defipc-interface "nn::olsc::srv::IOlscServiceForSystemService" :services ("olsc:s") :fallback "stub_ok")
(defipc-interface "nn::olsc::srv::IRemoteStorageController" :fallback "stub_ok")
(defipc-interface "nn::olsc::srv::ITransferTaskListController" :fallback "stub_ok")

(defipc-command "nn::olsc::srv::IAsyncDataTransferPolicyRequest" 0 "GetResult"
  :unserved t :firmware "0.0.0+" :layout "ns1/22.5.0")

(defipc-command "nn::olsc::srv::IAsyncDataTransferPolicyRequest" 1 "Cancel"
  :unserved t :firmware "0.0.0+" :layout "ns1/22.5.0")

(defipc-command "nn::olsc::srv::IAsyncDataTransferPolicyRequest" 2 "IsAvailable"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/22.5.0")

(defipc-command "nn::olsc::srv::IAsyncDataTransferPolicyRequest" 3 "GetSystemEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/22.5.0")

(defipc-command "nn::olsc::srv::IAsyncDataTransferPolicyRequest" 100 "GetDataTransferPolicy"
  :outs ((out-raw (bytes #x2 2)))
  :unserved t :firmware "0.0.0+" :layout "ns1/22.5.0")

(defipc-command "nn::olsc::srv::IAsyncListData" 0 "GetResult"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IAsyncListData" 1 "Cancel"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IAsyncListData" 2 "IsAvailable"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IAsyncListData" 3 "GetSystemEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IAsyncListData" 100 "GetDataCount"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IAsyncListData" 101 "GetData"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IAsyncTransferRequest" 0 "GetResult"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IAsyncTransferRequest" 1 "Cancel"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IAsyncTransferRequest" 2 "IsAvailable"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IAsyncTransferRequest" 3 "GetSystemEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IAsyncTransferRequest" 100 "GetOperationProgressInfo"
  :outs ((out-raw (bytes #x30 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IDaemonController" 0 "GetApplicationAutoTransferSetting"
  :args ((in-raw (bytes #x18 8)))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IDaemonController" 1 "SetApplicationAutoTransferSetting"
  :args ((in-raw (bytes #x20 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IDaemonController" 2 "GetGlobalAutoUploadSetting"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IDaemonController" 3 "SetGlobalAutoUploadSetting"
  :args ((in-raw (bytes #x18 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IDaemonController" 4 "RunTransferTaskAutonomyRegistration"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IDaemonController" 5 "GetGlobalAutoDownloadSetting"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "11.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IDaemonController" 6 "SetGlobalAutoDownloadSetting"
  :args ((in-raw (bytes #x18 8)))
  :unserved t :firmware "11.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IDaemonController" 10 "CreateForbiddenSaveDataInidication"
  :args ((in-raw (bytes #x8 8)))
  :out-objects ((out-obj0 "nn::olsc::srv::IForbiddenSaveDataIndication"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IDaemonController" 11 "StopAutonomyTaskExecution"
  :out-objects ((out-obj0 "nn::olsc::srv::IRemoteStorageController"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IDaemonController" 12 "GetAutonomyTaskStatus"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IDaemonController" 13 "Cmd13"
  :out-objects ((out-obj0 "xspe::stub::IObject") (out-obj1 "xspe::stub::IObject"))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IForbiddenSaveDataIndication" 0 "Update"
  :buffers ((buf0 #x5))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::INativeHandleHolder" 0 "GetNativeHandle"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IOlscServiceForApplication" 15 "SetCustomData"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x5))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IOlscServiceForApplication" 16 "DeleteSaveDataBackupSetting"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IOlscServiceForApplication" 18 "GetSaveDataBackupInfoCache"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x16))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IOlscServiceForApplication" 19 "UpdateSaveDataBackupInfoCacheAsync"
  :args ((in-raw (bytes #x10 8)))
  :out-objects ((out-obj0 "nn::olsc::srv::IAsyncResult"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IOlscServiceForApplication" 22 "DeleteSaveDataBackupAsync"
  :args ((in-raw (bytes #x18 8)))
  :out-objects ((out-obj0 "nn::olsc::srv::IAsyncResult"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IOlscServiceForApplication" 25 "ListDownloadableSaveDataBackupInfoAsync"
  :args ((in-raw (bytes #x18 8)))
  :handles ((handle0 copy))
  :out-objects ((out-obj0 "nn::olsc::srv::IAsyncListData"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IOlscServiceForApplication" 26 "DownloadSaveDataBackupAsync"
  :args ((in-raw (bytes #x18 8)))
  :out-objects ((out-obj0 "nn::olsc::srv::IAsyncTransferRequest"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IOlscServiceForApplication" 27 "UploadSaveDataBackupAsync"
  :args ((in-raw (bytes #x10 8)))
  :out-objects ((out-obj0 "nn::olsc::srv::IAsyncTransferRequest"))
  :unserved t :firmware "11.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IOlscServiceForApplication" 9010 "VerifySaveDataBackupLicenseAsyncForDebug"
  :unserved t :nosig t :firmware "10.0.0-10.0.4")

(defipc-command "nn::olsc::srv::IOlscServiceForApplication" 9013 "GetSaveDataBackupSettingForDebug"
  :unserved t :nosig t :firmware "10.0.0-10.0.4")

(defipc-command "nn::olsc::srv::IOlscServiceForApplication" 9014 "SetSaveDataBackupSettingEnabledForDebug"
  :unserved t :nosig t :firmware "10.0.0-10.0.4")

(defipc-command "nn::olsc::srv::IOlscServiceForApplication" 9015 "SetCustomDataForDebug"
  :unserved t :nosig t :firmware "10.0.0-10.0.4")

(defipc-command "nn::olsc::srv::IOlscServiceForApplication" 9016 "DeleteSaveDataBackupSettingForDebug"
  :unserved t :nosig t :firmware "10.0.0-10.0.4")

(defipc-command "nn::olsc::srv::IOlscServiceForApplication" 9018 "GetSaveDataBackupInfoCacheForDebug"
  :unserved t :nosig t :firmware "10.0.0-10.0.4")

(defipc-command "nn::olsc::srv::IOlscServiceForApplication" 9019 "UpdateSaveDataBackupInfoCacheAsyncForDebug"
  :unserved t :nosig t :firmware "10.0.0-10.0.4")

(defipc-command "nn::olsc::srv::IOlscServiceForApplication" 9022 "DeleteSaveDataBackupAsyncForDebug"
  :unserved t :nosig t :firmware "10.0.0-10.0.4")

(defipc-command "nn::olsc::srv::IOlscServiceForApplication" 9025 "ListDownloadableSaveDataBackupInfoAsyncForDebug"
  :unserved t :nosig t :firmware "10.0.0-10.0.4")

(defipc-command "nn::olsc::srv::IOlscServiceForApplication" 9026 "DownloadSaveDataBackupAsyncForDebug"
  :unserved t :nosig t :firmware "10.0.0-10.0.4")

(defipc-command "nn::olsc::srv::IOlscServiceForSystemService" 0 "GetTransferTaskListController"
  :out-objects ((out-obj0 "nn::olsc::srv::ITransferTaskListController"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IOlscServiceForSystemService" 1 "GetRemoteStorageController"
  :args ((in-raw (bytes #x10 8)))
  :out-objects ((out-obj0 "nn::olsc::srv::IRemoteStorageController"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IOlscServiceForSystemService" 2 "GetDaemonController"
  :out-objects ((out-obj0 "nn::olsc::srv::IDaemonController"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IOlscServiceForSystemService" 10 "PrepareDeleteUserProperty"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IOlscServiceForSystemService" 11 "DeleteUserSaveDataProperty"
  :args ((in-raw (bytes #x18 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IOlscServiceForSystemService" 12 "InvalidateMountCache"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IOlscServiceForSystemService" 13 "DeleteDeviceSaveDataProperty"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "10.1.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IOlscServiceForSystemService" 100 "ListTransferTaskErrorInfo"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IOlscServiceForSystemService" 101 "GetTransferTaskErrorInfoCount"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IOlscServiceForSystemService" 102 "RemoveTransferTaskErrorInfo0"
  :args ((in-raw (bytes #x18 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IOlscServiceForSystemService" 103 "GetTransferTaskErrorInfo0"
  :args ((in-raw (bytes #x18 8)))
  :outs ((out-raw (bytes #x30 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IOlscServiceForSystemService" 104 "GetTransferTaskErrorInfoUpdateNativeHandleHolder"
  :out-objects ((out-obj0 "nn::olsc::srv::INativeHandleHolder"))
  :unserved t :firmware "7.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IOlscServiceForSystemService" 105 "GetTransferTaskErrorInfo"
  :args ((in-raw (bytes #x18 8)))
  :outs ((out-raw (bytes #x30 8)))
  :unserved t :firmware "8.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IOlscServiceForSystemService" 200 "GetDataTransferPolicy"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x2 2)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IOlscServiceForSystemService" 201 "DeleteDataTransferPolicyCache"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IOlscServiceForSystemService" 202 "Cmd202"
  :unserved t :nosig t :firmware "6.0.0-7.0.1")

(defipc-command "nn::olsc::srv::IOlscServiceForSystemService" 203 "RequestUpdateDataTransferPolicyCacheAsync"
  :buffers ((buf0 #x5))
  :out-objects ((out-obj0 "nn::olsc::srv::IAsyncResult"))
  :unserved t :firmware "7.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IOlscServiceForSystemService" 204 "ClearDataTransferPolicyCache"
  :unserved t :firmware "7.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IOlscServiceForSystemService" 205 "RequestGetDataTransferPolicyAsync"
  :args ((in-raw (bytes #x10 8)))
  :out-objects ((out-obj0 "nn::olsc::srv::IAsyncDataTransferPolicyRequest"))
  :unserved t :firmware "11.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IOlscServiceForSystemService" 206 "Cmd206"
  :buffers ((buf0 #x5))
  :out-objects ((out-obj0 "nn::olsc::srv::IAsyncResult"))
  :unserved t :firmware "21.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IOlscServiceForSystemService" 300 "GetUserSaveDataProperty"
  :args ((in-raw (bytes #x18 8)))
  :outs ((out-raw (bytes #x18 8)))
  :unserved t :firmware "8.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IOlscServiceForSystemService" 301 "SetUserSaveDataProperty"
  :args ((in-raw (bytes #x30 8)))
  :unserved t :firmware "8.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IOlscServiceForSystemService" 302 "Cmd302"
  :out-objects ((out-obj0 "nn::olsc::srv::IAsyncResult"))
  :unserved t :firmware "21.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IOlscServiceForSystemService" 400 "CleanupSaveDataBackupContextForSpecificApplications"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "10.1.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IOlscServiceForSystemService" 900 "DeleteAllTransferTask"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IOlscServiceForSystemService" 902 "DeleteAllSeriesInfo"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IOlscServiceForSystemService" 903 "DeleteAllSdaInfoCache"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IOlscServiceForSystemService" 904 "DeleteAllApplicationSetting"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IOlscServiceForSystemService" 905 "DeleteAllTransferTaskErrorInfo"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IOlscServiceForSystemService" 906 "RegisterTransferTaskErrorInfo"
  :args ((in-raw (bytes #x30 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IOlscServiceForSystemService" 907 "AddSaveDataArchiveInfoCache"
  :args ((in-raw (bytes #x78 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IOlscServiceForSystemService" 908 "DeleteSeriesInfo"
  :args ((in-raw (bytes #x18 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IOlscServiceForSystemService" 909 "GetSeriesInfo"
  :args ((in-raw (bytes #x18 8)))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IOlscServiceForSystemService" 910 "RemoveTransferTaskErrorInfo"
  :args ((in-raw (bytes #x18 8)))
  :unserved t :firmware "8.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IOlscServiceForSystemService" 911 "DeleteAllSeriesInfoForSaveDataBackup"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "10.1.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IOlscServiceForSystemService" 912 "DeleteSeriesInfoForSaveDataBackup"
  :args ((in-raw (bytes #x18 8)))
  :unserved t :firmware "10.1.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IOlscServiceForSystemService" 913 "GetSeriesInfoForSaveDataBackup"
  :args ((in-raw (bytes #x18 8)))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "10.1.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IOlscServiceForSystemService" 914 "Cmd914"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "20.2.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IOlscServiceForSystemService" 1000 "Cmd1000"
  :buffers ((buf0 #x5))
  :out-objects ((out-obj0 "xspe::stub::IObject"))
  :unserved t :firmware "Cmd1000 0.0.0+; Cmd1000 7.0.0-8.1.0" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IOlscServiceForSystemService" 1010 "Cmd1010"
  :unserved t :nosig t :firmware "7.0.0-8.1.0")

(defipc-command "nn::olsc::srv::IOlscServiceForSystemService" 1011 "Cmd1011"
  :unserved t :nosig t :firmware "7.0.0-8.1.0")

(defipc-command "nn::olsc::srv::IOlscServiceForSystemService" 1012 "Cmd1012"
  :unserved t :nosig t :firmware "7.0.0-8.1.0")

(defipc-command "nn::olsc::srv::IOlscServiceForSystemService" 1013 "Cmd1013"
  :unserved t :nosig t :firmware "7.0.0-8.1.0")

(defipc-command "nn::olsc::srv::IOlscServiceForSystemService" 1014 "Cmd1014"
  :unserved t :nosig t :firmware "7.0.0-8.1.0")

(defipc-command "nn::olsc::srv::IOlscServiceForSystemService" 1020 "Cmd1020"
  :unserved t :nosig t :firmware "7.0.0-8.1.0")

(defipc-command "nn::olsc::srv::IOlscServiceForSystemService" 1021 "Cmd1021"
  :unserved t :nosig t :firmware "7.0.0-8.1.0")

(defipc-command "nn::olsc::srv::IOlscServiceForSystemService" 1022 "Cmd1022"
  :unserved t :nosig t :firmware "7.0.0-8.1.0")

(defipc-command "nn::olsc::srv::IOlscServiceForSystemService" 1023 "Cmd1023"
  :unserved t :nosig t :firmware "7.0.0-8.1.0")

(defipc-command "nn::olsc::srv::IOlscServiceForSystemService" 1024 "Cmd1024"
  :unserved t :nosig t :firmware "7.0.0-8.1.0")

(defipc-command "nn::olsc::srv::IOlscServiceForSystemService" 1100 "RepairUpdateIssueInfoCacheAync"
  :out-objects ((out-obj0 "nn::olsc::srv::IAsyncResult"))
  :unserved t :firmware "9.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IOlscServiceForSystemService" 1110 "RepairGetIssueInfo"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x20 8)))
  :unserved t :firmware "9.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IOlscServiceForSystemService" 1111 "RepairListIssueInfo"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "9.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IOlscServiceForSystemService" 1112 "RepairListOperationPermissionInfo"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "9.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IOlscServiceForSystemService" 1113 "RepairListDataInfoForRepairedSaveDataDownload"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "9.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IOlscServiceForSystemService" 1114 "RepairListDataInfoForOriginalSaveDataDownload"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "9.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IOlscServiceForSystemService" 1120 "RepairUploadSaveDataAsync"
  :args ((in-raw (bytes #x8 8)))
  :out-objects ((out-obj0 "nn::olsc::srv::IAsyncResult"))
  :unserved t :firmware "9.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IOlscServiceForSystemService" 1121 "RepairUploadSaveDataAsync1"
  :args ((in-raw (bytes #x18 8)))
  :out-objects ((out-obj0 "nn::olsc::srv::IAsyncResult"))
  :unserved t :firmware "9.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IOlscServiceForSystemService" 1122 "RepairDownloadRepairedSaveDataAsync"
  :args ((in-raw (bytes #x8 8)))
  :out-objects ((out-obj0 "nn::olsc::srv::IAsyncResult"))
  :unserved t :firmware "9.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IOlscServiceForSystemService" 1123 "RepairDownloadOriginalSaveDataAsync"
  :args ((in-raw (bytes #x8 8)))
  :out-objects ((out-obj0 "nn::olsc::srv::IAsyncResult"))
  :unserved t :firmware "9.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IOlscServiceForSystemService" 1124 "RepairGetOperationProgressInfo"
  :outs ((out-raw (bytes #x20 8)))
  :unserved t :firmware "9.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IOlscServiceForSystemService" 10000 "GetOlscServiceForSystemService"
  :out-objects ((out-obj0 "nn::olsc::srv::IOlscServiceForSystemService"))
  :unserved t :firmware "GetOlscServiceForSystemService 0.0.0+; GetOlscServiceForSystemService 17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IRemoteStorageController" 0 "RegisterUploadSaveDataTransferTask"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IRemoteStorageController" 1 "RegisterDownloadSaveDataTransferTask"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IRemoteStorageController" 2 "Cmd2"
  :unserved t :nosig t :firmware "6.0.0-7.0.1")

(defipc-command "nn::olsc::srv::IRemoteStorageController" 3 "GetCount"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IRemoteStorageController" 4 "Cmd4"
  :unserved t :nosig t :firmware "6.0.0-7.0.1")

(defipc-command "nn::olsc::srv::IRemoteStorageController" 6 "ClearDataInfoCache"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IRemoteStorageController" 7 "RequestUpdateDataInfoCacheAsync"
  :out-objects ((out-obj0 "nn::olsc::srv::IAsyncResult"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IRemoteStorageController" 8 "RequestUpdateDataInfoCacheOfSpecifiedApplicationAsync"
  :args ((in-raw (bytes #x8 8)))
  :out-objects ((out-obj0 "nn::olsc::srv::IAsyncResult"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IRemoteStorageController" 9 "DeleteDataInfoCache"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IRemoteStorageController" 10 "GetDataNewness"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IRemoteStorageController" 11 "RequestDeleteDataAsync"
  :args ((in-raw (bytes #x8 8)))
  :out-objects ((out-obj0 "nn::olsc::srv::IAsyncResult"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IRemoteStorageController" 12 "RegisterUploadSaveDataTransferTaskDetail"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IRemoteStorageController" 13 "RequestRegisterNotificationTokenAsync"
  :out-objects ((out-obj0 "nn::olsc::srv::IAsyncResult"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IRemoteStorageController" 14 "GetDataNewnessByApplicationId"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IRemoteStorageController" 15 "RegisterUploadSaveDataTransferTaskForAutonomyRegistration"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IRemoteStorageController" 16 "RequestCleanupToDeleteSaveDataArchiveAsync"
  :out-objects ((out-obj0 "nn::olsc::srv::IAsyncResult"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IRemoteStorageController" 17 "ListDataInfo"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "7.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IRemoteStorageController" 18 "GetDataInfo"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x30 8)))
  :unserved t :firmware "7.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IRemoteStorageController" 19 "GetDataInfoCacheUpdateNativeHandleHolder"
  :out-objects ((out-obj0 "nn::olsc::srv::INativeHandleHolder"))
  :unserved t :firmware "7.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IRemoteStorageController" 20 "RequestUpdateSaveDataBackupInfoCacheAsync"
  :out-objects ((out-obj0 "nn::olsc::srv::IAsyncResult"))
  :unserved t :firmware "10.1.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IRemoteStorageController" 21 "ListLoadedDataInfo"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "11.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IRemoteStorageController" 22 "GetLoadedDataInfo"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x20 8)))
  :unserved t :firmware "11.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IRemoteStorageController" 23 "ApplyLoadedData"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "11.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IRemoteStorageController" 24 "DeleteLoadedData"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "11.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IRemoteStorageController" 25 "RegisterDownloadSaveDataTransferTaskForAutonomyRegistration"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "11.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IRemoteStorageController" 26 "Cmd26"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IRemoteStorageController" 27 "Cmd27"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x38 8)))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IRemoteStorageController" 28 "Cmd28"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "20.2.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IRemoteStorageController" 29 "Cmd29"
  :out-objects ((out-obj0 "nn::olsc::srv::IAsyncResult"))
  :unserved t :firmware "21.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IRemoteStorageController" 800 "Cmd800"
  :buffers ((buf0 #x5))
  :out-objects ((out-obj0 "xspe::stub::IObject"))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IRemoteStorageController" 900 "SetLoadedDataMissing"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "11.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::IRemoteStorageController" 901 "Cmd901"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "20.2.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::ITransferTaskListController" 0 "GetTransferTaskCountForOcean"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::ITransferTaskListController" 1 "GetTransferTaskInfoForOcean"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x30 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::ITransferTaskListController" 2 "ListTransferTaskInfoForOcean"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::ITransferTaskListController" 3 "DeleteTransferTaskForOcean"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::ITransferTaskListController" 4 "RaiseTransferTaskPriorityForOcean"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::ITransferTaskListController" 5 "GetTransferTaskEndEventNativeHandleHolder"
  :out-objects ((out-obj0 "nn::olsc::srv::INativeHandleHolder"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::ITransferTaskListController" 6 "GetTransferTaskProgressForOcean"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x18 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::ITransferTaskListController" 7 "GetTransferTaskLastResultForOcean"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::ITransferTaskListController" 8 "StopNextTransferTaskExecution"
  :out-objects ((out-obj0 "nn::olsc::srv::IRemoteStorageController"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::ITransferTaskListController" 9 "GetTransferTaskStartEventNativeHandleHolder"
  :out-objects ((out-obj0 "nn::olsc::srv::INativeHandleHolder"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::ITransferTaskListController" 10 "SuspendTransferTaskForOcean"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::ITransferTaskListController" 11 "GetCurrentTransferTaskInfoForOcean"
  :outs ((out-raw (bytes #x30 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::ITransferTaskListController" 12 "FindTransferTaskInfoForOcean"
  :args ((in-raw (bytes #x18 8)))
  :outs ((out-raw (bytes #x30 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::ITransferTaskListController" 13 "CancelCurrentRepairTransferTask"
  :unserved t :firmware "9.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::ITransferTaskListController" 14 "GetRepairTransferTaskProgress"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x18 8)))
  :unserved t :firmware "9.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::ITransferTaskListController" 15 "EnsureExecutableForRepairTransferTask"
  :unserved t :firmware "9.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::ITransferTaskListController" 16 "GetTransferTaskCount"
  :args ((in-raw (bytes #x1 1)))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "10.1.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::ITransferTaskListController" 17 "GetTransferTaskInfo"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x30 8)))
  :unserved t :firmware "10.1.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::ITransferTaskListController" 18 "ListTransferTaskInfo"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "10.1.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::ITransferTaskListController" 19 "DeleteTransferTask"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "10.1.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::ITransferTaskListController" 20 "RaiseTransferTaskPriority"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "10.1.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::ITransferTaskListController" 21 "GetTransferTaskProgress"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x18 8)))
  :unserved t :firmware "10.1.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::ITransferTaskListController" 22 "GetTransferTaskLastResult"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "10.1.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::ITransferTaskListController" 23 "SuspendTransferTask"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "10.1.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::ITransferTaskListController" 24 "GetCurrentTransferTaskInfo"
  :args ((in-raw (bytes #x1 1)))
  :outs ((out-raw (bytes #x30 8)))
  :unserved t :firmware "10.1.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::ITransferTaskListController" 25 "FindTransferTaskInfo"
  :args ((in-raw (bytes #x20 8)))
  :outs ((out-raw (bytes #x30 8)))
  :unserved t :firmware "10.1.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::ITransferTaskListController" 26 "Cmd26"
  :out-objects ((out-obj0 "nn::olsc::srv::IRemoteStorageController"))
  :unserved t :firmware "20.1.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::ITransferTaskListController" 27 "Cmd27"
  :out-objects ((out-obj0 "nn::olsc::srv::IRemoteStorageController"))
  :unserved t :firmware "20.1.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::ITransferTaskListController" 28 "Cmd28"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "20.1.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::ITransferTaskListController" 29 "Cmd29"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "20.1.0+" :layout "ns1/23.0.1")

(defipc-command "nn::olsc::srv::ITransferTaskListController" 30 "Cmd30"
  :args ((in-raw (bytes #x1 1)))
  :outs ((out-raw (bytes #x38 8)))
  :unserved t :firmware "20.1.0+" :layout "ns1/23.0.1")
