;;;; riched20.lisp - riched20.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/riched20/riched20.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "riched20.dll" :path "C:\\Windows\\System32\\riched20.dll")

;;; STUBS (tools/winspec): 9. A stub says its name at its first call and returns 0.
(defwin32-extern "IID_IRichEditOle" :ordinal 2)
(defwin32-extern "IID_IRichEditOleCallback" :ordinal 3)
(defwin32-stdcall "CreateTextServices" :ordinal 4 :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr)))
(defwin32-extern "IID_ITextServices" :ordinal 5)
(defwin32-extern "IID_ITextHost" :ordinal 6)
(defwin32-extern "IID_ITextHost2" :ordinal 7)
(defwin32-stdcall "REExtendedRegisterClass" :ordinal 8 :ret :u64 :args ())
(defwin32-stdcall "RichEdit10ANSIWndProc" :ordinal 9 :ret :u64 :args ((ptr1 :addr) (long2 :i64) (long3 :i64) (long4 :i64)))
(defwin32-stdcall "RichEditANSIWndProc" :ordinal 10 :ret :u64 :args ((ptr1 :addr) (long2 :i64) (long3 :i64) (long4 :i64)))
