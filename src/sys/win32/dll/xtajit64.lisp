;;;; xtajit64.lisp - xtajit64.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/xtajit64/xtajit64.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "xtajit64.dll" :path "C:\\Windows\\System32\\xtajit64.dll")

;;; STUBS (tools/winspec): 20. A stub says its name at its first call and returns 0.
(defwin32-stdcall "BTCpu64FlushInstructionCache" :ret :u64 :args ((ptr1 :addr) (long2 :i64)))
(defwin32-stdcall "BTCpu64IsProcessorFeaturePresent" :ret :u64 :args ((long1 :i64)))
(defwin32-stdcall "BTCpu64NotifyMemoryDirty" :ret :u64 :args ((ptr1 :addr) (long2 :i64)))
(defwin32-stdcall "BTCpu64NotifyReadFile" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (long3 :i64) (long4 :i64) (long5 :i64)))
(defwin32-extern "DispatchJump")
(defwin32-extern "RetToEntryThunk")
(defwin32-extern "ExitToX64")
(defwin32-extern "BeginSimulation")
(defwin32-stdcall "FlushInstructionCacheHeavy" :ret :u64 :args ((ptr1 :addr) (long2 :i64)))
(defwin32-stdcall "NotifyMapViewOfSection" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr) (long4 :i64) (long5 :i64) (long6 :i64)))
(defwin32-stdcall "NotifyMemoryAlloc" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (long3 :i64) (long4 :i64) (long5 :i64) (long6 :i64)))
(defwin32-stdcall "NotifyMemoryFree" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (long3 :i64) (long4 :i64) (long5 :i64)))
(defwin32-stdcall "NotifyMemoryProtect" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (long3 :i64) (long4 :i64) (long5 :i64)))
(defwin32-stdcall "NotifyUnmapViewOfSection" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (long3 :i64)))
(defwin32-stdcall "ProcessInit" :ret :u64 :args ())
(defwin32-stdcall "ProcessTerm" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (long3 :i64)))
(defwin32-stdcall "ResetToConsistentState" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr)))
(defwin32-stdcall "ThreadInit" :ret :u64 :args ())
(defwin32-stdcall "ThreadTerm" :ret :u64 :args ((ptr1 :addr) (long2 :i64)))
(defwin32-stdcall "UpdateProcessorInformation" :ret :u64 :args ((ptr1 :addr)))
