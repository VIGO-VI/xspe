;;;; wevtapi.lisp - wevtapi.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/wevtapi/wevtapi.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "wevtapi.dll" :path "C:\\Windows\\System32\\wevtapi.dll")

;;; STUBS (tools/winspec): 46. A stub says its name at its first call and returns 0.
(defwin32-stub "EvtArchiveExportedLog")
(defwin32-stub "EvtCancel")
(defwin32-stub "EvtClearLog")
(defwin32-stdcall "EvtClose" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "EvtCreateBookmark" :ret :u64 :args ((wstr1 :addr)))
(defwin32-stdcall "EvtCreateRenderContext" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (long3 :i64)))
(defwin32-stdcall "EvtExportLog" :ret :u64 :args ((ptr1 :addr) (wstr2 :addr) (wstr3 :addr) (wstr4 :addr) (long5 :i64)))
(defwin32-stub "EvtFormatMessage")
(defwin32-stdcall "EvtGetChannelConfigProperty" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (long3 :i64) (long4 :i64) (ptr5 :addr) (ptr6 :addr)))
(defwin32-stub "EvtGetEventInfo")
(defwin32-stub "EvtGetEventMetadataProperty")
(defwin32-stub "EvtGetExtendedStatus")
(defwin32-stub "EvtGetLogInfo")
(defwin32-stub "EvtGetObjectArrayProperty")
(defwin32-stub "EvtGetObjectArraySize")
(defwin32-stub "EvtGetPublisherMetadataProperty")
(defwin32-stub "EvtGetQueryInfo")
(defwin32-stub "EvtIntAssertConfig")
(defwin32-stub "EvtIntCreateBinXMLFromCustomXML")
(defwin32-stub "EvtIntCreateLocalLogfile")
(defwin32-stub "EvtIntGetClassicLogDisplayName")
(defwin32-stub "EvtIntRenderResourceEventTemplate")
(defwin32-stub "EvtIntReportAuthzEventAndSourceAsync")
(defwin32-stub "EvtIntReportEventAndSourceAsync")
(defwin32-stub "EvtIntRetractConfig")
(defwin32-stub "EvtIntSysprepCleanup")
(defwin32-stub "EvtIntWriteXmlEventToLocalLogfile")
(defwin32-stdcall "EvtNext" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr) (long4 :i64) (long5 :i64) (ptr6 :addr)))
(defwin32-stdcall "EvtNextChannelPath" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr) (ptr4 :addr)))
(defwin32-stub "EvtNextEventMetadata")
(defwin32-stub "EvtNextPublisherId")
(defwin32-stdcall "EvtOpenChannelConfig" :ret :u64 :args ((ptr1 :addr) (wstr2 :addr) (long3 :i64)))
(defwin32-stdcall "EvtOpenChannelEnum" :ret :u64 :args ((ptr1 :addr) (long2 :i64)))
(defwin32-stub "EvtOpenEventMetadataEnum")
(defwin32-stdcall "EvtOpenLog" :ret :u64 :args ((ptr1 :addr) (wstr2 :addr) (long3 :i64)))
(defwin32-stub "EvtOpenPublisherEnum")
(defwin32-stub "EvtOpenPublisherMetadata")
(defwin32-stdcall "EvtOpenSession" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (long3 :i64) (long4 :i64)))
(defwin32-stdcall "EvtQuery" :ret :u64 :args ((ptr1 :addr) (wstr2 :addr) (wstr3 :addr) (long4 :i64)))
(defwin32-stub "EvtRender")
(defwin32-stdcall "EvtSaveChannelConfig" :ret :u64 :args ((ptr1 :addr) (long2 :i64)))
(defwin32-stub "EvtSeek")
(defwin32-stdcall "EvtSetChannelConfigProperty" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (long3 :i64) (ptr4 :addr)))
(defwin32-stub "EvtSetObjectArrayProperty")
(defwin32-stdcall "EvtSubscribe" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (wstr3 :addr) (wstr4 :addr) (ptr5 :addr) (ptr6 :addr) (ptr7 :addr) (long8 :i64)))
(defwin32-stub "EvtUpdateBookmark")
