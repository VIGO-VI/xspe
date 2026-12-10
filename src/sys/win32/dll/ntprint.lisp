;;;; ntprint.lisp - ntprint.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/ntprint/ntprint.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "ntprint.dll" :path "C:\\Windows\\System32\\ntprint.dll")

;;; STUBS (tools/winspec): 35. A stub says its name at its first call and returns 0.
(defwin32-stub "ClassInstall32")
(defwin32-stub "PSetupAssociateICMProfiles")
(defwin32-stub "PSetupBuildDriversFromPath")
(defwin32-stub "PSetupCreateDrvSetupPage")
(defwin32-stdcall "PSetupCreateMonitorInfo" :ret :u64 :args ((long1 :i64) (wstr2 :addr)))
(defwin32-stub "PSetupCreatePrinterDeviceInfoList")
(defwin32-stub "PSetupDestroyDriverInfo3")
(defwin32-stdcall "PSetupDestroyMonitorInfo" :ret :u64 :args ((long1 :i64)))
(defwin32-stub "PSetupDestroyPrinterDeviceInfoList")
(defwin32-stub "PSetupDestroySelectedDriverInfo")
(defwin32-stub "PSetupDriverInfoFromName")
(defwin32-stdcall "PSetupEnumMonitor" :ret :u64 :args ((long1 :i64) (long2 :i64) (ptr3 :addr) (ptr4 :addr)))
(defwin32-stub "PSetupFreeDrvField")
(defwin32-stub "PSetupGetDriverInfForPrinter")
(defwin32-stub "PSetupGetDriverInfo3")
(defwin32-stub "PSetupGetLocalDataField")
(defwin32-stub "PSetupGetPathToSearch")
(defwin32-stub "PSetupGetSelectedDriverInfo")
(defwin32-stub "PSetupInstallICMProfiles")
(defwin32-stub "PSetupInstallMonitor")
(defwin32-stub "PSetupInstallPrinterDriver")
(defwin32-stub "PSetupInstallPrinterDriverFromTheWeb")
(defwin32-stub "PSetupIsCompatibleDriver")
(defwin32-stub "PSetupIsDriverInstalled")
(defwin32-stub "PSetupIsMonitorInstalled")
(defwin32-stub "PSetupIsOemDriver")
(defwin32-stub "PSetupIsTheDriverFoundInInfInstalled")
(defwin32-stub "PSetupKillBadUserConnections")
(defwin32-stub "PSetupPreSelectDriver")
(defwin32-stub "PSetupProcessPrinterAdded")
(defwin32-stub "PSetupRefreshDriverList")
(defwin32-stub "PSetupSelectDeviceButtons")
(defwin32-stub "PSetupSelectDriver")
(defwin32-stub "PSetupSetSelectDevTitleAndInstructions")
(defwin32-stub "PSetupThisPlatform")
