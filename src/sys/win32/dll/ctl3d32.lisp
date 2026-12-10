;;;; ctl3d32.lisp - ctl3d32.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/ctl3d32/ctl3d32.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "ctl3d32.dll" :path "C:\\Windows\\System32\\ctl3d32.dll")

;;; STUBS (tools/winspec): 25. A stub says its name at its first call and returns 0.
(defwin32-stdcall "Ctl3dGetVer" :ordinal 1 :ret :u64 :args ())
(defwin32-stdcall "Ctl3dSubclassDlg" :ordinal 2 :ret :u64 :args ((long1 :i64) (long2 :i64)))
(defwin32-stdcall "Ctl3dSubclassCtl" :ordinal 3 :ret :u64 :args ((long1 :i64)))
(defwin32-stdcall "Ctl3dCtlColor" :ordinal 4 :ret :u64 :args ((long1 :i64) (long2 :i64)))
(defwin32-stdcall "Ctl3dEnabled" :ordinal 5 :ret :u64 :args ())
(defwin32-stdcall "Ctl3dColorChange" :ordinal 6 :ret :u64 :args ())
(defwin32-stdcall "BtnWndProc3d" :ordinal 7 :ret :u64 :args ((long1 :i64) (long2 :i64) (long3 :i64) (long4 :i64)))
(defwin32-stdcall "EditWndProc3d" :ordinal 8 :ret :u64 :args ((long1 :i64) (long2 :i64) (long3 :i64) (long4 :i64)))
(defwin32-stdcall "ListWndProc3d" :ordinal 9 :ret :u64 :args ((long1 :i64) (long2 :i64) (long3 :i64) (long4 :i64)))
(defwin32-stdcall "ComboWndProc3d" :ordinal 10 :ret :u64 :args ((long1 :i64) (long2 :i64) (long3 :i64) (long4 :i64)))
(defwin32-stdcall "StaticWndProc3d" :ordinal 11 :ret :u64 :args ((long1 :i64) (long2 :i64) (long3 :i64) (long4 :i64)))
(defwin32-stdcall "Ctl3dRegister" :ordinal 12 :ret :u64 :args ((long1 :i64)))
(defwin32-stdcall "Ctl3dUnregister" :ordinal 13 :ret :u64 :args ((long1 :i64)))
(defwin32-stdcall "Ctl3dAutoSubclass" :ordinal 16 :ret :u64 :args ((long1 :i64)))
(defwin32-stdcall "Ctl3dDlgProc" :ordinal 17 :ret :u64 :args ((long1 :i64) (long2 :i64) (long3 :i64) (long4 :i64)))
(defwin32-stdcall "Ctl3dCtlColorEx" :ordinal 18 :ret :u64 :args ((long1 :i64) (long2 :i64) (long3 :i64)))
(defwin32-stub "Ctl3dSetStyle" :ordinal 19)
(defwin32-stdcall "Ctl3dDlgFramePaint" :ordinal 20 :ret :u64 :args ((long1 :i64) (long2 :i64) (long3 :i64) (long4 :i64)))
(defwin32-stdcall "Ctl3dSubclassDlgEx" :ordinal 21 :ret :u64 :args ((long1 :i64) (long2 :i64)))
(defwin32-stdcall "Ctl3dWinIniChange" :ordinal 22 :ret :u64 :args ())
(defwin32-stdcall "Ctl3dIsAutoSubclass" :ordinal 23 :ret :u64 :args ())
(defwin32-stdcall "Ctl3dUnAutoSubclass" :ordinal 24 :ret :u64 :args ())
(defwin32-stdcall "Ctl3dSubclassCtlEx" :ordinal 25 :ret :u64 :args ((long1 :i64) (long2 :i64)))
(defwin32-stdcall "Ctl3dUnsubclassCtl" :ordinal 26 :ret :u64 :args ((long1 :i64)))
(defwin32-stdcall "Ctl3dAutoSubclassEx" :ordinal 27 :ret :u64 :args ((long1 :i64) (long2 :i64)))
