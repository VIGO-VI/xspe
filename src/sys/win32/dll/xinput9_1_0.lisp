;;;; xinput9_1_0.lisp - xinput9_1_0.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/xinput9_1_0/xinput9_1_0.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "xinput9_1_0.dll" :path "C:\\Windows\\System32\\xinput9_1_0.dll")

;;; STUBS (tools/winspec): 4. A stub says its name at its first call and returns 0.
(defwin32-stdcall "XInputGetCapabilities" :ret :u64 :args ((long1 :i64) (long2 :i64) (ptr3 :addr)))
(defwin32-stdcall "XInputGetDSoundAudioDeviceGuids" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (ptr3 :addr)))
(defwin32-stdcall "XInputSetState" :ret :u64 :args ((long1 :i64) (ptr2 :addr)))
(defwin32-stdcall "XInputGetState" :ret :u64 :args ((long1 :i64) (ptr2 :addr)))
