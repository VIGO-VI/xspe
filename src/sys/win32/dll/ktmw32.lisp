;;;; ktmw32.lisp - ktmw32.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/ktmw32/ktmw32.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "ktmw32.dll" :path "C:\\Windows\\System32\\ktmw32.dll")

;;; STUBS (tools/winspec): 44. A stub says its name at its first call and returns 0.
(defwin32-stub "CommitComplete")
(defwin32-stub "CommitEnlistment")
(defwin32-stdcall "CommitTransaction" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stub "CommitTransactionAsync")
(defwin32-stub "CreateEnlistment")
(defwin32-stub "CreateResourceManager")
(defwin32-stdcall "CreateTransaction" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (long3 :i64) (long4 :i64) (long5 :i64) (long6 :i64) (wstr7 :addr)))
(defwin32-stub "CreateTransactionManager")
(defwin32-stub "GetCurrentClockTransactionManager")
(defwin32-stub "GetEnlistmentId")
(defwin32-stub "GetEnlistmentRecoveryInformation")
(defwin32-stub "GetNotificationResourceManager")
(defwin32-stub "GetNotificationResourceManagerAsync")
(defwin32-stub "GetTransactionId")
(defwin32-stub "GetTransactionInformation")
(defwin32-stub "GetTransactionManagerId")
(defwin32-stub "OpenEnlistment")
(defwin32-stub "OpenResourceManager")
(defwin32-stub "OpenTransaction")
(defwin32-stub "OpenTransactionManager")
(defwin32-stub "OpenTransactionManagerById")
(defwin32-stub "PrePrepareComplete")
(defwin32-stub "PrePrepareEnlistment")
(defwin32-stub "PrepareComplete")
(defwin32-stub "PrepareEnlistment")
(defwin32-stub "PrivCreateTransaction")
(defwin32-stub "PrivIsLogWritableTransactionManager")
(defwin32-stub "PrivPropagationComplete")
(defwin32-stub "PrivPropagationFailed")
(defwin32-stub "PrivRegisterProtocolAddressInformation")
(defwin32-stub "ReadOnlyEnlistment")
(defwin32-stub "RecoverEnlistment")
(defwin32-stub "RecoverResourceManager")
(defwin32-stub "RecoverTransactionManager")
(defwin32-stub "RenameTransactionManager")
(defwin32-stub "RollbackComplete")
(defwin32-stub "RollbackEnlistment")
(defwin32-stdcall "RollbackTransaction" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stub "RollbackTransactionAsync")
(defwin32-stub "RollforwardTransactionManager")
(defwin32-stub "SetEnlistmentRecoveryInformation")
(defwin32-stub "SetResourceManagerCompletionPort")
(defwin32-stub "SetTransactionInformation")
(defwin32-stub "SinglePhaseReject")
