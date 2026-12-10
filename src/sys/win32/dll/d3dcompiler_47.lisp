;;;; d3dcompiler_47.lisp - d3dcompiler_47.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/d3dcompiler_47/d3dcompiler_47.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "d3dcompiler_47.dll" :path "C:\\Windows\\System32\\d3dcompiler_47.dll")

;;; STUBS (tools/winspec): 29. A stub says its name at its first call and returns 0.
(defwin32-stdcall "D3DAssemble" :private t :ret :u64 :args ((ptr1 :addr) (long2 :i64) (str3 :addr) (ptr4 :addr) (ptr5 :addr) (long6 :i64) (ptr7 :addr) (ptr8 :addr)))
(defwin32-stdcall "D3DCompile" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (str3 :addr) (ptr4 :addr) (ptr5 :addr) (str6 :addr) (str7 :addr) (long8 :i64) (long9 :i64) (ptr10 :addr) (ptr11 :addr)))
(defwin32-stdcall "D3DCompile2" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (str3 :addr) (ptr4 :addr) (ptr5 :addr) (str6 :addr) (str7 :addr) (long8 :i64) (long9 :i64) (long10 :i64) (ptr11 :addr) (long12 :i64) (ptr13 :addr) (ptr14 :addr)))
(defwin32-stdcall "D3DCompileFromFile" :ret :u64 :args ((wstr1 :addr) (ptr2 :addr) (ptr3 :addr) (str4 :addr) (str5 :addr) (long6 :i64) (long7 :i64) (ptr8 :addr) (ptr9 :addr)))
(defwin32-stub "D3DCompressShaders")
(defwin32-stdcall "D3DCreateBlob" :ret :u64 :args ((long1 :i64) (ptr2 :addr)))
(defwin32-stdcall "D3DCreateFunctionLinkingGraph" :ret :u64 :args ((long1 :i64) (ptr2 :addr)))
(defwin32-stdcall "D3DCreateLinker" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stub "D3DDecompressShaders")
(defwin32-stdcall "D3DDisassemble" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (long3 :i64) (ptr4 :addr) (ptr5 :addr)))
(defwin32-stub "D3DDisassemble10Effect(ptr")
(defwin32-stub "D3DDisassemble11Trace")
(defwin32-stub "D3DDisassembleRegion")
(defwin32-stdcall "D3DGetBlobPart" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (long3 :i64) (long4 :i64) (ptr5 :addr)))
(defwin32-stdcall "D3DGetDebugInfo" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr)))
(defwin32-stdcall "D3DGetInputAndOutputSignatureBlob" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr)))
(defwin32-stdcall "D3DGetInputSignatureBlob" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr)))
(defwin32-stdcall "D3DGetOutputSignatureBlob" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr)))
(defwin32-stub "D3DGetTraceInstructionOffsets")
(defwin32-stdcall "D3DLoadModule" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr)))
(defwin32-stdcall "D3DPreprocess" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (str3 :addr) (ptr4 :addr) (ptr5 :addr) (ptr6 :addr) (ptr7 :addr)))
(defwin32-stdcall "D3DReadFileToBlob" :ret :u64 :args ((wstr1 :addr) (ptr2 :addr)))
(defwin32-stdcall "D3DReflect" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr) (ptr4 :addr)))
(defwin32-stub "D3DReflectLibrary")
(defwin32-stub "D3DReturnFailure1")
(defwin32-stub "D3DSetBlobPart")
(defwin32-stdcall "D3DStripShader" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (long3 :i64) (ptr4 :addr)))
(defwin32-stdcall "D3DWriteBlobToFile" :ret :u64 :args ((ptr1 :addr) (wstr2 :addr) (long3 :i64)))
(defwin32-stub "DebugSetMute")
