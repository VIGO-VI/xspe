;;;; slc.lisp - slc.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/slc/slc.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "slc.dll" :path "C:\\Windows\\System32\\slc.dll")

;;; STUBS (tools/winspec): 41. A stub says its name at its first call and returns 0.
(defwin32-stub "SLpAuthenticateGenuineTicketResponse")
(defwin32-stub "SLpBeginGenuineTicketTransaction")
(defwin32-stub "SLpCheckProductKey")
(defwin32-stub "SLpGetGenuineBlob")
(defwin32-stub "SLpGetGenuineLocal")
(defwin32-stub "SLpGetLicenseAcquisitionInfo")
(defwin32-stub "SLpGetMachineUGUID")
(defwin32-stub "SLpVLActivateProduct")
(defwin32-stdcall "SLClose" :ret :u64 :args ((ptr1 :addr)) :forward "sppc.SLClose")
(defwin32-stub "SLConsumeRight")
(defwin32-stub "SLConsumeWindowsRight")
(defwin32-stub "SLDepositOfflineConfirmationId")
(defwin32-stub "SLFireEvent")
(defwin32-stub "SLGenerateOfflineInstallationId")
(defwin32-stub "SLGetInstalledSAMLicenseApplications")
(defwin32-stub "SLGetLicense")
(defwin32-stub "SLGetLicenseFileId")
(defwin32-stub "SLGetLicenseInformation")
(defwin32-stdcall "SLGetLicensingStatusInformation" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr) (wstr4 :addr) (ptr5 :addr) (ptr6 :addr)) :forward "sppc.SLGetLicensingStatusInformation")
(defwin32-stub "SLGetPKeyId")
(defwin32-stub "SLGetPKeyInformation")
(defwin32-stub "SLGetPolicyInformation")
(defwin32-stub "SLGetPolicyInformationDWORD")
(defwin32-stub "SLGetProductSkuInformation")
(defwin32-stub "SLGetSAMLicense")
(defwin32-stub "SLGetSLIDList")
(defwin32-stub "SLGetServiceInformation")
(defwin32-stdcall "SLGetWindowsInformation" :ret :u64 :args ((wstr1 :addr) (ptr2 :addr) (ptr3 :addr) (ptr4 :addr)))
(defwin32-stdcall "SLGetWindowsInformationDWORD" :ret :u64 :args ((wstr1 :addr) (ptr2 :addr)))
(defwin32-stub "SLInstallLicense")
(defwin32-stub "SLInstallProofOfPurchase")
(defwin32-stub "SLInstallSAMLicense")
(defwin32-stdcall "SLOpen" :ret :u64 :args ((ptr1 :addr)) :forward "sppc.SLOpen")
(defwin32-stub "SLReArmWindows")
(defwin32-stub "SLRegisterEvent")
(defwin32-stub "SLRegisterWindowsEvent")
(defwin32-stub "SLUninstallLicense")
(defwin32-stub "SLUninstallProofOfPurchase")
(defwin32-stub "SLUninstallSAMLicense")
(defwin32-stub "SLUnregisterEvent")
(defwin32-stub "SLUnregisterWindowsEvent")
