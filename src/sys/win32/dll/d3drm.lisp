;;;; d3drm.lisp - d3drm.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/d3drm/d3drm.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "d3drm.dll" :path "C:\\Windows\\System32\\d3drm.dll")

;;; STUBS (tools/winspec): 23. A stub says its name at its first call and returns 0.
(defwin32-stdcall "D3DRMColorGetAlpha" :ret :u64 :args ((long1 :i64)))
(defwin32-stdcall "D3DRMColorGetBlue" :ret :u64 :args ((long1 :i64)))
(defwin32-stdcall "D3DRMColorGetGreen" :ret :u64 :args ((long1 :i64)))
(defwin32-stdcall "D3DRMColorGetRed" :ret :u64 :args ((long1 :i64)))
(defwin32-stdcall "D3DRMCreateColorRGB" :ret :u64 :args ((float1 :f32) (float2 :f32) (float3 :f32)))
(defwin32-stdcall "D3DRMCreateColorRGBA" :ret :u64 :args ((float1 :f32) (float2 :f32) (float3 :f32) (float4 :f32)))
(defwin32-stdcall "D3DRMMatrixFromQuaternion" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stdcall "D3DRMQuaternionFromRotation" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (float3 :f32)))
(defwin32-stdcall "D3DRMQuaternionMultiply" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr)))
(defwin32-stdcall "D3DRMQuaternionSlerp" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr) (float4 :f32)))
(defwin32-stdcall "D3DRMVectorAdd" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr)))
(defwin32-stdcall "D3DRMVectorCrossProduct" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr)))
(defwin32-stdcall "D3DRMVectorDotProduct" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stdcall "D3DRMVectorModulus" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "D3DRMVectorNormalize" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "D3DRMVectorRandom" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "D3DRMVectorReflect" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr)))
(defwin32-stdcall "D3DRMVectorRotate" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr) (float4 :f32)))
(defwin32-stdcall "D3DRMVectorScale" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (float3 :f32)))
(defwin32-stdcall "D3DRMVectorSubtract" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr)))
(defwin32-stdcall "Direct3DRMCreate" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "DllCanUnloadNow" :private t :ret :u64 :args ())
(defwin32-stdcall "DllGetClassObject" :private t :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr)))
