;;;; kerberos.lisp - kerberos.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/kerberos/kerberos.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "kerberos.dll" :path "C:\\Windows\\System32\\kerberos.dll")

;;; STUBS (tools/winspec): 11. A stub says its name at its first call and returns 0.
(defwin32-stub "SpInitialize" :ordinal 1)
(defwin32-stub "KerbDomainChangeCallback" :ordinal 2)
(defwin32-stdcall "SpLsaModeInitialize" :ordinal 3 :ret :u64 :args ((long1 :i64) (ptr2 :addr) (ptr3 :addr) (ptr4 :addr)))
(defwin32-stdcall "SpUserModeInitialize" :ordinal 4 :ret :u64 :args ((long1 :i64) (ptr2 :addr) (ptr3 :addr) (ptr4 :addr)))
(defwin32-stub "SpInstanceInit" :ordinal 32)
(defwin32-stdcall "DllMain" :private t :ret :u64 :args ((long1 :i64) (long2 :i64) (ptr3 :addr)))
(defwin32-stub "KerbCreateTokenFromTicket")
(defwin32-stub "KerbIsInitialized")
(defwin32-stub "KerbKdcCallBack")
(defwin32-stub "KerbMakeKdcCall")
(defwin32-stub "Kerberos")
