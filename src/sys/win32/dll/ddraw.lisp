;;;; ddraw.lisp - ddraw.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/ddraw/ddraw.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "ddraw.dll" :path "C:\\Windows\\System32\\ddraw.dll")

;;; STUBS (tools/winspec): 28. A stub says its name at its first call and returns 0.
(defwin32-stub "DDHAL32_VidMemAlloc")
(defwin32-stub "DDHAL32_VidMemFree")
(defwin32-stub "DDInternalLock")
(defwin32-stub "DDInternalUnlock")
(defwin32-stub "DSoundHelp")
(defwin32-stdcall "DirectDrawCreate" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr)))
(defwin32-stdcall "DirectDrawCreateClipper" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (ptr3 :addr)))
(defwin32-stdcall "DirectDrawCreateEx" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr) (ptr4 :addr)))
(defwin32-stdcall "DirectDrawEnumerateA" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stdcall "DirectDrawEnumerateExA" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (long3 :i64)))
(defwin32-stdcall "DirectDrawEnumerateExW" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (long3 :i64)))
(defwin32-stdcall "DirectDrawEnumerateW" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stdcall "DllCanUnloadNow" :private t :ret :u64 :args ())
(defwin32-stdcall "DllGetClassObject" :private t :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr)))
(defwin32-stdcall "DllRegisterServer" :private t :ret :u64 :args ())
(defwin32-stdcall "DllUnregisterServer" :private t :ret :u64 :args ())
(defwin32-stub "GetNextMipMap")
(defwin32-stdcall "GetSurfaceFromDC" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr)))
(defwin32-stub "HeapVidMemAllocAligned")
(defwin32-stub "InternalLock")
(defwin32-stub "InternalUnlock")
(defwin32-stub "LateAllocateSurfaceMem")
(defwin32-stub "VidMemAlloc")
(defwin32-stub "VidMemAmountFree")
(defwin32-stub "VidMemFini")
(defwin32-stub "VidMemFree")
(defwin32-stub "VidMemInit")
(defwin32-stub "VidMemLargestFree")
