;;;; d3d10_1.lisp - d3d10_1.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/d3d10_1/d3d10_1.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "d3d10_1.dll" :path "C:\\Windows\\System32\\d3d10_1.dll")

;;; STUBS (tools/winspec): 30. A stub says its name at its first call and returns 0.
(defwin32-stub "RevertToOldImplementation")
(defwin32-stdcall "D3D10CompileEffectFromMemory" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (str3 :addr) (ptr4 :addr) (ptr5 :addr) (long6 :i64) (long7 :i64) (ptr8 :addr) (ptr9 :addr)) :forward "d3d10.D3D10CompileEffectFromMemory")
(defwin32-stdcall "D3D10CompileShader" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (str3 :addr) (ptr4 :addr) (ptr5 :addr) (str6 :addr) (str7 :addr) (long8 :i64) (ptr9 :addr) (ptr10 :addr)) :forward "d3d10.D3D10CompileShader")
(defwin32-stdcall "D3D10CreateBlob" :ret :u64 :args ((long1 :i64) (ptr2 :addr)) :forward "d3d10.D3D10CreateBlob")
(defwin32-stdcall "D3D10CreateDevice1" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr) (long4 :i64) (long5 :i64) (long6 :i64) (ptr7 :addr)))
(defwin32-stdcall "D3D10CreateDeviceAndSwapChain1" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr) (long4 :i64) (long5 :i64) (long6 :i64) (ptr7 :addr) (ptr8 :addr) (ptr9 :addr)))
(defwin32-stdcall "D3D10CreateEffectFromMemory" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (long3 :i64) (ptr4 :addr) (ptr5 :addr) (ptr6 :addr)) :forward "d3d10.D3D10CreateEffectFromMemory")
(defwin32-stdcall "D3D10CreateEffectPoolFromMemory" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (long3 :i64) (ptr4 :addr) (ptr5 :addr)) :forward "d3d10.D3D10CreateEffectPoolFromMemory")
(defwin32-stdcall "D3D10CreateStateBlock" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr)) :forward "d3d10.D3D10CreateStateBlock")
(defwin32-stub "D3D10DisassembleEffect")
(defwin32-stdcall "D3D10DisassembleShader" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (long3 :i64) (ptr4 :addr) (ptr5 :addr)) :forward "d3d10.D3D10DisassembleShader")
(defwin32-stdcall "D3D10GetGeometryShaderProfile" :ret :u64 :args ((ptr1 :addr)) :forward "d3d10.D3D10GetGeometryShaderProfile")
(defwin32-stdcall "D3D10GetInputAndOutputSignatureBlob" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr)) :forward "d3d10.D3D10GetInputAndOutputSignatureBlob")
(defwin32-stdcall "D3D10GetInputSignatureBlob" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr)) :forward "d3d10.D3D10GetInputSignatureBlob")
(defwin32-stdcall "D3D10GetOutputSignatureBlob" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr)) :forward "d3d10.D3D10GetOutputSignatureBlob")
(defwin32-stdcall "D3D10GetPixelShaderProfile" :ret :u64 :args ((ptr1 :addr)) :forward "d3d10.D3D10GetPixelShaderProfile")
(defwin32-stdcall "D3D10GetShaderDebugInfo" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr)) :forward "d3d10.D3D10GetShaderDebugInfo")
(defwin32-stub "D3D10GetVersion")
(defwin32-stdcall "D3D10GetVertexShaderProfile" :ret :u64 :args ((ptr1 :addr)) :forward "d3d10.D3D10GetVertexShaderProfile")
(defwin32-stub "D3D10PreprocessShader")
(defwin32-stdcall "D3D10ReflectShader" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr)) :forward "d3d10.D3D10ReflectShader")
(defwin32-stub "D3D10RegisterLayers")
(defwin32-stdcall "D3D10StateBlockMaskDifference" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr)) :forward "d3d10.D3D10StateBlockMaskDifference")
(defwin32-stdcall "D3D10StateBlockMaskDisableAll" :ret :u64 :args ((ptr1 :addr)) :forward "d3d10.D3D10StateBlockMaskDisableAll")
(defwin32-stdcall "D3D10StateBlockMaskDisableCapture" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (long3 :i64) (long4 :i64)) :forward "d3d10.D3D10StateBlockMaskDisableCapture")
(defwin32-stdcall "D3D10StateBlockMaskEnableAll" :ret :u64 :args ((ptr1 :addr)) :forward "d3d10.D3D10StateBlockMaskEnableAll")
(defwin32-stdcall "D3D10StateBlockMaskEnableCapture" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (long3 :i64) (long4 :i64)) :forward "d3d10.D3D10StateBlockMaskEnableCapture")
(defwin32-stdcall "D3D10StateBlockMaskGetSetting" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (long3 :i64)) :forward "d3d10.D3D10StateBlockMaskGetSetting")
(defwin32-stdcall "D3D10StateBlockMaskIntersect" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr)) :forward "d3d10.D3D10StateBlockMaskIntersect")
(defwin32-stdcall "D3D10StateBlockMaskUnion" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr)) :forward "d3d10.D3D10StateBlockMaskUnion")
