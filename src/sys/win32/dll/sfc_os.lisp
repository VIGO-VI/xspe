;;;; sfc_os.lisp - sfc_os.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/sfc_os/sfc_os.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "sfc_os.dll" :path "C:\\Windows\\System32\\sfc_os.dll")

;;; STUBS (tools/winspec): 18. A stub says its name at its first call and returns 0.
(defwin32-stub "BeginFileMapEnumeration")
(defwin32-stub "CloseFileMapEnumeration")
(defwin32-stub "GetNextFileMapContent")
(defwin32-stdcall "SRSetRestorePointA" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stdcall "SRSetRestorePointW" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stub "SfcClose")
(defwin32-stdcall "SfcConnectToServer" :ret :u64 :args ((long1 :i64)))
(defwin32-stub "SfcFileException")
(defwin32-stdcall "SfcGetNextProtectedFile" :ret :u64 :args ((long1 :i64) (ptr2 :addr)))
(defwin32-stub "SfcInitProt")
(defwin32-stub "SfcInitiateScan")
(defwin32-stub "SfcInstallProtectedFiles")
(defwin32-stdcall "SfcIsFileProtected" :ret :u64 :args ((ptr1 :addr) (wstr2 :addr)))
(defwin32-stdcall "SfcIsKeyProtected" :ret :u64 :args ((long1 :i64) (wstr2 :addr) (long3 :i64)))
(defwin32-stub "SfcTerminateWatcherThread")
(defwin32-stub "SfpDeleteCatalog")
(defwin32-stub "SfpInstallCatalog")
(defwin32-stdcall "SfpVerifyFile" :ret :u64 :args ((str1 :addr) (ptr2 :addr) (long3 :i64)))
