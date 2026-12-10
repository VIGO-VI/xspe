;;;; msacm32.lisp - msacm32.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/msacm32/msacm32.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "msacm32.dll" :path "C:\\Windows\\System32\\msacm32.dll")

;;; STUBS (tools/winspec): 44. A stub says its name at its first call and returns 0.
(defwin32-stdcall "acmDriverAddA" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (long3 :i64) (long4 :i64) (long5 :i64)))
(defwin32-stdcall "acmDriverAddW" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (long3 :i64) (long4 :i64) (long5 :i64)))
(defwin32-stdcall "acmDriverClose" :ret :u64 :args ((long1 :i64) (long2 :i64)))
(defwin32-stdcall "acmDriverDetailsA" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (long3 :i64)))
(defwin32-stdcall "acmDriverDetailsW" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (long3 :i64)))
(defwin32-stdcall "acmDriverEnum" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (long3 :i64)))
(defwin32-stdcall "acmDriverID" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (long3 :i64)))
(defwin32-stdcall "acmDriverMessage" :ret :u64 :args ((long1 :i64) (long2 :i64) (long3 :i64) (long4 :i64)))
(defwin32-stdcall "acmDriverOpen" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (long3 :i64)))
(defwin32-stdcall "acmDriverPriority" :ret :u64 :args ((long1 :i64) (long2 :i64) (long3 :i64)))
(defwin32-stdcall "acmDriverRemove" :ret :u64 :args ((long1 :i64) (long2 :i64)))
(defwin32-stdcall "acmFilterChooseA" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "acmFilterChooseW" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "acmFilterDetailsA" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (long3 :i64)))
(defwin32-stdcall "acmFilterDetailsW" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (long3 :i64)))
(defwin32-stdcall "acmFilterEnumA" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (ptr3 :addr) (long4 :i64) (long5 :i64)))
(defwin32-stdcall "acmFilterEnumW" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (ptr3 :addr) (long4 :i64) (long5 :i64)))
(defwin32-stdcall "acmFilterTagDetailsA" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (long3 :i64)))
(defwin32-stdcall "acmFilterTagDetailsW" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (long3 :i64)))
(defwin32-stdcall "acmFilterTagEnumA" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (ptr3 :addr) (long4 :i64) (long5 :i64)))
(defwin32-stdcall "acmFilterTagEnumW" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (ptr3 :addr) (long4 :i64) (long5 :i64)))
(defwin32-stdcall "acmFormatChooseA" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "acmFormatChooseW" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "acmFormatDetailsA" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (long3 :i64)))
(defwin32-stdcall "acmFormatDetailsW" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (long3 :i64)))
(defwin32-stdcall "acmFormatEnumA" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (ptr3 :addr) (long4 :i64) (long5 :i64)))
(defwin32-stdcall "acmFormatEnumW" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (ptr3 :addr) (long4 :i64) (long5 :i64)))
(defwin32-stdcall "acmFormatSuggest" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (ptr3 :addr) (long4 :i64) (long5 :i64)))
(defwin32-stdcall "acmFormatTagDetailsA" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (long3 :i64)))
(defwin32-stdcall "acmFormatTagDetailsW" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (long3 :i64)))
(defwin32-stdcall "acmFormatTagEnumA" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (ptr3 :addr) (long4 :i64) (long5 :i64)))
(defwin32-stdcall "acmFormatTagEnumW" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (ptr3 :addr) (long4 :i64) (long5 :i64)))
(defwin32-stdcall "acmGetVersion" :ret :u64 :args ())
(defwin32-stub "acmMessage32")
(defwin32-stdcall "acmMetrics" :ret :u64 :args ((long1 :i64) (long2 :i64) (ptr3 :addr)))
(defwin32-stdcall "acmStreamClose" :ret :u64 :args ((long1 :i64) (long2 :i64)))
(defwin32-stdcall "acmStreamConvert" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (long3 :i64)))
(defwin32-stdcall "acmStreamMessage" :ret :u64 :args ((long1 :i64) (long2 :i64) (long3 :i64) (long4 :i64)))
(defwin32-stdcall "acmStreamOpen" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr) (ptr4 :addr) (ptr5 :addr) (long6 :i64) (long7 :i64) (long8 :i64)))
(defwin32-stdcall "acmStreamPrepareHeader" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (long3 :i64)))
(defwin32-stdcall "acmStreamReset" :ret :u64 :args ((long1 :i64) (long2 :i64)))
(defwin32-stdcall "acmStreamSize" :ret :u64 :args ((long1 :i64) (long2 :i64) (ptr3 :addr) (long4 :i64)))
(defwin32-stdcall "acmStreamUnprepareHeader" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (long3 :i64)))
(defwin32-stdcall "DriverProc" :private t :ret :u64 :args ((long1 :i64) (long2 :i64) (long3 :i64) (long4 :i64) (long5 :i64)))
