;;;; wow64.lisp - wow64.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/wow64/wow64.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "wow64.dll" :path "C:\\Windows\\System32\\wow64.dll")

;;; STUBS (tools/winspec): 28. A stub says its name at its first call and returns 0.
(defwin32-stub "Wow64AllocThreadHeap")
(defwin32-stub "Wow64AllocateHeap")
(defwin32-stdcall "Wow64AllocateTemp" :ret :u64 :args ((long1 :i64)))
(defwin32-stdcall "Wow64ApcRoutine" :ret :u64 :args ((long1 :i64) (long2 :i64) (long3 :i64) (ptr4 :addr)))
(defwin32-stub "Wow64CheckIfNXEnabled")
(defwin32-stub "Wow64EmulateAtlThunk")
(defwin32-stub "Wow64FreeHeap")
(defwin32-stub "Wow64FreeThreadHeap")
(defwin32-stub "Wow64GetWow64ImageOption")
(defwin32-stub "Wow64IsControlFlowGuardEnforced")
(defwin32-stub "Wow64IsStackExtentsCheckEnforced")
(defwin32-stdcall "Wow64KiUserCallbackDispatcher" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (long3 :i64) (ptr4 :addr) (ptr5 :addr)))
(defwin32-stdcall "Wow64LdrpInitialize" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stub "Wow64LogPrint")
(defwin32-stub "Wow64NotifyUnsimulateComplete")
(defwin32-stdcall "Wow64PassExceptionToGuest" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stub "Wow64PrepareForDebuggerAttach")
(defwin32-stdcall "Wow64PrepareForException" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stdcall "Wow64ProcessPendingCrossProcessItems" :ret :u64 :args ())
(defwin32-stdcall "Wow64RaiseException" :ret :u64 :args ((long1 :i64) (ptr2 :addr)))
(defwin32-stub "Wow64ShallowThunkAllocObjectAttributes32TO64_FNC")
(defwin32-stub "Wow64ShallowThunkAllocSecurityQualityOfService32TO64_FNC")
(defwin32-stub "Wow64ShallowThunkSIZE_T32TO64")
(defwin32-stub "Wow64ShallowThunkSIZE_T64TO32")
(defwin32-stub "Wow64SuspendLocalThread")
(defwin32-stdcall "Wow64SystemServiceEx" :ret :u64 :args ((long1 :i64) (ptr2 :addr)))
(defwin32-stub "Wow64ValidateUserCallTarget")
(defwin32-stub "Wow64ValidateUserCallTargetFilter")
