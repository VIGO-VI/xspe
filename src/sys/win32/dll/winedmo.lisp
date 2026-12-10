;;;; winedmo.lisp - winedmo.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/winedmo/winedmo.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "winedmo.dll" :path "C:\\Windows\\System32\\winedmo.dll")

;;; STUBS (tools/winspec): 8. A stub says its name at its first call and returns 0.
(defwin32-cdecl "winedmo_demuxer_check" :ret :u64 :args ((str1 :addr)))
(defwin32-cdecl "winedmo_demuxer_create" :ret :u64 :args ((wstr1 :addr) (ptr2 :addr) (int64-3 :i64) (ptr4 :addr) (ptr5 :addr) (ptr6 :addr) (ptr7 :addr)))
(defwin32-cdecl "winedmo_demuxer_destroy" :ret :u64 :args ((ptr1 :addr)))
(defwin32-cdecl "winedmo_demuxer_read" :ret :u64 :args ((int64-1 :i64) (ptr2 :addr) (ptr3 :addr) (ptr4 :addr)))
(defwin32-cdecl "winedmo_demuxer_seek" :ret :u64 :args ((int64-1 :i64) (int64-2 :i64)))
(defwin32-cdecl "winedmo_demuxer_stream_lang" :ret :u64 :args ((int64-1 :i64) (long2 :i64) (ptr3 :addr) (long4 :i64)))
(defwin32-cdecl "winedmo_demuxer_stream_name" :ret :u64 :args ((int64-1 :i64) (long2 :i64) (ptr3 :addr) (long4 :i64)))
(defwin32-cdecl "winedmo_demuxer_stream_type" :ret :u64 :args ((int64-1 :i64) (long2 :i64) (ptr3 :addr) (ptr4 :addr)))
