;;;; comdlg32.lisp - comdlg32.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/comdlg32/comdlg32.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "comdlg32.dll" :path "C:\\Windows\\System32\\comdlg32.dll")

;;; STUBS (tools/winspec): 28. A stub says its name at its first call and returns 0.
(defwin32-stdcall "ChooseColorA" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "ChooseColorW" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "ChooseFontA" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "ChooseFontW" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "CommDlgExtendedError" :ret :u64 :args ())
(defwin32-stdcall "DllGetClassObject" :private t :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr)))
(defwin32-stdcall "DllRegisterServer" :private t :ret :u64 :args ())
(defwin32-stdcall "DllUnregisterServer" :private t :ret :u64 :args ())
(defwin32-stdcall "FindTextA" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "FindTextW" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "GetFileTitleA" :ret :u64 :args ((str1 :addr) (ptr2 :addr) (long3 :i64)))
(defwin32-stdcall "GetFileTitleW" :ret :u64 :args ((wstr1 :addr) (ptr2 :addr) (long3 :i64)))
(defwin32-stdcall "GetOpenFileNameA" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "GetOpenFileNameW" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "GetSaveFileNameA" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "GetSaveFileNameW" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stub "LoadAlterBitmap")
(defwin32-stdcall "PageSetupDlgA" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "PageSetupDlgW" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "PrintDlgA" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "PrintDlgExA" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "PrintDlgExW" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "PrintDlgW" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "ReplaceTextA" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "ReplaceTextW" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stub "WantArrows")
(defwin32-stub "dwLBSubclass")
(defwin32-stub "dwOKSubclass")
