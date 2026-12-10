;;;; compstui.lisp - compstui.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/compstui/compstui.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "compstui.dll" :path "C:\\Windows\\System32\\compstui.dll")

;;; STUBS (tools/winspec): 4. A stub says its name at its first call and returns 0.
(defwin32-stdcall "CommonPropertySheetUIA" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (long3 :i64) (ptr4 :addr)))
(defwin32-stdcall "CommonPropertySheetUIW" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (long3 :i64) (ptr4 :addr)))
(defwin32-stdcall "GetCPSUIUserData" :ret :u64 :args ((long1 :i64)))
(defwin32-stdcall "SetCPSUIUserData" :ret :u64 :args ((long1 :i64) (long2 :i64)))
