;;;; timesrv.lisp - the IPC declarations of timesrv's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::timesrv::detail::service::IAlarmService" :services ("time:al") :fallback "stub_ok")
(defipc-interface "nn::timesrv::detail::service::IPowerStateRequestHandler" :services ("time:p") :fallback "stub_ok")
(defipc-interface "nn::timesrv::detail::service::ISteadyClockAlarm" :fallback "stub_ok")
(defipc-interface "nn::timesrv::detail::service::ITimeServiceManager" :services ("time:m") :fallback "stub_ok")

(defipc-command "nn::timesrv::detail::service::IAlarmService" 0 "CreateWakeupAlarm"
  :out-objects ((out-obj0 "nn::timesrv::detail::service::ISteadyClockAlarm"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::timesrv::detail::service::IAlarmService" 1 "CreateBackgroundTaskAlarm"
  :out-objects ((out-obj0 "nn::timesrv::detail::service::ISteadyClockAlarm"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::timesrv::detail::service::IPowerStateRequestHandler" 0 "GetPowerStateRequestEventReadableHandle"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::timesrv::detail::service::IPowerStateRequestHandler" 1 "GetAndClearPowerStateRequest"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::timesrv::detail::service::IStaticService" 201 "GetStandardUserSystemClockAutomaticCorrectionUpdatedTime"
  :outs ((out-raw (bytes #x18 8)))
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::timesrv::detail::service::ISteadyClock" 101 "IsRtcResetDetected"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "IsRtcResetDetected 2.0.0+; IsRtcResetDetected 2.0.0+; IsRtcResetDetected 2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::timesrv::detail::service::ISteadyClock" 102 "GetSetupResultValue"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "GetSetupResultValue 2.0.0+; GetSetupResultValue 2.0.0+; GetSetupResultValue 2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::timesrv::detail::service::ISteadyClock" 201 "SetInternalOffset"
  :unserved t :nosig t :firmware "SetInternalOffset 3.0.0-3.0.2; SetInternalOffset 3.0.0-3.0.2; SetInternalOffset 3.0.0-3.0.2")

(defipc-command "nn::timesrv::detail::service::ISteadyClockAlarm" 0 "GetAlarmEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::timesrv::detail::service::ISteadyClockAlarm" 1 "Enable"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::timesrv::detail::service::ISteadyClockAlarm" 2 "Disable"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::timesrv::detail::service::ISteadyClockAlarm" 3 "IsEnabled"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::timesrv::detail::service::ISteadyClockAlarm" 10 "CreateWakeLock"
  :out-objects ((out-obj0 "nn::psc::sf::IPmStateLock"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::timesrv::detail::service::ISteadyClockAlarm" 11 "DestroyWakeLock"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::timesrv::detail::service::ITimeServiceManager" 0 "GetStaticServiceAsUser"
  :out-objects ((out-obj0 "nn::timesrv::detail::service::IStaticService"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::timesrv::detail::service::ITimeServiceManager" 5 "GetStaticServiceAsAdmin"
  :out-objects ((out-obj0 "nn::timesrv::detail::service::IStaticService"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::timesrv::detail::service::ITimeServiceManager" 6 "GetStaticServiceAsRepair"
  :out-objects ((out-obj0 "nn::timesrv::detail::service::IStaticService"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::timesrv::detail::service::ITimeServiceManager" 9 "GetStaticServiceAsServiceManager"
  :out-objects ((out-obj0 "nn::timesrv::detail::service::IStaticService"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::timesrv::detail::service::ITimeServiceManager" 10 "SetupStandardSteadyClockCore"
  :args ((in-raw (bytes #x30 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::timesrv::detail::service::ITimeServiceManager" 11 "SetupStandardLocalSystemClockCore"
  :args ((in-raw (bytes #x28 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::timesrv::detail::service::ITimeServiceManager" 12 "SetupStandardNetworkSystemClockCore"
  :args ((in-raw (bytes #x28 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::timesrv::detail::service::ITimeServiceManager" 13 "SetupStandardUserSystemClockCore"
  :args ((in-raw (bytes #x20 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::timesrv::detail::service::ITimeServiceManager" 14 "SetupTimeZoneServiceCore"
  :args ((in-raw (bytes #x50 8)))
  :buffers ((buf0 #x21))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::timesrv::detail::service::ITimeServiceManager" 15 "SetupEphemeralNetworkSystemClockCore"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::timesrv::detail::service::ITimeServiceManager" 20 "GetStandardSteadyClockCurrentTimePoint"
  :outs ((out-raw (bytes #x18 8)))
  :unserved t :firmware "19.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::timesrv::detail::service::ITimeServiceManager" 50 "GetStandardLocalClockOperationEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::timesrv::detail::service::ITimeServiceManager" 51 "GetStandardNetworkClockOperationEventForServiceManager"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::timesrv::detail::service::ITimeServiceManager" 52 "GetEphemeralNetworkClockOperationEventForServiceManager"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::timesrv::detail::service::ITimeServiceManager" 60 "GetStandardUserSystemClockAutomaticCorrectionUpdatedEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::timesrv::detail::service::ITimeServiceManager" 100 "SetStandardSteadyClockBaseTime"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::timesrv::detail::service::ITimeServiceManager" 200 "GetClosestAlarmUpdatedEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::timesrv::detail::service::ITimeServiceManager" 201 "CheckAndSignalAlarms"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::timesrv::detail::service::ITimeServiceManager" 202 "GetClosestAlarmInfo"
  :outs ((out-raw (bytes #x20 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::timesrv::detail::service::ITimeZoneService" 7 "SetDeviceLocationNameWithTimeZoneRule"
  :args ((in-raw (bytes #x24 4)))
  :buffers ((buf0 #x21))
  :unserved t :firmware "SetDeviceLocationNameWithTimeZoneRule 9.0.0+; SetDeviceLocationNameWithTimeZoneRule 9.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::timesrv::detail::service::ITimeZoneService" 8 "ParseTimeZoneBinary"
  :buffers ((buf0 #x16) (buf1 #x21))
  :unserved t :firmware "ParseTimeZoneBinary 9.0.0+; ParseTimeZoneBinary 9.0.0+" :layout "ns1/23.0.1")
