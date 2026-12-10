;;;; nddeapi.lisp - nddeapi.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/nddeapi/nddeapi.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "nddeapi.dll" :path "C:\\Windows\\System32\\nddeapi.dll")

;;; STUBS (tools/winspec): 28. A stub says its name at its first call and returns 0.
(defwin32-stdcall "NDdeShareAddA" :ordinal 500 :ret :u64 :args ((str1 :addr) (long2 :i64) (ptr3 :addr) (ptr4 :addr) (long5 :i64)))
(defwin32-stdcall "NDdeShareDelA" :ordinal 501 :ret :u64 :args ((str1 :addr) (str2 :addr) (long3 :i64)))
(defwin32-stdcall "NDdeShareEnumA" :ordinal 502 :ret :u64 :args ((str1 :addr) (long2 :i64) (ptr3 :addr) (long4 :i64) (ptr5 :addr) (ptr6 :addr)))
(defwin32-stdcall "NDdeShareGetInfoA" :ordinal 503 :ret :u64 :args ((str1 :addr) (str2 :addr) (long3 :i64) (ptr4 :addr) (long5 :i64) (ptr6 :addr) (ptr7 :addr)))
(defwin32-stdcall "NDdeShareSetInfoA" :ordinal 504 :ret :u64 :args ((str1 :addr) (str2 :addr) (long3 :i64) (ptr4 :addr) (long5 :i64) (long6 :i64)))
(defwin32-stdcall "NDdeGetErrorStringA" :ordinal 505 :ret :u64 :args ((long1 :i64) (ptr2 :addr) (long3 :i64)))
(defwin32-stdcall "NDdeIsValidShareNameA" :ordinal 506 :ret :u64 :args ((str1 :addr)))
(defwin32-stdcall "NDdeIsValidAppTopicListA" :ordinal 507 :ret :u64 :args ((str1 :addr)))
(defwin32-stdcall "NDdeGetShareSecurityA" :ordinal 509 :ret :u64 :args ((str1 :addr) (str2 :addr) (long3 :i64) (ptr4 :addr) (long5 :i64) (ptr6 :addr)))
(defwin32-stdcall "NDdeSetShareSecurityA" :ordinal 510 :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (long3 :i64) (ptr4 :addr)))
(defwin32-stdcall "NDdeGetTrustedShareA" :ordinal 511 :ret :u64 :args ((str1 :addr) (str2 :addr) (ptr3 :addr) (ptr4 :addr) (ptr5 :addr)))
(defwin32-stdcall "NDdeSetTrustedShareA" :ordinal 512 :ret :u64 :args ((str1 :addr) (str2 :addr) (long3 :i64)))
(defwin32-stdcall "NDdeTrustedShareEnumA" :ordinal 513 :ret :u64 :args ((str1 :addr) (long2 :i64) (ptr3 :addr) (long4 :i64) (ptr5 :addr) (ptr6 :addr)))
(defwin32-stdcall "NDdeShareAddW" :ordinal 600 :ret :u64 :args ((wstr1 :addr) (long2 :i64) (ptr3 :addr) (ptr4 :addr) (long5 :i64)))
(defwin32-stdcall "NDdeShareDelW" :ordinal 601 :ret :u64 :args ((wstr1 :addr) (wstr2 :addr) (long3 :i64)))
(defwin32-stdcall "NDdeShareEnumW" :ordinal 602 :ret :u64 :args ((wstr1 :addr) (long2 :i64) (ptr3 :addr) (long4 :i64) (ptr5 :addr) (ptr6 :addr)))
(defwin32-stdcall "NDdeShareGetInfoW" :ordinal 603 :ret :u64 :args ((wstr1 :addr) (wstr2 :addr) (long3 :i64) (ptr4 :addr) (long5 :i64) (ptr6 :addr) (ptr7 :addr)))
(defwin32-stdcall "NDdeShareSetInfoW" :ordinal 604 :ret :u64 :args ((wstr1 :addr) (wstr2 :addr) (long3 :i64) (ptr4 :addr) (long5 :i64) (long6 :i64)))
(defwin32-stdcall "NDdeGetErrorStringW" :ordinal 605 :ret :u64 :args ((long1 :i64) (wstr2 :addr) (long3 :i64)))
(defwin32-stdcall "NDdeIsValidShareNameW" :ordinal 606 :ret :u64 :args ((wstr1 :addr)))
(defwin32-stdcall "NDdeIsValidAppTopicListW" :ordinal 607 :ret :u64 :args ((wstr1 :addr)))
(defwin32-stdcall "NDdeGetShareSecurityW" :ordinal 609 :ret :u64 :args ((wstr1 :addr) (wstr2 :addr) (long3 :i64) (ptr4 :addr) (long5 :i64) (ptr6 :addr)))
(defwin32-stdcall "NDdeSetShareSecurityW" :ordinal 610 :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (long3 :i64) (ptr4 :addr)))
(defwin32-stdcall "NDdeGetTrustedShareW" :ordinal 611 :ret :u64 :args ((wstr1 :addr) (wstr2 :addr) (ptr3 :addr) (ptr4 :addr) (ptr5 :addr)))
(defwin32-stdcall "NDdeSetTrustedShareW" :ordinal 612 :ret :u64 :args ((wstr1 :addr) (wstr2 :addr) (long3 :i64)))
(defwin32-stdcall "NDdeTrustedShareEnumW" :ordinal 613 :ret :u64 :args ((wstr1 :addr) (long2 :i64) (ptr3 :addr) (long4 :i64) (ptr5 :addr) (ptr6 :addr)))
(defwin32-stub "NDdeSpecialCommandA")
(defwin32-stub "NDdeSpecialCommandW")
