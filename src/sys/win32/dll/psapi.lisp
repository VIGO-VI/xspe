;;;; psapi.lisp - psapi.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/psapi/psapi.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "psapi.dll" :path "C:\\Windows\\System32\\psapi.dll")

;;; STUBS (tools/winspec): 27. A stub says its name at its first call and returns 0.
(defwin32-stdcall "EmptyWorkingSet" :ret :u64 :args ((long1 :i64)))
(defwin32-stdcall "EnumDeviceDrivers" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr)))
(defwin32-stdcall "EnumPageFilesA" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stdcall "EnumPageFilesW" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stdcall "EnumProcessModules" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (long3 :i64) (ptr4 :addr)))
(defwin32-stdcall "EnumProcessModulesEx" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (long3 :i64) (ptr4 :addr) (long5 :i64)))
(defwin32-stdcall "EnumProcesses" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr)))
(defwin32-stdcall "GetDeviceDriverBaseNameA" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (long3 :i64)))
(defwin32-stdcall "GetDeviceDriverBaseNameW" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (long3 :i64)))
(defwin32-stdcall "GetDeviceDriverFileNameA" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (long3 :i64)))
(defwin32-stdcall "GetDeviceDriverFileNameW" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (long3 :i64)))
(defwin32-stdcall "GetMappedFileNameA" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (ptr3 :addr) (long4 :i64)))
(defwin32-stdcall "GetMappedFileNameW" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (ptr3 :addr) (long4 :i64)))
(defwin32-stdcall "GetModuleBaseNameA" :ret :u64 :args ((long1 :i64) (long2 :i64) (ptr3 :addr) (long4 :i64)))
(defwin32-stdcall "GetModuleBaseNameW" :ret :u64 :args ((long1 :i64) (long2 :i64) (ptr3 :addr) (long4 :i64)))
(defwin32-stdcall "GetModuleFileNameExA" :ret :u64 :args ((long1 :i64) (long2 :i64) (ptr3 :addr) (long4 :i64)))
(defwin32-stdcall "GetModuleFileNameExW" :ret :u64 :args ((long1 :i64) (long2 :i64) (ptr3 :addr) (long4 :i64)))
(defwin32-stdcall "GetModuleInformation" :ret :u64 :args ((long1 :i64) (long2 :i64) (ptr3 :addr) (long4 :i64)))
(defwin32-stdcall "GetPerformanceInfo" :ret :u64 :args ((ptr1 :addr) (long2 :i64)))
(defwin32-stdcall "GetProcessImageFileNameA" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (long3 :i64)))
(defwin32-stdcall "GetProcessImageFileNameW" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (long3 :i64)))
(defwin32-stdcall "GetProcessMemoryInfo" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (long3 :i64)))
(defwin32-stdcall "GetWsChanges" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (long3 :i64)))
(defwin32-stdcall "GetWsChangesEx" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (ptr3 :addr)))
(defwin32-stdcall "InitializeProcessForWsWatch" :ret :u64 :args ((long1 :i64)))
(defwin32-stdcall "QueryWorkingSet" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (long3 :i64)))
(defwin32-stdcall "QueryWorkingSetEx" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (long3 :i64)))
