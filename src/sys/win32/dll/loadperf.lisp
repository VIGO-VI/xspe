;;;; loadperf.lisp - loadperf.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/loadperf/loadperf.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "loadperf.dll" :path "C:\\Windows\\System32\\loadperf.dll")

;;; STUBS (tools/winspec): 14. A stub says its name at its first call and returns 0.
(defwin32-stub "BackupPerfRegistryToFileW")
(defwin32-stdcall "InstallPerfDllA" :ret :u64 :args ((str1 :addr) (str2 :addr) (long3 :i64)))
(defwin32-stdcall "InstallPerfDllW" :ret :u64 :args ((wstr1 :addr) (wstr2 :addr) (long3 :i64)))
(defwin32-stub "LoadMofFromInstalledServiceA")
(defwin32-stub "LoadMofFromInstalledServiceW")
(defwin32-stdcall "LoadPerfCounterTextStringsA" :ret :u64 :args ((str1 :addr) (long2 :i64)))
(defwin32-stdcall "LoadPerfCounterTextStringsW" :ret :u64 :args ((wstr1 :addr) (long2 :i64)))
(defwin32-stub "RestorePerfRegistryFromFileW")
(defwin32-stub "SetServiceAsTrustedA")
(defwin32-stub "SetServiceAsTrustedW")
(defwin32-stdcall "UnloadPerfCounterTextStringsA" :ret :u64 :args ((str1 :addr) (long2 :i64)))
(defwin32-stdcall "UnloadPerfCounterTextStringsW" :ret :u64 :args ((wstr1 :addr) (long2 :i64)))
(defwin32-stub "UpdatePerfNameFilesA")
(defwin32-stub "UpdatePerfNameFilesW")
