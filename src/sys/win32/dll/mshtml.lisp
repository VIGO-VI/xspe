;;;; mshtml.lisp - mshtml.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/mshtml/mshtml.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "mshtml.dll" :path "C:\\Windows\\System32\\mshtml.dll")

;;; STUBS (tools/winspec): 15. A stub says its name at its first call and returns 0.
(defwin32-stub "CreateHTMLPropertyPage")
(defwin32-stdcall "DllCanUnloadNow" :private t :ret :u64 :args ())
(defwin32-stub "DllEnumClassObjects")
(defwin32-stdcall "DllGetClassObject" :private t :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr)))
(defwin32-stdcall "DllInstall" :private t :ret :u64 :args ((long1 :i64) (wstr2 :addr)))
(defwin32-stdcall "DllRegisterServer" :private t :ret :u64 :args ())
(defwin32-stdcall "DllUnregisterServer" :private t :ret :u64 :args ())
(defwin32-stub "MatchExactGetIDsOfNames")
(defwin32-stdcall "PrintHTML" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (str3 :addr) (long4 :i64)))
(defwin32-stdcall "RNIGetCompatibleVersion" :ret :u64 :args ())
(defwin32-stdcall "RunHTMLApplication" :ret :u64 :args ((long1 :i64) (long2 :i64) (str3 :addr) (long4 :i64)))
(defwin32-stdcall "ShowHTMLDialog" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr) (wstr4 :addr) (ptr5 :addr)))
(defwin32-stub "ShowModalDialog")
(defwin32-stub "ShowModelessHTMLDialog")
(defwin32-stdcall "NP_GetEntryPoints" :ret :u64 :args ((ptr1 :addr)))
