;;;; authz.lisp - authz.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/authz/authz.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "authz.dll" :path "C:\\Windows\\System32\\authz.dll")

;;; STUBS (tools/winspec): 42. A stub says its name at its first call and returns 0.
(defwin32-stdcall "AuthzAccessCheck" :ret :u64 :args ((long1 :i64) (long2 :i64) (ptr3 :addr) (long4 :i64) (ptr5 :addr) (ptr6 :addr) (long7 :i64) (ptr8 :addr) (ptr9 :addr)))
(defwin32-stub "AuthzAddSidsToContext")
(defwin32-stub "AuthzCachedAccessCheck")
(defwin32-stub "AuthzEnumerateSecurityEventSources")
(defwin32-stub "AuthzEvaluateSacl")
(defwin32-stub "AuthzFreeAuditEvent")
(defwin32-stdcall "AuthzFreeContext" :ret :u64 :args ((long1 :i64)))
(defwin32-stub "AuthzFreeHandle")
(defwin32-stdcall "AuthzFreeResourceManager" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stub "AuthzGetInformationFromContext")
(defwin32-stub "AuthzInitializeContextFromAuthzContext")
(defwin32-stdcall "AuthzInitializeContextFromSid" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (long3 :i64) (ptr4 :addr) (int64-5 :i64) (ptr6 :addr) (ptr7 :addr)))
(defwin32-stdcall "AuthzInitializeContextFromToken" :ret :u64 :args ((long1 :i64) (long2 :i64) (long3 :i64) (ptr4 :addr) (int64-5 :i64) (ptr6 :addr) (ptr7 :addr)))
(defwin32-stub "AuthzInitializeObjectAccessAuditEvent")
(defwin32-stub "AuthzInitializeObjectAccessAuditEvent2")
(defwin32-stdcall "AuthzInitializeResourceManager" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (ptr3 :addr) (ptr4 :addr) (wstr5 :addr) (ptr6 :addr)))
(defwin32-stdcall "AuthzInstallSecurityEventSource" :ret :u64 :args ((long1 :i64) (ptr2 :addr)))
(defwin32-stub "AuthzOpenObjectAudit")
(defwin32-stub "AuthzRegisterSecurityEventSource")
(defwin32-stub "AuthzReportSecurityEvent")
(defwin32-stub "AuthzReportSecurityEventFromParams")
(defwin32-stub "AuthzUninstallSecurityEventSource")
(defwin32-stub "AuthzUnregisterSecurityEventSource")
(defwin32-stub "AuthziAllocateAuditParams")
(defwin32-stub "AuthziCheckContextMembership")
(defwin32-stub "AuthziFreeAuditEventType")
(defwin32-stub "AuthziFreeAuditParams")
(defwin32-stub "AuthziFreeAuditQueue")
(defwin32-stub "AuthziGenerateAdminAlertAuditW")
(defwin32-stub "AuthziInitializeAuditEvent")
(defwin32-stub "AuthziInitializeAuditEventType")
(defwin32-stub "AuthziInitializeAuditParams")
(defwin32-stub "AuthziInitializeAuditParamsFromArray")
(defwin32-stub "AuthziInitializeAuditParamsWithRM")
(defwin32-stub "AuthziInitializeAuditQueue")
(defwin32-stub "AuthziInitializeContextFromSid")
(defwin32-stub "AuthziLogAuditEvent")
(defwin32-stub "AuthziModifyAuditEvent2")
(defwin32-stub "AuthziModifyAuditEvent")
(defwin32-stub "AuthziModifyAuditEventType")
(defwin32-stub "AuthziModifyAuditQueue")
(defwin32-stub "AuthziSourceAudit")
