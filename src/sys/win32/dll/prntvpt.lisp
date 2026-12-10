;;;; prntvpt.lisp - prntvpt.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/prntvpt/prntvpt.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "prntvpt.dll" :path "C:\\Windows\\System32\\prntvpt.dll")

;;; STUBS (tools/winspec): 27. A stub says its name at its first call and returns 0.
(defwin32-stdcall "PTQuerySchemaVersionSupport" :ret :u64 :args ((wstr1 :addr) (ptr2 :addr)))
(defwin32-stdcall "PTOpenProvider" :ret :u64 :args ((wstr1 :addr) (long2 :i64) (ptr3 :addr)))
(defwin32-stdcall "PTOpenProviderEx" :ret :u64 :args ((wstr1 :addr) (long2 :i64) (long3 :i64) (ptr4 :addr) (ptr5 :addr)))
(defwin32-stdcall "PTCloseProvider" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "BindPTProviderThunk" :ret :u64 :args ((wstr1 :addr) (long2 :i64) (long3 :i64) (ptr4 :addr) (ptr5 :addr)))
(defwin32-stdcall "PTGetPrintCapabilities" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr) (ptr4 :addr)))
(defwin32-stdcall "PTMergeAndValidatePrintTicket" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr) (long4 :i64) (ptr5 :addr) (ptr6 :addr)))
(defwin32-stdcall "PTConvertPrintTicketToDevMode" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (long3 :i64) (long4 :i64) (ptr5 :addr) (ptr6 :addr) (ptr7 :addr)))
(defwin32-stdcall "PTConvertDevModeToPrintTicket" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr) (long4 :i64) (ptr5 :addr)))
(defwin32-stdcall "PTReleaseMemory" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "ConvertDevModeToPrintTicketThunk2" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (long3 :i64) (long4 :i64) (ptr5 :addr) (ptr6 :addr)))
(defwin32-stub "ConvertDevModeToPrintTicketThunk")
(defwin32-stdcall "ConvertPrintTicketToDevModeThunk2" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (long3 :i64) (long4 :i64) (long5 :i64) (ptr6 :addr) (ptr7 :addr) (ptr8 :addr)))
(defwin32-stub "ConvertPrintTicketToDevModeThunk")
(defwin32-stdcall "DllCanUnloadNow" :private t :ret :u64 :args ())
(defwin32-stub "DllGetClassObject")
(defwin32-stdcall "DllMain" :private t :ret :u64 :args ((long1 :i64) (long2 :i64) (ptr3 :addr)))
(defwin32-stdcall "DllRegisterServer" :private t :ret :u64 :args ())
(defwin32-stdcall "DllUnregisterServer" :private t :ret :u64 :args ())
(defwin32-stub "GetDeviceDefaultPrintTicketThunk")
(defwin32-stub "GetDeviceNamespacesThunk")
(defwin32-stdcall "GetPrintCapabilitiesThunk2" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (long3 :i64) (ptr4 :addr) (ptr5 :addr) (ptr6 :addr)))
(defwin32-stub "GetPrintCapabilitiesThunk")
(defwin32-stub "GetSchemaVersionThunk")
(defwin32-stub "MergeAndValidatePrintTicketThunk2")
(defwin32-stub "MergeAndValidatePrintTicketThunk")
(defwin32-stdcall "UnbindPTProviderThunk" :ret :u64 :args ((ptr1 :addr)))
