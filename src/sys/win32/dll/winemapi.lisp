;;;; winemapi.lisp - winemapi.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/winemapi/winemapi.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "winemapi.dll" :path "C:\\Windows\\System32\\winemapi.dll")

;;; STUBS (tools/winspec): 11. A stub says its name at its first call and returns 0.
(defwin32-stdcall "MAPIAddress" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (str3 :addr) (long4 :i64) (str5 :addr) (long6 :i64) (ptr7 :addr) (long8 :i64) (long9 :i64) (ptr10 :addr) (ptr11 :addr)))
(defwin32-stdcall "MAPIDeleteMail" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (str3 :addr) (long4 :i64) (long5 :i64)))
(defwin32-stdcall "MAPIDetails" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr) (long4 :i64) (long5 :i64)))
(defwin32-stdcall "MAPIFindNext" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (str3 :addr) (str4 :addr) (long5 :i64) (long6 :i64) (ptr7 :addr)))
(defwin32-stdcall "MAPILogon" :ret :u64 :args ((long1 :i64) (str2 :addr) (str3 :addr) (long4 :i64) (long5 :i64) (ptr6 :addr)))
(defwin32-stdcall "MAPILogoff" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (long3 :i64) (long4 :i64)))
(defwin32-stdcall "MAPIReadMail" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (str3 :addr) (long4 :i64) (long5 :i64) (ptr6 :addr)))
(defwin32-stdcall "MAPIResolveName" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (str3 :addr) (long4 :i64) (long5 :i64) (ptr6 :addr)))
(defwin32-stdcall "MAPISaveMail" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr) (long4 :i64) (long5 :i64) (str6 :addr)))
(defwin32-stdcall "MAPISendDocuments" :ret :u64 :args ((long1 :i64) (str2 :addr) (str3 :addr) (str4 :addr) (long5 :i64)))
(defwin32-stdcall "MAPISendMail" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr) (long4 :i64) (long5 :i64)))
