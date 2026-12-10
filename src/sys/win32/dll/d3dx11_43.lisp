;;;; d3dx11_43.lisp - d3dx11_43.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/d3dx11_43/d3dx11_43.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "d3dx11_43.dll" :path "C:\\Windows\\System32\\d3dx11_43.dll")

;;; STUBS (tools/winspec): 44. A stub says its name at its first call and returns 0.
(defwin32-stdcall "D3DX11CheckVersion" :ret :u64 :args ((long1 :i64) (long2 :i64)))
(defwin32-stdcall "D3DX11CompileFromFileA" :ret :u64 :args ((str1 :addr) (ptr2 :addr) (ptr3 :addr) (str4 :addr) (str5 :addr) (long6 :i64) (long7 :i64) (ptr8 :addr) (ptr9 :addr) (ptr10 :addr) (ptr11 :addr)))
(defwin32-stdcall "D3DX11CompileFromFileW" :ret :u64 :args ((wstr1 :addr) (ptr2 :addr) (ptr3 :addr) (str4 :addr) (str5 :addr) (long6 :i64) (long7 :i64) (ptr8 :addr) (ptr9 :addr) (ptr10 :addr) (ptr11 :addr)))
(defwin32-stdcall "D3DX11CompileFromMemory" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (str3 :addr) (ptr4 :addr) (ptr5 :addr) (str6 :addr) (str7 :addr) (long8 :i64) (long9 :i64) (ptr10 :addr) (ptr11 :addr) (ptr12 :addr) (ptr13 :addr)))
(defwin32-stub "D3DX11CompileFromResourceA")
(defwin32-stub "D3DX11CompileFromResourceW")
(defwin32-stub "D3DX11ComputeNormalMap")
(defwin32-stub "D3DX11CreateAsyncCompilerProcessor")
(defwin32-stdcall "D3DX11CreateAsyncFileLoaderA" :ret :u64 :args ((str1 :addr) (ptr2 :addr)))
(defwin32-stdcall "D3DX11CreateAsyncFileLoaderW" :ret :u64 :args ((wstr1 :addr) (ptr2 :addr)))
(defwin32-stdcall "D3DX11CreateAsyncMemoryLoader" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr)))
(defwin32-stdcall "D3DX11CreateAsyncResourceLoaderA" :ret :u64 :args ((long1 :i64) (str2 :addr) (ptr3 :addr)))
(defwin32-stdcall "D3DX11CreateAsyncResourceLoaderW" :ret :u64 :args ((long1 :i64) (wstr2 :addr) (ptr3 :addr)))
(defwin32-stub "D3DX11CreateAsyncShaderPreprocessProcessor")
(defwin32-stdcall "D3DX11CreateAsyncShaderResourceViewProcessor" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr)))
(defwin32-stdcall "D3DX11CreateAsyncTextureInfoProcessor" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stdcall "D3DX11CreateAsyncTextureProcessor" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr)))
(defwin32-stdcall "D3DX11CreateShaderResourceViewFromFileA" :ret :u64 :args ((ptr1 :addr) (str2 :addr) (ptr3 :addr) (ptr4 :addr) (ptr5 :addr) (ptr6 :addr)))
(defwin32-stdcall "D3DX11CreateShaderResourceViewFromFileW" :ret :u64 :args ((ptr1 :addr) (wstr2 :addr) (ptr3 :addr) (ptr4 :addr) (ptr5 :addr) (ptr6 :addr)))
(defwin32-stdcall "D3DX11CreateShaderResourceViewFromMemory" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (long3 :i64) (ptr4 :addr) (ptr5 :addr) (ptr6 :addr) (ptr7 :addr)))
(defwin32-stdcall "D3DX11CreateShaderResourceViewFromResourceA" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (str3 :addr) (ptr4 :addr) (ptr5 :addr) (ptr6 :addr) (ptr7 :addr)))
(defwin32-stdcall "D3DX11CreateShaderResourceViewFromResourceW" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (wstr3 :addr) (ptr4 :addr) (ptr5 :addr) (ptr6 :addr) (ptr7 :addr)))
(defwin32-stdcall "D3DX11CreateTextureFromFileA" :ret :u64 :args ((ptr1 :addr) (str2 :addr) (ptr3 :addr) (ptr4 :addr) (ptr5 :addr) (ptr6 :addr)))
(defwin32-stdcall "D3DX11CreateTextureFromFileW" :ret :u64 :args ((ptr1 :addr) (wstr2 :addr) (ptr3 :addr) (ptr4 :addr) (ptr5 :addr) (ptr6 :addr)))
(defwin32-stdcall "D3DX11CreateTextureFromMemory" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (long3 :i64) (ptr4 :addr) (ptr5 :addr) (ptr6 :addr) (ptr7 :addr)))
(defwin32-stdcall "D3DX11CreateTextureFromResourceA" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (str3 :addr) (ptr4 :addr) (ptr5 :addr) (ptr6 :addr) (ptr7 :addr)))
(defwin32-stdcall "D3DX11CreateTextureFromResourceW" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (wstr3 :addr) (ptr4 :addr) (ptr5 :addr) (ptr6 :addr) (ptr7 :addr)))
(defwin32-stdcall "D3DX11CreateThreadPump" :ret :u64 :args ((long1 :i64) (long2 :i64) (ptr3 :addr)))
(defwin32-stdcall "D3DX11FilterTexture" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (long3 :i64) (long4 :i64)))
(defwin32-stdcall "D3DX11GetImageInfoFromFileA" :ret :u64 :args ((str1 :addr) (ptr2 :addr) (ptr3 :addr) (ptr4 :addr)))
(defwin32-stdcall "D3DX11GetImageInfoFromFileW" :ret :u64 :args ((wstr1 :addr) (ptr2 :addr) (ptr3 :addr) (ptr4 :addr)))
(defwin32-stdcall "D3DX11GetImageInfoFromMemory" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr) (ptr4 :addr) (ptr5 :addr)))
(defwin32-stdcall "D3DX11GetImageInfoFromResourceA" :ret :u64 :args ((long1 :i64) (str2 :addr) (ptr3 :addr) (ptr4 :addr) (ptr5 :addr)))
(defwin32-stdcall "D3DX11GetImageInfoFromResourceW" :ret :u64 :args ((long1 :i64) (wstr2 :addr) (ptr3 :addr) (ptr4 :addr) (ptr5 :addr)))
(defwin32-stdcall "D3DX11LoadTextureFromTexture" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr) (ptr4 :addr)))
(defwin32-stub "D3DX11PreprocessShaderFromFileA")
(defwin32-stub "D3DX11PreprocessShaderFromFileW")
(defwin32-stub "D3DX11PreprocessShaderFromMemory")
(defwin32-stub "D3DX11PreprocessShaderFromResourceA")
(defwin32-stub "D3DX11PreprocessShaderFromResourceW")
(defwin32-stub "D3DX11SHProjectCubeMap")
(defwin32-stdcall "D3DX11SaveTextureToFileA" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (long3 :i64) (str4 :addr)))
(defwin32-stdcall "D3DX11SaveTextureToFileW" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (long3 :i64) (wstr4 :addr)))
(defwin32-stdcall "D3DX11SaveTextureToMemory" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (long3 :i64) (ptr4 :addr) (long5 :i64)))
