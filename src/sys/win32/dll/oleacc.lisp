;;;; oleacc.lisp - oleacc.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/oleacc/oleacc.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "oleacc.dll" :path "C:\\Windows\\System32\\oleacc.dll")

;;; STUBS (tools/winspec): 22. A stub says its name at its first call and returns 0.
(defwin32-stdcall "AccessibleChildren" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (long3 :i64) (ptr4 :addr) (ptr5 :addr)))
(defwin32-stdcall "AccessibleObjectFromEvent" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (long3 :i64) (ptr4 :addr) (ptr5 :addr)))
(defwin32-stdcall "AccessibleObjectFromPoint" :ret :u64 :args ((int64-1 :i64) (ptr2 :addr) (ptr3 :addr)))
(defwin32-stdcall "AccessibleObjectFromWindow" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr) (ptr4 :addr)))
(defwin32-stdcall "CreateStdAccessibleObject" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr) (ptr4 :addr)))
(defwin32-stub "CreateStdAccessibleProxyA")
(defwin32-stub "CreateStdAccessibleProxyW")
(defwin32-stdcall "DllGetClassObject" :private t :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr)))
(defwin32-stdcall "DllRegisterServer" :private t :ret :u64 :args ())
(defwin32-stdcall "DllUnregisterServer" :private t :ret :u64 :args ())
(defwin32-stdcall "GetOleaccVersionInfo" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stdcall "GetProcessHandleFromHwnd" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "GetRoleTextA" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (long3 :i64)))
(defwin32-stdcall "GetRoleTextW" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (long3 :i64)))
(defwin32-stdcall "GetStateTextA" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (long3 :i64)))
(defwin32-stdcall "GetStateTextW" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (long3 :i64)))
(defwin32-extern "IID_IAccessible")
(defwin32-extern "IID_IAccessibleHandler")
(defwin32-extern "LIBID_Accessibility")
(defwin32-stdcall "LresultFromObject" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr)))
(defwin32-stdcall "ObjectFromLresult" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (long3 :i64) (ptr4 :addr)))
(defwin32-stdcall "WindowFromAccessibleObject" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
