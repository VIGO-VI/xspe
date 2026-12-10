;;;; uart.lisp - the IPC declarations of uart's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::uart::IManager" :fallback "stub_ok")
(defipc-interface "nn::uart::IPortSession" :fallback "stub_ok")

(defipc-command "nn::uart::IManager" 0 "HasPort"
  :unserved t :nosig t :firmware "1.0.0-16.1.0")

(defipc-command "nn::uart::IManager" 1 "HasPortForDev"
  :unserved t :nosig t :firmware "1.0.0-16.1.0")

(defipc-command "nn::uart::IManager" 2 "IsSupportedBaudRate"
  :unserved t :nosig t :firmware "1.0.0-16.1.0")

(defipc-command "nn::uart::IManager" 3 "IsSupportedBaudRateForDev"
  :unserved t :nosig t :firmware "1.0.0-16.1.0")

(defipc-command "nn::uart::IManager" 4 "IsSupportedFlowControlMode"
  :unserved t :nosig t :firmware "1.0.0-16.1.0")

(defipc-command "nn::uart::IManager" 5 "IsSupportedFlowControlModeForDev"
  :unserved t :nosig t :firmware "1.0.0-16.1.0")

(defipc-command "nn::uart::IManager" 6 "CreatePortSession"
  :out-objects ((out-obj0 "nn::uart::IPortSession"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::uart::IManager" 7 "IsSupportedPortEvent"
  :unserved t :nosig t :firmware "1.0.0-16.1.0")

(defipc-command "nn::uart::IManager" 8 "IsSupportedPortEventForDev"
  :unserved t :nosig t :firmware "1.0.0-16.1.0")

(defipc-command "nn::uart::IManager" 9 "IsSupportedDeviceVariation"
  :unserved t :nosig t :firmware "7.0.0-16.1.0")

(defipc-command "nn::uart::IManager" 10 "IsSupportedDeviceVariationForDev"
  :unserved t :nosig t :firmware "7.0.0-16.1.0")

(defipc-command "nn::uart::IPortSession" 0 "OpenPort"
  :args ((in-raw (bytes #x28 8)))
  :handles ((handle0 copy) (handle1 copy))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::uart::IPortSession" 1 "OpenPortForDev"
  :args ((in-raw (bytes #x28 8)))
  :handles ((handle0 copy) (handle1 copy))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::uart::IPortSession" 2 "GetWritableLength"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::uart::IPortSession" 3 "Send_2"
  :buffers ((buf0 #x21))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::uart::IPortSession" 4 "GetReadableLength"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::uart::IPortSession" 5 "Receive_2"
  :buffers ((buf0 #x22))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::uart::IPortSession" 6 "BindPortEvent"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x1 1)))
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::uart::IPortSession" 7 "UnbindPortEvent"
  :args ((in-raw (bytes #x4 4)))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::uart::IPortSession" 8 "OpenPort2"
  :args ((in-raw (bytes #x28 8)))
  :handles ((handle0 copy) (handle1 copy))
  :unserved t :firmware "14.0.0+" :layout "ns1/23.0.1")
