;;;; xinputuap.lisp - xinputuap.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/xinputuap/xinputuap.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "xinputuap.dll" :path "C:\\Windows\\System32\\xinputuap.dll")

;;; STUBS (tools/winspec): 8. A stub says its name at its first call and returns 0.
(defwin32-stdcall "DllMain" :ordinal 1 :private t :ret :u64 :args ((long1 :i64) (long2 :i64) (ptr3 :addr)))
(defwin32-stdcall "XInputEnable" :ordinal 2 :ret :u64 :args ((long1 :i64)))
(defwin32-stub "XInputGetAudioDeviceIds(long" :ordinal 3)
(defwin32-stdcall "XInputGetBatteryInformation" :ordinal 4 :ret :u64 :args ((long1 :i64) (long2 :i64) (ptr3 :addr)))
(defwin32-stdcall "XInputGetCapabilities" :ordinal 5 :ret :u64 :args ((long1 :i64) (long2 :i64) (ptr3 :addr)))
(defwin32-stdcall "XInputGetKeystroke" :ordinal 6 :ret :u64 :args ((long1 :i64) (long2 :i64) (ptr3 :addr)))
(defwin32-stdcall "XInputGetState" :ordinal 7 :ret :u64 :args ((long1 :i64) (ptr2 :addr)))
(defwin32-stdcall "XInputSetState" :ordinal 8 :ret :u64 :args ((long1 :i64) (ptr2 :addr)))
