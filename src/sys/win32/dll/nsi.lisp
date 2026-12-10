;;;; nsi.lisp - nsi.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/nsi/nsi.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "nsi.dll" :path "C:\\Windows\\System32\\nsi.dll")

;;; STUBS (tools/winspec): 26. A stub says its name at its first call and returns 0.
(defwin32-stub "NsiAllocateAndGetPersistentDataWithMaskTable")
(defwin32-stdcall "NsiAllocateAndGetTable" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (long3 :i64) (ptr4 :addr) (long5 :i64) (ptr6 :addr) (long7 :i64) (ptr8 :addr) (long9 :i64) (ptr10 :addr) (long11 :i64) (ptr12 :addr) (long13 :i64)))
(defwin32-stdcall "NsiCancelChangeNotification" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stub "NsiDeregisterChangeNotification")
(defwin32-stub "NsiDeregisterChangeNotificationEx")
(defwin32-stdcall "NsiEnumerateObjectsAllParameters" :ret :u64 :args ((long1 :i64) (long2 :i64) (ptr3 :addr) (long4 :i64) (ptr5 :addr) (long6 :i64) (ptr7 :addr) (long8 :i64) (ptr9 :addr) (long10 :i64) (ptr11 :addr) (long12 :i64) (ptr13 :addr)))
(defwin32-stdcall "NsiEnumerateObjectsAllParametersEx" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stub "NsiEnumerateObjectsAllPersistentParametersWithMask")
(defwin32-stub "NsiFreePersistentDataWithMaskTable")
(defwin32-stdcall "NsiFreeTable" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr) (ptr4 :addr)))
(defwin32-stdcall "NsiGetAllParameters" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (long3 :i64) (ptr4 :addr) (long5 :i64) (ptr6 :addr) (long7 :i64) (ptr8 :addr) (long9 :i64) (ptr10 :addr) (long11 :i64)))
(defwin32-stdcall "NsiGetAllParametersEx" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stub "NsiGetAllPersistentParametersWithMask")
(defwin32-stub "NsiObjectSecurity")
(defwin32-stdcall "NsiGetParameter" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (long3 :i64) (ptr4 :addr) (long5 :i64) (long6 :i64) (ptr7 :addr) (long8 :i64) (long9 :i64)))
(defwin32-stdcall "NsiGetParameterEx" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stub "NsiRegisterChangeNotification")
(defwin32-stub "NsiRegisterChangeNotificationEx")
(defwin32-stdcall "NsiRequestChangeNotification" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (long3 :i64) (ptr4 :addr) (ptr5 :addr)))
(defwin32-stdcall "NsiRequestChangeNotificationEx" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stub "NsiSetAllParameters")
(defwin32-stub "NsiSetAllParametersEx")
(defwin32-stub "NsiSetAllPersistentParametersWithMask")
(defwin32-stub "NsiSetObjectSecurity")
(defwin32-stub "NsiSetParameter")
(defwin32-stub "NsiSetParameterEx")
