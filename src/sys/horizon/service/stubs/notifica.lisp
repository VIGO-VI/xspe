;;;; notifica.lisp - the IPC declarations of notification's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::notification::server::INotificationServices" :services ("notif:s") :fallback "stub_ok")
(defipc-interface "nn::notification::server::INotificationServicesForApplication" :services ("notif:a") :fallback "stub_ok")
(defipc-interface "nn::notification::server::INotificationSystemEventAccessor" :fallback "stub_ok")

(defipc-command "nn::notification::server::INotificationServices" 500 "RegisterAlarmSetting"
  :buffers ((buf0 #x15) (buf1 #x5))
  :outs ((out-raw (bytes #x2 2)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::notification::server::INotificationServices" 510 "UpdateAlarmSetting"
  :buffers ((buf0 #x15) (buf1 #x5))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::notification::server::INotificationServices" 520 "ListAlarmSettings"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::notification::server::INotificationServices" 530 "LoadApplicationParameter"
  :args ((in-raw (bytes #x2 2)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::notification::server::INotificationServices" 540 "DeleteAlarmSetting"
  :args ((in-raw (bytes #x2 2)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::notification::server::INotificationServices" 1000 "GetNotificationCount"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::notification::server::INotificationServices" 1010 "ListNotifications"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::notification::server::INotificationServices" 1020 "DeleteNotification"
  :buffers ((buf0 #x15))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::notification::server::INotificationServices" 1030 "ClearNotifications"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::notification::server::INotificationServices" 1040 "GetNotificationSendingNotifier"
  :out-objects ((out-obj0 "nn::notification::server::INotificationSystemEventAccessor"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::notification::server::INotificationServices" 1500 "SetNotificationPresentationSetting"
  :args ((in-raw (bytes #x11 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::notification::server::INotificationServices" 1510 "GetNotificationPresentationSetting"
  :args ((in-raw (bytes #x1 1)))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::notification::server::INotificationServices" 2000 "GetAlarmSetting"
  :args ((in-raw (bytes #x2 2)))
  :buffers ((buf0 #x16))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::notification::server::INotificationServices" 2001 "GetAlarmSettingWithApplicationParameter"
  :args ((in-raw (bytes #x2 2)))
  :buffers ((buf0 #x16) (buf1 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::notification::server::INotificationServices" 2010 "SetAlarmSettingIsMuted"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::notification::server::INotificationServices" 2020 "IsAlarmSettingDeletable"
  :args ((in-raw (bytes #x2 2)))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::notification::server::INotificationServices" 3000 "Cmd3000"
  :buffers ((buf0 #x5))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::notification::server::INotificationServices" 3010 "Cmd3010"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::notification::server::INotificationServices" 8000 "RegisterAppletResourceUserId"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::notification::server::INotificationServices" 8010 "UnregisterAppletResourceUserId"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::notification::server::INotificationServices" 8999 "GetCurrentTime"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "10.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::notification::server::INotificationServices" 9000 "GetAlarmSettingNextNotificationTime"
  :args ((in-raw (bytes #x2 2)))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::notification::server::INotificationServicesForApplication" 500 "RegisterAlarmSetting"
  :buffers ((buf0 #x15) (buf1 #x5))
  :outs ((out-raw (bytes #x2 2)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::notification::server::INotificationServicesForApplication" 510 "UpdateAlarmSetting"
  :buffers ((buf0 #x15) (buf1 #x5))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::notification::server::INotificationServicesForApplication" 520 "ListAlarmSettings"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::notification::server::INotificationServicesForApplication" 530 "LoadApplicationParameter"
  :args ((in-raw (bytes #x2 2)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::notification::server::INotificationServicesForApplication" 540 "DeleteAlarmSetting"
  :args ((in-raw (bytes #x2 2)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::notification::server::INotificationServicesForApplication" 1000 "Initialize"
  :args ((pid pid))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::notification::server::INotificationSystemEventAccessor" 0 "GetSystemEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")
