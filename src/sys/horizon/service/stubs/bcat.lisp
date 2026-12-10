;;;; bcat.lisp - the IPC declarations of bcat's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::bcat::ipc::IBcatService" :fallback "stub_ok")
(defipc-interface "nn::bcat::ipc::IDeliveryCacheDirectoryService" :fallback "stub_ok")
(defipc-interface "nn::bcat::ipc::IDeliveryCacheFileService" :fallback "stub_ok")
(defipc-interface "nn::bcat::ipc::IDeliveryCacheProgressService" :fallback "stub_ok")
(defipc-interface "nn::bcat::ipc::IDeliveryCacheStorageService" :fallback "stub_ok")
(defipc-interface "nn::bcat::ipc::IDeliveryTaskSuspensionService" :fallback "stub_ok")
(defipc-interface "nn::bcat::ipc::INotifierService" :fallback "stub_ok")

(defipc-command "nn::bcat::ipc::IBcatService" 10100 "RequestSyncDeliveryCache"
  :out-objects ((out-obj0 "nn::bcat::ipc::IDeliveryCacheProgressService"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bcat::ipc::IBcatService" 10101 "RequestSyncDeliveryCacheWithDirectoryName"
  :args ((in-raw (bytes #x20 8)))
  :out-objects ((out-obj0 "nn::bcat::ipc::IDeliveryCacheProgressService"))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bcat::ipc::IBcatService" 10200 "CancelSyncDeliveryCacheRequest"
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bcat::ipc::IBcatService" 20100 "RequestSyncDeliveryCacheWithApplicationId"
  :args ((in-raw (bytes #x10 8)))
  :out-objects ((out-obj0 "nn::bcat::ipc::IDeliveryCacheProgressService"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bcat::ipc::IBcatService" 20101 "RequestSyncDeliveryCacheWithApplicationIdAndDirectoryName"
  :args ((in-raw (bytes #x30 8)))
  :out-objects ((out-obj0 "nn::bcat::ipc::IDeliveryCacheProgressService"))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bcat::ipc::IBcatService" 20300 "GetDeliveryCacheStorageUpdateNotifier"
  :args ((in-raw (bytes #x8 8)))
  :out-objects ((out-obj0 "nn::bcat::ipc::INotifierService"))
  :unserved t :firmware "8.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bcat::ipc::IBcatService" 20301 "RequestSuspendDeliveryTask"
  :args ((in-raw (bytes #x8 8)))
  :out-objects ((out-obj0 "nn::bcat::ipc::IDeliveryTaskSuspensionService"))
  :unserved t :firmware "8.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bcat::ipc::IBcatService" 20400 "RegisterSystemApplicationDeliveryTask"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "9.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bcat::ipc::IBcatService" 20401 "UnregisterSystemApplicationDeliveryTask"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "9.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bcat::ipc::IBcatService" 20410 "SetSystemApplicationDeliveryTaskTimer"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "9.1.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bcat::ipc::IBcatService" 30100 "SetPassphrase"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x9))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bcat::ipc::IBcatService" 30101 "Cmd30101"
  :unserved t :nosig t :firmware "2.0.0-2.3.0")

(defipc-command "nn::bcat::ipc::IBcatService" 30102 "Cmd30102"
  :unserved t :nosig t :firmware "2.0.0-2.3.0")

(defipc-command "nn::bcat::ipc::IBcatService" 30200 "RegisterDeliveryTask"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bcat::ipc::IBcatService" 30201 "UnregisterDeliveryTask"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bcat::ipc::IBcatService" 30202 "BlockDeliveryTask"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bcat::ipc::IBcatService" 30203 "UnblockDeliveryTask"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bcat::ipc::IBcatService" 30210 "SetDeliveryTaskTimer"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "9.1.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bcat::ipc::IBcatService" 30300 "RegisterSystemApplicationDeliveryTasks"
  :unserved t :firmware "8.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bcat::ipc::IBcatService" 90100 "GetDeliveryTaskList"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bcat::ipc::IBcatService" 90101 "GetDeliveryTaskListForSystem"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "11.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bcat::ipc::IBcatService" 90200 "GetDeliveryList"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bcat::ipc::IBcatService" 90201 "ClearDeliveryCacheStorage"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bcat::ipc::IBcatService" 90202 "ClearDeliveryTaskSubscriptionStatus"
  :unserved t :firmware "8.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bcat::ipc::IBcatService" 90300 "GetPushNotificationLog"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bcat::ipc::IBcatService" 90301 "GetDeliveryCacheStorageUsage"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x30 8)))
  :unserved t :firmware "11.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bcat::ipc::IDeliveryCacheDirectoryService" 0 "Open"
  :args ((in-raw (bytes #x20 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bcat::ipc::IDeliveryCacheDirectoryService" 1 "Read"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bcat::ipc::IDeliveryCacheDirectoryService" 2 "GetCount"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bcat::ipc::IDeliveryCacheFileService" 0 "Open"
  :args ((in-raw (bytes #x40 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bcat::ipc::IDeliveryCacheFileService" 1 "Read"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bcat::ipc::IDeliveryCacheFileService" 2 "GetSize"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bcat::ipc::IDeliveryCacheFileService" 3 "GetDigest"
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bcat::ipc::IDeliveryCacheProgressService" 0 "GetEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bcat::ipc::IDeliveryCacheProgressService" 1 "GetImpl"
  :buffers ((buf0 #x1A))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bcat::ipc::IDeliveryCacheStorageService" 0 "CreateFileService"
  :out-objects ((out-obj0 "nn::bcat::ipc::IDeliveryCacheFileService"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bcat::ipc::IDeliveryCacheStorageService" 1 "CreateDirectoryService"
  :out-objects ((out-obj0 "nn::bcat::ipc::IDeliveryCacheDirectoryService"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bcat::ipc::IDeliveryCacheStorageService" 10 "EnumerateDeliveryCacheDirectory"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bcat::ipc::IDeliveryTaskSuspensionService" 0 "GetEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bcat::ipc::INotifierService" 0 "GetEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")
