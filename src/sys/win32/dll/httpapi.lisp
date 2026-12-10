;;;; httpapi.lisp - httpapi.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/httpapi/httpapi.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "httpapi.dll" :path "C:\\Windows\\System32\\httpapi.dll")

;;; STUBS (tools/winspec): 37. A stub says its name at its first call and returns 0.
(defwin32-stub "HttpAddFragmentToCache")
(defwin32-stdcall "HttpAddUrl" :ret :u64 :args ((ptr1 :addr) (wstr2 :addr) (ptr3 :addr)))
(defwin32-stdcall "HttpAddUrlToUrlGroup" :ret :u64 :args ((int64-1 :i64) (wstr2 :addr) (int64-3 :i64) (long4 :i64)))
(defwin32-stub "HttpCancelHttpRequest")
(defwin32-stdcall "HttpCloseRequestQueue" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "HttpCloseServerSession" :ret :u64 :args ((int64-1 :i64)))
(defwin32-stdcall "HttpCloseUrlGroup" :ret :u64 :args ((int64-1 :i64)))
(defwin32-stub "HttpControlService")
(defwin32-stdcall "HttpCreateHttpHandle" :ret :u64 :args ((ptr1 :addr) (long2 :i64)))
(defwin32-stdcall "HttpCreateRequestQueue" :ret :u64 :args ((long1 :i64) (wstr2 :addr) (ptr3 :addr) (long4 :i64) (ptr5 :addr)))
(defwin32-stdcall "HttpCreateServerSession" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (long3 :i64)))
(defwin32-stdcall "HttpCreateUrlGroup" :ret :u64 :args ((int64-1 :i64) (ptr2 :addr) (long3 :i64)))
(defwin32-stdcall "HttpDeleteServiceConfiguration" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr) (long4 :i64) (ptr5 :addr)))
(defwin32-stub "HttpFlushResponseCache")
(defwin32-stub "HttpGetCounters")
(defwin32-stdcall "HttpInitialize" :ret :u64 :args ((long1 :i64) (long2 :i64) (ptr3 :addr)))
(defwin32-stub "HttpQueryRequestQueueProperty")
(defwin32-stub "HttpQueryServerSessionProperty")
(defwin32-stdcall "HttpQueryServiceConfiguration" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr) (long4 :i64) (ptr5 :addr) (long6 :i64) (ptr7 :addr) (ptr8 :addr)))
(defwin32-stub "HttpQueryUrlGroupProperty")
(defwin32-stub "HttpReadFragmentFromCache")
(defwin32-stub "HttpReceiveClientCertificate")
(defwin32-stdcall "HttpReceiveHttpRequest" :ret :u64 :args ((ptr1 :addr) (int64-2 :i64) (long3 :i64) (ptr4 :addr) (long5 :i64) (ptr6 :addr) (ptr7 :addr)))
(defwin32-stdcall "HttpReceiveRequestEntityBody" :ret :u64 :args ((ptr1 :addr) (int64-2 :i64) (long3 :i64) (ptr4 :addr) (long5 :i64) (ptr6 :addr) (ptr7 :addr)))
(defwin32-stdcall "HttpRemoveUrl" :ret :u64 :args ((ptr1 :addr) (wstr2 :addr)))
(defwin32-stdcall "HttpRemoveUrlFromUrlGroup" :ret :u64 :args ((int64-1 :i64) (wstr2 :addr) (long3 :i64)))
(defwin32-stdcall "HttpSendHttpResponse" :ret :u64 :args ((ptr1 :addr) (int64-2 :i64) (long3 :i64) (ptr4 :addr) (ptr5 :addr) (ptr6 :addr) (ptr7 :addr) (long8 :i64) (ptr9 :addr) (ptr10 :addr)))
(defwin32-stdcall "HttpSendResponseEntityBody" :ret :u64 :args ((ptr1 :addr) (int64-2 :i64) (long3 :i64) (long4 :i64) (ptr5 :addr) (ptr6 :addr) (ptr7 :addr) (long8 :i64) (ptr9 :addr) (ptr10 :addr)))
(defwin32-stdcall "HttpSetRequestQueueProperty" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr) (long4 :i64) (long5 :i64) (ptr6 :addr)))
(defwin32-stdcall "HttpSetServerSessionProperty" :ret :u64 :args ((int64-1 :i64) (long2 :i64) (ptr3 :addr) (long4 :i64)))
(defwin32-stdcall "HttpSetServiceConfiguration" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr) (long4 :i64) (ptr5 :addr)))
(defwin32-stdcall "HttpSetUrlGroupProperty" :ret :u64 :args ((int64-1 :i64) (long2 :i64) (ptr3 :addr) (long4 :i64)))
(defwin32-stub "HttpShutdownRequestQueue")
(defwin32-stdcall "HttpTerminate" :ret :u64 :args ((long1 :i64) (ptr2 :addr)))
(defwin32-stub "HttpWaitForDemandStart")
(defwin32-stub "HttpWaitForDisconnect")
(defwin32-stub "HttpWaitForDisconnectEx")
