;;;; rstrtmgr.lisp - rstrtmgr.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/rstrtmgr/rstrtmgr.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "rstrtmgr.dll" :path "C:\\Windows\\System32\\rstrtmgr.dll")

;;; STUBS (tools/winspec): 12. A stub says its name at its first call and returns 0.
(defwin32-stdcall "RmAddFilter" :ret :u64 :args ((long1 :i64) (wstr2 :addr) (ptr3 :addr) (wstr4 :addr) (long5 :i64)))
(defwin32-stub "RmCancelCurrentTask")
(defwin32-stdcall "RmEndSession" :ret :u64 :args ((long1 :i64)))
(defwin32-stub "RmGetFilterList")
(defwin32-stdcall "RmGetList" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (ptr3 :addr) (ptr4 :addr) (ptr5 :addr)))
(defwin32-stub "RmJoinSession")
(defwin32-stdcall "RmRegisterResources" :ret :u64 :args ((long1 :i64) (long2 :i64) (ptr3 :addr) (long4 :i64) (ptr5 :addr) (long6 :i64) (ptr7 :addr)))
(defwin32-stdcall "RmRemoveFilter" :ret :u64 :args ((long1 :i64) (wstr2 :addr) (ptr3 :addr) (wstr4 :addr)))
(defwin32-stub "RmReserveHeap")
(defwin32-stdcall "RmRestart" :ret :u64 :args ((long1 :i64) (long2 :i64) (ptr3 :addr)))
(defwin32-stdcall "RmShutdown" :ret :u64 :args ((long1 :i64) (long2 :i64) (ptr3 :addr)))
(defwin32-stdcall "RmStartSession" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr)))
