;;;; msctf.lisp - msctf.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/msctf/msctf.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "msctf.dll" :path "C:\\Windows\\System32\\msctf.dll")

;;; STUBS (tools/winspec): 34. A stub says its name at its first call and returns 0.
(defwin32-stdcall "DllCanUnloadNow" :private t :ret :u64 :args ())
(defwin32-stdcall "DllGetClassObject" :private t :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr)))
(defwin32-stdcall "DllRegisterServer" :private t :ret :u64 :args ())
(defwin32-stdcall "DllUnregisterServer" :private t :ret :u64 :args ())
(defwin32-stdcall "SetInputScope" :ret :u64 :args ((long1 :i64) (long2 :i64)))
(defwin32-stub "SetInputScopeXML")
(defwin32-stdcall "SetInputScopes" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (long3 :i64) (ptr4 :addr) (long5 :i64) (wstr6 :addr) (wstr7 :addr)))
(defwin32-stub "TF_CUASAppFix")
(defwin32-stub "TF_CheckThreadInputIdle")
(defwin32-stub "TF_ClearLangBarAddIns")
(defwin32-stub "TF_CreateCategoryMgr")
(defwin32-stub "TF_CreateCicLoadMutex")
(defwin32-stub "TF_CreateDisplayAttributeMgr")
(defwin32-stdcall "TF_CreateInputProcessorProfiles" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "TF_CreateLangBarItemMgr" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "TF_CreateLangBarMgr" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "TF_CreateThreadMgr" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stub "TF_DllDetachInOther")
(defwin32-stub "TF_GetGlobalCompartment")
(defwin32-stub "TF_GetInputScope")
(defwin32-stub "TF_GetLangIcon")
(defwin32-stub "TF_GetMlngHKL")
(defwin32-stub "TF_GetMlngIconIndex")
(defwin32-stub "TF_GetThreadFlags")
(defwin32-stdcall "TF_GetThreadMgr" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stub "TF_InatExtractIcon")
(defwin32-stdcall "TF_InitMlngInfo" :ret :u64 :args ())
(defwin32-stub "TF_InitSystem")
(defwin32-stub "TF_InvalidAssemblyListCache")
(defwin32-stdcall "TF_InvalidAssemblyListCacheIfExist" :ret :u64 :args ())
(defwin32-stub "TF_IsCtfmonRunning")
(defwin32-stub "TF_IsInMarshaling")
(defwin32-stub "TF_MlngInfoCount")
(defwin32-stub "TF_RunInputCPL")
