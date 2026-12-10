;;;; ctapi32.lisp - ctapi32.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/ctapi32/ctapi32.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "ctapi32.dll" :path "C:\\Windows\\System32\\ctapi32.dll")

;;; STUBS (tools/winspec): 3. A stub says its name at its first call and returns 0.
(defwin32-stdcall "CT_close" :ret :u64 :args ((long1 :i64)))
(defwin32-stdcall "CT_data" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (ptr3 :addr) (long4 :i64) (ptr5 :addr) (ptr6 :addr) (ptr7 :addr)))
(defwin32-stdcall "CT_init" :ret :u64 :args ((long1 :i64) (long2 :i64)))
