;;;; d2d1.lisp - d2d1.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/d2d1/d2d1.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "d2d1.dll" :path "C:\\Windows\\System32\\d2d1.dll")

;;; STUBS (tools/winspec): 12. A stub says its name at its first call and returns 0.
(defwin32-stdcall "D2D1CreateFactory" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (ptr3 :addr) (ptr4 :addr)))
(defwin32-stdcall "D2D1MakeRotateMatrix" :ret :u64 :args ((float1 :f32) (float2 :f32) (float3 :f32) (ptr4 :addr)))
(defwin32-stdcall "D2D1MakeSkewMatrix" :ret :u64 :args ((float1 :f32) (float2 :f32) (float3 :f32) (float4 :f32) (ptr5 :addr)))
(defwin32-stdcall "D2D1IsMatrixInvertible" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "D2D1InvertMatrix" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "D2D1ConvertColorSpace" :ret :u64 :args ((long1 :i64) (long2 :i64) (ptr3 :addr)))
(defwin32-stdcall "D2D1CreateDevice" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr)))
(defwin32-stdcall "D2D1CreateDeviceContext" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr)))
(defwin32-stdcall "D2D1SinCos" :ret :u64 :args ((float1 :f32) (ptr2 :addr) (ptr3 :addr)))
(defwin32-stdcall "D2D1Tan" :ret :u64 :args ((float1 :f32)))
(defwin32-stdcall "D2D1Vec3Length" :ret :u64 :args ((float1 :f32) (float2 :f32) (float3 :f32)))
(defwin32-stdcall "D2D1ComputeMaximumScaleFactor" :ret :u64 :args ((ptr1 :addr)))
