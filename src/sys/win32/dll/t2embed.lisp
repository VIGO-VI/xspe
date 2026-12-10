;;;; t2embed.lisp - t2embed.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/t2embed/t2embed.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "t2embed.dll" :path "C:\\Windows\\System32\\t2embed.dll")

;;; STUBS (tools/winspec): 25. A stub says its name at its first call and returns 0.
(defwin32-stub "TTCharToUnicode")
(defwin32-stdcall "TTDeleteEmbeddedFont" :ret :u64 :args ((long1 :i64) (long2 :i64) (ptr3 :addr)))
(defwin32-stdcall "TTEmbedFont" :ret :u64 :args ((long1 :i64) (long2 :i64) (long3 :i64) (ptr4 :addr) (ptr5 :addr) (ptr6 :addr) (ptr7 :addr) (ptr8 :addr) (long9 :i64) (long10 :i64) (ptr11 :addr)))
(defwin32-stub "TTEmbedFontFromFileA")
(defwin32-stub "TTEnableEmbeddingForFacename")
(defwin32-stub "TTGetEmbeddedFontInfo")
(defwin32-stdcall "TTGetEmbeddingType" :ret :u64 :args ((long1 :i64) (ptr2 :addr)))
(defwin32-stdcall "TTIsEmbeddingEnabled" :ret :u64 :args ((long1 :i64) (ptr2 :addr)))
(defwin32-stdcall "TTIsEmbeddingEnabledForFacename" :ret :u64 :args ((str1 :addr) (ptr2 :addr)))
(defwin32-stdcall "TTLoadEmbeddedFont" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr) (long4 :i64) (ptr5 :addr) (ptr6 :addr) (ptr7 :addr) (wstr8 :addr) (str9 :addr) (ptr10 :addr)))
(defwin32-stub "TTRunValidationTests")
(defwin32-stub "_TTCharToUnicode@24")
(defwin32-stub "_TTDeleteEmbeddedFont@12")
(defwin32-stdcall "_TTEmbedFont@44" :ret :u64 :args ((long1 :i64) (long2 :i64) (long3 :i64) (ptr4 :addr) (ptr5 :addr) (ptr6 :addr) (ptr7 :addr) (ptr8 :addr) (long9 :i64) (long10 :i64) (ptr11 :addr)))
(defwin32-stub "_TTEmbedFontFromFileA@52")
(defwin32-stub "_TTEnableEmbeddingForFacename@8")
(defwin32-stub "_TTGetEmbeddedFontInfo@28")
(defwin32-stdcall "_TTGetEmbeddingType@8" :ret :u64 :args ((long1 :i64) (ptr2 :addr)))
(defwin32-stdcall "_TTIsEmbeddingEnabled@8" :ret :u64 :args ((long1 :i64) (ptr2 :addr)))
(defwin32-stdcall "_TTIsEmbeddingEnabledForFacename@8" :ret :u64 :args ((str1 :addr) (ptr2 :addr)))
(defwin32-stdcall "_TTLoadEmbeddedFont@40" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr) (long4 :i64) (ptr5 :addr) (ptr6 :addr) (ptr7 :addr) (wstr8 :addr) (str9 :addr) (ptr10 :addr)))
(defwin32-stub "_TTRunValidationTests@8")
(defwin32-stub "TTEmbedFontEx")
(defwin32-stub "TTRunValidationTestsEx")
(defwin32-stub "TTGetNewFontName")
