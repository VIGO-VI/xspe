;;;; wsdapi.lisp - wsdapi.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/wsdapi/wsdapi.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "wsdapi.dll" :path "C:\\Windows\\System32\\wsdapi.dll")

;;; STUBS (tools/winspec): 45. A stub says its name at its first call and returns 0.
(defwin32-stub "WSDAddFirewallCheck")
(defwin32-stub "WSDCancelNetworkChangeNotify")
(defwin32-stub "WSDCopyNameList")
(defwin32-stub "WSDNotifyNetworkChange")
(defwin32-stub "WSDRemoveFirewallCheck")
(defwin32-stub "WSDXMLCompareNames")
(defwin32-stdcall "WSDAllocateLinkedMemory" :ret :u64 :args ((ptr1 :addr) (long2 :i64)))
(defwin32-stdcall "WSDAttachLinkedMemory" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stub "WSDCompareEndpoints")
(defwin32-stub "WSDCopyEndpoint")
(defwin32-stub "WSDCreateDeviceHost2")
(defwin32-stub "WSDCreateDeviceHost")
(defwin32-stub "WSDCreateDeviceHostAdvanced")
(defwin32-stub "WSDCreateDeviceProxy2")
(defwin32-stub "WSDCreateDeviceProxy")
(defwin32-stub "WSDCreateDeviceProxyAdvanced")
(defwin32-stub "WSDCreateDiscoveryProvider2")
(defwin32-stdcall "WSDCreateDiscoveryProvider" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stub "WSDCreateDiscoveryPublisher2")
(defwin32-stdcall "WSDCreateDiscoveryPublisher" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stub "WSDCreateHttpAddress")
(defwin32-stub "WSDCreateHttpMessageParameters")
(defwin32-stub "WSDCreateHttpTransport")
(defwin32-stub "WSDCreateMetadataAgent")
(defwin32-stub "WSDCreateOutboundAttachment")
(defwin32-stdcall "WSDCreateUdpAddress" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "WSDCreateUdpMessageParameters" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stub "WSDCreateUdpTransport")
(defwin32-stdcall "WSDDetachLinkedMemory" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "WSDFreeLinkedMemory" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stub "WSDGenerateFault")
(defwin32-stub "WSDGenerateFaultEx")
(defwin32-stub "WSDGenerateRandomDelay")
(defwin32-stub "WSDGetConfigurationOption")
(defwin32-stub "WSDProcessFault")
(defwin32-stub "WSDSetConfigurationOption")
(defwin32-stub "WSDUriDecode")
(defwin32-stub "WSDUriEncode")
(defwin32-stdcall "WSDXMLAddChild" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stdcall "WSDXMLAddSibling" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stdcall "WSDXMLBuildAnyForSingleElement" :ret :u64 :args ((ptr1 :addr) (wstr2 :addr) (ptr3 :addr)))
(defwin32-stdcall "WSDXMLCleanupElement" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "WSDXMLCreateContext" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stub "WSDXMLGetNameFromBuiltinNamespace")
(defwin32-stdcall "WSDXMLGetValueFromAny" :ret :u64 :args ((wstr1 :addr) (wstr2 :addr) (ptr3 :addr) (ptr4 :addr)))
