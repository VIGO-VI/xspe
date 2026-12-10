;;;; d3d9.lisp - d3d9.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/d3d9/d3d9.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "d3d9.dll" :path "C:\\Windows\\System32\\d3d9.dll")

;;; STUBS (tools/winspec): 15. A stub says its name at its first call and returns 0.
(defwin32-stdcall "Direct3DShaderValidatorCreate9" :ret :u64 :args ())
(defwin32-stub "PSGPError")
(defwin32-stub "PSGPSampleTexture")
(defwin32-stdcall "D3DPERF_BeginEvent" :ret :u64 :args ((long1 :i64) (wstr2 :addr)))
(defwin32-stdcall "D3DPERF_EndEvent" :ret :u64 :args ())
(defwin32-stdcall "D3DPERF_GetStatus" :ret :u64 :args ())
(defwin32-stdcall "D3DPERF_QueryRepeatFrame" :ret :u64 :args ())
(defwin32-stdcall "D3DPERF_SetMarker" :ret :u64 :args ((long1 :i64) (wstr2 :addr)))
(defwin32-stdcall "D3DPERF_SetOptions" :ret :u64 :args ((long1 :i64)))
(defwin32-stdcall "D3DPERF_SetRegion" :ret :u64 :args ((long1 :i64) (wstr2 :addr)))
(defwin32-stub "DebugSetLevel")
(defwin32-stdcall "DebugSetMute" :ret :u64 :args ())
(defwin32-stdcall "Direct3DCreate9" :ret :u64 :args ((long1 :i64)))
(defwin32-stdcall "Direct3DCreate9Ex" :ret :u64 :args ((long1 :i64) (ptr2 :addr)))
(defwin32-stdcall "Direct3DCreate9On12" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (long3 :i64)))
