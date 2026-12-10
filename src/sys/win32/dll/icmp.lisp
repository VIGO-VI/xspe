;;;; icmp.lisp - icmp.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/icmp/icmp.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "icmp.dll" :path "C:\\Windows\\System32\\icmp.dll")

;;; STUBS (tools/winspec): 8. A stub says its name at its first call and returns 0.
(defwin32-stdcall "IcmpCloseHandle" :ret :u64 :args ((ptr1 :addr)) :forward "iphlpapi.IcmpCloseHandle")
(defwin32-stdcall "IcmpCreateFile" :ret :u64 :args () :forward "iphlpapi.IcmpCreateFile")
(defwin32-stdcall "IcmpParseReplies" :ret :u64 :args ((ptr1 :addr) (long2 :i64)) :forward "iphlpapi.IcmpParseReplies")
(defwin32-stdcall "IcmpSendEcho2" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr) (ptr4 :addr) (long5 :i64) (ptr6 :addr) (long7 :i64) (ptr8 :addr) (ptr9 :addr) (long10 :i64) (long11 :i64)) :forward "iphlpapi.IcmpSendEcho2")
(defwin32-stdcall "IcmpSendEcho" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr) (long4 :i64) (ptr5 :addr) (ptr6 :addr) (long7 :i64) (long8 :i64)) :forward "iphlpapi.IcmpSendEcho")
(defwin32-stdcall "do_echo_rep" :ret :u64 :args () :forward "iphlpapi.do_echo_rep")
(defwin32-stdcall "do_echo_req" :ret :u64 :args () :forward "iphlpapi.do_echo_req")
(defwin32-stdcall "register_icmp" :ret :u64 :args () :forward "iphlpapi.register_icmp")
