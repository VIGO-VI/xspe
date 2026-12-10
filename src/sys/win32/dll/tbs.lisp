;;;; tbs.lisp - tbs.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/tbs/tbs.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "tbs.dll" :path "C:\\Windows\\System32\\tbs.dll")

;;; STUBS (tools/winspec): 21. A stub says its name at its first call and returns 0.
(defwin32-stub "Tbsi_Create_Attestation_From_Log")
(defwin32-stub "Tbsi_Get_TCG_Logs")
(defwin32-stub "GetDeviceID")
(defwin32-stdcall "GetDeviceIDString" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr) (ptr4 :addr)))
(defwin32-stub "GetDeviceIDWithTimeout")
(defwin32-stdcall "Tbsi_Context_Create" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stub "Tbsi_Create_Windows_Key")
(defwin32-stub "Tbsi_FilterLog")
(defwin32-stdcall "Tbsi_GetDeviceInfo" :ret :u64 :args ((long1 :i64) (ptr2 :addr)))
(defwin32-stub "Tbsi_Get_OwnerAuth")
(defwin32-stub "Tbsi_Get_TCG_Log")
(defwin32-stub "Tbsi_Get_TCG_Log_Ex")
(defwin32-stub "Tbsi_Physical_Presence_Command")
(defwin32-stub "Tbsi_Revoke_Attestation")
(defwin32-stub "Tbsi_ShaHash")
(defwin32-stub "Tbsip_Cancel_Commands")
(defwin32-stub "Tbsip_Context_Close")
(defwin32-stub "Tbsip_Submit_Command")
(defwin32-stub "Tbsip_Submit_Command_NonBlocking")
(defwin32-stub "Tbsip_TestInterruptInformation")
(defwin32-stub "Tbsip_TestMorBit")
