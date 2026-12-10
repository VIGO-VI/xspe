;;;; usbd.sys.lisp - usbd.sys, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/usbd.sys/usbd.sys.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "usbd.sys" :path "C:\\Windows\\System32\\drivers\\usbd.sys")

;;; STUBS (tools/winspec): 35. A stub says its name at its first call and returns 0.
(defwin32-stdcall "USBD_CreateConfigurationRequestEx" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stdcall "USBD_ParseConfigurationDescriptorEx" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (long3 :i64) (long4 :i64) (long5 :i64) (long6 :i64) (long7 :i64)))
(defwin32-stdcall "USBD_ParseDescriptors" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr) (long4 :i64)))
(defwin32-stub "USBD_AllocateDeviceName")
(defwin32-stub "USBD_CalculateUsbBandwidth")
(defwin32-stub "USBD_CompleteRequest")
(defwin32-stdcall "USBD_CreateConfigurationRequest" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stdcall "_USBD_CreateConfigurationRequestEx@8" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stub "USBD_CreateDevice")
(defwin32-stub "USBD_Debug_GetHeap")
(defwin32-stub "USBD_Debug_LogEntry")
(defwin32-stub "USBD_Debug_RetHeap")
(defwin32-stub "USBD_Dispatch")
(defwin32-stub "USBD_FreeDeviceMutex")
(defwin32-stub "USBD_FreeDeviceName")
(defwin32-stub "USBD_GetDeviceInformation")
(defwin32-stdcall "USBD_GetInterfaceLength" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stub "USBD_GetPdoRegistryParameter")
(defwin32-stub "USBD_GetRegistryKeyValue")
(defwin32-stub "USBD_GetSuspendPowerState")
(defwin32-stdcall "USBD_GetUSBDIVersion" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stub "USBD_InitializeDevice")
(defwin32-stub "USBD_MakePdoName")
(defwin32-stdcall "USBD_ParseConfigurationDescriptor" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (long3 :i64)))
(defwin32-stdcall "_USBD_ParseConfigurationDescriptorEx@28" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (long3 :i64) (long4 :i64) (long5 :i64) (long6 :i64) (long7 :i64)))
(defwin32-stdcall "_USBD_ParseDescriptors@16" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr) (long4 :i64)))
(defwin32-stub "USBD_QueryBusTime")
(defwin32-stub "USBD_RegisterHcDeviceCapabilities")
(defwin32-stub "USBD_RegisterHcFilter")
(defwin32-stub "USBD_RegisterHostController")
(defwin32-stub "USBD_RemoveDevice")
(defwin32-stub "USBD_RestoreDevice")
(defwin32-stub "USBD_SetSuspendPowerState")
(defwin32-stdcall "USBD_ValidateConfigurationDescriptor" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (long3 :i64) (ptr4 :addr) (long5 :i64)))
(defwin32-stub "USBD_WaitDeviceMutex")
