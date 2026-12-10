;;;; wow32.lisp - wow32.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/wow32/wow32.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "wow32.dll" :path "C:\\Windows\\System32\\wow32.dll")

;;; STUBS (tools/winspec): 17. A stub says its name at its first call and returns 0.
(defwin32-stdcall "WOWGetDescriptor" :ordinal 1 :ret :u64 :args ((long1 :i64) (ptr2 :addr)))
(defwin32-stdcall "WOWCallback16" :ret :u64 :args ((long1 :i64) (long2 :i64)))
(defwin32-stdcall "WOWCallback16Ex" :ret :u64 :args ((long1 :i64) (long2 :i64) (long3 :i64) (ptr4 :addr) (ptr5 :addr)))
(defwin32-stdcall "WOWDirectedYield16" :ret :u64 :args ((long1 :i64)))
(defwin32-stdcall "WOWGetVDMPointer" :ret :u64 :args ((long1 :i64) (long2 :i64) (long3 :i64)))
(defwin32-stdcall "WOWGetVDMPointerFix" :ret :u64 :args ((long1 :i64) (long2 :i64) (long3 :i64)))
(defwin32-stdcall "WOWGetVDMPointerUnfix" :ret :u64 :args ((long1 :i64)))
(defwin32-stdcall "WOWGlobalAlloc16" :ret :u64 :args ((long1 :i64) (long2 :i64)))
(defwin32-stdcall "WOWGlobalAllocLock16" :ret :u64 :args ((long1 :i64) (long2 :i64) (ptr3 :addr)))
(defwin32-stdcall "WOWGlobalFree16" :ret :u64 :args ((long1 :i64)))
(defwin32-stdcall "WOWGlobalLock16" :ret :u64 :args ((long1 :i64)))
(defwin32-stdcall "WOWGlobalLockSize16" :ret :u64 :args ((long1 :i64) (ptr2 :addr)))
(defwin32-stdcall "WOWGlobalUnlock16" :ret :u64 :args ((long1 :i64)))
(defwin32-stdcall "WOWGlobalUnlockFree16" :ret :u64 :args ((long1 :i64)))
(defwin32-stdcall "WOWHandle16" :ret :u64 :args ((long1 :i64) (long2 :i64)))
(defwin32-stdcall "WOWHandle32" :ret :u64 :args ((long1 :i64) (long2 :i64)))
(defwin32-stdcall "WOWYield16" :ret :u64 :args ())
