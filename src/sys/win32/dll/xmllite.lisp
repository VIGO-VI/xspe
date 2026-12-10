;;;; xmllite.lisp - xmllite.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/xmllite/xmllite.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "xmllite.dll" :path "C:\\Windows\\System32\\xmllite.dll")

;;; STUBS (tools/winspec): 6. A stub says its name at its first call and returns 0.
(defwin32-stdcall "CreateXmlReader" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr)))
(defwin32-stdcall "CreateXmlReaderInputWithEncodingCodePage" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (long3 :i64) (long4 :i64) (wstr5 :addr) (ptr6 :addr)))
(defwin32-stdcall "CreateXmlReaderInputWithEncodingName" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (wstr3 :addr) (long4 :i64) (wstr5 :addr) (ptr6 :addr)))
(defwin32-stdcall "CreateXmlWriter" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr)))
(defwin32-stdcall "CreateXmlWriterOutputWithEncodingCodePage" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (long3 :i64) (ptr4 :addr)))
(defwin32-stdcall "CreateXmlWriterOutputWithEncodingName" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (wstr3 :addr) (ptr4 :addr)))
