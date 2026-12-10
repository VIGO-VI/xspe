;;;; normaliz.lisp - normaliz.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/normaliz/normaliz.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "normaliz.dll" :path "C:\\Windows\\System32\\normaliz.dll")

;;; STUBS (tools/winspec): 5. A stub says its name at its first call and returns 0.
(defwin32-stdcall "IdnToAscii" :ret :u64 :args ((long1 :i64) (wstr2 :addr) (long3 :i64) (ptr4 :addr) (long5 :i64)) :forward "kernel32.IdnToAscii")
(defwin32-stdcall "IdnToNameprepUnicode" :ret :u64 :args ((long1 :i64) (wstr2 :addr) (long3 :i64) (ptr4 :addr) (long5 :i64)) :forward "kernel32.IdnToNameprepUnicode")
(defwin32-stdcall "IdnToUnicode" :ret :u64 :args ((long1 :i64) (wstr2 :addr) (long3 :i64) (ptr4 :addr) (long5 :i64)) :forward "kernel32.IdnToUnicode")
(defwin32-stdcall "IsNormalizedString" :ret :u64 :args ((long1 :i64) (wstr2 :addr) (long3 :i64)) :forward "kernel32.IsNormalizedString")
(defwin32-stdcall "NormalizeString" :ret :u64 :args ((long1 :i64) (wstr2 :addr) (long3 :i64) (ptr4 :addr) (long5 :i64)) :forward "kernel32.NormalizeString")
