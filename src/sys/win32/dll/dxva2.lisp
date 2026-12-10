;;;; dxva2.lisp - dxva2.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/dxva2/dxva2.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "dxva2.dll" :path "C:\\Windows\\System32\\dxva2.dll")

;;; STUBS (tools/winspec): 38. A stub says its name at its first call and returns 0.
(defwin32-stdcall "CapabilitiesRequestAndCapabilitiesReply" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (long3 :i64)))
(defwin32-stdcall "DXVA2CreateDirect3DDeviceManager9" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stdcall "DXVA2CreateVideoService" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr)))
(defwin32-stdcall "DXVAHD_CreateDevice" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (long3 :i64) (ptr4 :addr) (ptr5 :addr)))
(defwin32-stdcall "DegaussMonitor" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "DestroyPhysicalMonitor" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "DestroyPhysicalMonitors" :ret :u64 :args ((long1 :i64) (ptr2 :addr)))
(defwin32-stdcall "GetCapabilitiesStringLength" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stdcall "GetMonitorBrightness" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr) (ptr4 :addr)))
(defwin32-stdcall "GetMonitorCapabilities" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr)))
(defwin32-stdcall "GetMonitorColorTemperature" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stdcall "GetMonitorContrast" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr) (ptr4 :addr)))
(defwin32-stdcall "GetMonitorDisplayAreaPosition" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr) (ptr4 :addr) (ptr5 :addr)))
(defwin32-stdcall "GetMonitorDisplayAreaSize" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr) (ptr4 :addr) (ptr5 :addr)))
(defwin32-stdcall "GetMonitorRedGreenOrBlueDrive" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr) (ptr4 :addr) (ptr5 :addr)))
(defwin32-stdcall "GetMonitorRedGreenOrBlueGain" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr) (ptr4 :addr) (ptr5 :addr)))
(defwin32-stdcall "GetMonitorTechnologyType" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stdcall "GetNumberOfPhysicalMonitorsFromHMONITOR" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stdcall "GetNumberOfPhysicalMonitorsFromIDirect3DDevice9" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stdcall "GetPhysicalMonitorsFromHMONITOR" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr)))
(defwin32-stdcall "GetPhysicalMonitorsFromIDirect3DDevice9" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr)))
(defwin32-stdcall "GetTimingReport" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stdcall "GetVCPFeatureAndVCPFeatureReply" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr) (ptr4 :addr) (ptr5 :addr)))
(defwin32-stdcall "OPMGetVideoOutputsFromHMONITOR" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr) (ptr4 :addr)))
(defwin32-stdcall "OPMGetVideoOutputsFromIDirect3DDevice9Object" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr) (ptr4 :addr)))
(defwin32-stdcall "RestoreMonitorFactoryColorDefaults" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "RestoreMonitorFactoryDefaults" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "SaveCurrentMonitorSettings" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "SaveCurrentSettings" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "SetMonitorBrightness" :ret :u64 :args ((ptr1 :addr) (long2 :i64)))
(defwin32-stdcall "SetMonitorColorTemperature" :ret :u64 :args ((ptr1 :addr) (long2 :i64)))
(defwin32-stdcall "SetMonitorContrast" :ret :u64 :args ((ptr1 :addr) (long2 :i64)))
(defwin32-stdcall "SetMonitorDisplayAreaPosition" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (long3 :i64)))
(defwin32-stdcall "SetMonitorDisplayAreaSize" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (long3 :i64)))
(defwin32-stdcall "SetMonitorRedGreenOrBlueDrive" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (long3 :i64)))
(defwin32-stdcall "SetMonitorRedGreenOrBlueGain" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (long3 :i64)))
(defwin32-stdcall "SetVCPFeature" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (long3 :i64)))
(defwin32-stub "UABGetCertificate")
