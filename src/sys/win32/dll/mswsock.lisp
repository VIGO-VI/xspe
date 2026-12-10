;;;; mswsock.lisp - mswsock.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/mswsock/mswsock.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "mswsock.dll" :path "C:\\Windows\\System32\\mswsock.dll")

;;; STUBS (tools/winspec): 32. A stub says its name at its first call and returns 0.
(defwin32-stdcall "AcceptEx" :ret :u64 :args ((long1 :i64) (long2 :i64) (ptr3 :addr) (long4 :i64) (long5 :i64) (long6 :i64) (ptr7 :addr) (ptr8 :addr)))
(defwin32-stdcall "EnumProtocolsA" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr)) :forward "ws2_32.WSAEnumProtocolsA")
(defwin32-stdcall "EnumProtocolsW" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr)) :forward "ws2_32.WSAEnumProtocolsW")
(defwin32-stdcall "GetAcceptExSockaddrs" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (long3 :i64) (long4 :i64) (ptr5 :addr) (ptr6 :addr) (ptr7 :addr) (ptr8 :addr)))
(defwin32-stub "GetAddressByNameA")
(defwin32-stub "GetAddressByNameW")
(defwin32-stub "GetNameByTypeA")
(defwin32-stub "GetNameByTypeW")
(defwin32-stub "GetServiceA")
(defwin32-stub "GetServiceW")
(defwin32-stub "GetTypeByNameA")
(defwin32-stub "GetTypeByNameW")
(defwin32-stub "MigrateWinsockConfiguration")
(defwin32-stub "NPLoadNameSpaces")
(defwin32-stub "NSPStartup")
(defwin32-stub "ServiceMain")
(defwin32-stub "SetServiceA")
(defwin32-stub "SetServiceW")
(defwin32-stub "StartWsdpService")
(defwin32-stub "StopWsdpService")
(defwin32-stub "SvchostPushServiceGlobals")
(defwin32-stdcall "TransmitFile" :ret :u64 :args ((long1 :i64) (long2 :i64) (long3 :i64) (long4 :i64) (ptr5 :addr) (ptr6 :addr) (long7 :i64)))
(defwin32-stdcall "WSARecvEx" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (long3 :i64) (ptr4 :addr)))
(defwin32-stub "WSPStartup")
(defwin32-stub "dn_expand")
(defwin32-stub "getnetbyname")
(defwin32-stub "inet_network")
(defwin32-stub "rcmd")
(defwin32-stub "rexec")
(defwin32-stub "rresvport")
(defwin32-stub "s_perror")
(defwin32-stub "sethostname")
