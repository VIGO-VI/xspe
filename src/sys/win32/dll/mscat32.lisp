;;;; mscat32.lisp - mscat32.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/mscat32/mscat32.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "mscat32.dll" :path "C:\\Windows\\System32\\mscat32.dll")

;;; STUBS (tools/winspec): 35. A stub says its name at its first call and returns 0.
(defwin32-stub "CryptCATVerifyMember" :ordinal 1)
(defwin32-stdcall "CryptCATAdminAcquireContext" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (long3 :i64)) :forward "wintrust.CryptCATAdminAcquireContext")
(defwin32-stdcall "CryptCATAdminAddCatalog" :ret :u64 :args ((long1 :i64) (wstr2 :addr) (wstr3 :addr) (long4 :i64)) :forward "wintrust.CryptCATAdminAddCatalog")
(defwin32-stdcall "CryptCATAdminCalcHashFromFileHandle" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (ptr3 :addr) (long4 :i64)) :forward "wintrust.CryptCATAdminCalcHashFromFileHandle")
(defwin32-stdcall "CryptCATAdminEnumCatalogFromHash" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (long3 :i64) (long4 :i64) (ptr5 :addr)) :forward "wintrust.CryptCATAdminEnumCatalogFromHash")
(defwin32-stdcall "CryptCATAdminReleaseCatalogContext" :ret :u64 :args ((long1 :i64) (long2 :i64) (long3 :i64)) :forward "wintrust.CryptCATAdminReleaseCatalogContext")
(defwin32-stdcall "CryptCATAdminReleaseContext" :ret :u64 :args ((long1 :i64) (long2 :i64)) :forward "wintrust.CryptCATAdminReleaseContext")
(defwin32-stdcall "CryptCATCDFClose" :ret :u64 :args ((ptr1 :addr)) :forward "wintrust.CryptCATCDFClose")
(defwin32-stub "CryptCATCDFEnumAttributes")
(defwin32-stdcall "CryptCATCDFEnumAttributesWithCDFTag" :ret :u64 :args ((ptr1 :addr) (wstr2 :addr) (ptr3 :addr) (ptr4 :addr) (ptr5 :addr)) :forward "wintrust.CryptCATCDFEnumAttributesWithCDFTag")
(defwin32-stdcall "CryptCATCDFEnumCatAttributes" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr)) :forward "wintrust.CryptCATCDFEnumCatAttributes")
(defwin32-stub "CryptCATCDFEnumMembers")
(defwin32-stdcall "CryptCATCDFEnumMembersByCDFTag" :ret :u64 :args ((ptr1 :addr) (wstr2 :addr) (ptr3 :addr) (ptr4 :addr) (long5 :i64)) :forward "wintrust.CryptCATCDFEnumMembersByCDFTag")
(defwin32-stdcall "CryptCATCDFEnumMembersByCDFTagEx" :ret :u64 :args ((ptr1 :addr) (wstr2 :addr) (ptr3 :addr) (ptr4 :addr) (long5 :i64) (ptr6 :addr)) :forward "wintrust.CryptCATCDFEnumMembersByCDFTagEx")
(defwin32-stdcall "CryptCATCDFOpen" :ret :u64 :args ((wstr1 :addr) (ptr2 :addr)) :forward "wintrust.CryptCATCDFOpen")
(defwin32-stdcall "CryptCATCatalogInfoFromContext" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (long3 :i64)) :forward "wintrust.CryptCATCatalogInfoFromContext")
(defwin32-stdcall "CryptCATClose" :ret :u64 :args ((long1 :i64)) :forward "wintrust.CryptCATClose")
(defwin32-stdcall "CryptCATEnumerateAttr" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr)) :forward "wintrust.CryptCATEnumerateAttr")
(defwin32-stdcall "CryptCATEnumerateCatAttr" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)) :forward "wintrust.CryptCATEnumerateCatAttr")
(defwin32-stdcall "CryptCATEnumerateMember" :ret :u64 :args ((long1 :i64) (ptr2 :addr)) :forward "wintrust.CryptCATEnumerateMember")
(defwin32-stdcall "CryptCATGetAttrInfo" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (wstr3 :addr)) :forward "wintrust.CryptCATGetAttrInfo")
(defwin32-stdcall "CryptCATGetCatAttrInfo" :ret :u64 :args ((ptr1 :addr) (wstr2 :addr)) :forward "wintrust.CryptCATGetCatAttrInfo")
(defwin32-stdcall "CryptCATGetMemberInfo" :ret :u64 :args ((ptr1 :addr) (wstr2 :addr)) :forward "wintrust.CryptCATGetMemberInfo")
(defwin32-stdcall "CryptCATHandleFromStore" :ret :u64 :args ((ptr1 :addr)) :forward "wintrust.CryptCATHandleFromStore")
(defwin32-stdcall "CryptCATOpen" :ret :u64 :args ((wstr1 :addr) (long2 :i64) (long3 :i64) (long4 :i64) (long5 :i64)) :forward "wintrust.CryptCATOpen")
(defwin32-stdcall "CryptCATPersistStore" :ret :u64 :args ((ptr1 :addr)) :forward "wintrust.CryptCATPersistStore")
(defwin32-stdcall "CryptCATPutAttrInfo" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (wstr3 :addr) (long4 :i64) (long5 :i64) (ptr6 :addr)) :forward "wintrust.CryptCATPutAttrInfo")
(defwin32-stdcall "CryptCATPutCatAttrInfo" :ret :u64 :args ((ptr1 :addr) (wstr2 :addr) (long3 :i64) (long4 :i64) (ptr5 :addr)) :forward "wintrust.CryptCATPutCatAttrInfo")
(defwin32-stdcall "CryptCATPutMemberInfo" :ret :u64 :args ((ptr1 :addr) (wstr2 :addr) (wstr3 :addr) (ptr4 :addr) (long5 :i64) (long6 :i64) (ptr7 :addr)) :forward "wintrust.CryptCATPutMemberInfo")
(defwin32-stdcall "CryptCATStoreFromHandle" :ret :u64 :args ((ptr1 :addr)) :forward "wintrust.CryptCATStoreFromHandle")
(defwin32-stdcall "DllRegisterServer" :private t :ret :u64 :args () :forward "wintrust.mscat32DllRegisterServer")
(defwin32-stdcall "DllUnregisterServer" :private t :ret :u64 :args () :forward "wintrust.mscat32DllUnregisterServer")
(defwin32-stdcall "IsCatalogFile" :ret :u64 :args ((ptr1 :addr) (wstr2 :addr)) :forward "wintrust.IsCatalogFile")
(defwin32-stub "MsCatConstructHashTag")
(defwin32-stub "MsCatFreeHashTag")
