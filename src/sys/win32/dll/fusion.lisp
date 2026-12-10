;;;; fusion.lisp - fusion.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/fusion/fusion.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "fusion.dll" :path "C:\\Windows\\System32\\fusion.dll")

;;; STUBS (tools/winspec): 17. A stub says its name at its first call and returns 0.
(defwin32-stdcall "CopyPDBs" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "ClearDownloadCache" :ret :u64 :args ())
(defwin32-stdcall "CreateApplicationContext" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stdcall "CreateAssemblyCache" :ret :u64 :args ((ptr1 :addr) (long2 :i64)))
(defwin32-stdcall "CreateAssemblyEnum" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr) (long4 :i64) (ptr5 :addr)))
(defwin32-stdcall "CreateAssemblyNameObject" :ret :u64 :args ((ptr1 :addr) (wstr2 :addr) (long3 :i64) (ptr4 :addr)))
(defwin32-stub "CreateHistoryReader")
(defwin32-stdcall "CreateInstallReferenceEnum" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (long3 :i64) (ptr4 :addr)))
(defwin32-stdcall "GetCachePath" :ret :u64 :args ((long1 :i64) (wstr2 :addr) (ptr3 :addr)))
(defwin32-stub "GetHistoryFileDirectory")
(defwin32-stdcall "InitializeFusion" :ret :u64 :args ())
(defwin32-stub "InstallCustomAssembly")
(defwin32-stub "InstallCustomModule")
(defwin32-stub "LookupHistoryAssembly")
(defwin32-stub "NukeDownloadedCache")
(defwin32-stub "PreBindAssembly")
(defwin32-stub "PreBindAssemblyEx")
