;;;; wmi.lisp - wmi.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/wmi/wmi.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "wmi.dll" :path "C:\\Windows\\System32\\wmi.dll")

;;; STUBS (tools/winspec): 45. A stub says its name at its first call and returns 0.
(defwin32-stdcall "CloseTrace" :ret :u64 :args ((int64-1 :i64)) :forward "advapi32.CloseTrace")
(defwin32-stdcall "ControlTraceA" :ret :u64 :args ((int64-1 :i64) (str2 :addr) (ptr3 :addr) (long4 :i64)) :forward "advapi32.ControlTraceA")
(defwin32-stdcall "ControlTraceW" :ret :u64 :args ((int64-1 :i64) (wstr2 :addr) (ptr3 :addr) (long4 :i64)) :forward "advapi32.ControlTraceW")
(defwin32-stdcall "CreateTraceInstanceId" :ret :u64 :args ((long1 :i64) (ptr2 :addr)) :forward "advapi32.CreateTraceInstanceId")
(defwin32-stdcall "EnableTrace" :ret :u64 :args ((long1 :i64) (long2 :i64) (long3 :i64) (ptr4 :addr) (int64-5 :i64)) :forward "advapi32.EnableTrace")
(defwin32-stdcall "GetTraceEnableFlags" :ret :u64 :args ((int64-1 :i64)) :forward "advapi32.GetTraceEnableFlags")
(defwin32-stdcall "GetTraceEnableLevel" :ret :u64 :args ((int64-1 :i64)) :forward "advapi32.GetTraceEnableLevel")
(defwin32-stdcall "GetTraceLoggerHandle" :ret :u64 :args ((ptr1 :addr)) :forward "advapi32.GetTraceLoggerHandle")
(defwin32-stdcall "OpenTraceA" :ret :u64 :args ((ptr1 :addr)) :forward "advapi32.OpenTraceA")
(defwin32-stdcall "OpenTraceW" :ret :u64 :args ((ptr1 :addr)) :forward "advapi32.OpenTraceW")
(defwin32-stdcall "ProcessTrace" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr) (ptr4 :addr)) :forward "advapi32.ProcessTrace")
(defwin32-stdcall "QueryAllTracesA" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr)) :forward "advapi32.QueryAllTracesA")
(defwin32-stdcall "QueryAllTracesW" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr)) :forward "advapi32.QueryAllTracesW")
(defwin32-stdcall "RegisterTraceGuidsA" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr) (long4 :i64) (ptr5 :addr) (str6 :addr) (str7 :addr) (ptr8 :addr)) :forward "advapi32.RegisterTraceGuidsA")
(defwin32-stdcall "RegisterTraceGuidsW" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr) (long4 :i64) (ptr5 :addr) (wstr6 :addr) (wstr7 :addr) (ptr8 :addr)) :forward "advapi32.RegisterTraceGuidsW")
(defwin32-stdcall "RemoveTraceCallback" :ret :u64 :args ((ptr1 :addr)) :forward "advapi32.RemoveTraceCallback")
(defwin32-stdcall "SetTraceCallback" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)) :forward "advapi32.SetTraceCallback")
(defwin32-stdcall "StartTraceA" :ret :u64 :args ((ptr1 :addr) (str2 :addr) (ptr3 :addr)) :forward "advapi32.StartTraceA")
(defwin32-stdcall "StartTraceW" :ret :u64 :args ((ptr1 :addr) (wstr2 :addr) (ptr3 :addr)) :forward "advapi32.StartTraceW")
(defwin32-stdcall "TraceEvent" :ret :u64 :args ((int64-1 :i64) (ptr2 :addr)) :forward "advapi32.TraceEvent")
(defwin32-stdcall "TraceEventInstance" :ret :u64 :args ((int64-1 :i64) (ptr2 :addr) (ptr3 :addr) (ptr4 :addr)) :forward "advapi32.TraceEventInstance")
(defwin32-stdcall "UnregisterTraceGuids" :ret :u64 :args ((int64-1 :i64)) :forward "advapi32.UnregisterTraceGuids")
(defwin32-stdcall "WmiCloseBlock" :ret :u64 :args () :forward "advapi32.WmiCloseBlock")
(defwin32-stdcall "WmiDevInstToInstanceNameA" :ret :u64 :args () :forward "advapi32.WmiDevInstToInstanceNameA")
(defwin32-stdcall "WmiDevInstToInstanceNameW" :ret :u64 :args () :forward "advapi32.WmiDevInstToInstanceNameW")
(defwin32-stdcall "WmiEnumerateGuids" :ret :u64 :args () :forward "advapi32.WmiEnumerateGuids")
(defwin32-stdcall "WmiExecuteMethodA" :ret :u64 :args () :forward "advapi32.WmiExecuteMethodA")
(defwin32-stdcall "WmiExecuteMethodW" :ret :u64 :args () :forward "advapi32.WmiExecuteMethodW")
(defwin32-stdcall "WmiFileHandleToInstanceNameA" :ret :u64 :args () :forward "advapi32.WmiFileHandleToInstanceNameA")
(defwin32-stdcall "WmiFileHandleToInstanceNameW" :ret :u64 :args () :forward "advapi32.WmiFileHandleToInstanceNameW")
(defwin32-stdcall "WmiFreeBuffer" :ret :u64 :args () :forward "advapi32.WmiFreeBuffer")
(defwin32-stdcall "WmiMofEnumerateResourcesA" :ret :u64 :args () :forward "advapi32.WmiMofEnumerateResourcesA")
(defwin32-stdcall "WmiMofEnumerateResourcesW" :ret :u64 :args () :forward "advapi32.WmiMofEnumerateResourcesW")
(defwin32-stdcall "WmiNotificationRegistrationA" :ret :u64 :args () :forward "advapi32.WmiNotificationRegistrationA")
(defwin32-stdcall "WmiNotificationRegistrationW" :ret :u64 :args () :forward "advapi32.WmiNotificationRegistrationW")
(defwin32-stdcall "WmiOpenBlock" :ret :u64 :args () :forward "advapi32.WmiOpenBlock")
(defwin32-stdcall "WmiQueryAllDataA" :ret :u64 :args () :forward "advapi32.WmiQueryAllDataA")
(defwin32-stdcall "WmiQueryAllDataW" :ret :u64 :args () :forward "advapi32.WmiQueryAllDataW")
(defwin32-stdcall "WmiQueryGuidInformation" :ret :u64 :args () :forward "advapi32.WmiQueryGuidInformation")
(defwin32-stdcall "WmiQuerySingleInstanceA" :ret :u64 :args () :forward "advapi32.WmiQuerySingleInstanceA")
(defwin32-stdcall "WmiQuerySingleInstanceW" :ret :u64 :args () :forward "advapi32.WmiQuerySingleInstanceW")
(defwin32-stdcall "WmiSetSingleInstanceA" :ret :u64 :args () :forward "advapi32.WmiSetSingleInstanceA")
(defwin32-stdcall "WmiSetSingleInstanceW" :ret :u64 :args () :forward "advapi32.WmiSetSingleInstanceW")
(defwin32-stdcall "WmiSetSingleItemA" :ret :u64 :args () :forward "advapi32.WmiSetSingleItemA")
(defwin32-stdcall "WmiSetSingleItemW" :ret :u64 :args () :forward "advapi32.WmiSetSingleItemW")
