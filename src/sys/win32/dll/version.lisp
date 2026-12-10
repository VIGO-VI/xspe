;;;; version.lisp - version.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/version/version.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "version.dll" :path "C:\\Windows\\System32\\version.dll")

;;; STUBS (tools/winspec): 16. A stub says its name at its first call and returns 0.
(defwin32-stdcall "GetFileVersionInfoA" :ret :u64 :args ((str1 :addr) (long2 :i64) (long3 :i64) (ptr4 :addr)))
(defwin32-stdcall "GetFileVersionInfoExA" :ret :u64 :args ((long1 :i64) (str2 :addr) (long3 :i64) (long4 :i64) (ptr5 :addr)))
(defwin32-stdcall "GetFileVersionInfoExW" :ret :u64 :args ((long1 :i64) (wstr2 :addr) (long3 :i64) (long4 :i64) (ptr5 :addr)))
(defwin32-stdcall "GetFileVersionInfoSizeA" :ret :u64 :args ((str1 :addr) (ptr2 :addr)))
(defwin32-stdcall "GetFileVersionInfoSizeExA" :ret :u64 :args ((long1 :i64) (str2 :addr) (ptr3 :addr)))
(defwin32-stdcall "GetFileVersionInfoSizeExW" :ret :u64 :args ((long1 :i64) (wstr2 :addr) (ptr3 :addr)))
(defwin32-stdcall "GetFileVersionInfoSizeW" :ret :u64 :args ((wstr1 :addr) (ptr2 :addr)))
(defwin32-stdcall "GetFileVersionInfoW" :ret :u64 :args ((wstr1 :addr) (long2 :i64) (long3 :i64) (ptr4 :addr)))
(defwin32-stdcall "VerFindFileA" :ret :u64 :args ((long1 :i64) (str2 :addr) (str3 :addr) (str4 :addr) (ptr5 :addr) (ptr6 :addr) (ptr7 :addr) (ptr8 :addr)))
(defwin32-stdcall "VerFindFileW" :ret :u64 :args ((long1 :i64) (wstr2 :addr) (wstr3 :addr) (wstr4 :addr) (ptr5 :addr) (ptr6 :addr) (ptr7 :addr) (ptr8 :addr)))
(defwin32-stdcall "VerInstallFileA" :ret :u64 :args ((long1 :i64) (str2 :addr) (str3 :addr) (str4 :addr) (str5 :addr) (str6 :addr) (ptr7 :addr) (ptr8 :addr)))
(defwin32-stdcall "VerInstallFileW" :ret :u64 :args ((long1 :i64) (wstr2 :addr) (wstr3 :addr) (wstr4 :addr) (wstr5 :addr) (wstr6 :addr) (ptr7 :addr) (ptr8 :addr)))
(defwin32-stdcall "VerLanguageNameA" :ret :u64 :args ((long1 :i64) (str2 :addr) (long3 :i64)) :forward "kernel32.VerLanguageNameA")
(defwin32-stdcall "VerLanguageNameW" :ret :u64 :args ((long1 :i64) (wstr2 :addr) (long3 :i64)) :forward "kernel32.VerLanguageNameW")
(defwin32-stdcall "VerQueryValueA" :ret :u64 :args ((ptr1 :addr) (str2 :addr) (ptr3 :addr) (ptr4 :addr)))
(defwin32-stdcall "VerQueryValueW" :ret :u64 :args ((ptr1 :addr) (wstr2 :addr) (ptr3 :addr) (ptr4 :addr)))
