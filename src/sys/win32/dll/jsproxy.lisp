;;;; jsproxy.lisp - jsproxy.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/jsproxy/jsproxy.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "jsproxy.dll" :path "C:\\Windows\\System32\\jsproxy.dll")

;;; STUBS (tools/winspec): 6. A stub says its name at its first call and returns 0.
(defwin32-stdcall "InternetInitializeAutoProxyDll" :ordinal 101 :ret :u64 :args ((long1 :i64) (str2 :addr) (str3 :addr) (ptr4 :addr) (ptr5 :addr)))
(defwin32-stdcall "InternetDeInitializeAutoProxyDll" :ordinal 102 :ret :u64 :args ((str1 :addr) (long2 :i64)))
(defwin32-stdcall "InternetGetProxyInfo" :ordinal 103 :ret :u64 :args ((str1 :addr) (long2 :i64) (str3 :addr) (long4 :i64) (ptr5 :addr) (ptr6 :addr)))
(defwin32-stub "InternetInitializeAutoProxyDllEx" :ordinal 104)
(defwin32-stub "InternetDeInitializeAutoProxyDllEx" :ordinal 105)
(defwin32-stub "InternetGetProxyInfoEx" :ordinal 106)
