;;;; url.lisp - url.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/url/url.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "url.dll" :path "C:\\Windows\\System32\\url.dll")

;;; STUBS (tools/winspec): 21. A stub says its name at its first call and returns 0.
(defwin32-stdcall "AddMIMEFileTypesPS" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stub "AutodialHookCallback")
(defwin32-stub "DummyEntryPoint")
(defwin32-stub "DummyEntryPointA")
(defwin32-stdcall "FileProtocolHandler" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (str3 :addr) (long4 :i64)))
(defwin32-stdcall "FileProtocolHandlerA" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (str3 :addr) (long4 :i64)))
(defwin32-stdcall "InetIsOffline" :ret :u64 :args ((long1 :i64)))
(defwin32-stub "MIMEAssociationDialogA")
(defwin32-stub "MIMEAssociationDialogW")
(defwin32-stub "MailToProtocolHandler")
(defwin32-stub "MailToProtocolHandlerA")
(defwin32-stub "NewsProtocolHandler")
(defwin32-stub "NewsProtocolHandlerA")
(defwin32-stdcall "OpenURL" :ret :u64 :args ((long1 :i64) (long2 :i64) (str3 :addr) (long4 :i64)))
(defwin32-stdcall "OpenURLA" :ret :u64 :args ((long1 :i64) (long2 :i64) (str3 :addr) (long4 :i64)))
(defwin32-stdcall "TelnetProtocolHandler" :ret :u64 :args ((long1 :i64) (str2 :addr)))
(defwin32-stdcall "TelnetProtocolHandlerA" :ret :u64 :args ((long1 :i64) (str2 :addr)))
(defwin32-stub "TranslateURLA")
(defwin32-stub "TranslateURLW")
(defwin32-stub "URLAssociationDialogA")
(defwin32-stub "URLAssociationDialogW")
