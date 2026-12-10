;;;; usb.lisp - the IPC declarations of usb's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::usb::ds::IDsEndpoint" :fallback "stub_ok")
(defipc-interface "nn::usb::ds::IDsInterface" :fallback "stub_ok")
(defipc-interface "nn::usb::ds::IDsRootSession" :fallback "stub_ok")
(defipc-interface "nn::usb::ds::IDsService" :fallback "stub_ok")
(defipc-interface "nn::usb::hs::IClientEpSession" :fallback "stub_ok")
(defipc-interface "nn::usb::hs::IClientIfSession" :fallback "stub_ok")
(defipc-interface "nn::usb::hs::IClientRootSession" :services ("usb:hs") :fallback "stub_ok")
(defipc-interface "nn::usb::pd::detail::IPdCradleManager" :services ("usb:pd:c") :fallback "stub_ok")
(defipc-interface "nn::usb::pd::detail::IPdCradleSession" :fallback "stub_ok")
(defipc-interface "nn::usb::pd::detail::IPdManager" :services ("usb:pd") :fallback "stub_ok")
(defipc-interface "nn::usb::pd::detail::IPdManufactureManager" :services ("usb:pd:m") :fallback "stub_ok")
(defipc-interface "nn::usb::pd::detail::IPdManufactureSession" :fallback "stub_ok")
(defipc-interface "nn::usb::pd::detail::IPdSession" :fallback "stub_ok")
(defipc-interface "nn::usb::pm::IPmMainService" :fallback "stub_ok")
(defipc-interface "nn::usb::pm::IPmObserverService" :services ("usb:obsv") :fallback "stub_ok")
(defipc-interface "nn::usb::pm::IPmService" :services ("usb:pm") :fallback "stub_ok")
(defipc-interface "nn::usb::qdb::IQdbManager" :services ("usb:qdb") :fallback "stub_ok")

