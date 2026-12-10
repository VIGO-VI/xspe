;;;; security.lisp - security.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/security/security.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "security.dll" :path "C:\\Windows\\System32\\security.dll")

;;; STUBS (tools/winspec): 36. A stub says its name at its first call and returns 0.
(defwin32-stdcall "AcceptSecurityContext" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr) (long4 :i64) (long5 :i64) (ptr6 :addr) (ptr7 :addr) (ptr8 :addr) (ptr9 :addr)) :forward "secur32.AcceptSecurityContext")
(defwin32-stdcall "AcquireCredentialsHandleA" :ret :u64 :args ((str1 :addr) (str2 :addr) (long3 :i64) (ptr4 :addr) (ptr5 :addr) (ptr6 :addr) (ptr7 :addr) (ptr8 :addr) (ptr9 :addr)) :forward "secur32.AcquireCredentialsHandleA")
(defwin32-stdcall "AcquireCredentialsHandleW" :ret :u64 :args ((wstr1 :addr) (wstr2 :addr) (long3 :i64) (ptr4 :addr) (ptr5 :addr) (ptr6 :addr) (ptr7 :addr) (ptr8 :addr) (ptr9 :addr)) :forward "secur32.AcquireCredentialsHandleW")
(defwin32-stdcall "AddSecurityPackageA" :ret :u64 :args ((str1 :addr) (ptr2 :addr)) :forward "secur32.AddSecurityPackageA")
(defwin32-stdcall "AddSecurityPackageW" :ret :u64 :args ((wstr1 :addr) (ptr2 :addr)) :forward "secur32.AddSecurityPackageW")
(defwin32-stdcall "ApplyControlToken" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)) :forward "secur32.ApplyControlToken")
(defwin32-stdcall "CompleteAuthToken" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)) :forward "secur32.CompleteAuthToken")
(defwin32-stdcall "DecryptMessage" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (long3 :i64) (ptr4 :addr)) :forward "secur32.DecryptMessage")
(defwin32-stdcall "DeleteSecurityContext" :ret :u64 :args ((ptr1 :addr)) :forward "secur32.DeleteSecurityContext")
(defwin32-stdcall "DeleteSecurityPackageA" :ret :u64 :args ((str1 :addr)) :forward "secur32.DeleteSecurityPackageA")
(defwin32-stdcall "DeleteSecurityPackageW" :ret :u64 :args ((wstr1 :addr)) :forward "secur32.DeleteSecurityPackageW")
(defwin32-stdcall "EncryptMessage" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr) (long4 :i64)) :forward "secur32.EncryptMessage")
(defwin32-stdcall "EnumerateSecurityPackagesA" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)) :forward "secur32.EnumerateSecurityPackagesA")
(defwin32-stdcall "EnumerateSecurityPackagesW" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)) :forward "secur32.EnumerateSecurityPackagesW")
(defwin32-stdcall "ExportSecurityContext" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr) (ptr4 :addr)) :forward "secur32.ExportSecurityContext")
(defwin32-stdcall "FreeContextBuffer" :ret :u64 :args ((ptr1 :addr)) :forward "secur32.FreeContextBuffer")
(defwin32-stdcall "FreeCredentialsHandle" :ret :u64 :args ((ptr1 :addr)) :forward "secur32.FreeCredentialsHandle")
(defwin32-stdcall "ImpersonateSecurityContext" :ret :u64 :args ((ptr1 :addr)) :forward "secur32.ImpersonateSecurityContext")
(defwin32-stdcall "ImportSecurityContextA" :ret :u64 :args ((str1 :addr) (ptr2 :addr) (ptr3 :addr) (ptr4 :addr)) :forward "secur32.ImportSecurityContextA")
(defwin32-stdcall "ImportSecurityContextW" :ret :u64 :args ((wstr1 :addr) (ptr2 :addr) (ptr3 :addr) (ptr4 :addr)) :forward "secur32.ImportSecurityContextW")
(defwin32-stdcall "InitSecurityInterfaceA" :ret :u64 :args () :forward "secur32.InitSecurityInterfaceA")
(defwin32-stdcall "InitSecurityInterfaceW" :ret :u64 :args () :forward "secur32.InitSecurityInterfaceW")
(defwin32-stdcall "InitializeSecurityContextA" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (str3 :addr) (long4 :i64) (long5 :i64) (long6 :i64) (ptr7 :addr) (long8 :i64) (ptr9 :addr) (ptr10 :addr) (ptr11 :addr) (ptr12 :addr)) :forward "secur32.InitializeSecurityContextA")
(defwin32-stdcall "InitializeSecurityContextW" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (wstr3 :addr) (long4 :i64) (long5 :i64) (long6 :i64) (ptr7 :addr) (long8 :i64) (ptr9 :addr) (ptr10 :addr) (ptr11 :addr) (ptr12 :addr)) :forward "secur32.InitializeSecurityContextW")
(defwin32-stdcall "MakeSignature" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr) (long4 :i64)) :forward "secur32.MakeSignature")
(defwin32-stdcall "QueryContextAttributesA" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr)) :forward "secur32.QueryContextAttributesA")
(defwin32-stdcall "QueryContextAttributesW" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr)) :forward "secur32.QueryContextAttributesW")
(defwin32-stdcall "QueryCredentialsAttributesA" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr)) :forward "secur32.QueryCredentialsAttributesA")
(defwin32-stdcall "QueryCredentialsAttributesW" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr)) :forward "secur32.QueryCredentialsAttributesW")
(defwin32-stdcall "QuerySecurityContextToken" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)) :forward "secur32.QuerySecurityContextToken")
(defwin32-stdcall "QuerySecurityPackageInfoA" :ret :u64 :args ((str1 :addr) (ptr2 :addr)) :forward "secur32.QuerySecurityPackageInfoA")
(defwin32-stdcall "QuerySecurityPackageInfoW" :ret :u64 :args ((wstr1 :addr) (ptr2 :addr)) :forward "secur32.QuerySecurityPackageInfoW")
(defwin32-stdcall "RevertSecurityContext" :ret :u64 :args ((ptr1 :addr)) :forward "secur32.RevertSecurityContext")
(defwin32-stdcall "SealMessage" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr) (long4 :i64)) :forward "secur32.SealMessage")
(defwin32-stdcall "UnsealMessage" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (long3 :i64) (ptr4 :addr)) :forward "secur32.UnsealMessage")
(defwin32-stdcall "VerifySignature" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (long3 :i64) (ptr4 :addr)) :forward "secur32.VerifySignature")
