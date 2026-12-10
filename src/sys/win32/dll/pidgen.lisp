;;;; pidgen.lisp - pidgen.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/pidgen/pidgen.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "pidgen.dll" :path "C:\\Windows\\System32\\pidgen.dll")

;;; STUBS (tools/winspec): 7. A stub says its name at its first call and returns 0.
(defwin32-stub "PIDGenA")
(defwin32-stub "PIDGenW")
(defwin32-stdcall "PIDGenSimpA" :ret :u64 :args ((str1 :addr) (long2 :i64) (long3 :i64) (long4 :i64) (long5 :i64) (long6 :i64) (long7 :i64) (long8 :i64) (long9 :i64)))
(defwin32-stdcall "PIDGenSimpW" :ret :u64 :args ((wstr1 :addr) (long2 :i64) (long3 :i64) (long4 :i64) (long5 :i64) (long6 :i64) (long7 :i64) (long8 :i64) (long9 :i64)))
(defwin32-stub "SetupPIDGenA")
(defwin32-stub "SetupPIDGenW")
(defwin32-stub "VerifyPIDSequenceW")
