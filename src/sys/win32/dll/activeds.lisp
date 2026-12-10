;;;; activeds.lisp - activeds.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/activeds/activeds.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "activeds.dll" :path "C:\\Windows\\System32\\activeds.dll")

;;; STUBS (tools/winspec): 28. A stub says its name at its first call and returns 0.
(defwin32-stdcall "ADsGetObject" :ordinal 3 :ret :u64 :args ((wstr1 :addr) (ptr2 :addr) (ptr3 :addr)))
(defwin32-stdcall "ADsBuildEnumerator" :ordinal 4 :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stdcall "ADsFreeEnumerator" :ordinal 5 :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "ADsEnumerateNext" :ordinal 6 :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr) (ptr4 :addr)))
(defwin32-stdcall "ADsBuildVarArrayStr" :ordinal 7 :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr)))
(defwin32-stdcall "ADsBuildVarArrayInt" :ordinal 8 :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr)))
(defwin32-stdcall "ADsOpenObject" :ordinal 9 :ret :u64 :args ((wstr1 :addr) (wstr2 :addr) (wstr3 :addr) (long4 :i64) (ptr5 :addr) (ptr6 :addr)))
(defwin32-stdcall "ADsSetLastError" :ordinal 12 :ret :u64 :args ((long1 :i64) (ptr2 :addr) (ptr3 :addr)))
(defwin32-stdcall "ADsGetLastError" :ordinal 13 :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (long3 :i64) (ptr4 :addr) (long5 :i64)))
(defwin32-stdcall "AllocADsMem" :ordinal 14 :ret :u64 :args ((long1 :i64)))
(defwin32-stdcall "FreeADsMem" :ordinal 15 :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "ReallocADsMem" :ordinal 16 :ret :u64 :args ((ptr1 :addr) (long2 :i64) (long3 :i64)))
(defwin32-stdcall "AllocADsStr" :ordinal 17 :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "FreeADsStr" :ordinal 18 :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "ReallocADsStr" :ordinal 19 :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stdcall "ADsEncodeBinaryData" :ordinal 20 :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr)))
(defwin32-stub "PropVariantToAdsType" :ordinal 21)
(defwin32-stub "AdsTypeToPropVariant" :ordinal 22)
(defwin32-stub "AdsFreeAdsValues" :ordinal 23)
(defwin32-stub "ADsDecodeBinaryData" :ordinal 24)
(defwin32-stub "AdsTypeToPropVariant2" :ordinal 25)
(defwin32-stub "PropVariantToAdsType2" :ordinal 26)
(defwin32-stub "ConvertSecDescriptorToVariant" :ordinal 27)
(defwin32-stub "ConvertSecurityDescriptorToSecDes" :ordinal 28)
(defwin32-stdcall "DllCanUnloadNow" :private t :ret :u64 :args ())
(defwin32-stdcall "DllGetClassObject" :private t :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr)))
(defwin32-stdcall "DllRegisterServer" :private t :ret :u64 :args ())
(defwin32-stdcall "DllUnregisterServer" :private t :ret :u64 :args ())
