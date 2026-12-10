;;;; dciman32.lisp - dciman32.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/dciman32/dciman32.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "dciman32.dll" :path "C:\\Windows\\System32\\dciman32.dll")

;;; STUBS (tools/winspec): 21. A stub says its name at its first call and returns 0.
(defwin32-stub "DCIBeginAccess")
(defwin32-stdcall "DCICloseProvider" :ret :u64 :args ((long1 :i64)))
(defwin32-stub "DCICreateOffscreen")
(defwin32-stub "DCICreateOverlay")
(defwin32-stdcall "DCICreatePrimary" :ret :u64 :args ((long1 :i64) (ptr2 :addr)))
(defwin32-stub "DCIDestroy")
(defwin32-stub "DCIDraw")
(defwin32-stub "DCIEndAccess")
(defwin32-stub "DCIEnum")
(defwin32-stdcall "DCIOpenProvider" :ret :u64 :args ())
(defwin32-stub "DCISetClipList")
(defwin32-stub "DCISetDestination")
(defwin32-stub "DCISetSrcDestClip")
(defwin32-stdcall "DllEntryPoint" :private t :ret :u64 :args ((long1 :i64) (long2 :i64) (ptr3 :addr)))
(defwin32-stub "GetDCRegionData")
(defwin32-stub "GetWindowRegionData")
(defwin32-stub "WinWatchClose")
(defwin32-stub "WinWatchDidStatusChange")
(defwin32-stub "WinWatchGetClipList")
(defwin32-stub "WinWatchNotify")
(defwin32-stub "WinWatchOpen")
