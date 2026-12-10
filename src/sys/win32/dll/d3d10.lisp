;;;; d3d10.lisp - d3d10.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/d3d10/d3d10.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "d3d10.dll" :path "C:\\Windows\\System32\\d3d10.dll")

;;; STUBS (tools/winspec): 29. A stub says its name at its first call and returns 0.
(defwin32-stdcall "D3D10CompileEffectFromMemory" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (str3 :addr) (ptr4 :addr) (ptr5 :addr) (long6 :i64) (long7 :i64) (ptr8 :addr) (ptr9 :addr)))
(defwin32-stdcall "D3D10CompileShader" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (str3 :addr) (ptr4 :addr) (ptr5 :addr) (str6 :addr) (str7 :addr) (long8 :i64) (ptr9 :addr) (ptr10 :addr)))
(defwin32-stdcall "D3D10CreateBlob" :ret :u64 :args ((long1 :i64) (ptr2 :addr)) :forward "d3dcompiler_43.D3DCreateBlob")
(defwin32-stdcall "D3D10CreateDevice" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr) (long4 :i64) (long5 :i64) (ptr6 :addr)))
(defwin32-stdcall "D3D10CreateDeviceAndSwapChain" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr) (long4 :i64) (long5 :i64) (ptr6 :addr) (ptr7 :addr) (ptr8 :addr)))
(defwin32-stdcall "D3D10CreateEffectFromMemory" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (long3 :i64) (ptr4 :addr) (ptr5 :addr) (ptr6 :addr)))
(defwin32-stdcall "D3D10CreateEffectPoolFromMemory" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (long3 :i64) (ptr4 :addr) (ptr5 :addr)))
(defwin32-stdcall "D3D10CreateStateBlock" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr)))
(defwin32-stub "D3D10DisassembleEffect")
(defwin32-stdcall "D3D10DisassembleShader" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (long3 :i64) (ptr4 :addr) (ptr5 :addr)))
(defwin32-stdcall "D3D10GetGeometryShaderProfile" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "D3D10GetInputAndOutputSignatureBlob" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr)) :forward "d3dcompiler_43.D3DGetInputAndOutputSignatureBlob")
(defwin32-stdcall "D3D10GetInputSignatureBlob" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr)) :forward "d3dcompiler_43.D3DGetInputSignatureBlob")
(defwin32-stdcall "D3D10GetOutputSignatureBlob" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr)) :forward "d3dcompiler_43.D3DGetOutputSignatureBlob")
(defwin32-stdcall "D3D10GetPixelShaderProfile" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "D3D10GetShaderDebugInfo" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr)) :forward "d3dcompiler_43.D3DGetDebugInfo")
(defwin32-stub "D3D10GetVersion")
(defwin32-stdcall "D3D10GetVertexShaderProfile" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stub "D3D10PreprocessShader")
(defwin32-stdcall "D3D10ReflectShader" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr)))
(defwin32-stub "D3D10RegisterLayers")
(defwin32-stdcall "D3D10StateBlockMaskDifference" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr)))
(defwin32-stdcall "D3D10StateBlockMaskDisableAll" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "D3D10StateBlockMaskDisableCapture" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (long3 :i64) (long4 :i64)))
(defwin32-stdcall "D3D10StateBlockMaskEnableAll" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "D3D10StateBlockMaskEnableCapture" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (long3 :i64) (long4 :i64)))
(defwin32-stdcall "D3D10StateBlockMaskGetSetting" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (long3 :i64)))
(defwin32-stdcall "D3D10StateBlockMaskIntersect" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr)))
(defwin32-stdcall "D3D10StateBlockMaskUnion" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr)))
