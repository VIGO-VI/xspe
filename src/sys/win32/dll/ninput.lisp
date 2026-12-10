;;;; ninput.lisp - ninput.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/ninput/ninput.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "ninput.dll" :path "C:\\Windows\\System32\\ninput.dll")

;;; STUBS (tools/winspec): 24. A stub says its name at its first call and returns 0.
(defwin32-stub "DefaultInputHandler")
(defwin32-stub "AddPointerInteractionContext")
(defwin32-stub "BufferPointerPacketsInteractionContext")
(defwin32-stdcall "CreateInteractionContext" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "DestroyInteractionContext" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stub "GetCrossSlideParameterInteractionContext")
(defwin32-stub "GetInertiaParameterInteractionContext")
(defwin32-stub "GetInteractionConfigurationInteractionContext")
(defwin32-stub "GetMouseWheelParameterInteractionContext")
(defwin32-stdcall "GetPropertyInteractionContext" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr)))
(defwin32-stub "GetStateInteractionContext")
(defwin32-stub "ProcessBufferedPacketsInteractionContext")
(defwin32-stdcall "ProcessInertiaInteractionContext" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stub "ProcessPointerFramesInteractionContext")
(defwin32-stdcall "RegisterOutputCallbackInteractionContext" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr)))
(defwin32-stub "RemovePointerInteractionContext")
(defwin32-stub "ResetInteractionContext")
(defwin32-stub "SetCrossSlideParametersInteractionContext")
(defwin32-stub "SetInertiaParameterInteractionContext")
(defwin32-stdcall "SetInteractionConfigurationInteractionContext" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr)))
(defwin32-stub "SetMouseWheelParameterInteractionContext")
(defwin32-stub "SetPivotInteractionContext")
(defwin32-stdcall "SetPropertyInteractionContext" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (long3 :i64)))
(defwin32-stub "StopInteractionContext")
