;;;; lz32.lisp - lz32.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/lz32/lz32.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "lz32.dll" :path "C:\\Windows\\System32\\lz32.dll")

;;; STUBS (tools/winspec): 12. A stub says its name at its first call and returns 0.
(defwin32-stdcall "CopyLZFile" :ret :u64 :args ((long1 :i64) (long2 :i64)) :forward "kernel32.CopyLZFile")
(defwin32-stdcall "GetExpandedNameA" :ret :u64 :args ((str1 :addr) (ptr2 :addr)) :forward "kernel32.GetExpandedNameA")
(defwin32-stdcall "GetExpandedNameW" :ret :u64 :args ((wstr1 :addr) (ptr2 :addr)) :forward "kernel32.GetExpandedNameW")
(defwin32-stdcall "LZClose" :ret :u64 :args ((long1 :i64)) :forward "kernel32.LZClose")
(defwin32-stdcall "LZCopy" :ret :u64 :args ((long1 :i64) (long2 :i64)) :forward "kernel32.LZCopy")
(defwin32-stdcall "LZDone" :ret :u64 :args () :forward "kernel32.LZDone")
(defwin32-stdcall "LZInit" :ret :u64 :args ((long1 :i64)) :forward "kernel32.LZInit")
(defwin32-stdcall "LZOpenFileA" :ret :u64 :args ((str1 :addr) (ptr2 :addr) (long3 :i64)) :forward "kernel32.LZOpenFileA")
(defwin32-stdcall "LZOpenFileW" :ret :u64 :args ((wstr1 :addr) (ptr2 :addr) (long3 :i64)) :forward "kernel32.LZOpenFileW")
(defwin32-stdcall "LZRead" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (long3 :i64)) :forward "kernel32.LZRead")
(defwin32-stdcall "LZSeek" :ret :u64 :args ((long1 :i64) (long2 :i64) (long3 :i64)) :forward "kernel32.LZSeek")
(defwin32-stdcall "LZStart" :ret :u64 :args () :forward "kernel32.LZStart")
