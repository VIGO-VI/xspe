;;;; fltlib.lisp - fltlib.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/fltlib/fltlib.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "fltlib.dll" :path "C:\\Windows\\System32\\fltlib.dll")

;;; STUBS (tools/winspec): 29. A stub says its name at its first call and returns 0.
(defwin32-stub "FilterAttach")
(defwin32-stub "FilterAttachAtAltitude")
(defwin32-stub "FilterClose")
(defwin32-stdcall "FilterConnectCommunicationPort" :ret :u64 :args ((wstr1 :addr) (long2 :i64) (ptr3 :addr) (long4 :i64) (ptr5 :addr) (ptr6 :addr)))
(defwin32-stub "FilterCreate")
(defwin32-stub "FilterDetach")
(defwin32-stdcall "FilterFindClose" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "FilterFindFirst" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (long3 :i64) (ptr4 :addr) (ptr5 :addr)))
(defwin32-stub "FilterFindNext")
(defwin32-stub "FilterGetDosName")
(defwin32-stub "FilterGetInformation")
(defwin32-stub "FilterGetMessage")
(defwin32-stub "FilterInstanceClose")
(defwin32-stub "FilterInstanceCreate")
(defwin32-stub "FilterInstanceFindClose")
(defwin32-stub "FilterInstanceFindFirst")
(defwin32-stub "FilterInstanceFindNext")
(defwin32-stub "FilterInstanceGetInformation")
(defwin32-stdcall "FilterLoad" :ret :u64 :args ((wstr1 :addr)))
(defwin32-stub "FilterReplyMessage")
(defwin32-stub "FilterSendMessage")
(defwin32-stdcall "FilterUnload" :ret :u64 :args ((wstr1 :addr)))
(defwin32-stub "FilterVolumeClose")
(defwin32-stub "FilterVolumeFindClose")
(defwin32-stub "FilterVolumeFindFirst")
(defwin32-stub "FilterVolumeFindNext")
(defwin32-stub "FilterVolumeInstanceFindClose")
(defwin32-stub "FilterVolumeInstanceFindFirst")
(defwin32-stub "FilterVolumeInstanceFindNext")
