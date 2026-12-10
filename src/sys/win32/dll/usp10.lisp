;;;; usp10.lisp - usp10.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/usp10/usp10.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "usp10.dll" :path "C:\\Windows\\System32\\usp10.dll")

;;; STUBS (tools/winspec): 44. A stub says its name at its first call and returns 0.
(defwin32-stdcall "LpkPresent" :ret :u64 :args () :forward "gdi32.LpkPresent")
(defwin32-stdcall "ScriptApplyDigitSubstitution" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr)) :forward "gdi32.ScriptApplyDigitSubstitution")
(defwin32-stdcall "ScriptApplyLogicalWidth" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (long3 :i64) (ptr4 :addr) (ptr5 :addr) (ptr6 :addr) (ptr7 :addr) (ptr8 :addr) (ptr9 :addr)) :forward "gdi32.ScriptApplyLogicalWidth")
(defwin32-stdcall "ScriptBreak" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr) (ptr4 :addr)) :forward "gdi32.ScriptBreak")
(defwin32-stdcall "ScriptCPtoX" :ret :u64 :args ((long1 :i64) (long2 :i64) (long3 :i64) (long4 :i64) (ptr5 :addr) (ptr6 :addr) (ptr7 :addr) (ptr8 :addr) (ptr9 :addr)) :forward "gdi32.ScriptCPtoX")
(defwin32-stdcall "ScriptCacheGetHeight" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr)) :forward "gdi32.ScriptCacheGetHeight")
(defwin32-stdcall "ScriptFreeCache" :ret :u64 :args ((ptr1 :addr)) :forward "gdi32.ScriptFreeCache")
(defwin32-stdcall "ScriptGetCMap" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr) (long4 :i64) (long5 :i64) (ptr6 :addr)) :forward "gdi32.ScriptGetCMap")
(defwin32-stdcall "ScriptGetFontAlternateGlyphs" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (ptr3 :addr) (long4 :i64) (long5 :i64) (long6 :i64) (long7 :i64) (long8 :i64) (ptr9 :addr) (ptr10 :addr)) :forward "gdi32.ScriptGetFontAlternateGlyphs")
(defwin32-stdcall "ScriptGetFontFeatureTags" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (ptr3 :addr) (long4 :i64) (long5 :i64) (long6 :i64) (ptr7 :addr) (ptr8 :addr)) :forward "gdi32.ScriptGetFontFeatureTags")
(defwin32-stdcall "ScriptGetFontLanguageTags" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (ptr3 :addr) (long4 :i64) (long5 :i64) (ptr6 :addr) (ptr7 :addr)) :forward "gdi32.ScriptGetFontLanguageTags")
(defwin32-stdcall "ScriptGetFontProperties" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (ptr3 :addr)) :forward "gdi32.ScriptGetFontProperties")
(defwin32-stdcall "ScriptGetFontScriptTags" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (ptr3 :addr) (long4 :i64) (ptr5 :addr) (ptr6 :addr)) :forward "gdi32.ScriptGetFontScriptTags")
(defwin32-stdcall "ScriptGetGlyphABCWidth" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (long3 :i64) (ptr4 :addr)) :forward "gdi32.ScriptGetGlyphABCWidth")
(defwin32-stdcall "ScriptGetLogicalWidths" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (long3 :i64) (ptr4 :addr) (ptr5 :addr) (ptr6 :addr) (ptr7 :addr)) :forward "gdi32.ScriptGetLogicalWidths")
(defwin32-stdcall "ScriptGetProperties" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)) :forward "gdi32.ScriptGetProperties")
(defwin32-stdcall "ScriptIsComplex" :ret :u64 :args ((wstr1 :addr) (long2 :i64) (long3 :i64)) :forward "gdi32.ScriptIsComplex")
(defwin32-stdcall "ScriptItemize" :ret :u64 :args ((wstr1 :addr) (long2 :i64) (long3 :i64) (ptr4 :addr) (ptr5 :addr) (ptr6 :addr) (ptr7 :addr)) :forward "gdi32.ScriptItemize")
(defwin32-stdcall "ScriptItemizeOpenType" :ret :u64 :args ((wstr1 :addr) (long2 :i64) (long3 :i64) (ptr4 :addr) (ptr5 :addr) (ptr6 :addr) (ptr7 :addr) (ptr8 :addr)) :forward "gdi32.ScriptItemizeOpenType")
(defwin32-stdcall "ScriptJustify" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (long3 :i64) (long4 :i64) (long5 :i64) (ptr6 :addr)) :forward "gdi32.ScriptJustify")
(defwin32-stdcall "ScriptLayout" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (ptr3 :addr) (ptr4 :addr)) :forward "gdi32.ScriptLayout")
(defwin32-stdcall "ScriptPlace" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr) (long4 :i64) (ptr5 :addr) (ptr6 :addr) (ptr7 :addr) (ptr8 :addr) (ptr9 :addr)) :forward "gdi32.ScriptPlace")
(defwin32-stdcall "ScriptPlaceOpenType" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr) (long4 :i64) (long5 :i64) (ptr6 :addr) (ptr7 :addr) (long8 :i64) (wstr9 :addr) (ptr10 :addr) (ptr11 :addr) (long12 :i64) (ptr13 :addr) (ptr14 :addr) (long15 :i64) (ptr16 :addr) (ptr17 :addr) (ptr18 :addr)) :forward "gdi32.ScriptPlaceOpenType")
(defwin32-stdcall "ScriptPositionSingleGlyph" :ret :u64 :args () :forward "gdi32.ScriptPositionSingleGlyph")
(defwin32-stdcall "ScriptRecordDigitSubstitution" :ret :u64 :args ((long1 :i64) (ptr2 :addr)) :forward "gdi32.ScriptRecordDigitSubstitution")
(defwin32-stdcall "ScriptShape" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr) (long4 :i64) (long5 :i64) (ptr6 :addr) (ptr7 :addr) (ptr8 :addr) (ptr9 :addr) (ptr10 :addr)) :forward "gdi32.ScriptShape")
(defwin32-stdcall "ScriptShapeOpenType" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr) (long4 :i64) (long5 :i64) (ptr6 :addr) (ptr7 :addr) (long8 :i64) (wstr9 :addr) (long10 :i64) (long11 :i64) (ptr12 :addr) (ptr13 :addr) (ptr14 :addr) (ptr15 :addr) (ptr16 :addr)) :forward "gdi32.ScriptShapeOpenType")
(defwin32-stdcall "ScriptStringAnalyse" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (long3 :i64) (long4 :i64) (long5 :i64) (long6 :i64) (long7 :i64) (ptr8 :addr) (ptr9 :addr) (ptr10 :addr) (ptr11 :addr) (ptr12 :addr) (ptr13 :addr)) :forward "gdi32.ScriptStringAnalyse")
(defwin32-stdcall "ScriptStringCPtoX" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (long3 :i64) (ptr4 :addr)) :forward "gdi32.ScriptStringCPtoX")
(defwin32-stdcall "ScriptStringFree" :ret :u64 :args ((ptr1 :addr)) :forward "gdi32.ScriptStringFree")
(defwin32-stdcall "ScriptStringGetLogicalWidths" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)) :forward "gdi32.ScriptStringGetLogicalWidths")
(defwin32-stdcall "ScriptStringGetOrder" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)) :forward "gdi32.ScriptStringGetOrder")
(defwin32-stdcall "ScriptStringOut" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (long3 :i64) (long4 :i64) (ptr5 :addr) (long6 :i64) (long7 :i64) (long8 :i64)) :forward "gdi32.ScriptStringOut")
(defwin32-stdcall "ScriptStringValidate" :ret :u64 :args ((ptr1 :addr)) :forward "gdi32.ScriptStringValidate")
(defwin32-stdcall "ScriptStringXtoCP" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr) (ptr4 :addr)) :forward "gdi32.ScriptStringXtoCP")
(defwin32-stdcall "ScriptString_pLogAttr" :ret :u64 :args ((ptr1 :addr)) :forward "gdi32.ScriptString_pLogAttr")
(defwin32-stdcall "ScriptString_pSize" :ret :u64 :args ((ptr1 :addr)) :forward "gdi32.ScriptString_pSize")
(defwin32-stdcall "ScriptString_pcOutChars" :ret :u64 :args ((ptr1 :addr)) :forward "gdi32.ScriptString_pcOutChars")
(defwin32-stdcall "ScriptSubstituteSingleGlyph" :ret :u64 :args () :forward "gdi32.ScriptSubstituteSingleGlyph")
(defwin32-stdcall "ScriptTextOut" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (long3 :i64) (long4 :i64) (long5 :i64) (ptr6 :addr) (ptr7 :addr) (ptr8 :addr) (long9 :i64) (ptr10 :addr) (long11 :i64) (ptr12 :addr) (ptr13 :addr) (ptr14 :addr)) :forward "gdi32.ScriptTextOut")
(defwin32-stdcall "ScriptXtoCP" :ret :u64 :args ((long1 :i64) (long2 :i64) (long3 :i64) (ptr4 :addr) (ptr5 :addr) (ptr6 :addr) (ptr7 :addr) (ptr8 :addr) (ptr9 :addr)) :forward "gdi32.ScriptXtoCP")
(defwin32-stdcall "UspAllocCache" :ret :u64 :args () :forward "gdi32.UspAllocCache")
(defwin32-stdcall "UspAllocTemp" :ret :u64 :args () :forward "gdi32.UspAllocTemp")
(defwin32-stdcall "UspFreeMem" :ret :u64 :args () :forward "gdi32.UspFreeMem")
