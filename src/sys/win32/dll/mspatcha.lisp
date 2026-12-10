;;;; mspatcha.lisp - mspatcha.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/mspatcha/mspatcha.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "mspatcha.dll" :path "C:\\Windows\\System32\\mspatcha.dll")

;;; STUBS (tools/winspec): 16. A stub says its name at its first call and returns 0.
(defwin32-stdcall "ApplyPatchToFileA" :ret :u64 :args ((str1 :addr) (str2 :addr) (str3 :addr) (long4 :i64)))
(defwin32-stdcall "ApplyPatchToFileByBuffers" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr) (long4 :i64) (ptr5 :addr) (long6 :i64) (ptr7 :addr) (ptr8 :addr) (long9 :i64) (ptr10 :addr) (ptr11 :addr)))
(defwin32-stdcall "ApplyPatchToFileByHandles" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr) (long4 :i64)))
(defwin32-stdcall "ApplyPatchToFileByHandlesEx" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr) (long4 :i64) (ptr5 :addr) (ptr6 :addr)))
(defwin32-stdcall "ApplyPatchToFileExA" :ret :u64 :args ((str1 :addr) (str2 :addr) (str3 :addr) (long4 :i64) (ptr5 :addr) (ptr6 :addr)))
(defwin32-stdcall "ApplyPatchToFileExW" :ret :u64 :args ((wstr1 :addr) (wstr2 :addr) (wstr3 :addr) (long4 :i64) (ptr5 :addr) (ptr6 :addr)))
(defwin32-stdcall "ApplyPatchToFileW" :ret :u64 :args ((wstr1 :addr) (wstr2 :addr) (wstr3 :addr) (long4 :i64)))
(defwin32-stdcall "GetFilePatchSignatureA" :ret :u64 :args ((str1 :addr) (long2 :i64) (ptr3 :addr) (long4 :i64) (ptr5 :addr) (long6 :i64) (ptr7 :addr) (long8 :i64) (ptr9 :addr)))
(defwin32-stdcall "GetFilePatchSignatureByBuffer" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (long3 :i64) (ptr4 :addr) (long5 :i64) (ptr6 :addr) (long7 :i64) (ptr8 :addr) (long9 :i64) (ptr10 :addr)))
(defwin32-stdcall "GetFilePatchSignatureByHandle" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr) (long4 :i64) (ptr5 :addr) (long6 :i64) (ptr7 :addr) (long8 :i64) (ptr9 :addr)))
(defwin32-stdcall "GetFilePatchSignatureW" :ret :u64 :args ((wstr1 :addr) (long2 :i64) (ptr3 :addr) (long4 :i64) (ptr5 :addr) (long6 :i64) (ptr7 :addr) (long8 :i64) (ptr9 :addr)))
(defwin32-stdcall "NormalizeFileForPatchSignature" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (long3 :i64) (ptr4 :addr) (long5 :i64) (long6 :i64) (long7 :i64) (ptr8 :addr) (long9 :i64) (ptr10 :addr)))
(defwin32-stdcall "TestApplyPatchToFileA" :ret :u64 :args ((str1 :addr) (str2 :addr) (long3 :i64)))
(defwin32-stdcall "TestApplyPatchToFileByBuffers" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr) (long4 :i64) (ptr5 :addr) (long6 :i64)))
(defwin32-stdcall "TestApplyPatchToFileByHandles" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (long3 :i64)))
(defwin32-stdcall "TestApplyPatchToFileW" :ret :u64 :args ((wstr1 :addr) (wstr2 :addr) (long3 :i64)))
