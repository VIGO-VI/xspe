;;;; rtworkq.lisp - rtworkq.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/rtworkq/rtworkq.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "rtworkq.dll" :path "C:\\Windows\\System32\\rtworkq.dll")

;;; STUBS (tools/winspec): 37. A stub says its name at its first call and returns 0.
(defwin32-stdcall "RtwqAddPeriodicCallback" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr)))
(defwin32-stdcall "RtwqAllocateSerialWorkQueue" :ret :u64 :args ((long1 :i64) (ptr2 :addr)))
(defwin32-stdcall "RtwqAllocateWorkQueue" :ret :u64 :args ((long1 :i64) (ptr2 :addr)))
(defwin32-stdcall "RtwqBeginRegisterWorkQueueWithMMCSS" :ret :u64 :args ((long1 :i64) (wstr2 :addr) (long3 :i64) (long4 :i64) (ptr5 :addr) (ptr6 :addr)))
(defwin32-stdcall "RtwqBeginUnregisterWorkQueueWithMMCSS" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (ptr3 :addr)))
(defwin32-stdcall "RtwqCancelDeadline" :ret :u64 :args ((long1 :i64)))
(defwin32-stub "RtwqCancelMultipleWaitingWorkItem")
(defwin32-stdcall "RtwqCancelWorkItem" :ret :u64 :args ((int64-1 :i64)))
(defwin32-stdcall "RtwqCreateAsyncResult" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr) (ptr4 :addr)))
(defwin32-stdcall "RtwqEndRegisterWorkQueueWithMMCSS" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stdcall "RtwqEndUnregisterWorkQueueWithMMCSS" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stub "RtwqGetPlatform")
(defwin32-stdcall "RtwqGetWorkQueueMMCSSClass" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (ptr3 :addr)))
(defwin32-stdcall "RtwqGetWorkQueueMMCSSPriority" :ret :u64 :args ((long1 :i64) (ptr2 :addr)))
(defwin32-stdcall "RtwqGetWorkQueueMMCSSTaskId" :ret :u64 :args ((long1 :i64) (ptr2 :addr)))
(defwin32-stdcall "RtwqInvokeCallback" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "RtwqJoinWorkQueue" :ret :u64 :args ((long1 :i64) (long2 :i64) (ptr3 :addr)))
(defwin32-stdcall "RtwqLockPlatform" :ret :u64 :args ())
(defwin32-stdcall "RtwqLockSharedWorkQueue" :ret :u64 :args ((wstr1 :addr) (long2 :i64) (ptr3 :addr) (ptr4 :addr)))
(defwin32-stdcall "RtwqLockWorkQueue" :ret :u64 :args ((long1 :i64)))
(defwin32-stub "RtwqPutMultipleWaitingWorkItem")
(defwin32-stdcall "RtwqPutWaitingWorkItem" :ret :u64 :args ((long1 :i64) (long2 :i64) (ptr3 :addr) (ptr4 :addr)))
(defwin32-stdcall "RtwqPutWorkItem" :ret :u64 :args ((long1 :i64) (long2 :i64) (ptr3 :addr)))
(defwin32-stdcall "RtwqRegisterPlatformEvents" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "RtwqRegisterPlatformWithMMCSS" :ret :u64 :args ((wstr1 :addr) (ptr2 :addr) (long3 :i64)))
(defwin32-stdcall "RtwqRemovePeriodicCallback" :ret :u64 :args ((long1 :i64)))
(defwin32-stdcall "RtwqScheduleWorkItem" :ret :u64 :args ((ptr1 :addr) (int64-2 :i64) (ptr3 :addr)))
(defwin32-stdcall "RtwqSetDeadline" :ret :u64 :args ((long1 :i64) (int64-2 :i64) (ptr3 :addr)))
(defwin32-stdcall "RtwqSetDeadline2" :ret :u64 :args ((long1 :i64) (int64-2 :i64) (int64-3 :i64) (ptr4 :addr)))
(defwin32-stdcall "RtwqSetLongRunning" :ret :u64 :args ((long1 :i64) (long2 :i64)))
(defwin32-stdcall "RtwqShutdown" :ret :u64 :args ())
(defwin32-stdcall "RtwqStartup" :ret :u64 :args ())
(defwin32-stdcall "RtwqUnjoinWorkQueue" :ret :u64 :args ((long1 :i64) (long2 :i64)))
(defwin32-stdcall "RtwqUnlockPlatform" :ret :u64 :args ())
(defwin32-stdcall "RtwqUnlockWorkQueue" :ret :u64 :args ((long1 :i64)))
(defwin32-stdcall "RtwqUnregisterPlatformEvents" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "RtwqUnregisterPlatformFromMMCSS" :ret :u64 :args ())
