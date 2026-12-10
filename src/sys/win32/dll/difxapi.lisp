;;;; difxapi.lisp - difxapi.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/difxapi/difxapi.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "difxapi.dll" :path "C:\\Windows\\System32\\difxapi.dll")

;;; STUBS (tools/winspec): 12. A stub says its name at its first call and returns 0.
(defwin32-stdcall "DIFXAPISetLogCallbackA" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stdcall "DIFXAPISetLogCallbackW" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stdcall "DriverPackageGetPathA" :ret :u64 :args ((str1 :addr) (ptr2 :addr) (ptr3 :addr)))
(defwin32-stdcall "DriverPackageGetPathW" :ret :u64 :args ((wstr1 :addr) (ptr2 :addr) (ptr3 :addr)))
(defwin32-stdcall "DriverPackageInstallA" :ret :u64 :args ((str1 :addr) (long2 :i64) (ptr3 :addr) (ptr4 :addr)))
(defwin32-stdcall "DriverPackageInstallW" :ret :u64 :args ((wstr1 :addr) (long2 :i64) (ptr3 :addr) (ptr4 :addr)))
(defwin32-stdcall "DriverPackagePreinstallA" :ret :u64 :args ((str1 :addr) (long2 :i64)))
(defwin32-stdcall "DriverPackagePreinstallW" :ret :u64 :args ((wstr1 :addr) (long2 :i64)))
(defwin32-stdcall "DriverPackageUninstallA" :ret :u64 :args ((str1 :addr) (long2 :i64) (ptr3 :addr) (ptr4 :addr)))
(defwin32-stdcall "DriverPackageUninstallW" :ret :u64 :args ((wstr1 :addr) (long2 :i64) (ptr3 :addr) (ptr4 :addr)))
(defwin32-stdcall "SetDifxLogCallbackA" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stdcall "SetDifxLogCallbackW" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
