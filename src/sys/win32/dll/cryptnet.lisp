;;;; cryptnet.lisp - cryptnet.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/cryptnet/cryptnet.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "cryptnet.dll" :path "C:\\Windows\\System32\\cryptnet.dll")

;;; STUBS (tools/winspec): 18. A stub says its name at its first call and returns 0.
(defwin32-stub "CertDllVerifyCTLUsage")
(defwin32-stdcall "CertDllVerifyRevocation" :ret :u64 :args ((long1 :i64) (long2 :i64) (long3 :i64) (ptr4 :addr) (long5 :i64) (ptr6 :addr) (ptr7 :addr)))
(defwin32-stub "CryptnetWlxLogoffEvent")
(defwin32-stub "LdapProvOpenStore")
(defwin32-stub "CryptCancelAsyncRetrieval")
(defwin32-stub "CryptFlushTimeValidObject")
(defwin32-stdcall "CryptGetObjectUrl" :ret :u64 :args ((str1 :addr) (ptr2 :addr) (long3 :i64) (ptr4 :addr) (ptr5 :addr) (ptr6 :addr) (ptr7 :addr) (ptr8 :addr)))
(defwin32-stub "CryptGetTimeValidObject")
(defwin32-stub "CryptInstallCancelRetrieval")
(defwin32-stdcall "CryptRetrieveObjectByUrlA" :ret :u64 :args ((str1 :addr) (str2 :addr) (long3 :i64) (long4 :i64) (ptr5 :addr) (ptr6 :addr) (ptr7 :addr) (ptr8 :addr) (ptr9 :addr)))
(defwin32-stdcall "CryptRetrieveObjectByUrlW" :ret :u64 :args ((wstr1 :addr) (str2 :addr) (long3 :i64) (long4 :i64) (ptr5 :addr) (ptr6 :addr) (ptr7 :addr) (ptr8 :addr) (ptr9 :addr)))
(defwin32-stub "CryptUninstallCancelRetrieval")
(defwin32-stdcall "DllRegisterServer" :private t :ret :u64 :args ())
(defwin32-stdcall "DllUnregisterServer" :private t :ret :u64 :args ())
(defwin32-stub "I_CryptNetEnumUrlCacheEntry")
(defwin32-stub "I_CryptNetGetHostNameFromUrl")
(defwin32-stub "I_CryptNetGetUserDsStoreUrl")
(defwin32-stub "I_CryptNetIsConnected")
