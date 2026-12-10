;;;; pcie.lisp - the IPC declarations of pcie's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::pcie::detail::ILoggedStateManager" :services ("pcie:log") :fallback "stub_ok")
(defipc-interface "nn::pcie::detail::IManager" :fallback "stub_ok")
(defipc-interface "nn::pcie::detail::ISession" :fallback "stub_ok")

(defipc-command "nn::pcie::detail::ILoggedStateManager" 0 "GetLoggedState"
  :args ((in-raw (bytes #x1 1)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pcie::detail::ILoggedStateManager" 1 "GetLoggedStateEvent"
  :args ((in-raw (bytes #x1 1)))
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pcie::detail::IManager" 0 "RegisterClassDriver"
  :args ((in-raw (bytes #x18 8)))
  :handles ((handle0 copy))
  :out-handles ((out-handle0 copy))
  :out-objects ((out-obj0 "nn::pcie::detail::ISession"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pcie::detail::IManager" 1 "QueryFunctions"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pcie::detail::ISession" 0 "QueryFunctions_2"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pcie::detail::ISession" 1 "AcquireFunction"
  :args ((in-raw (bytes #x4 4)))
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pcie::detail::ISession" 2 "ReleaseFunction"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pcie::detail::ISession" 3 "GetFunctionState"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x6))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pcie::detail::ISession" 4 "GetBarProfile"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x20 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1" :note "ns2/23.0.1 differs: in 0x8 out 0x10")

(defipc-command "nn::pcie::detail::ISession" 5 "ReadConfig"
  :args ((in-raw (bytes #xC 4)))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pcie::detail::ISession" 6 "WriteConfig"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pcie::detail::ISession" 7 "ReadBarRegion"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x22))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pcie::detail::ISession" 8 "WriteBarRegion"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x21))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pcie::detail::ISession" 9 "FindCapability"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pcie::detail::ISession" 10 "FindExtendedCapability"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pcie::detail::ISession" 11 "MapDma"
  :args ((in-raw (bytes #x18 8)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pcie::detail::ISession" 12 "UnmapDmaByProcVa"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pcie::detail::ISession" 13 "UnmapDmaByBusAddress"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1" :note "ns2/23.0.1 differs: in 0x10 out 0x8")

(defipc-command "nn::pcie::detail::ISession" 14 "GetDmaBusAddress"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1" :note "ns2/23.0.1 differs: in 0x8 out 0x0")

(defipc-command "nn::pcie::detail::ISession" 15 "GetDmaBusAddressRange"
  :args ((in-raw (bytes #x4 4)))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1" :note "ns2/23.0.1 differs: in 0xC out 0x0")

(defipc-command "nn::pcie::detail::ISession" 16 "SetDmaEnable"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1" :note "ns2/23.0.1 differs: in 0x4 out 0x0")

(defipc-command "nn::pcie::detail::ISession" 17 "AcquireIrq"
  :args ((in-raw (bytes #xC 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pcie::detail::ISession" 18 "ReleaseIrq"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1" :note "ns2/23.0.1 differs: in 0x8 out 0x0 handles out copy")

(defipc-command "nn::pcie::detail::ISession" 19 "SetIrqEnable"
  :args ((in-raw (bytes #xC 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1" :note "ns2/23.0.1 differs: in 0x8 out 0x0")

(defipc-command "nn::pcie::detail::ISession" 20 "GetIrqEvent"
  :args ((in-raw (bytes #x8 8)))
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "SetAspmEnable 1.0.0-6.2.0; GetIrqEvent 7.0.0+" :layout "ns1/23.0.1" :note "ns2/23.0.1 differs: in 0x8 out 0x0")

(defipc-command "nn::pcie::detail::ISession" 21 "SetAspmEnable"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "SetResetUponResumeEnable 3.0.0-6.2.0; SetAspmEnable 7.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::pcie::detail::ISession" 22 "SetResetUponResumeEnable"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "ResetFunction 4.0.0-6.2.0; SetResetUponResumeEnable 7.0.0+" :layout "ns1/23.0.1" :note "ns2/23.0.1 differs: in 0x18 out 0x0 handles out copy")

(defipc-command "nn::pcie::detail::ISession" 23 "ResetFunction"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "7.0.0+" :layout "ns1/23.0.1")
