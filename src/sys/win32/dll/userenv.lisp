;;;; userenv.lisp - userenv.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/userenv/userenv.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "userenv.dll" :path "C:\\Windows\\System32\\userenv.dll")

;;; STUBS (tools/winspec): 23. A stub says its name at its first call and returns 0.
(defwin32-stdcall "#138" :ordinal 138 :ret :u64 :args ((long1 :i64) (str2 :addr) (str3 :addr) (str4 :addr) (str5 :addr) (long6 :i64) (str7 :addr) (long8 :i64) (long9 :i64) (str10 :addr) (str11 :addr) (long12 :i64)) :noname t)
(defwin32-stdcall "CreateAppContainerProfile" :ret :u64 :args ((wstr1 :addr) (wstr2 :addr) (wstr3 :addr) (ptr4 :addr) (long5 :i64) (ptr6 :addr)))
(defwin32-stdcall "CreateEnvironmentBlock" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (long3 :i64)))
(defwin32-stdcall "DestroyEnvironmentBlock" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "EnterCriticalPolicySection" :ret :u64 :args ((long1 :i64)))
(defwin32-stdcall "ExpandEnvironmentStringsForUserA" :ret :u64 :args ((ptr1 :addr) (str2 :addr) (ptr3 :addr) (long4 :i64)))
(defwin32-stdcall "ExpandEnvironmentStringsForUserW" :ret :u64 :args ((ptr1 :addr) (wstr2 :addr) (ptr3 :addr) (long4 :i64)))
(defwin32-stdcall "GetAllUsersProfileDirectoryA" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stdcall "GetAllUsersProfileDirectoryW" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stdcall "GetAppliedGPOListW" :ret :u64 :args ((long1 :i64) (wstr2 :addr) (ptr3 :addr) (ptr4 :addr) (ptr5 :addr)))
(defwin32-stdcall "GetDefaultUserProfileDirectoryA" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stdcall "GetDefaultUserProfileDirectoryW" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stdcall "GetProfilesDirectoryA" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stdcall "GetProfilesDirectoryW" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stdcall "GetProfileType" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "GetUserProfileDirectoryA" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr)))
(defwin32-stdcall "GetUserProfileDirectoryW" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr)))
(defwin32-stdcall "LeaveCriticalPolicySection" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "LoadUserProfileA" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stdcall "LoadUserProfileW" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stdcall "RegisterGPNotification" :ret :u64 :args ((long1 :i64) (long2 :i64)))
(defwin32-stdcall "UnloadUserProfile" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stdcall "UnregisterGPNotification" :ret :u64 :args ((long1 :i64)))
