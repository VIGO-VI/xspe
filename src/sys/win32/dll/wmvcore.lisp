;;;; wmvcore.lisp - wmvcore.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/wmvcore/wmvcore.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "wmvcore.dll" :path "C:\\Windows\\System32\\wmvcore.dll")

;;; STUBS (tools/winspec): 20. A stub says its name at its first call and returns 0.
(defwin32-stdcall "WMCheckURLExtension" :ret :u64 :args ((wstr1 :addr)))
(defwin32-stdcall "WMCheckURLScheme" :ret :u64 :args ((wstr1 :addr)))
(defwin32-stdcall "WMCreateBackupRestorerPrivate" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stub "WMIsAvailableOffline")
(defwin32-stub "WMValidateData")
(defwin32-stdcall "DllRegisterServer" :private t :ret :u64 :args ())
(defwin32-stdcall "WMCreateBackupRestorer" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stdcall "WMCreateEditor" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stub "WMCreateIndexer")
(defwin32-stdcall "WMCreateProfileManager" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "WMCreateReader" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr)))
(defwin32-stdcall "WMCreateReaderPriv" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "WMCreateSyncReader" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr)))
(defwin32-stdcall "WMCreateSyncReaderPriv" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "WMCreateWriter" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stub "WMCreateWriterFileSink")
(defwin32-stub "WMCreateWriterNetworkSink")
(defwin32-stdcall "WMCreateWriterPriv" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stub "WMCreateWriterPushSink")
(defwin32-stdcall "WMIsContentProtected" :ret :u64 :args ((wstr1 :addr) (ptr2 :addr)))
