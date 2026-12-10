;;;; qwave.lisp - qwave.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/qwave/qwave.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "qwave.dll" :path "C:\\Windows\\System32\\qwave.dll")

;;; STUBS (tools/winspec): 14. A stub says its name at its first call and returns 0.
(defwin32-stub "QDLHPathDiagnostics")
(defwin32-stub "QDLHStartDiagnosingPath")
(defwin32-stdcall "QOSAddSocketToFlow" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr) (long4 :i64) (long5 :i64) (ptr6 :addr)))
(defwin32-stub "QOSCancel")
(defwin32-stdcall "QOSCloseHandle" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "QOSCreateHandle" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stub "QOSEnumerateFlows")
(defwin32-stub "QOSNotifyFlow")
(defwin32-stub "QOSQueryFlow")
(defwin32-stub "QOSRemoveSocketFromFlow")
(defwin32-stub "QOSSetFlow")
(defwin32-stub "QOSStartTrackingClient")
(defwin32-stub "QOSStopTrackingClient")
(defwin32-stub "ServiceMain")
