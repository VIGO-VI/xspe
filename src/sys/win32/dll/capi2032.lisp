;;;; capi2032.lisp - capi2032.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/capi2032/capi2032.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "capi2032.dll" :path "C:\\Windows\\System32\\capi2032.dll")

;;; STUBS (tools/winspec): 11. A stub says its name at its first call and returns 0.
(defwin32-stdcall "CAPI_REGISTER" :ordinal 1 :ret :u64 :args ((long1 :i64) (long2 :i64) (long3 :i64) (long4 :i64) (ptr5 :addr)))
(defwin32-stdcall "CAPI_RELEASE" :ordinal 2 :ret :u64 :args ((long1 :i64)))
(defwin32-stdcall "CAPI_PUT_MESSAGE" :ordinal 3 :ret :u64 :args ((long1 :i64) (ptr2 :addr)))
(defwin32-stdcall "CAPI_GET_MESSAGE" :ordinal 4 :ret :u64 :args ((long1 :i64) (ptr2 :addr)))
(defwin32-stdcall "CAPI_WAIT_FOR_SIGNAL" :ordinal 5 :ret :u64 :args ((long1 :i64)))
(defwin32-stdcall "CAPI_GET_MANUFACTURER" :ordinal 6 :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "CAPI_GET_VERSION" :ordinal 7 :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr) (ptr4 :addr)))
(defwin32-stdcall "CAPI_GET_SERIAL_NUMBER" :ordinal 8 :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "CAPI_GET_PROFILE" :ordinal 9 :ret :u64 :args ((ptr1 :addr) (long2 :i64)))
(defwin32-stdcall "CAPI_INSTALLED" :ordinal 10 :ret :u64 :args ())
(defwin32-stdcall "CAPI_MANUFACTURER" :ordinal 99 :ret :u64 :args ((long1 :i64) (long2 :i64) (long3 :i64) (ptr4 :addr) (long5 :i64)))
