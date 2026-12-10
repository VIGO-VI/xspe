;;;; msimg32.lisp - msimg32.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/msimg32/msimg32.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "msimg32.dll" :path "C:\\Windows\\System32\\msimg32.dll")

;;; STUBS (tools/winspec): 5. A stub says its name at its first call and returns 0.
(defwin32-stdcall "vSetDdrawflag" :ordinal 1 :ret :u64 :args ())
(defwin32-stdcall "AlphaBlend" :ret :u64 :args ((long1 :i64) (long2 :i64) (long3 :i64) (long4 :i64) (long5 :i64) (long6 :i64) (long7 :i64) (long8 :i64) (long9 :i64) (long10 :i64) (long11 :i64)) :forward "gdi32.GdiAlphaBlend")
(defwin32-stdcall "DllInitialize" :private t :ret :u64 :args ((long1 :i64) (long2 :i64) (ptr3 :addr)))
(defwin32-stdcall "GradientFill" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (long3 :i64) (ptr4 :addr) (long5 :i64) (long6 :i64)) :forward "gdi32.GdiGradientFill")
(defwin32-stdcall "TransparentBlt" :ret :u64 :args ((long1 :i64) (long2 :i64) (long3 :i64) (long4 :i64) (long5 :i64) (long6 :i64) (long7 :i64) (long8 :i64) (long9 :i64) (long10 :i64) (long11 :i64)) :forward "gdi32.GdiTransparentBlt")
