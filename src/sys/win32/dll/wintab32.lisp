;;;; wintab32.lisp - wintab32.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/wintab32/wintab32.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "wintab32.dll" :path "C:\\Windows\\System32\\wintab32.dll")

;;; STUBS (tools/winspec): 44. A stub says its name at its first call and returns 0.
(defwin32-stdcall "WTInfoA" :ordinal 20 :ret :u64 :args ((long1 :i64) (long2 :i64) (ptr3 :addr)))
(defwin32-stdcall "WTOpenA" :ordinal 21 :ret :u64 :args ((long1 :i64) (ptr2 :addr) (long3 :i64)))
(defwin32-stdcall "WTClose" :ordinal 22 :ret :u64 :args ((long1 :i64)))
(defwin32-stdcall "WTPacketsGet" :ordinal 23 :ret :u64 :args ((long1 :i64) (long2 :i64) (ptr3 :addr)))
(defwin32-stdcall "WTPacket" :ordinal 24 :ret :u64 :args ((long1 :i64) (long2 :i64) (ptr3 :addr)))
(defwin32-stdcall "WTEnable" :ordinal 40 :ret :u64 :args ((long1 :i64) (long2 :i64)))
(defwin32-stdcall "WTOverlap" :ordinal 41 :ret :u64 :args ((long1 :i64) (long2 :i64)))
(defwin32-stdcall "WTConfig" :ordinal 60 :ret :u64 :args ((long1 :i64) (long2 :i64)))
(defwin32-stdcall "WTGetA" :ordinal 61 :ret :u64 :args ((long1 :i64) (ptr2 :addr)))
(defwin32-stdcall "WTSetA" :ordinal 62 :ret :u64 :args ((long1 :i64) (ptr2 :addr)))
(defwin32-stdcall "WTExtGet" :ordinal 63 :ret :u64 :args ((long1 :i64) (long2 :i64) (ptr3 :addr)))
(defwin32-stdcall "WTExtSet" :ordinal 64 :ret :u64 :args ((long1 :i64) (long2 :i64) (ptr3 :addr)))
(defwin32-stdcall "WTSave" :ordinal 65 :ret :u64 :args ((long1 :i64) (ptr2 :addr)))
(defwin32-stdcall "WTRestore" :ordinal 66 :ret :u64 :args ((long1 :i64) (ptr2 :addr) (long3 :i64)))
(defwin32-stdcall "WTPacketsPeek" :ordinal 80 :ret :u64 :args ((long1 :i64) (long2 :i64) (ptr3 :addr)))
(defwin32-stdcall "WTDataGet" :ordinal 81 :ret :u64 :args ((long1 :i64) (long2 :i64) (long3 :i64) (long4 :i64) (ptr5 :addr) (ptr6 :addr)))
(defwin32-stdcall "WTDataPeek" :ordinal 82 :ret :u64 :args ((long1 :i64) (long2 :i64) (long3 :i64) (long4 :i64) (ptr5 :addr) (ptr6 :addr)))
(defwin32-stdcall "WTQueueSizeGet" :ordinal 84 :ret :u64 :args ((long1 :i64)))
(defwin32-stdcall "WTQueueSizeSet" :ordinal 85 :ret :u64 :args ((long1 :i64) (long2 :i64)))
(defwin32-stdcall "WTMgrOpen" :ordinal 100 :ret :u64 :args ((long1 :i64) (long2 :i64)))
(defwin32-stdcall "WTMgrClose" :ordinal 101 :ret :u64 :args ((long1 :i64)))
(defwin32-stdcall "WTMgrContextEnum" :ordinal 120 :ret :u64 :args ((long1 :i64) (ptr2 :addr) (long3 :i64)))
(defwin32-stdcall "WTMgrContextOwner" :ordinal 121 :ret :u64 :args ((long1 :i64) (long2 :i64)))
(defwin32-stdcall "WTMgrDefContext" :ordinal 122 :ret :u64 :args ((long1 :i64) (long2 :i64)))
(defwin32-stdcall "WTMgrDeviceConfig" :ordinal 140 :ret :u64 :args ((long1 :i64) (long2 :i64) (long3 :i64)))
(defwin32-stdcall "WTMgrExt" :ordinal 180 :ret :u64 :args ((long1 :i64) (long2 :i64) (ptr3 :addr)))
(defwin32-stdcall "WTMgrCsrEnable" :ordinal 181 :ret :u64 :args ((long1 :i64) (long2 :i64) (long3 :i64)))
(defwin32-stdcall "WTMgrCsrButtonMap" :ordinal 182 :ret :u64 :args ((long1 :i64) (long2 :i64) (ptr3 :addr) (ptr4 :addr)))
(defwin32-stdcall "WTMgrCsrPressureBtnMarks" :ordinal 183 :ret :u64 :args ((long1 :i64) (long2 :i64) (long3 :i64) (long4 :i64)))
(defwin32-stdcall "WTMgrCsrPressureResponse" :ordinal 184 :ret :u64 :args ((long1 :i64) (long2 :i64) (ptr3 :addr) (ptr4 :addr)))
(defwin32-stdcall "WTMgrCsrExt" :ordinal 185 :ret :u64 :args ((long1 :i64) (long2 :i64) (long3 :i64) (ptr4 :addr)))
(defwin32-stdcall "WTQueuePacketsEx" :ordinal 200 :ret :u64 :args ((long1 :i64) (ptr2 :addr) (ptr3 :addr)))
(defwin32-stdcall "WTMgrCsrPressureBtnMarksEx" :ordinal 201 :ret :u64 :args ((long1 :i64) (long2 :i64) (ptr3 :addr) (ptr4 :addr)))
(defwin32-stdcall "WTMgrConfigReplaceExA" :ordinal 202 :ret :u64 :args ((long1 :i64) (long2 :i64) (str3 :addr) (str4 :addr)))
(defwin32-stdcall "WTMgrPacketHookExA" :ordinal 203 :ret :u64 :args ((long1 :i64) (long2 :i64) (str3 :addr) (str4 :addr)))
(defwin32-stdcall "WTMgrPacketUnhook" :ordinal 204 :ret :u64 :args ((long1 :i64)))
(defwin32-stdcall "WTMgrPacketHookNext" :ordinal 205 :ret :u64 :args ((long1 :i64) (long2 :i64) (long3 :i64) (long4 :i64)))
(defwin32-stdcall "WTMgrDefContextEx" :ordinal 206 :ret :u64 :args ((long1 :i64) (long2 :i64) (long3 :i64)))
(defwin32-stdcall "WTInfoW" :ordinal 1020 :ret :u64 :args ((long1 :i64) (long2 :i64) (ptr3 :addr)))
(defwin32-stdcall "WTOpenW" :ordinal 1021 :ret :u64 :args ((long1 :i64) (ptr2 :addr) (long3 :i64)))
(defwin32-stdcall "WTGetW" :ordinal 1061 :ret :u64 :args ((long1 :i64) (ptr2 :addr)))
(defwin32-stdcall "WTSetW" :ordinal 1062 :ret :u64 :args ((long1 :i64) (ptr2 :addr)))
(defwin32-stdcall "WTMgrConfigReplaceExW" :ordinal 1202 :ret :u64 :args ((long1 :i64) (long2 :i64) (wstr3 :addr) (str4 :addr)))
(defwin32-stdcall "WTMgrPacketHookExW" :ordinal 1203 :ret :u64 :args ((long1 :i64) (long2 :i64) (wstr3 :addr) (str4 :addr)))
