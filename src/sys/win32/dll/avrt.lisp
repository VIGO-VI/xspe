;;;; avrt.lisp - avrt.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/avrt/avrt.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "avrt.dll" :path "C:\\Windows\\System32\\avrt.dll")

;;; STUBS (tools/winspec): 14. A stub says its name at its first call and returns 0.
(defwin32-stdcall "AvQuerySystemResponsiveness" :ret :u64 :args ((long1 :i64) (ptr2 :addr)))
(defwin32-stdcall "AvRevertMmThreadCharacteristics" :ret :u64 :args ((long1 :i64)))
(defwin32-stub "AvRtCreateThreadOrderingGroup")
(defwin32-stub "AvRtCreateThreadOrderingGroupExA")
(defwin32-stub "AvRtCreateThreadOrderingGroupExW")
(defwin32-stub "AvRtDeleteThreadOrderingGroup")
(defwin32-stub "AvRtJoinThreadOrderingGroup")
(defwin32-stub "AvRtLeaveThreadOrderingGroup")
(defwin32-stub "AvRtWaitOnThreadOrderingGroup")
(defwin32-stdcall "AvSetMmMaxThreadCharacteristicsA" :ret :u64 :args ((str1 :addr) (str2 :addr) (ptr3 :addr)))
(defwin32-stdcall "AvSetMmMaxThreadCharacteristicsW" :ret :u64 :args ((wstr1 :addr) (wstr2 :addr) (ptr3 :addr)))
(defwin32-stdcall "AvSetMmThreadCharacteristicsA" :ret :u64 :args ((str1 :addr) (ptr2 :addr)))
(defwin32-stdcall "AvSetMmThreadCharacteristicsW" :ret :u64 :args ((wstr1 :addr) (ptr2 :addr)))
(defwin32-stdcall "AvSetMmThreadPriority" :ret :u64 :args ((ptr1 :addr) (long2 :i64)))