(defipc-command "nn::usb::ds::IDsEndpoint" 0 "PostBufferAsync"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::ds::IDsEndpoint" 1 "Cancel"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::ds::IDsEndpoint" 2 "GetCompletionEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::ds::IDsEndpoint" 3 "GetUrbReport"
  :outs ((out-raw (bytes #x84 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::ds::IDsEndpoint" 4 "Stall"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::ds::IDsEndpoint" 5 "SetZlt"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::ds::IDsEndpoint" 6 "IsStalled"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "7.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::ds::IDsEndpoint" 7 "GetStallClearedEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "7.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::ds::IDsEndpoint" 8 "Cmd8"
  :unserved t :nosig t :firmware "11.0.0-14.1.2")

(defipc-command "nn::usb::ds::IDsEndpoint" 9 "Cmd9"
  :unserved t :nosig t :firmware "11.0.0-14.1.2")

(defipc-command "nn::usb::ds::IDsInterface" 0 "RegisterEndpoint"
  :args ((in-raw (bytes #x1 1)))
  :out-objects ((out-obj0 "nn::usb::ds::IDsEndpoint"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::ds::IDsInterface" 1 "GetSetupEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::ds::IDsInterface" 2 "GetSetupPacket"
  :buffers ((buf0 #x6))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::ds::IDsInterface" 3 "CtrlInAsync"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "Enable 1.0.0-10.2.0; CtrlInAsync 11.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::ds::IDsInterface" 4 "CtrlOutAsync"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "Disable 1.0.0-10.2.0; CtrlOutAsync 11.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::ds::IDsInterface" 5 "GetCtrlInCompletionEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "CtrlInAsync 1.0.0-10.2.0; GetCtrlInCompletionEvent 11.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::ds::IDsInterface" 6 "GetCtrlInUrbReport"
  :outs ((out-raw (bytes #x84 4)))
  :unserved t :firmware "CtrlOutAsync 1.0.0-10.2.0; GetCtrlInUrbReport 11.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::ds::IDsInterface" 7 "GetCtrlOutCompletionEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "GetCtrlInCompletionEvent 1.0.0-10.2.0; GetCtrlOutCompletionEvent 11.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::ds::IDsInterface" 8 "GetCtrlOutUrbReport"
  :outs ((out-raw (bytes #x84 4)))
  :unserved t :firmware "GetCtrlInUrbReport 1.0.0-10.2.0; GetCtrlOutUrbReport 11.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::ds::IDsInterface" 9 "CtrlStall"
  :unserved t :firmware "GetCtrlOutCompletionEvent 1.0.0-10.2.0; CtrlStall 11.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::ds::IDsInterface" 10 "AppendConfigurationData"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x5))
  :unserved t :firmware "GetCtrlOutUrbReport 1.0.0-10.2.0; AppendConfigurationData 11.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::ds::IDsInterface" 11 "SetGuid"
  :buffers ((buf0 #x5))
  :unserved t :firmware "CtrlStall 1.0.0-10.2.0; SetGuid 13.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::ds::IDsInterface" 12 "RegisterTransferMemory"
  :args ((in-raw (bytes #x8 8)))
  :handles ((handle0 copy))
  :unserved t :firmware "AppendConfigurationData 5.0.0-10.2.0; RegisterTransferMemory 15.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::ds::IDsRootSession" 0 "CreateDsService"
  :out-objects ((out-obj0 "nn::usb::ds::IDsService"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::ds::IDsService" 0 "Initialize"
  :args ((in-raw (bytes #x4 4)))
  :handles ((handle0 copy))
  :unserved t :firmware "CreateDsService 0.0.0+; Initialize 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::ds::IDsService" 1 "RegisterInterface"
  :args ((in-raw (bytes #x1 1)))
  :out-objects ((out-obj0 "nn::usb::ds::IDsInterface"))
  :unserved t :firmware "11.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::ds::IDsService" 2 "GetStateChangeEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "RegisterInterface 1.0.0-10.2.0; GetStateChangeEvent 11.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::ds::IDsService" 3 "GetState"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "GetStateChangeEvent 1.0.0-10.2.0; GetState 11.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::ds::IDsService" 4 "ClearDeviceData"
  :unserved t :firmware "GetState 1.0.0-10.2.0; ClearDeviceData 11.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::ds::IDsService" 5 "AddUsbStringDescriptor"
  :buffers ((buf0 #x5))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "SetVidPidBcd 5.0.0-10.2.0; AddUsbStringDescriptor 11.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::ds::IDsService" 6 "DeleteUsbStringDescriptor"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "AddUsbStringDescriptor 5.0.0-10.2.0; DeleteUsbStringDescriptor 11.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::ds::IDsService" 7 "SetUsbDeviceDescriptor"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x5))
  :unserved t :firmware "DeleteUsbStringDescriptor 5.0.0-10.2.0; SetUsbDeviceDescriptor 11.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::ds::IDsService" 8 "SetBinaryObjectStore"
  :buffers ((buf0 #x5))
  :unserved t :firmware "SetUsbDeviceDescriptor 5.0.0-10.2.0; SetBinaryObjectStore 11.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::ds::IDsService" 9 "EnableDevice"
  :unserved t :firmware "SetBinaryObjectStore 5.0.0-10.2.0; EnableDevice 11.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::ds::IDsService" 10 "DisableDevice"
  :unserved t :firmware "EnableDevice 5.0.0-10.2.0; DisableDevice 11.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::ds::IDsService" 11 "GetSpeed"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "DisableDevice 5.0.0-10.2.0; GetSpeed 11.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::ds::IDsService" 12 "GetSpeed_12"
  :unserved t :nosig t :firmware "8.0.0-10.2.0")

(defipc-command "nn::usb::hs::IClientEpSession" 0 "ReOpen"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::hs::IClientEpSession" 1 "Close"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::hs::IClientEpSession" 2 "GetCompletionEvent_2"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::hs::IClientEpSession" 3 "PopulateRing"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::hs::IClientEpSession" 4 "PostBufferAsync_2"
  :args ((in-raw (bytes #x18 8)))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::hs::IClientEpSession" 5 "GetXferReport"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x22))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::hs::IClientEpSession" 6 "BatchBufferAsync"
  :args ((in-raw (bytes #x20 8)))
  :buffers ((buf0 #x21))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::hs::IClientEpSession" 7 "CreateSmmuSpace"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::hs::IClientEpSession" 8 "ShareReportRing"
  :args ((in-raw (bytes #x4 4)))
  :handles ((handle0 copy))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::hs::IClientIfSession" 0 "GetStateChangeEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::hs::IClientIfSession" 1 "SetInterface"
  :args ((in-raw (bytes #x1 1)))
  :buffers ((buf0 #x6))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::hs::IClientIfSession" 2 "GetInterface"
  :buffers ((buf0 #x6))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::hs::IClientIfSession" 3 "GetAlternateInterface"
  :args ((in-raw (bytes #x1 1)))
  :buffers ((buf0 #x6))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::hs::IClientIfSession" 4 "GetCurrentFrame"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::hs::IClientIfSession" 5 "CtrlXferAsync"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::hs::IClientIfSession" 6 "GetCtrlXferCompletionEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::hs::IClientIfSession" 7 "GetCtrlXferReport"
  :buffers ((buf0 #x6))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::hs::IClientIfSession" 8 "ResetDevice"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::hs::IClientIfSession" 9 "OpenUsbEp"
  :args ((in-raw (bytes #x14 4)))
  :outs ((out-raw (bytes #x7 1)))
  :out-objects ((out-obj0 "nn::usb::hs::IClientEpSession"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::hs::IClientRootSession" 0 "BindClientProcess_2"
  :handles ((handle0 copy))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::hs::IClientRootSession" 1 "QueryAllInterfaces"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::hs::IClientRootSession" 2 "QueryAvailableInterfaces"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::hs::IClientRootSession" 3 "QueryAcquiredInterfaces"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::hs::IClientRootSession" 4 "CreateInterfaceAvailableEvent"
  :args ((in-raw (bytes #x12 2)))
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::hs::IClientRootSession" 5 "DestroyInterfaceAvailableEvent"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::hs::IClientRootSession" 6 "GetInterfaceStateChangeEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::hs::IClientRootSession" 7 "AcquireUsbIf"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x6) (buf1 #x6))
  :out-objects ((out-obj0 "nn::usb::hs::IClientIfSession"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::hs::IClientRootSession" 8 "SetTestMode"
  :args ((in-raw (bytes #xC 4)))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::pd::detail::IPdCradleManager" 0 "OpenCradleSession"
  :out-objects ((out-obj0 "nn::usb::pd::detail::IPdCradleSession"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::pd::detail::IPdCradleSession" 0 "SetCradleVdo"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::pd::detail::IPdCradleSession" 1 "GetCradleVdo"
  :args ((in-raw (bytes #x4 4)))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::pd::detail::IPdCradleSession" 2 "ResetCradleUsbHub"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::pd::detail::IPdCradleSession" 3 "GetHostPdcFirmwareType"
  :outs ((out-raw (bytes #x2 2)))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::pd::detail::IPdCradleSession" 4 "GetHostPdcFirmwareRevision"
  :outs ((out-raw (bytes #x2 2)))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::pd::detail::IPdCradleSession" 5 "GetHostPdcManufactureId"
  :outs ((out-raw (bytes #x2 2)))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::pd::detail::IPdCradleSession" 6 "GetHostPdcDeviceId"
  :outs ((out-raw (bytes #x2 2)))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::pd::detail::IPdCradleSession" 7 "EnableCradleRecovery"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::pd::detail::IPdCradleSession" 8 "DisableCradleRecovery"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::pd::detail::IPdManager" 0 "OpenSession"
  :out-objects ((out-obj0 "nn::usb::pd::detail::IPdSession"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::pd::detail::IPdManufactureManager" 0 "OpenManufactureSession"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::usb::pd::detail::IPdManufactureSession" 0 "GetHostPdcFirmwareType"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::usb::pd::detail::IPdManufactureSession" 1 "GetHostPdcFirmwareRevision"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::usb::pd::detail::IPdManufactureSession" 2 "GetHostPdcManufactureId"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::usb::pd::detail::IPdManufactureSession" 3 "GetHostPdcDeviceId"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::usb::pd::detail::IPdSession" 0 "BindNoticeEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::pd::detail::IPdSession" 1 "UnbindNoticeEvent"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::pd::detail::IPdSession" 2 "GetStatus"
  :outs ((out-raw (bytes #x14 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::pd::detail::IPdSession" 3 "GetNotice"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::pd::detail::IPdSession" 4 "EnablePowerRequestNotice"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::pd::detail::IPdSession" 5 "DisablePowerRequestNotice"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::pd::detail::IPdSession" 6 "ReplyPowerRequest"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::pm::IPmMainService" 0 "GetPowerEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::pm::IPmMainService" 1 "GetPowerState"
  :buffers ((buf0 #x6))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::pm::IPmMainService" 2 "GetDataEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::pm::IPmMainService" 3 "GetDataRole"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::pm::IPmMainService" 4 "SetDiagData"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::pm::IPmMainService" 5 "GetDiagData"
  :args ((in-raw (bytes #x4 4)))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::pm::IPmObserverService" 0 "GetTopologyChangeEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::pm::IPmObserverService" 1 "GetFlattenedTopology"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::pm::IPmService" 0 "GetPowerEvent"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::usb::pm::IPmService" 1 "GetPowerState"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::usb::pm::IPmService" 2 "GetDataEvent"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::usb::pm::IPmService" 3 "GetDataRole"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::usb::pm::IPmService" 4 "SetDiagData"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::usb::pm::IPmService" 5 "GetDiagData"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::usb::qdb::IQdbManager" 0 "ImportQuirkDevices"
  :buffers ((buf0 #x5))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::usb::qdb::IQdbManager" 1 "HasQuirk"
  :args ((in-raw (bytes #x6 2)))
  :buffers ((buf0 #x5))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")
