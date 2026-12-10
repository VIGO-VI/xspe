;;;; virtdisk.lisp - virtdisk.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/virtdisk/virtdisk.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "virtdisk.dll" :path "C:\\Windows\\System32\\virtdisk.dll")

;;; STUBS (tools/winspec): 21. A stub says its name at its first call and returns 0.
(defwin32-stub "AddVirtualDiskParent")
(defwin32-stub "AttachVirtualDisk")
(defwin32-stub "BreakMirrorVirtualDisk")
(defwin32-stub "CompactVirtualDisk")
(defwin32-stub "CreateVirtualDisk")
(defwin32-stub "DeleteVirtualDiskMetadata")
(defwin32-stdcall "DetachVirtualDisk" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (long3 :i64)))
(defwin32-stub "EnumerateVirtualDiskMetadata")
(defwin32-stub "ExpandVirtualDisk")
(defwin32-stub "GetAllAttachedVirtualDiskPhysicalPaths")
(defwin32-stdcall "GetStorageDependencyInformation" :ret :u64 :args ((long1 :i64) (long2 :i64) (long3 :i64) (ptr4 :addr) (ptr5 :addr)))
(defwin32-stub "GetVirtualDiskInformation")
(defwin32-stub "GetVirtualDiskMetadata")
(defwin32-stub "GetVirtualDiskOperationProgress")
(defwin32-stub "GetVirtualDiskPhysicalPath")
(defwin32-stub "MergeVirtualDisk")
(defwin32-stub "MirrorVirtualDisk")
(defwin32-stdcall "OpenVirtualDisk" :ret :u64 :args ((ptr1 :addr) (wstr2 :addr) (long3 :i64) (long4 :i64) (ptr5 :addr) (ptr6 :addr)))
(defwin32-stub "ResizeVirtualDisk")
(defwin32-stub "SetVirtualDiskInformation")
(defwin32-stub "SetVirtualDiskMetadata")
