;;;; hid.lisp - hid.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/hid/hid.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "hid.dll" :path "C:\\Windows\\System32\\hid.dll")

;;; STUBS (tools/winspec): 44. A stub says its name at its first call and returns 0.
(defwin32-stdcall "HidD_FlushQueue" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "HidD_FreePreparsedData" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "HidD_GetAttributes" :ret :u64 :args ((long1 :i64) (ptr2 :addr)))
(defwin32-stub "HidD_GetConfiguration")
(defwin32-stdcall "HidD_GetFeature" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (long3 :i64)))
(defwin32-stdcall "HidD_GetHidGuid" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "HidD_GetIndexedString" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr) (long4 :i64)))
(defwin32-stdcall "HidD_GetInputReport" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (long3 :i64)))
(defwin32-stdcall "HidD_GetManufacturerString" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (long3 :i64)))
(defwin32-stub "HidD_GetMsGenreDescriptor")
(defwin32-stdcall "HidD_GetNumInputBuffers" :ret :u64 :args ((long1 :i64) (ptr2 :addr)))
(defwin32-stdcall "HidD_GetPhysicalDescriptor" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (long3 :i64)))
(defwin32-stdcall "HidD_GetPreparsedData" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stdcall "HidD_GetProductString" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (long3 :i64)))
(defwin32-stdcall "HidD_GetSerialNumberString" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (long3 :i64)))
(defwin32-stub "HidD_Hello")
(defwin32-stub "HidD_SetConfiguration")
(defwin32-stdcall "HidD_SetFeature" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (long3 :i64)))
(defwin32-stdcall "HidD_SetNumInputBuffers" :ret :u64 :args ((long1 :i64) (long2 :i64)))
(defwin32-stdcall "HidD_SetOutputReport" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (long3 :i64)))
(defwin32-stdcall "HidP_GetButtonCaps" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (ptr3 :addr) (ptr4 :addr)))
(defwin32-stdcall "HidP_GetCaps" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stdcall "HidP_GetData" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (ptr3 :addr) (ptr4 :addr) (ptr5 :addr) (long6 :i64)))
(defwin32-stub "HidP_GetExtendedAttributes")
(defwin32-stdcall "HidP_GetLinkCollectionNodes" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr)))
(defwin32-stdcall "HidP_GetScaledUsageValue" :ret :u64 :args ((long1 :i64) (long2 :i64) (long3 :i64) (long4 :i64) (ptr5 :addr) (ptr6 :addr) (ptr7 :addr) (long8 :i64)))
(defwin32-stdcall "HidP_GetSpecificButtonCaps" :ret :u64 :args ((long1 :i64) (long2 :i64) (long3 :i64) (long4 :i64) (ptr5 :addr) (ptr6 :addr) (ptr7 :addr)))
(defwin32-stdcall "HidP_GetSpecificValueCaps" :ret :u64 :args ((long1 :i64) (long2 :i64) (long3 :i64) (long4 :i64) (ptr5 :addr) (ptr6 :addr) (ptr7 :addr)))
(defwin32-stdcall "HidP_GetUsageValue" :ret :u64 :args ((long1 :i64) (long2 :i64) (long3 :i64) (long4 :i64) (ptr5 :addr) (ptr6 :addr) (ptr7 :addr) (long8 :i64)))
(defwin32-stdcall "HidP_GetUsageValueArray" :ret :u64 :args ((long1 :i64) (long2 :i64) (long3 :i64) (long4 :i64) (ptr5 :addr) (long6 :i64) (ptr7 :addr) (ptr8 :addr) (long9 :i64)))
(defwin32-stdcall "HidP_GetUsages" :ret :u64 :args ((long1 :i64) (long2 :i64) (long3 :i64) (ptr4 :addr) (ptr5 :addr) (ptr6 :addr) (ptr7 :addr) (long8 :i64)))
(defwin32-stdcall "HidP_GetUsagesEx" :ret :u64 :args ((long1 :i64) (long2 :i64) (ptr3 :addr) (ptr4 :addr) (ptr5 :addr) (ptr6 :addr) (long7 :i64)))
(defwin32-stdcall "HidP_GetValueCaps" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (ptr3 :addr) (ptr4 :addr)))
(defwin32-stdcall "HidP_InitializeReportForID" :ret :u64 :args ((long1 :i64) (long2 :i64) (ptr3 :addr) (ptr4 :addr) (long5 :i64)))
(defwin32-stdcall "HidP_MaxDataListLength" :ret :u64 :args ((long1 :i64) (ptr2 :addr)))
(defwin32-stdcall "HidP_MaxUsageListLength" :ret :u64 :args ((long1 :i64) (long2 :i64) (ptr3 :addr)))
(defwin32-stdcall "HidP_SetData" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (ptr3 :addr) (ptr4 :addr) (ptr5 :addr) (long6 :i64)))
(defwin32-stdcall "HidP_SetScaledUsageValue" :ret :u64 :args ((long1 :i64) (long2 :i64) (long3 :i64) (long4 :i64) (long5 :i64) (ptr6 :addr) (ptr7 :addr) (long8 :i64)))
(defwin32-stdcall "HidP_SetUsageValue" :ret :u64 :args ((long1 :i64) (long2 :i64) (long3 :i64) (long4 :i64) (long5 :i64) (ptr6 :addr) (ptr7 :addr) (long8 :i64)))
(defwin32-stdcall "HidP_SetUsageValueArray" :ret :u64 :args ((long1 :i64) (long2 :i64) (long3 :i64) (long4 :i64) (ptr5 :addr) (long6 :i64) (ptr7 :addr) (ptr8 :addr) (long9 :i64)))
(defwin32-stdcall "HidP_SetUsages" :ret :u64 :args ((long1 :i64) (long2 :i64) (long3 :i64) (ptr4 :addr) (ptr5 :addr) (ptr6 :addr) (ptr7 :addr) (long8 :i64)))
(defwin32-stdcall "HidP_TranslateUsagesToI8042ScanCodes" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (long3 :i64) (ptr4 :addr) (ptr5 :addr) (ptr6 :addr)))
(defwin32-stdcall "HidP_UnsetUsages" :ret :u64 :args ((long1 :i64) (long2 :i64) (long3 :i64) (ptr4 :addr) (ptr5 :addr) (ptr6 :addr) (ptr7 :addr) (long8 :i64)))
(defwin32-stub "HidP_UsageListDifference")
