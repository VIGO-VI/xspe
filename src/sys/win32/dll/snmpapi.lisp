;;;; snmpapi.lisp - snmpapi.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/snmpapi/snmpapi.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "snmpapi.dll" :path "C:\\Windows\\System32\\snmpapi.dll")

;;; STUBS (tools/winspec): 45. A stub says its name at its first call and returns 0.
(defwin32-stub "SnmpSvcAddrIsIpx")
(defwin32-stub "SnmpSvcAddrToSocket")
(defwin32-stub "SnmpSvcBufRevAndCpy")
(defwin32-stub "SnmpSvcBufRevInPlace")
(defwin32-stub "SnmpSvcDecodeMessage")
(defwin32-stub "SnmpSvcEncodeMessage")
(defwin32-stub "SnmpSvcGenerateAuthFailTrap")
(defwin32-stub "SnmpSvcGenerateColdStartTrap")
(defwin32-stub "SnmpSvcGenerateLinkDownTrap")
(defwin32-stub "SnmpSvcGenerateLinkUpTrap")
(defwin32-stub "SnmpSvcGenerateTrap")
(defwin32-stub "SnmpSvcGenerateWarmStartTrap")
(defwin32-stub "SnmpSvcGetEnterpriseOID")
(defwin32-stdcall "SnmpSvcGetUptime" :ret :u64 :args ())
(defwin32-stub "SnmpSvcInitUptime")
(defwin32-stub "SnmpSvcReleaseMessage")
(defwin32-stub "SnmpSvcReportEvent")
(defwin32-stub "SnmpSvcSetLogLevel")
(defwin32-stub "SnmpSvcSetLogType")
(defwin32-stub "SnmpUtilAnsiToUnicode")
(defwin32-stdcall "SnmpUtilAsnAnyCpy" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stdcall "SnmpUtilAsnAnyFree" :ret :u64 :args ((ptr1 :addr)))
(defwin32-cdecl "SnmpUtilDbgPrint" :ret :u64 :args ((long1 :i64) (str2 :addr)) :variadic 1)
(defwin32-stdcall "SnmpUtilIdsToA" :ret :u64 :args ((ptr1 :addr) (long2 :i64)))
(defwin32-stdcall "SnmpUtilMemAlloc" :ret :u64 :args ((long1 :i64)))
(defwin32-stdcall "SnmpUtilMemFree" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "SnmpUtilMemReAlloc" :ret :u64 :args ((ptr1 :addr) (long2 :i64)))
(defwin32-stdcall "SnmpUtilOctetsCmp" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stdcall "SnmpUtilOctetsCpy" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stdcall "SnmpUtilOctetsFree" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "SnmpUtilOctetsNCmp" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (long3 :i64)))
(defwin32-stdcall "SnmpUtilOidAppend" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stdcall "SnmpUtilOidCmp" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stdcall "SnmpUtilOidCpy" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stdcall "SnmpUtilOidFree" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "SnmpUtilOidNCmp" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (long3 :i64)))
(defwin32-stdcall "SnmpUtilOidToA" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "SnmpUtilPrintAsnAny" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "SnmpUtilPrintOid" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stub "SnmpUtilStrlenW")
(defwin32-stub "SnmpUtilUnicodeToAnsi")
(defwin32-stdcall "SnmpUtilVarBindCpy" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stdcall "SnmpUtilVarBindFree" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "SnmpUtilVarBindListCpy" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stdcall "SnmpUtilVarBindListFree" :ret :u64 :args ((ptr1 :addr)))
