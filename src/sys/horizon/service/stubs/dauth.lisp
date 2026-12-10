;;;; dauth.lisp - the IPC declarations of dauth's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::dauth::detail::IAsyncResult" :fallback "stub_ok")
(defipc-interface "nn::dauth::detail::IService" :services ("dauth:0") :fallback "stub_ok")

(defipc-command "nn::dauth::detail::IAsyncResult" 0 "GetResult"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::dauth::detail::IAsyncResult" 1 "Cancel"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::dauth::detail::IAsyncResult" 2 "IsAvailable"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::dauth::detail::IAsyncResult" 3 "GetSystemEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::dauth::detail::IService" 0 "EnsureAuthenticationTokenCacheAsync"
  :args ((in-raw (bytes #x10 8)))
  :out-objects ((out-obj0 "nn::dauth::detail::IAsyncResult"))
  :unserved t :firmware "EnsureAuthenticationTokenCacheAsync 0.0.0+; GeneratePostData 5.0.0-5.1.0" :layout "ns1/23.0.1")

(defipc-command "nn::dauth::detail::IService" 1 "LoadAuthenticationTokenCache"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::dauth::detail::IService" 2 "InvalidateAuthenticationTokenCache"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::dauth::detail::IService" 3 "IsDeviceAuthenticationTokenCacheAvailable"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "16.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::dauth::detail::IService" 10 "EnsureEdgeTokenCacheAsync"
  :args ((in-raw (bytes #x18 8)))
  :out-objects ((out-obj0 "nn::dauth::detail::IAsyncResult"))
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::dauth::detail::IService" 11 "LoadEdgeTokenCache"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::dauth::detail::IService" 12 "InvalidateEdgeTokenCache"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::dauth::detail::IService" 13 "IsEdgeTokenCacheAvailable"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "16.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::dauth::detail::IService" 20 "EnsureApplicationAuthenticationCacheAsync"
  :args ((in-raw (bytes #x20 8)))
  :out-objects ((out-obj0 "nn::dauth::detail::IAsyncResult"))
  :unserved t :firmware "11.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::dauth::detail::IService" 21 "LoadApplicationAuthenticationTokenCache"
  :args ((in-raw (bytes #x18 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "11.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::dauth::detail::IService" 22 "LoadApplicationNetworkServiceClientConfigCache"
  :args ((in-raw (bytes #x18 8)))
  :buffers ((buf0 #x1A))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "11.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::dauth::detail::IService" 23 "IsApplicationAuthenticationCacheAvailable"
  :args ((in-raw (bytes #x18 8)))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "11.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::dauth::detail::IService" 24 "InvalidateApplicationAuthenticationCache"
  :args ((in-raw (bytes #x18 8)))
  :unserved t :firmware "11.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::dauth::detail::IService" 1000 "GetInactiveElicenseUsedEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "15.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::dauth::detail::IService" 9000 "ImportVirtualClientCertificate"
  :buffers ((buf0 #x5) (buf1 #x5))
  :unserved t :firmware "15.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::dauth::detail::IService" 9010 "DeleteVirtualClientCertificate"
  :unserved t :firmware "15.0.0+" :layout "ns1/23.0.1")
