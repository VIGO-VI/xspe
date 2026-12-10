;;;; dp2hdmi.lisp - the IPC declarations of dp2hdmi's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::dp2hdmi::detail::IDp2hdmiController" :fallback "stub_ok")

(defipc-command "nn::dp2hdmi::detail::IDp2hdmiController" 0 "GetFirmwareVersion"
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::dp2hdmi::detail::IDp2hdmiController" 1 "GetAvailableFirmwareVersion"
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::dp2hdmi::detail::IDp2hdmiController" 2 "CheckFirmwareUpdateRequired"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::dp2hdmi::detail::IDp2hdmiController" 3 "StartFirmwareUpdate"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::dp2hdmi::detail::IDp2hdmiController" 4 "StartFirmwareUpdateWithSpecifiedImage"
  :args ((in-raw (bytes #x4 4)))
  :handles ((handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::dp2hdmi::detail::IDp2hdmiController" 5 "GetFirmwareUpdateState"
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "GetFirmwareUpdateState 0.0.0+; OverwriteFirmware 11.0.0-11.0.1" :layout "ns1/23.0.1")

(defipc-command "nn::dp2hdmi::detail::IDp2hdmiController" 6 "ResetDevice"
  :unserved t :firmware "ResetDevice 0.0.0+; OverwriteFirmwareWithSpecifiedImage 11.0.0-11.0.1" :layout "ns1/23.0.1")

(defipc-command "nn::dp2hdmi::detail::IDp2hdmiController" 7 "StartBootFirmwareUpdate"
  :unserved t :nosig t :firmware "GetFirmwareUpdateState 11.0.0-11.0.1; StartBootFirmwareUpdate 16.0.0-18.1.0")

(defipc-command "nn::dp2hdmi::detail::IDp2hdmiController" 8 "StartBootFirmwareUpdateWithSpecifiedImage"
  :args ((in-raw (bytes #x4 4)))
  :handles ((handle0 copy))
  :unserved t :firmware "ResetDevice 11.0.0-11.0.1; StartBootFirmwareUpdateWithSpecifiedImage 16.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::dp2hdmi::detail::IDp2hdmiController" 9 "GetBootFirmwareVersion"
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "17.0.0+" :layout "ns1/23.0.1")
