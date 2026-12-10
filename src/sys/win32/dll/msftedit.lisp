;;;; msftedit.lisp - msftedit.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/msftedit/msftedit.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "msftedit.dll" :path "C:\\Windows\\System32\\msftedit.dll")

;;; STUBS (tools/winspec): 14. A stub says its name at its first call and returns 0.
(defwin32-extern "IID_IRichEditOle" :ordinal 2)
(defwin32-extern "IID_IRichEditOleCallback" :ordinal 3)
(defwin32-stdcall "CreateTextServices" :ordinal 4 :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr)) :forward "riched20.CreateTextServices")
(defwin32-extern "IID_ITextServices" :ordinal 5 :forward "riched20.IID_ITextServices")
(defwin32-extern "IID_ITextHost" :ordinal 6 :forward "riched20.IID_ITextHost")
(defwin32-extern "IID_ITextHost2" :ordinal 7 :forward "riched20.IID_ITextHost2")
(defwin32-stdcall "REExtendedRegisterClass" :ordinal 8 :ret :u64 :args () :forward "riched20.REExtendedRegisterClass")
(defwin32-stdcall "RichEdit10ANSIWndProc" :ordinal 9 :ret :u64 :args ((ptr1 :addr) (long2 :i64) (long3 :i64) (long4 :i64)) :forward "riched20.RichEdit10ANSIWndProc")
(defwin32-stdcall "RichEditANSIWndProc" :ordinal 10 :ret :u64 :args ((ptr1 :addr) (long2 :i64) (long3 :i64) (long4 :i64)) :forward "riched20.RichEditANSIWndProc")
(defwin32-stub "SetCustomTextOutHandlerEx" :ordinal 11)
(defwin32-stdcall "DllGetVersion" :ordinal 12 :private t :ret :u64 :args ((ptr1 :addr)))
(defwin32-stub "RichEditWndProc" :ordinal 13)
(defwin32-stub "RichListBoxWndProc" :ordinal 14)
(defwin32-stub "RichComboBoxWndProc" :ordinal 15)
