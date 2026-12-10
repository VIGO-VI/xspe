;;;; mssign32.lisp - mssign32.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/mssign32/mssign32.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "mssign32.dll" :path "C:\\Windows\\System32\\mssign32.dll")

;;; STUBS (tools/winspec): 30. A stub says its name at its first call and returns 0.
(defwin32-stdcall "DllRegisterServer" :private t :ret :u64 :args ())
(defwin32-stdcall "DllUnregisterServer" :private t :ret :u64 :args ())
(defwin32-stub "FreeCryptProvFromCert")
(defwin32-stub "GetCryptProvFromCert")
(defwin32-stdcall "PvkFreeCryptProv" :ret :u64 :args ((ptr1 :addr) (wstr2 :addr) (long3 :i64) (wstr4 :addr)))
(defwin32-stdcall "PvkGetCryptProv" :ret :u64 :args ((ptr1 :addr) (wstr2 :addr) (wstr3 :addr) (long4 :i64) (wstr5 :addr) (wstr6 :addr) (ptr7 :addr) (ptr8 :addr) (ptr9 :addr)))
(defwin32-stub "PvkPrivateKeyAcquireContext")
(defwin32-stub "PvkPrivateKeyAcquireContextA")
(defwin32-stdcall "PvkPrivateKeyAcquireContextFromMemory" :ret :u64 :args ((wstr1 :addr) (long2 :i64) (ptr3 :addr) (long4 :i64) (ptr5 :addr) (wstr6 :addr) (ptr7 :addr) (ptr8 :addr) (ptr9 :addr)))
(defwin32-stub "PvkPrivateKeyAcquireContextFromMemoryA")
(defwin32-stub "PvkPrivateKeyLoad")
(defwin32-stub "PvkPrivateKeyLoadA")
(defwin32-stub "PvkPrivateKeyLoadFromMemory")
(defwin32-stub "PvkPrivateKeyLoadFromMemoryA")
(defwin32-stub "PvkPrivateKeyReleaseContext")
(defwin32-stub "PvkPrivateKeyReleaseContextA")
(defwin32-stub "PvkPrivateKeySave")
(defwin32-stub "PvkPrivateKeySaveA")
(defwin32-stub "PvkPrivateKeySaveToMemory")
(defwin32-stub "PvkPrivateKeySaveToMemoryA")
(defwin32-stub "SignError")
(defwin32-stub "SignerAddTimeStampResponse")
(defwin32-stub "SignerAddTimeStampResponseEx")
(defwin32-stub "SignerCreateTimeStampRequest")
(defwin32-stdcall "SignerFreeSignerContext" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "SignerSign" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr) (ptr4 :addr) (wstr5 :addr) (ptr6 :addr) (ptr7 :addr)))
(defwin32-stdcall "SignerSignEx" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (ptr3 :addr) (ptr4 :addr) (ptr5 :addr) (wstr6 :addr) (ptr7 :addr) (ptr8 :addr) (ptr9 :addr)))
(defwin32-stub "SignerTimeStamp")
(defwin32-stub "SignerTimeStampEx")
(defwin32-stub "SpcGetCertFromKey")
