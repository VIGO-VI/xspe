;;;; credui.lisp - credui.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/credui/credui.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "credui.dll" :path "C:\\Windows\\System32\\credui.dll")

;;; STUBS (tools/winspec): 21. A stub says its name at its first call and returns 0.
(defwin32-stdcall "CredPackAuthenticationBufferW" :ret :u64 :args ((long1 :i64) (wstr2 :addr) (ptr3 :addr) (ptr4 :addr) (ptr5 :addr)))
(defwin32-stub "CredUICmdLinePromptForCredentialsA")
(defwin32-stub "CredUICmdLinePromptForCredentialsW")
(defwin32-stub "CredUIConfirmCredentialsA")
(defwin32-stdcall "CredUIConfirmCredentialsW" :ret :u64 :args ((wstr1 :addr) (long2 :i64)))
(defwin32-stdcall "CredUIInitControls" :ret :u64 :args ())
(defwin32-stub "CredUIParseUserNameA")
(defwin32-stdcall "CredUIParseUserNameW" :ret :u64 :args ((wstr1 :addr) (ptr2 :addr) (long3 :i64) (ptr4 :addr) (long5 :i64)))
(defwin32-stub "CredUIPromptForCredentialsA")
(defwin32-stdcall "CredUIPromptForCredentialsW" :ret :u64 :args ((ptr1 :addr) (wstr2 :addr) (ptr3 :addr) (long4 :i64) (ptr5 :addr) (long6 :i64) (ptr7 :addr) (long8 :i64) (ptr9 :addr) (long10 :i64)))
(defwin32-stdcall "CredUIPromptForWindowsCredentialsW" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr) (ptr4 :addr) (long5 :i64) (ptr6 :addr) (ptr7 :addr) (ptr8 :addr) (long9 :i64)))
(defwin32-stdcall "CredUIReadSSOCredA" :ret :u64 :args ((str1 :addr) (ptr2 :addr)))
(defwin32-stdcall "CredUIReadSSOCredW" :ret :u64 :args ((wstr1 :addr) (ptr2 :addr)))
(defwin32-stdcall "CredUIStoreSSOCredA" :ret :u64 :args ((str1 :addr) (str2 :addr) (str3 :addr) (long4 :i64)))
(defwin32-stdcall "CredUIStoreSSOCredW" :ret :u64 :args ((wstr1 :addr) (wstr2 :addr) (wstr3 :addr) (long4 :i64)))
(defwin32-stdcall "CredUnPackAuthenticationBufferW" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (long3 :i64) (ptr4 :addr) (ptr5 :addr) (ptr6 :addr) (ptr7 :addr) (ptr8 :addr) (ptr9 :addr)))
(defwin32-stdcall "DllCanUnloadNow" :private t :ret :u64 :args ())
(defwin32-stub "DllGetClassObject")
(defwin32-stdcall "DllRegisterServer" :private t :ret :u64 :args ())
(defwin32-stdcall "DllUnregisterServer" :private t :ret :u64 :args ())
(defwin32-stdcall "SspiPromptForCredentialsW" :ret :u64 :args ((wstr1 :addr) (ptr2 :addr) (long3 :i64) (wstr4 :addr) (ptr5 :addr) (ptr6 :addr) (ptr7 :addr) (long8 :i64)))
