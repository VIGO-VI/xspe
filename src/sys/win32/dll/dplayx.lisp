;;;; dplayx.lisp - dplayx.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/dplayx/dplayx.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "dplayx.dll" :path "C:\\Windows\\System32\\dplayx.dll")

;;; STUBS (tools/winspec): 11. A stub says its name at its first call and returns 0.
(defwin32-stdcall "DirectPlayCreate" :ordinal 1 :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr)))
(defwin32-stdcall "DirectPlayEnumerateA" :ordinal 2 :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stdcall "DirectPlayEnumerateW" :ordinal 3 :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stdcall "DirectPlayLobbyCreateA" :ordinal 4 :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr) (ptr4 :addr) (long5 :i64)))
(defwin32-stdcall "DirectPlayLobbyCreateW" :ordinal 5 :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr) (ptr4 :addr) (long5 :i64)))
(defwin32-extern "gdwDPlaySPRefCount" :ordinal 6)
(defwin32-stdcall "DirectPlayEnumerate" :ordinal 9 :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stdcall "DllCanUnloadNow" :private t :ret :u64 :args ())
(defwin32-stdcall "DllGetClassObject" :private t :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr)))
(defwin32-stdcall "DllRegisterServer" :private t :ret :u64 :args ())
(defwin32-stdcall "DllUnregisterServer" :private t :ret :u64 :args ())
