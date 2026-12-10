;;;; ts.lisp - the IPC declarations of ts's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::ts::server::IMeasurementServer" :fallback "stub_ok")
(defipc-interface "nn::ts::server::ISession" :fallback "stub_ok")

(defipc-command "nn::ts::server::IMeasurementServer" 0 "GetTemperatureRange"
  :unserved t :nosig t :firmware "1.0.0-16.1.0")

(defipc-command "nn::ts::server::IMeasurementServer" 1 "GetTemperature"
  :unserved t :nosig t :firmware "1.0.0-16.1.0")

(defipc-command "nn::ts::server::IMeasurementServer" 2 "SetMeasurementMode"
  :unserved t :nosig t :firmware "1.0.0-13.2.1")

(defipc-command "nn::ts::server::IMeasurementServer" 3 "GetTemperatureMilliC"
  :unserved t :nosig t :firmware "1.0.0-13.2.1")

(defipc-command "nn::ts::server::IMeasurementServer" 4 "OpenSession_2"
  :unserved t :nosig t :firmware "8.0.0+")

(defipc-command "nn::ts::server::ISession" 0 "GetTemperatureRange"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ts::server::ISession" 1 "Cmd1"
  :unserved t :nosig t :firmware "8.0.0-13.2.1")

(defipc-command "nn::ts::server::ISession" 2 "SetMeasurementMode"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ts::server::ISession" 3 "Cmd3"
  :unserved t :nosig t :firmware "8.0.0-13.2.1")

(defipc-command "nn::ts::server::ISession" 4 "GetTemperature"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "10.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ts::server::ISession" 5 "SetAlertThreshold"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ts::server::ISession" 6 "SetThermThreshold"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ts::server::ISession" 7 "GetTemperatureWithError"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "17.0.0+" :layout "ns1/23.0.1")
