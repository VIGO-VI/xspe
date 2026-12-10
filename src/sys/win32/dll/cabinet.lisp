;;;; cabinet.lisp - cabinet.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/cabinet/cabinet.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "cabinet.dll" :path "C:\\Windows\\System32\\cabinet.dll")

;;; STUBS (tools/winspec): 14. A stub says its name at its first call and returns 0.
(defwin32-stub "GetDllVersion" :ordinal 1)
(defwin32-stdcall "DllGetVersion" :ordinal 2 :private t :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "Extract" :ordinal 3 :ret :u64 :args ((ptr1 :addr) (str2 :addr)))
(defwin32-stub "DeleteExtractedFiles" :ordinal 4)
(defwin32-cdecl "FCICreate" :ordinal 10 :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr) (ptr4 :addr) (ptr5 :addr) (ptr6 :addr) (ptr7 :addr) (ptr8 :addr) (ptr9 :addr) (ptr10 :addr) (ptr11 :addr) (ptr12 :addr) (ptr13 :addr)))
(defwin32-cdecl "FCIAddFile" :ordinal 11 :ret :u64 :args ((long1 :i64) (ptr2 :addr) (ptr3 :addr) (long4 :i64) (ptr5 :addr) (ptr6 :addr) (ptr7 :addr) (long8 :i64)))
(defwin32-cdecl "FCIFlushFolder" :ordinal 12 :ret :u64 :args ((long1 :i64) (ptr2 :addr) (ptr3 :addr)))
(defwin32-cdecl "FCIFlushCabinet" :ordinal 13 :ret :u64 :args ((long1 :i64) (long2 :i64) (ptr3 :addr) (ptr4 :addr)))
(defwin32-cdecl "FCIDestroy" :ordinal 14 :ret :u64 :args ((long1 :i64)))
(defwin32-cdecl "FDICreate" :ordinal 20 :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr) (ptr4 :addr) (ptr5 :addr) (ptr6 :addr) (ptr7 :addr) (long8 :i64) (ptr9 :addr)))
(defwin32-cdecl "FDIIsCabinet" :ordinal 21 :ret :u64 :args ((long1 :i64) (long2 :i64) (ptr3 :addr)))
(defwin32-cdecl "FDICopy" :ordinal 22 :ret :u64 :args ((long1 :i64) (ptr2 :addr) (ptr3 :addr) (long4 :i64) (ptr5 :addr) (ptr6 :addr) (ptr7 :addr)))
(defwin32-cdecl "FDIDestroy" :ordinal 23 :ret :u64 :args ((long1 :i64)))
(defwin32-cdecl "FDITruncateCabinet" :ordinal 24 :ret :u64 :args ((long1 :i64) (ptr2 :addr) (long3 :i64)))
