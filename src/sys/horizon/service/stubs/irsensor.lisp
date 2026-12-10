;;;; irsensor.lisp - the IPC declarations of irsensor's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::irsensor::IIrSensorSystemServer" :services ("irs:sys") :fallback "stub_ok")

(defipc-command "nn::irsensor::IIrSensorServer" 302 "ActivateIrsensor"
  :args ((pid pid))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::irsensor::IIrSensorServer" 305 "StopImageProcessor"
  :args ((pid pid) (in-raw (bytes #x8 8)))
  :unserved t :unsorted t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::irsensor::IIrSensorServer" 306 "RunMomentProcessor"
  :args ((pid pid) (in-raw (bytes #x28 8)))
  :unserved t :unsorted t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::irsensor::IIrSensorServer" 307 "RunClusteringProcessor"
  :args ((pid pid) (in-raw (bytes #x30 8)))
  :unserved t :unsorted t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::irsensor::IIrSensorServer" 308 "RunImageTransferProcessor"
  :args ((pid pid) (in-raw (bytes #x28 8)))
  :handles ((handle0 copy))
  :unserved t :unsorted t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::irsensor::IIrSensorServer" 309 "GetImageTransferProcessorState"
  :args ((pid pid) (in-raw (bytes #x8 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :unsorted t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::irsensor::IIrSensorServer" 310 "RunTeraPluginProcessor"
  :args ((pid pid) (in-raw (bytes #x10 8)))
  :unserved t :unsorted t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::irsensor::IIrSensorServer" 312 "RunPointingProcessor"
  :args ((pid pid) (in-raw (bytes #x10 8)))
  :unserved t :unsorted t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::irsensor::IIrSensorServer" 313 "SuspendImageProcessor"
  :args ((pid pid) (in-raw (bytes #x8 8)))
  :unserved t :unsorted t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::irsensor::IIrSensorServer" 314 "CheckFirmwareVersion"
  :args ((pid pid) (in-raw (bytes #x8 8)))
  :unserved t :unsorted t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::irsensor::IIrSensorServer" 315 "SetFunctionLevel"
  :args ((pid pid) (in-raw (bytes #x8 8)))
  :unserved t :unsorted t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::irsensor::IIrSensorServer" 316 "RunImageTransferExProcessor"
  :args ((pid pid) (in-raw (bytes #x30 8)))
  :handles ((handle0 copy))
  :unserved t :unsorted t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::irsensor::IIrSensorServer" 317 "RunIrLedProcessor"
  :args ((pid pid) (in-raw (bytes #x10 8)))
  :unserved t :unsorted t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::irsensor::IIrSensorServer" 318 "StopImageProcessorAsync"
  :args ((pid pid) (in-raw (bytes #x8 8)))
  :unserved t :unsorted t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::irsensor::IIrSensorServer" 319 "ActivateIrsensorWithFunctionLevel"
  :args ((pid pid) (in-raw (bytes #x8 8)))
  :unserved t :unsorted t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::irsensor::IIrSensorSystemServer" 500 "SetAppletResourceUserId"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::irsensor::IIrSensorSystemServer" 501 "RegisterAppletResourceUserId"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::irsensor::IIrSensorSystemServer" 502 "UnregisterAppletResourceUserId"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::irsensor::IIrSensorSystemServer" 503 "EnableAppletToGetInput"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")
