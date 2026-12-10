;;;; acledit.lisp - acledit.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/acledit/acledit.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "acledit.dll" :path "C:\\Windows\\System32\\acledit.dll")

;;; STUBS (tools/winspec): 8. A stub says its name at its first call and returns 0.
(defwin32-stub "EditAuditInfo" :ordinal 1)
(defwin32-stub "EditOwnerInfo" :ordinal 2)
(defwin32-stub "EditPermissionInfo" :ordinal 3)
(defwin32-stdcall "FMExtensionProcW" :ordinal 4 :ret :u64 :args ((long1 :i64) (long2 :i64) (long3 :i64)))
(defwin32-stdcall "DllMain" :ordinal 5 :private t :ret :u64 :args ((long1 :i64) (long2 :i64) (ptr3 :addr)))
(defwin32-stub "SedDiscretionaryAclEditor" :ordinal 6)
(defwin32-stub "SedSystemAclEditor" :ordinal 7)
(defwin32-stub "SedTakeOwnership" :ordinal 8)
