;;;; arp.lisp - the IPC declarations of arp's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::arp::detail::IReader" :fallback "stub_ok")
(defipc-interface "nn::arp::detail::IRegistrar" :fallback "stub_ok")
(defipc-interface "nn::arp::detail::IUnregistrationNotifier" :fallback "stub_ok")
(defipc-interface "nn::arp::detail::IUpdater" :fallback "stub_ok")
(defipc-interface "nn::arp::detail::IWriter" :services ("arp:w") :fallback "stub_ok")

(defipc-command "nn::arp::detail::IReader" 0 "GetApplicationLaunchProperty"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::arp::detail::IReader" 1 "GetApplicationControlProperty"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x16))
  :unserved t :firmware "GetApplicationLaunchPropertyWithApplicationId 1.0.0-9.2.0; GetApplicationControlProperty 10.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::arp::detail::IReader" 2 "GetApplicationProcessProperty"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "GetApplicationControlProperty 1.0.0-9.2.0; GetApplicationProcessProperty 10.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::arp::detail::IReader" 3 "GetApplicationInstanceId"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "GetApplicationControlPropertyWithApplicationId 1.0.0-9.2.0; GetApplicationInstanceId 10.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::arp::detail::IReader" 4 "GetApplicationInstanceUnregistrationNotifier"
  :out-objects ((out-obj0 "nn::arp::detail::IUnregistrationNotifier"))
  :unserved t :firmware "10.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::arp::detail::IReader" 5 "ListApplicationInstanceId"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "10.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::arp::detail::IReader" 6 "GetMicroApplicationInstanceId"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "10.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::arp::detail::IReader" 7 "GetApplicationCertificate"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x16))
  :unserved t :firmware "10.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::arp::detail::IReader" 9998 "GetPreomiaApplicationLaunchProperty"
  :unserved t :nosig t :firmware "9.0.0-9.2.0")

(defipc-command "nn::arp::detail::IReader" 9999 "GetPreomiaApplicationControlProperty"
  :unserved t :nosig t :firmware "9.0.0-9.2.0")

(defipc-command "nn::arp::detail::IRegistrar" 0 "Issue"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::arp::detail::IRegistrar" 1 "SetApplicationLaunchProperty"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::arp::detail::IRegistrar" 2 "SetApplicationControlProperty"
  :unserved t :nosig t :firmware "1.0.0-18.1.0")

(defipc-command "nn::arp::detail::IUnregistrationNotifier" 0 "GetReadableHandle"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::arp::detail::IUpdater" 0 "Issue_2"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::arp::detail::IUpdater" 1 "SetApplicationProcessProperty"
  :args ((in-raw (bytes #x18 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::arp::detail::IUpdater" 2 "DeleteApplicationProcessProperty"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::arp::detail::IUpdater" 3 "SetApplicationCertificate"
  :buffers ((buf0 #x15))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::arp::detail::IWriter" 0 "AcquireRegistrar"
  :out-objects ((out-obj0 "nn::arp::detail::IRegistrar"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::arp::detail::IWriter" 1 "UnregisterApplicationInstance"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "DeleteProperties 1.0.0-9.2.0; UnregisterApplicationInstance 10.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::arp::detail::IWriter" 2 "AcquireApplicationProcessPropertyUpdater"
  :args ((in-raw (bytes #x8 8)))
  :out-objects ((out-obj0 "nn::arp::detail::IUpdater"))
  :unserved t :firmware "AcquireUpdater 10.0.0-14.1.2; AcquireApplicationProcessPropertyUpdater 15.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::arp::detail::IWriter" 3 "AcquireApplicationCertificateUpdater"
  :args ((in-raw (bytes #x8 8)))
  :out-objects ((out-obj0 "nn::arp::detail::IUpdater"))
  :unserved t :firmware "15.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::arp::detail::IWriter" 4 "RegisterApplicationControlProperty"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x15))
  :unserved t :firmware "19.0.0+" :layout "ns1/23.0.1")
