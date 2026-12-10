;;;; sfc.lisp - sfc.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/sfc/sfc.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "sfc.dll" :path "C:\\Windows\\System32\\sfc.dll")

;;; STUBS (tools/winspec): 16. A stub says its name at its first call and returns 0.
(defwin32-stdcall "#1" :ordinal 1 :ret :u64 :args () :forward "sfc_os.SfcInitProt" :noname t)
(defwin32-stdcall "#2" :ordinal 2 :ret :u64 :args () :forward "sfc_os.SfcTerminateWatcherThread" :noname t)
(defwin32-stdcall "#3" :ordinal 3 :ret :u64 :args ((long1 :i64)) :forward "sfc_os.SfcConnectToServer" :noname t)
(defwin32-stdcall "#4" :ordinal 4 :ret :u64 :args () :forward "sfc_os.SfcClose" :noname t)
(defwin32-stdcall "#5" :ordinal 5 :ret :u64 :args () :forward "sfc_os.SfcFileException" :noname t)
(defwin32-stdcall "#6" :ordinal 6 :ret :u64 :args () :forward "sfc_os.SfcInitiateScan" :noname t)
(defwin32-stdcall "#7" :ordinal 7 :ret :u64 :args () :forward "sfc_os.SfcInstallProtectedFiles" :noname t)
(defwin32-stdcall "#8" :ordinal 8 :ret :u64 :args () :forward "sfc_os.SfpInstallCatalog" :noname t)
(defwin32-stdcall "#9" :ordinal 9 :ret :u64 :args () :forward "sfc_os.SfpDeleteCatalog" :noname t)
(defwin32-stdcall "SRSetRestorePoint" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)) :forward "sfc_os.SRSetRestorePointA")
(defwin32-stdcall "SRSetRestorePointA" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)) :forward "sfc_os.SRSetRestorePointA")
(defwin32-stdcall "SRSetRestorePointW" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)) :forward "sfc_os.SRSetRestorePointW")
(defwin32-stdcall "SfcGetNextProtectedFile" :ret :u64 :args ((long1 :i64) (ptr2 :addr)) :forward "sfc_os.SfcGetNextProtectedFile")
(defwin32-stdcall "SfcIsFileProtected" :ret :u64 :args ((ptr1 :addr) (wstr2 :addr)) :forward "sfc_os.SfcIsFileProtected")
(defwin32-stdcall "SfcIsKeyProtected" :ret :u64 :args ((long1 :i64) (wstr2 :addr) (long3 :i64)) :forward "sfc_os.SfcIsKeyProtected")
(defwin32-stdcall "SfpVerifyFile" :ret :u64 :args ((str1 :addr) (ptr2 :addr) (long3 :i64)) :forward "sfc_os.SfpVerifyFile")
