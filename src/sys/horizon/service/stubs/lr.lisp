;;;; lr.lisp - the IPC declarations of lr's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::lr::IAddOnContentLocationResolver" :fallback "stub_ok")
(defipc-interface "nn::lr::ILocationResolver" :fallback "stub_ok")
(defipc-interface "nn::lr::ILocationResolverManager" :fallback "stub_ok")
(defipc-interface "nn::lr::IRegisteredLocationResolver" :fallback "stub_ok")

(defipc-command "nn::lr::IAddOnContentLocationResolver" 0 "ResolveAddOnContentPath"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x1A))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lr::IAddOnContentLocationResolver" 1 "RegisterAddOnContentStorage"
  :args ((in-raw (bytes #x18 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lr::IAddOnContentLocationResolver" 2 "UnregisterAllAddOnContentPath"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lr::IAddOnContentLocationResolver" 3 "RefreshApplicationAddOnContent"
  :buffers ((buf0 #x5))
  :unserved t :firmware "9.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lr::IAddOnContentLocationResolver" 4 "UnregisterApplicationAddOnContent"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "9.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lr::IAddOnContentLocationResolver" 5 "GetRegisteredAddOnContentPaths"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x16) (buf1 #x16))
  :unserved t :firmware "15.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lr::IAddOnContentLocationResolver" 6 "RegisterAddOnContentPath"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x15))
  :unserved t :firmware "15.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lr::IAddOnContentLocationResolver" 7 "RegisterAddOnContentPaths"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x15) (buf1 #x15))
  :unserved t :firmware "15.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lr::ILocationResolver" 0 "ResolveProgramPath"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x1A))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lr::ILocationResolver" 1 "RedirectProgramPath"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x19 u8 #x301))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lr::ILocationResolver" 2 "ResolveApplicationControlPath"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x1A))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lr::ILocationResolver" 3 "ResolveApplicationHtmlDocumentPath"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x1A))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lr::ILocationResolver" 4 "ResolveDataPath"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x1A))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lr::ILocationResolver" 5 "RedirectApplicationControlPath"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x19 u8 #x301))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lr::ILocationResolver" 6 "RedirectApplicationHtmlDocumentPath"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x19 u8 #x301))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lr::ILocationResolver" 7 "ResolveApplicationLegalInformationPath"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x1A))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lr::ILocationResolver" 8 "RedirectApplicationLegalInformationPath"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x19 u8 #x301))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lr::ILocationResolver" 9 "Refresh"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lr::ILocationResolver" 10 "RedirectApplicationProgramPath"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x19 u8 #x301))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lr::ILocationResolver" 11 "ClearApplicationRedirection"
  :buffers ((buf0 #x5))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lr::ILocationResolver" 12 "EraseProgramRedirection"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lr::ILocationResolver" 13 "EraseApplicationControlRedirection"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lr::ILocationResolver" 14 "EraseApplicationHtmlDocumentRedirection"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lr::ILocationResolver" 15 "EraseApplicationLegalInformationRedirection"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lr::ILocationResolver" 16 "ResolveProgramPathForDebug"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x1A))
  :unserved t :firmware "7.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lr::ILocationResolver" 17 "RedirectProgramPathForDebug"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x19 u8 #x301))
  :unserved t :firmware "7.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lr::ILocationResolver" 18 "RedirectApplicationProgramPathForDebug"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x19 u8 #x301))
  :unserved t :firmware "7.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lr::ILocationResolver" 19 "EraseProgramRedirectionForDebug"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "7.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lr::ILocationResolver" 20 "Disable"
  :unserved t :firmware "15.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lr::ILocationResolverManager" 0 "OpenLocationResolver"
  :args ((in-raw (bytes #x1 1)))
  :out-objects ((out-obj0 "nn::lr::ILocationResolver"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lr::ILocationResolverManager" 1 "OpenRegisteredLocationResolver"
  :out-objects ((out-obj0 "nn::lr::IRegisteredLocationResolver"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lr::ILocationResolverManager" 2 "RefreshLocationResolver"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lr::ILocationResolverManager" 3 "OpenAddOnContentLocationResolver"
  :out-objects ((out-obj0 "nn::lr::IAddOnContentLocationResolver"))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lr::ILocationResolverManager" 4 "SetEnabled"
  :buffers ((buf0 #x5))
  :unserved t :firmware "15.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lr::IRegisteredLocationResolver" 0 "ResolveProgramPath_2"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x1A))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lr::IRegisteredLocationResolver" 1 "RegisterProgramPath"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x19 u8 #x301))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lr::IRegisteredLocationResolver" 2 "UnregisterProgramPath"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lr::IRegisteredLocationResolver" 3 "RedirectProgramPath_2"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x19 u8 #x301))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lr::IRegisteredLocationResolver" 4 "ResolveHtmlDocumentPath"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x1A))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lr::IRegisteredLocationResolver" 5 "RegisterHtmlDocumentPath"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x19 u8 #x301))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lr::IRegisteredLocationResolver" 6 "UnregisterHtmlDocumentPath"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lr::IRegisteredLocationResolver" 7 "RedirectHtmlDocumentPath"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x19 u8 #x301))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lr::IRegisteredLocationResolver" 8 "Refresh_2"
  :unserved t :firmware "7.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lr::IRegisteredLocationResolver" 9 "RefreshExcluding"
  :buffers ((buf0 #x5))
  :unserved t :firmware "9.0.0+" :layout "ns1/23.0.1")
