;;;; sxs.lisp - sxs.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/sxs/sxs.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "sxs.dll" :path "C:\\Windows\\System32\\sxs.dll")

;;; STUBS (tools/winspec): 4. A stub says its name at its first call and returns 0.
(defwin32-stdcall "CreateAssemblyCache" :ret :u64 :args ((ptr1 :addr) (long2 :i64)))
(defwin32-stdcall "CreateAssemblyNameObject" :ret :u64 :args ((ptr1 :addr) (wstr2 :addr) (long3 :i64) (ptr4 :addr)))
(defwin32-stdcall "SxsLookupClrGuid" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (ptr3 :addr) (ptr4 :addr) (long5 :i64) (ptr6 :addr)))
(defwin32-stdcall "SxspGenerateManifestPathOnAssemblyIdentity" :ret :u64 :args ((wstr1 :addr) (ptr2 :addr) (long3 :i64) (ptr4 :addr)))
