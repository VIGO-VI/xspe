;;;; wlanapi.lisp - wlanapi.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/wlanapi/wlanapi.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "wlanapi.dll" :path "C:\\Windows\\System32\\wlanapi.dll")

;;; STUBS (tools/winspec): 39. A stub says its name at its first call and returns 0.
(defwin32-stdcall "WlanAllocateMemory" :ret :u64 :args ((long1 :i64)))
(defwin32-stdcall "WlanCloseHandle" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stub "WlanConnect")
(defwin32-stub "WlanDeleteProfile")
(defwin32-stub "WlanDisconnect")
(defwin32-stdcall "WlanEnumInterfaces" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (ptr3 :addr)))
(defwin32-stub "WlanExtractPsdIEDataList")
(defwin32-stdcall "WlanFreeMemory" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "WlanGetAvailableNetworkList" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (long3 :i64) (ptr4 :addr) (ptr5 :addr)))
(defwin32-stub "WlanGetFilterList")
(defwin32-stub "WlanGetInterfaceCapability")
(defwin32-stub "WlanGetNetworkBssList")
(defwin32-stub "WlanGetProfile")
(defwin32-stub "WlanGetProfileCustomUserData")
(defwin32-stub "WlanGetProfileList")
(defwin32-stub "WlanGetSecuritySettings")
(defwin32-stdcall "WlanHostedNetworkQueryProperty" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr) (ptr4 :addr) (ptr5 :addr) (ptr6 :addr)))
(defwin32-stdcall "WlanHostedNetworkQuerySecondaryKey" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr) (ptr4 :addr) (ptr5 :addr) (ptr6 :addr) (ptr7 :addr)))
(defwin32-stdcall "WlanHostedNetworkQueryStatus" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr)))
(defwin32-stub "WlanIhvControl")
(defwin32-stdcall "WlanOpenHandle" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (ptr3 :addr) (ptr4 :addr)))
(defwin32-stub "WlanQueryAutoConfigParameter")
(defwin32-stdcall "WlanQueryInterface" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (long3 :i64) (ptr4 :addr) (ptr5 :addr) (ptr6 :addr) (ptr7 :addr)))
(defwin32-stub "WlanReasonCodeToString")
(defwin32-stdcall "WlanRegisterNotification" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (long3 :i64) (ptr4 :addr) (ptr5 :addr) (ptr6 :addr) (ptr7 :addr)))
(defwin32-stub "WlanRenameProfile")
(defwin32-stub "WlanSaveTemporaryProfile")
(defwin32-stdcall "WlanScan" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr) (ptr4 :addr) (ptr5 :addr)))
(defwin32-stub "WlanSetAutoConfigParameter")
(defwin32-stub "WlanSetFilterList")
(defwin32-stub "WlanSetInterface")
(defwin32-stub "WlanSetProfile")
(defwin32-stub "WlanSetProfileCustomUserData")
(defwin32-stub "WlanSetProfileEapUserData")
(defwin32-stub "WlanSetProfileEapXmlUserData")
(defwin32-stub "WlanSetProfileList")
(defwin32-stub "WlanSetProfilePosition")
(defwin32-stub "WlanSetPsdIEDataList")
(defwin32-stub "WlanSetSecuritySettings")
