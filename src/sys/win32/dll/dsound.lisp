;;;; dsound.lisp - dsound.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/dsound/dsound.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "dsound.dll" :path "C:\\Windows\\System32\\dsound.dll")

;;; STUBS (tools/winspec): 14. A stub says its name at its first call and returns 0.
(defwin32-stdcall "DirectSoundCreate" :ordinal 1 :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr)))
(defwin32-stdcall "DirectSoundEnumerateA" :ordinal 2 :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stdcall "DirectSoundEnumerateW" :ordinal 3 :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stdcall "DirectSoundCaptureCreate" :ordinal 6 :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr)))
(defwin32-stdcall "DirectSoundCaptureEnumerateA" :ordinal 7 :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stdcall "DirectSoundCaptureEnumerateW" :ordinal 8 :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stdcall "GetDeviceID" :ordinal 9 :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stdcall "DirectSoundFullDuplexCreate" :ordinal 10 :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr) (ptr4 :addr) (long5 :i64) (long6 :i64) (ptr7 :addr) (ptr8 :addr) (ptr9 :addr) (ptr10 :addr)))
(defwin32-stdcall "DirectSoundCreate8" :ordinal 11 :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr)))
(defwin32-stdcall "DirectSoundCaptureCreate8" :ordinal 12 :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr)))
(defwin32-stdcall "DllCanUnloadNow" :private t :ret :u64 :args ())
(defwin32-stdcall "DllGetClassObject" :private t :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr)))
(defwin32-stdcall "DllRegisterServer" :private t :ret :u64 :args ())
(defwin32-stdcall "DllUnregisterServer" :private t :ret :u64 :args ())
