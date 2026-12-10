;;;; msv1_0.lisp - msv1_0.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/msv1_0/msv1_0.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "msv1_0.dll" :path "C:\\Windows\\System32\\msv1_0.dll")

;;; STUBS (tools/winspec): 19. A stub says its name at its first call and returns 0.
(defwin32-stdcall "DllMain" :private t :ret :u64 :args ((long1 :i64) (long2 :i64) (ptr3 :addr)))
(defwin32-stub "LsaApCallPackage")
(defwin32-stub "LsaApCallPackagePassthrough")
(defwin32-stub "LsaApCallPackageUntrusted")
(defwin32-stub "LsaApInitializePackage")
(defwin32-stub "LsaApLogonTerminated")
(defwin32-stub "LsaApLogonUserEx2")
(defwin32-stub "Msv1_0ExportSubAuthenticationRoutine")
(defwin32-stub "Msv1_0SubAuthenticationPresent")
(defwin32-stub "MsvGetLogonAttemptCount")
(defwin32-stub "MsvIsIpAddressLocal")
(defwin32-stub "MsvIsLocalhostAliases")
(defwin32-stub "MsvSamLogoff")
(defwin32-stub "MsvSamValidate")
(defwin32-stub "MsvValidateTarget")
(defwin32-stub "SpInitialize")
(defwin32-stub "SpInstanceInit")
(defwin32-stdcall "SpLsaModeInitialize" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (ptr3 :addr) (ptr4 :addr)))
(defwin32-stdcall "SpUserModeInitialize" :ret :u64 :args ((long1 :i64) (ptr2 :addr) (ptr3 :addr) (ptr4 :addr)))
