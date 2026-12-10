;;;; omm.lisp - the IPC declarations of omm's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::omm::detail::ICradleFirmwareUpdater" :fallback "stub_ok")
(defipc-interface "nn::omm::detail::IOperationModeManager" :fallback "stub_ok")
(defipc-interface "nn::omm::srv::IDisplayLayerControl" :fallback "stub_ok")

(defipc-command "nn::omm::detail::ICradleFirmwareUpdater" 0 "Start"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::detail::ICradleFirmwareUpdater" 1 "Finish"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::detail::ICradleFirmwareUpdater" 2 "GetUpdateDeviceStatus"
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::detail::ICradleFirmwareUpdater" 3 "GetUpdateProgress"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::detail::ICradleFirmwareUpdater" 4 "GetUpdateDeviceStatusChangeEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::detail::ICradleFirmwareUpdater" 5 "GetUpdateProgress2"
  :outs ((out-raw (bytes #xC 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::detail::IOperationModeManager" 0 "GetOperationMode"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "GetOperationMode 0.0.0+; GetOperationMode 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::detail::IOperationModeManager" 1 "GetOperationModeChangeEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "GetOperationModeChangeEvent 0.0.0+; GetOperationModeChangeEvent 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::detail::IOperationModeManager" 2 "EnableAudioVisual"
  :unserved t :firmware "EnableAudioVisual 0.0.0+; EnableAudioVisual 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::detail::IOperationModeManager" 3 "DisableAudioVisual"
  :unserved t :firmware "DisableAudioVisual 0.0.0+; DisableAudioVisual 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::detail::IOperationModeManager" 4 "EnterSleepAndWait"
  :handles ((handle0 copy))
  :unserved t :firmware "EnterSleepAndWait 0.0.0+; EnterSleepAndWait 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::detail::IOperationModeManager" 5 "GetCradleStatus"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "GetCradleStatus 0.0.0+; GetCradleStatus 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::detail::IOperationModeManager" 6 "FadeInDisplay"
  :unserved t :firmware "FadeInDisplay 0.0.0+; FadeInDisplay 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::detail::IOperationModeManager" 7 "FadeOutDisplay"
  :unserved t :firmware "FadeOutDisplay 0.0.0+; FadeOutDisplay 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::detail::IOperationModeManager" 8 "GetCradleFwVersion"
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "GetCradleFwVersion 2.0.0+; GetCradleFwVersion 2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::detail::IOperationModeManager" 9 "NotifyCecSettingsChanged"
  :unserved t :firmware "NotifyCecSettingsChanged 2.0.0+; NotifyCecSettingsChanged 2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::detail::IOperationModeManager" 10 "SetOperationModePolicy"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "SetOperationModePolicy 3.0.0+; SetOperationModePolicy 3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::detail::IOperationModeManager" 11 "GetDefaultDisplayResolution"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "GetDefaultDisplayResolution 3.0.0+; GetDefaultDisplayResolution 3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::detail::IOperationModeManager" 12 "GetDefaultDisplayResolutionChangeEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "GetDefaultDisplayResolutionChangeEvent 3.0.0+; GetDefaultDisplayResolutionChangeEvent 3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::detail::IOperationModeManager" 13 "UpdateDefaultDisplayResolution"
  :unserved t :firmware "UpdateDefaultDisplayResolution 3.0.0+; UpdateDefaultDisplayResolution 3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::detail::IOperationModeManager" 14 "ShouldSleepOnBoot"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "ShouldSleepOnBoot 3.0.0+; ShouldSleepOnBoot 3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::detail::IOperationModeManager" 15 "NotifyHdcpApplicationExecutionStarted"
  :unserved t :firmware "NotifyHdcpApplicationExecutionStarted 4.0.0+; NotifyHdcpApplicationExecutionStarted 4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::detail::IOperationModeManager" 16 "NotifyHdcpApplicationExecutionFinished"
  :unserved t :firmware "NotifyHdcpApplicationExecutionFinished 4.0.0+; NotifyHdcpApplicationExecutionFinished 4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::detail::IOperationModeManager" 17 "NotifyHdcpApplicationDrawingStarted"
  :unserved t :firmware "NotifyHdcpApplicationDrawingStarted 4.0.0+; NotifyHdcpApplicationDrawingStarted 4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::detail::IOperationModeManager" 18 "NotifyHdcpApplicationDrawingFinished"
  :unserved t :firmware "NotifyHdcpApplicationDrawingFinished 4.0.0+; NotifyHdcpApplicationDrawingFinished 4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::detail::IOperationModeManager" 19 "GetHdcpAuthenticationFailedEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "GetHdcpAuthenticationFailedEvent 4.0.0+; GetHdcpAuthenticationFailedEvent 4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::detail::IOperationModeManager" 20 "GetHdcpAuthenticationFailedEmulationEnabled"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "GetHdcpAuthenticationFailedEmulationEnabled 4.0.0+; GetHdcpAuthenticationFailedEmulationEnabled 4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::detail::IOperationModeManager" 21 "SetHdcpAuthenticationFailedEmulation"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "SetHdcpAuthenticationFailedEmulation 4.0.0+; SetHdcpAuthenticationFailedEmulation 4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::detail::IOperationModeManager" 22 "GetHdcpStateChangeEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "GetHdcpStateChangeEvent 4.0.0+; GetHdcpStateChangeEvent 4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::detail::IOperationModeManager" 23 "GetHdcpState"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "GetHdcpState 4.0.0+; GetHdcpState 4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::detail::IOperationModeManager" 24 "ShowCardUpdateProcessing"
  :unserved t :firmware "ShowCardUpdateProcessing 5.0.0+; ShowCardUpdateProcessing 5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::detail::IOperationModeManager" 25 "SetApplicationCecSettingsAndNotifyChanged"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "SetApplicationCecSettingsAndNotifyChanged 5.0.0+; SetApplicationCecSettingsAndNotifyChanged 5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::detail::IOperationModeManager" 26 "GetOperationModeSystemInfo"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "GetOperationModeSystemInfo 7.0.0+; GetOperationModeSystemInfo 7.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::detail::IOperationModeManager" 27 "GetAppletFullAwakingSystemEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "GetAppletFullAwakingSystemEvent 9.0.0+; GetAppletFullAwakingSystemEvent 9.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::detail::IOperationModeManager" 28 "CreateCradleFirmwareUpdater"
  :args ((in-raw (bytes #x4 4)))
  :out-objects ((out-obj0 "nn::omm::detail::ICradleFirmwareUpdater"))
  :unserved t :firmware "CreateCradleFirmwareUpdater 12.0.0+; CreateCradleFirmwareUpdater 12.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::detail::IOperationModeManager" 29 "GetCradleStatusChangeEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "19.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::detail::IOperationModeManager" 40 "GetAudioMode"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::detail::IOperationModeManager" 41 "SetAudioMode"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::detail::IOperationModeManager" 50 "GetDisplayResolution"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "20.1.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::detail::IOperationModeManager" 300 "Cmd300"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "21.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::detail::IOperationModeManager" 301 "Cmd301"
  :unserved t :firmware "21.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::detail::IOperationModeManager" 500 "LblSwitchBacklightOnForAm"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "14.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::detail::IOperationModeManager" 501 "LblSwitchBacklightOffForAm"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "14.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::detail::IOperationModeManager" 900 "HideStartupLogo"
  :unserved t :firmware "14.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::srv::IDisplayLayerControl" 100 "CreateIndirectLayer"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::srv::IDisplayLayerControl" 101 "DestroyIndirectLayer"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::srv::IDisplayLayerControl" 110 "CreateIndirectConsumerEndPoint"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::srv::IDisplayLayerControl" 111 "DestroyIndirectConsumerEndPoint"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::srv::IDisplayLayerControl" 200 "Deactivate"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::srv::IDisplayLayerControl" 210 "Activate"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::srv::IDisplayLayerControl" 300 "IsActivated"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::srv::IDisplayLayerControl" 301 "CreateLayer"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::srv::IDisplayLayerControl" 302 "DestroyLayer"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::srv::IDisplayLayerControl" 303 "GetLayerType"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::srv::IDisplayLayerControl" 304 "GetLayerTargetKind"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::srv::IDisplayLayerControl" 305 "GetLayerSourceKind"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::srv::IDisplayLayerControl" 306 "SetLayerType_1"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::srv::IDisplayLayerControl" 307 "SetLayerType_2"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::srv::IDisplayLayerControl" 308 "SetLayerType_3"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::srv::IDisplayLayerControl" 309 "SetLayerType_4"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::srv::IDisplayLayerControl" 310 "SetLayerType_5"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::srv::IDisplayLayerControl" 311 "SetLayerTarget_1"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::srv::IDisplayLayerControl" 312 "SetLayerTarget_3_Value"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::srv::IDisplayLayerControl" 313 "SetLayerTarget_2"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::srv::IDisplayLayerControl" 314 "SetLayerSource_1"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::srv::IDisplayLayerControl" 315 "SetLayerSource_2"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::srv::IDisplayLayerControl" 316 "ImportSharedBuffer"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::srv::IDisplayLayerControl" 330 "SetLayerForeground"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::srv::IDisplayLayerControl" 340 "GetLayerManagedLayerId"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::srv::IDisplayLayerControl" 341 "GetLayerSubManagedLayerId"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::srv::IDisplayLayerControl" 342 "GetLayerIndirectProducerId"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::srv::IDisplayLayerControl" 343 "GetLayerSharedLayerId"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::srv::IDisplayLayerControl" 344 "SetLayerOrder"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::srv::IDisplayLayerControl" 345 "SetLayerZ"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::srv::IDisplayLayerControl" 346 "SetLayerTransparent"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::srv::IDisplayLayerControl" 350 "SetLayerTransitionPending"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::srv::IDisplayLayerControl" 351 "SetLayerConductor"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::srv::IDisplayLayerControl" 360 "SetLayerOpaqueOnSecondary"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::srv::IDisplayLayerControl" 361 "SetLayerTransparentOnSecondary"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::srv::IDisplayLayerControl" 370 "SetLayerOpaqueOnPrimary"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::srv::IDisplayLayerControl" 371 "SetLayerTransparentOnPrimary"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::srv::IDisplayLayerControl" 400 "SetFillScreenVisible"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::srv::IDisplayLayerControl" 410 "SetFillScreenColor"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::srv::IDisplayLayerControl" 500 "InitializeApplicationCopyrightSharedBuffer"
  :args ((in-raw (bytes #x10 8)))
  :handles ((handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::srv::IDisplayLayerControl" 501 "FinalizeApplicationCopyrightSharedBuffer"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::srv::IDisplayLayerControl" 510 "SetApplicationCopyrightImage"
  :args ((in-raw (bytes #x14 4)))
  :buffers ((buf0 #x45))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::srv::IDisplayLayerControl" 520 "HasApplicationCopyrightImage"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::srv::IDisplayLayerControl" 540 "SetApplicationCopyrightVisible"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::srv::IDisplayLayerControl" 600 "Cmd600"
  :unserved t :nosig t :firmware "14.0.0-16.1.0")

(defipc-command "nn::omm::srv::IDisplayLayerControl" 610 "ProcessScreenShotRequest"
  :buffers ((buf0 #x15))
  :unserved t :firmware "17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::srv::IDisplayLayerControl" 611 "CancelScreenShotRequest"
  :buffers ((buf0 #x15))
  :unserved t :firmware "17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::srv::IDisplayLayerControl" 612 "FailScreenShotRequest"
  :buffers ((buf0 #x15))
  :unserved t :firmware "17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::srv::IDisplayLayerControl" 700 "GetScreenImageSlot"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::srv::IDisplayLayerControl" 701 "IsScreenImageEnabled"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::srv::IDisplayLayerControl" 710 "CaptureForegroundLayer"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::srv::IDisplayLayerControl" 711 "CaptureLayer"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::srv::IDisplayLayerControl" 720 "CopyImageFromCaptureBuffer"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::srv::IDisplayLayerControl" 721 "FillScreenImage"
  :args ((in-raw (bytes #xC 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::srv::IDisplayLayerControl" 722 "CopyScreenImage"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::srv::IDisplayLayerControl" 800 "GetFullHdResolution"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::srv::IDisplayLayerControl" 810 "SetDisplayMagnification"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::omm::srv::IDisplayLayerControl" 900 "Cmd900"
  :buffers ((buf0 #x45))
  :unserved t :firmware "17.0.0+" :layout "ns1/23.0.1")
