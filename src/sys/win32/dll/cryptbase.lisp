;;;; cryptbase.lisp - cryptbase.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/cryptbase/cryptbase.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "cryptbase.dll" :path "C:\\Windows\\System32\\cryptbase.dll")

;;; STUBS (tools/winspec): 11. A stub says its name at its first call and returns 0.
(defwin32-stdcall "SystemFunction001" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr)))
(defwin32-stdcall "SystemFunction002" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr)))
(defwin32-stdcall "SystemFunction003" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stdcall "SystemFunction004" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr)))
(defwin32-stdcall "SystemFunction005" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr)))
(defwin32-stub "SystemFunction028")
(defwin32-stub "SystemFunction029")
(defwin32-stub "SystemFunction034")
(defwin32-stdcall "SystemFunction036" :ret :u64 :args ((ptr1 :addr) (long2 :i64)))
(defwin32-stdcall "SystemFunction040" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (long3 :i64)))
(defwin32-stdcall "SystemFunction041" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (long3 :i64)))
