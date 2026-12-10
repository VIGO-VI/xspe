;;;; shfolder.lisp - shfolder.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/shfolder/shfolder.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "shfolder.dll" :path "C:\\Windows\\System32\\shfolder.dll")

;;; STUBS (tools/winspec): 2. A stub says its name at its first call and returns 0.
(defwin32-stdcall "SHGetFolderPathA" :ret :u64 :args ((long1 :i64) (long2 :i64) (long3 :i64) (long4 :i64) (ptr5 :addr)) :forward "shell32.SHGetFolderPathA")
(defwin32-stdcall "SHGetFolderPathW" :ret :u64 :args ((long1 :i64) (long2 :i64) (long3 :i64) (long4 :i64) (ptr5 :addr)) :forward "shell32.SHGetFolderPathW")
