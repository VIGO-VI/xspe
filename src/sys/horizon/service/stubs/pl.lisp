;;;; pl.lisp - the IPC declarations of pl's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::pl::detail::IPlatformServiceManagerForSystem" :fallback "stub_ok")
(defipc-interface "nn::pl::sharedresource::detail::IFontService" :fallback "stub_ok") ; ounceOnly
(defipc-interface "nn::pl::sharedresource::detail::IPlatformSharedResourceManager" :fallback "stub_ok")

(defipc-command "nn::pl::detail::IPlatformServiceManagerForSystem" 0 "RequestLoad"
  :unserved t :nosig t :firmware "1.0.0-15.0.1")

(defipc-command "nn::pl::detail::IPlatformServiceManagerForSystem" 1 "GetLoadState"
  :unserved t :nosig t :firmware "1.0.0-15.0.1")

(defipc-command "nn::pl::detail::IPlatformServiceManagerForSystem" 2 "GetSize"
  :unserved t :nosig t :firmware "1.0.0-15.0.1")

(defipc-command "nn::pl::detail::IPlatformServiceManagerForSystem" 3 "GetSharedMemoryAddressOffset"
  :unserved t :nosig t :firmware "1.0.0-15.0.1")

(defipc-command "nn::pl::detail::IPlatformServiceManagerForSystem" 4 "GetSharedMemoryNativeHandle"
  :unserved t :nosig t :firmware "1.0.0-15.0.1")

(defipc-command "nn::pl::detail::IPlatformServiceManagerForSystem" 5 "GetSharedFontInOrderOfPriority"
  :unserved t :nosig t :firmware "1.0.0-15.0.1")

(defipc-command "nn::pl::detail::IPlatformServiceManagerForSystem" 6 "GetSharedFontInOrderOfPriorityForSystem"
  :unserved t :nosig t :firmware "4.0.0-15.0.1")

(defipc-command "nn::pl::detail::IPlatformServiceManagerForSystem" 100 "RequestApplicationFunctionAuthorization"
  :args ((pid pid) (in-raw (bytes #x8 8)))
  :unserved t :unsorted t :firmware "8.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pl::detail::IPlatformServiceManagerForSystem" 101 "RequestApplicationFunctionAuthorizationByProcessId"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "8.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pl::detail::IPlatformServiceManagerForSystem" 102 "RequestApplicationFunctionAuthorizationByApplicationId"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "10.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pl::detail::IPlatformServiceManagerForSystem" 103 "RefreshApplicationFunctionBlackListDebugRecord"
  :unserved t :firmware "11.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pl::detail::IPlatformServiceManagerForSystem" 104 "RequestApplicationFunctionAuthorizationByProgramId"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "11.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pl::detail::IPlatformServiceManagerForSystem" 105 "GetFunctionBlackListSystemVersionToAuthorize"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "11.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pl::detail::IPlatformServiceManagerForSystem" 106 "GetFunctionBlackListVersion"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "11.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pl::detail::IPlatformServiceManagerForSystem" 107 "RequestApplicationFunctionAuthorizationByApplicationIdAndProgramId"
  :args ((in-raw (bytes #x18 8)))
  :unserved t :firmware "17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pl::detail::IPlatformServiceManagerForSystem" 108 "GetRequiredApplicationVersion"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pl::detail::IPlatformServiceManagerForSystem" 1000 "LoadNgWordDataForPlatformRegionChina"
  :unserved t :nosig t :firmware "9.0.0-20.5.0")

(defipc-command "nn::pl::detail::IPlatformServiceManagerForSystem" 1001 "GetNgWordDataSizeForPlatformRegionChina"
  :unserved t :nosig t :firmware "9.0.0-20.5.0")

(defipc-command "nn::pl::sharedresource::detail::IFontService" 0 "Cmd0"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::pl::sharedresource::detail::IFontService" 1 "Cmd1"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::pl::sharedresource::detail::IPlatformSharedResourceManager" 0 "RequestLoad"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pl::sharedresource::detail::IPlatformSharedResourceManager" 1 "GetLoadState"
  :args ((in-raw (bytes #x4 4)))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pl::sharedresource::detail::IPlatformSharedResourceManager" 2 "GetSize"
  :args ((in-raw (bytes #x4 4)))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pl::sharedresource::detail::IPlatformSharedResourceManager" 3 "GetSharedMemoryAddressOffset"
  :args ((in-raw (bytes #x4 4)))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pl::sharedresource::detail::IPlatformSharedResourceManager" 4 "GetSharedMemoryNativeHandle"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pl::sharedresource::detail::IPlatformSharedResourceManager" 5 "GetSharedFontInOrderOfPriority"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x6) (buf1 #x6) (buf2 #x6))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pl::sharedresource::detail::IPlatformSharedResourceManager" 6 "GetSharedFontInOrderOfPriorityForSystem"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x6) (buf1 #x6) (buf2 #x6))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pl::sharedresource::detail::IPlatformSharedResourceManager" 2000 "Cmd2000"
  :outs ((out-raw (bytes #x4 4)))
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::pl::sharedresource::detail::IPlatformSharedResourceManager" 2010 "Cmd2010"
  :args ((in-raw (bytes #x2 2)))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::pl::sharedresource::detail::IPlatformSharedResourceManager" 2020 "Cmd2020"
  :args ((in-raw (bytes #x9 1)))
  :buffers ((buf0 #x6) (buf1 #x5))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")

(defipc-command "nn::pl::sharedresource::detail::IPlatformSharedResourceManager" 2100 "IFontService"
  :args ((in-raw (bytes #x8 8)))
  :handles ((handle0 copy))
  :out-objects ((out-obj0 "nn::pl::sharedresource::detail::IFontService"))
  :unserved t :firmware "0.0.0+ ounceOnly" :layout "ns2/23.0.1")
