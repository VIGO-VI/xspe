;;;; oledlg.lisp - oledlg.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/oledlg/oledlg.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "oledlg.dll" :path "C:\\Windows\\System32\\oledlg.dll")

;;; STUBS (tools/winspec): 23. A stub says its name at its first call and returns 0.
(defwin32-stdcall "OleUIAddVerbMenuA" :ordinal 1 :ret :u64 :args ((ptr1 :addr) (str2 :addr) (long3 :i64) (long4 :i64) (long5 :i64) (long6 :i64) (long7 :i64) (long8 :i64) (ptr9 :addr)))
(defwin32-stdcall "OleUICanConvertOrActivateAs" :ordinal 2 :ret :u64 :args ((ptr1 :addr) (long2 :i64) (long3 :i64)))
(defwin32-stdcall "OleUIInsertObjectA" :ordinal 3 :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "OleUIPasteSpecialA" :ordinal 4 :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "OleUIEditLinksA" :ordinal 5 :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "OleUIChangeIconA" :ordinal 6 :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "OleUIConvertA" :ordinal 7 :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "OleUIBusyA" :ordinal 8 :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "OleUIUpdateLinksA" :ordinal 9 :ret :u64 :args ((ptr1 :addr) (long2 :i64) (str3 :addr) (long4 :i64)))
(defwin32-cdecl "OleUIPromptUserA" :ordinal 10 :ret :u64 :args ((long1 :i64) (long2 :i64)) :variadic 1)
(defwin32-stdcall "OleUIObjectPropertiesA" :ordinal 11 :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "OleUIChangeSourceA" :ordinal 12 :ret :u64 :args ((ptr1 :addr)))
(defwin32-cdecl "OleUIPromptUserW" :ordinal 13 :ret :u64 :args ((long1 :i64) (long2 :i64)) :variadic 1)
(defwin32-stdcall "OleUIAddVerbMenuW" :ordinal 14 :ret :u64 :args ((ptr1 :addr) (wstr2 :addr) (long3 :i64) (long4 :i64) (long5 :i64) (long6 :i64) (long7 :i64) (long8 :i64) (ptr9 :addr)))
(defwin32-stdcall "OleUIBusyW" :ordinal 15 :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "OleUIChangeIconW" :ordinal 16 :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "OleUIChangeSourceW" :ordinal 17 :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "OleUIConvertW" :ordinal 18 :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "OleUIEditLinksW" :ordinal 19 :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "OleUIInsertObjectW" :ordinal 20 :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "OleUIObjectPropertiesW" :ordinal 21 :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "OleUIPasteSpecialW" :ordinal 22 :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "OleUIUpdateLinksW" :ordinal 23 :ret :u64 :args ((ptr1 :addr) (long2 :i64) (wstr3 :addr) (long4 :i64)))
