;;;; coml2.lisp - coml2.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/coml2/coml2.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "coml2.dll" :path "C:\\Windows\\System32\\coml2.dll")

;;; STUBS (tools/winspec): 33. A stub says its name at its first call and returns 0.
(defwin32-stub "#1" :ordinal 1 :noname t)
(defwin32-stub "#2" :ordinal 2 :noname t)
(defwin32-stub "#3" :ordinal 3 :noname t)
(defwin32-stub "#4" :ordinal 4 :noname t)
(defwin32-stub "#5" :ordinal 5 :noname t)
(defwin32-stub "#6" :ordinal 6 :noname t)
(defwin32-stub "#7" :ordinal 7 :noname t)
(defwin32-stub "#8" :ordinal 8 :noname t)
(defwin32-stub "#11" :ordinal 11 :noname t)
(defwin32-stub "#12" :ordinal 12 :noname t)
(defwin32-stub "Coml2DllGetClassObject")
(defwin32-stdcall "CreateILockBytesOnHGlobal" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr)))
(defwin32-stub "DllGetClassObject")
(defwin32-stdcall "FmtIdToPropStgName" :ret :u64 :args ((ptr1 :addr) (wstr2 :addr)))
(defwin32-stdcall "GetConvertStg" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "GetHGlobalFromILockBytes" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stdcall "PropStgNameToFmtId" :ret :u64 :args ((wstr1 :addr) (ptr2 :addr)))
(defwin32-stdcall "ReadClassStg" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stdcall "ReadClassStm" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stub "StgCreateDocfile")
(defwin32-stub "StgCreateDocfileOnILockBytes")
(defwin32-stdcall "StgCreatePropSetStg" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr)))
(defwin32-stub "StgCreatePropStg")
(defwin32-stub "StgCreateStorageEx")
(defwin32-stdcall "StgIsStorageFile" :ret :u64 :args ((wstr1 :addr)))
(defwin32-stdcall "StgIsStorageILockBytes" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stub "StgOpenPropStg")
(defwin32-stub "StgOpenStorage")
(defwin32-stub "StgOpenStorageEx")
(defwin32-stub "StgOpenStorageOnILockBytes")
(defwin32-stub "StgSetTimes")
(defwin32-stdcall "WriteClassStg" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stdcall "WriteClassStm" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
