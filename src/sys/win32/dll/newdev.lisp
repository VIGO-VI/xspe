;;;; newdev.lisp - newdev.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/newdev/newdev.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "newdev.dll" :path "C:\\Windows\\System32\\newdev.dll")

;;; STUBS (tools/winspec): 18. A stub says its name at its first call and returns 0.
(defwin32-stub "DeviceInternetSettingUiW")
(defwin32-stub "DiInstallDevice")
(defwin32-stdcall "DiInstallDriverA" :ret :u64 :args ((ptr1 :addr) (str2 :addr) (long3 :i64) (ptr4 :addr)))
(defwin32-stdcall "DiInstallDriverW" :ret :u64 :args ((ptr1 :addr) (wstr2 :addr) (long3 :i64) (ptr4 :addr)))
(defwin32-stub "DiRollbackDriver")
(defwin32-stub "DiShowUpdateDevice")
(defwin32-stub "DiUninstallDevice")
(defwin32-stdcall "InstallNewDevice" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (ptr3 :addr)))
(defwin32-stdcall "InstallSelectedDriver" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (wstr3 :addr) (long4 :i64) (ptr5 :addr)))
(defwin32-stub "InstallWindowsUpdateDriver")
(defwin32-stub "SetInternetPolicies")
(defwin32-stdcall "UpdateDriverForPlugAndPlayDevicesA" :ret :u64 :args ((long1 :i64) (str2 :addr) (str3 :addr) (long4 :i64) (ptr5 :addr)))
(defwin32-stdcall "UpdateDriverForPlugAndPlayDevicesW" :ret :u64 :args ((long1 :i64) (wstr2 :addr) (wstr3 :addr) (long4 :i64) (ptr5 :addr)))
(defwin32-stub "pDiDeviceInstallActionW")
(defwin32-stub "pDiDeviceInstallNotificationW")
(defwin32-stub "pDiDoDeviceInstallAsAdmin")
(defwin32-stub "pDiDoFinishInstallAsAdmin")
(defwin32-stub "pDiDoNullDriverInstall")
