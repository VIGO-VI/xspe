;;;; wineps.drv.lisp - wineps.drv, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/wineps.drv/wineps.drv.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "wineps.drv" :path "C:\\Windows\\System32\\wineps.drv")

;;; STUBS (tools/winspec): 9. A stub says its name at its first call and returns 0.
(defwin32-cdecl "wine_driver_open_dc" :ret :u64 :args ((wstr1 :addr) (ptr2 :addr) (wstr3 :addr)))
(defwin32-stdcall "DllRegisterServer" :private t :ret :u64 :args ())
(defwin32-stdcall "DrvDeviceCapabilities" :ret :u64 :args ((ptr1 :addr) (wstr2 :addr) (long3 :i64) (ptr4 :addr) (ptr5 :addr)))
(defwin32-stdcall "DrvDocumentPropertySheets" :ret :u64 :args ((ptr1 :addr) (long2 :i64)))
(defwin32-stdcall "EnumPrintProcessorDatatypesW" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (long3 :i64) (ptr4 :addr) (long5 :i64) (ptr6 :addr) (ptr7 :addr)))
(defwin32-stdcall "OpenPrintProcessor" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stdcall "PrintDocumentOnPrintProcessor" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stdcall "ControlPrintProcessor" :ret :u64 :args ((ptr1 :addr) (long2 :i64)))
(defwin32-stdcall "ClosePrintProcessor" :ret :u64 :args ((ptr1 :addr)))
