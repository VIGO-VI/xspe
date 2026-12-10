;;;; powrprof.lisp - powrprof.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/powrprof/powrprof.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "powrprof.dll" :path "C:\\Windows\\System32\\powrprof.dll")

;;; STUBS (tools/winspec): 33. A stub says its name at its first call and returns 0.
(defwin32-stdcall "CallNtPowerInformation" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (long3 :i64) (ptr4 :addr) (long5 :i64)))
(defwin32-stdcall "CanUserWritePwrScheme" :ret :u64 :args ())
(defwin32-stdcall "DeletePwrScheme" :ret :u64 :args ((long1 :i64)))
(defwin32-stdcall "EnumPwrSchemes" :ret :u64 :args ((ptr1 :addr) (long2 :i64)))
(defwin32-stdcall "GetActivePwrScheme" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "GetCurrentPowerPolicies" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stdcall "GetPwrCapabilities" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "GetPwrDiskSpindownRange" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stdcall "IsAdminOverrideActive" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "IsPwrHibernateAllowed" :ret :u64 :args ())
(defwin32-stdcall "IsPwrShutdownAllowed" :ret :u64 :args ())
(defwin32-stdcall "IsPwrSuspendAllowed" :ret :u64 :args ())
(defwin32-stdcall "PowerDeterminePlatformRole" :ret :u64 :args ())
(defwin32-stdcall "PowerDeterminePlatformRoleEx" :ret :u64 :args ((long1 :i64)))
(defwin32-stdcall "PowerEnumerate" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (ptr3 :addr) (long4 :i64) (long5 :i64) (ptr6 :addr) (ptr7 :addr)))
(defwin32-stdcall "PowerGetActiveScheme" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stdcall "PowerSetActiveScheme" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stdcall "PowerReadDCValue" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr) (ptr4 :addr) (ptr5 :addr) (ptr6 :addr) (ptr7 :addr)))
(defwin32-stdcall "PowerReadFriendlyName" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr) (ptr4 :addr) (ptr5 :addr) (ptr6 :addr)))
(defwin32-stdcall "PowerRegisterForEffectivePowerModeNotifications" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (ptr3 :addr) (ptr4 :addr)))
(defwin32-stdcall "PowerRegisterSuspendResumeNotification" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (ptr3 :addr)))
(defwin32-stdcall "PowerUnregisterSuspendResumeNotification" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "PowerSettingRegisterNotification" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr) (ptr4 :addr)))
(defwin32-stdcall "PowerSettingUnregisterNotification" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "PowerWriteACValueIndex" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr) (ptr4 :addr) (long5 :i64)))
(defwin32-stdcall "ReadGlobalPwrPolicy" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "ReadProcessorPwrScheme" :ret :u64 :args ((long1 :i64) (ptr2 :addr)))
(defwin32-stdcall "ReadPwrScheme" :ret :u64 :args ((long1 :i64) (ptr2 :addr)))
(defwin32-stdcall "SetActivePwrScheme" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (ptr3 :addr)))
(defwin32-stdcall "SetSuspendState" :ret :u64 :args ((long1 :i64) (long2 :i64) (long3 :i64)))
(defwin32-stdcall "WriteGlobalPwrPolicy" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "WriteProcessorPwrScheme" :ret :u64 :args ((long1 :i64) (ptr2 :addr)))
(defwin32-stdcall "WritePwrScheme" :ret :u64 :args ((ptr1 :addr) (str2 :addr) (str3 :addr) (ptr4 :addr)))
