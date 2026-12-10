;;;; wing32.lisp - wing32.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/wing32/wing32.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "wing32.dll" :path "C:\\Windows\\System32\\wing32.dll")

;;; STUBS (tools/winspec): 10. A stub says its name at its first call and returns 0.
(defwin32-stdcall "WinGBitBlt" :ret :u64 :args ((long1 :i64) (long2 :i64) (long3 :i64) (long4 :i64) (long5 :i64) (long6 :i64) (long7 :i64) (long8 :i64)))
(defwin32-stdcall "WinGCreateBitmap" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (ptr3 :addr)))
(defwin32-stdcall "WinGCreateDC" :ret :u64 :args ())
(defwin32-stdcall "WinGCreateHalftoneBrush" :ret :u64 :args ((long1 :i64) (long2 :i64) (long3 :i64)))
(defwin32-stdcall "WinGCreateHalftonePalette" :ret :u64 :args ())
(defwin32-stdcall "WinGGetDIBColorTable" :ret :u64 :args ((long1 :i64) (long2 :i64) (long3 :i64) (ptr4 :addr)))
(defwin32-stdcall "WinGGetDIBPointer" :ret :u64 :args ((long1 :i64) (ptr2 :addr)))
(defwin32-stdcall "WinGRecommendDIBFormat" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "WinGSetDIBColorTable" :ret :u64 :args ((long1 :i64) (long2 :i64) (long3 :i64) (ptr4 :addr)))
(defwin32-stdcall "WinGStretchBlt" :ret :u64 :args ((long1 :i64) (long2 :i64) (long3 :i64) (long4 :i64) (long5 :i64) (long6 :i64) (long7 :i64) (long8 :i64) (long9 :i64) (long10 :i64)))
