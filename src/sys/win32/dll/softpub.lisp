;;;; softpub.lisp - softpub.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/softpub/softpub.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "softpub.dll" :path "C:\\Windows\\System32\\softpub.dll")

;;; STUBS (tools/winspec): 24. A stub says its name at its first call and returns 0.
(defwin32-stdcall "GenericChainCertificateTrust" :ordinal 1 :ret :u64 :args ((ptr1 :addr)) :forward "wintrust.GenericChainCertificateTrust")
(defwin32-stdcall "GenericChainFinalProv" :ordinal 2 :ret :u64 :args ((ptr1 :addr)) :forward "wintrust.GenericChainFinalProv")
(defwin32-stdcall "HTTPSCertificateTrust" :ordinal 3 :ret :u64 :args ((ptr1 :addr)) :forward "wintrust.HTTPSCertificateTrust")
(defwin32-stdcall "SoftpubDefCertInit" :ordinal 4 :ret :u64 :args ((ptr1 :addr)) :forward "wintrust.SoftpubDefCertInit")
(defwin32-stub "SoftpubFreeDefUsageCallData" :ordinal 5)
(defwin32-stub "SoftpubLoadDefUsageCallData" :ordinal 6)
(defwin32-stub "AddPersonalTrustDBPages" :ordinal 7)
(defwin32-stdcall "DllRegisterServer" :ordinal 8 :private t :ret :u64 :args () :forward "wintrust.SoftpubDllRegisterServer")
(defwin32-stdcall "DllUnregisterServer" :ordinal 9 :private t :ret :u64 :args () :forward "wintrust.SoftpubDllUnregisterServer")
(defwin32-stdcall "DriverCleanupPolicy" :ordinal 10 :ret :u64 :args ((ptr1 :addr)) :forward "wintrust.DriverCleanupPolicy")
(defwin32-stdcall "DriverFinalPolicy" :ordinal 11 :ret :u64 :args ((ptr1 :addr)) :forward "wintrust.DriverFinalPolicy")
(defwin32-stdcall "DriverInitializePolicy" :ordinal 12 :ret :u64 :args ((ptr1 :addr)) :forward "wintrust.DriverInitializePolicy")
(defwin32-stdcall "FindCertsByIssuer" :ordinal 13 :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr) (ptr4 :addr) (long5 :i64) (wstr6 :addr) (long7 :i64)) :forward "wintrust.FindCertsByIssuer")
(defwin32-stdcall "HTTPSFinalProv" :ordinal 14 :ret :u64 :args ((ptr1 :addr)) :forward "wintrust.HTTPSFinalProv")
(defwin32-stdcall "OfficeCleanupPolicy" :ordinal 15 :ret :u64 :args ((ptr1 :addr)) :forward "wintrust.OfficeCleanupPolicy")
(defwin32-stdcall "OfficeInitializePolicy" :ordinal 16 :ret :u64 :args ((ptr1 :addr)) :forward "wintrust.OfficeInitializePolicy")
(defwin32-stdcall "OpenPersonalTrustDBDialog" :ordinal 17 :ret :u64 :args ((long1 :i64)) :forward "wintrust.OpenPersonalTrustDBDialog")
(defwin32-stdcall "SoftpubAuthenticode" :ordinal 18 :ret :u64 :args ((ptr1 :addr)) :forward "wintrust.SoftpubAuthenticode")
(defwin32-stdcall "SoftpubCheckCert" :ordinal 19 :ret :u64 :args ((ptr1 :addr) (long2 :i64) (long3 :i64) (long4 :i64)) :forward "wintrust.SoftpubCheckCert")
(defwin32-stdcall "SoftpubCleanup" :ordinal 20 :ret :u64 :args ((ptr1 :addr)) :forward "wintrust.SoftpubCleanup")
(defwin32-stdcall "SoftpubDumpStructure" :ordinal 21 :ret :u64 :args ((ptr1 :addr)) :forward "wintrust.SoftpubDumpStructure")
(defwin32-stdcall "SoftpubInitialize" :ordinal 22 :ret :u64 :args ((ptr1 :addr)) :forward "wintrust.SoftpubInitialize")
(defwin32-stdcall "SoftpubLoadMessage" :ordinal 23 :ret :u64 :args ((ptr1 :addr)) :forward "wintrust.SoftpubLoadMessage")
(defwin32-stdcall "SoftpubLoadSignature" :ordinal 24 :ret :u64 :args ((ptr1 :addr)) :forward "wintrust.SoftpubLoadSignature")
