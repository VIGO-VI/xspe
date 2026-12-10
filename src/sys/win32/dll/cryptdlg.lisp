;;;; cryptdlg.lisp - cryptdlg.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/cryptdlg/cryptdlg.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "cryptdlg.dll" :path "C:\\Windows\\System32\\cryptdlg.dll")

;;; STUBS (tools/winspec): 21. A stub says its name at its first call and returns 0.
(defwin32-stub "CertConfigureTrustA" :ordinal 1)
(defwin32-stub "CertConfigureTrustW" :ordinal 2)
(defwin32-stdcall "CertTrustCertPolicy" :ordinal 3 :ret :u64 :args ((ptr1 :addr) (long2 :i64) (long3 :i64) (long4 :i64)))
(defwin32-stdcall "CertTrustCleanup" :ordinal 4 :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "CertTrustFinalPolicy" :ordinal 5 :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "CertTrustInit" :ordinal 6 :ret :u64 :args ((ptr1 :addr)))
(defwin32-stub "DecodeAttrSequence" :ordinal 7)
(defwin32-stub "DecodeRecipientID" :ordinal 8)
(defwin32-stub "EncodeAttrSequence" :ordinal 9)
(defwin32-stub "EncodeRecipientID" :ordinal 10)
(defwin32-stub "FormatPKIXEmailProtection" :ordinal 11)
(defwin32-stdcall "FormatVerisignExtension" :ordinal 12 :ret :u64 :args ((long1 :i64) (long2 :i64) (long3 :i64) (ptr4 :addr) (str5 :addr) (ptr6 :addr) (long7 :i64) (ptr8 :addr) (ptr9 :addr)))
(defwin32-stub "CertModifyCertificatesToTrust" :ordinal 13)
(defwin32-stub "CertSelectCertificateA" :ordinal 14)
(defwin32-stub "CertSelectCertificateW" :ordinal 15)
(defwin32-stdcall "CertViewPropertiesA" :ordinal 16 :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "CertViewPropertiesW" :ordinal 17 :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "DllRegisterServer" :ordinal 18 :private t :ret :u64 :args ())
(defwin32-stdcall "DllUnregisterServer" :ordinal 19 :private t :ret :u64 :args ())
(defwin32-stdcall "GetFriendlyNameOfCertA" :ordinal 20 :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (long3 :i64)))
(defwin32-stdcall "GetFriendlyNameOfCertW" :ordinal 21 :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (long3 :i64)))
