;;;; lbl.lisp - the IPC declarations of lbl's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::lbl::detail::ILblController" :fallback "stub_ok")

(defipc-command "nn::lbl::detail::ILblController" 0 "SaveCurrentSetting"
  :unserved t :firmware "SaveCurrentSetting 0.0.0+; SaveCurrentSetting 0.0.0+; SaveCurrentSetting 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lbl::detail::ILblController" 1 "LoadCurrentSetting"
  :unserved t :firmware "LoadCurrentSetting 0.0.0+; LoadCurrentSetting 0.0.0+; LoadCurrentSetting 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lbl::detail::ILblController" 2 "SetCurrentBrightnessSetting"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "SetCurrentBrightnessSetting 0.0.0+; SetCurrentBrightnessSetting 0.0.0+; SetCurrentBrightnessSetting 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lbl::detail::ILblController" 3 "GetCurrentBrightnessSetting"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "GetCurrentBrightnessSetting 0.0.0+; GetCurrentBrightnessSetting 0.0.0+; GetCurrentBrightnessSetting 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lbl::detail::ILblController" 4 "ApplyCurrentBrightnessSettingToBacklight"
  :unserved t :firmware "ApplyCurrentBrightnessSettingToBacklight 0.0.0+; ApplyCurrentBrightnessSettingToBacklight 0.0.0+; ApplyCurrentBrightnessSettingToBacklight 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lbl::detail::ILblController" 5 "GetBrightnessSettingAppliedToBacklight"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "GetBrightnessSettingAppliedToBacklight 0.0.0+; GetBrightnessSettingAppliedToBacklight 0.0.0+; GetBrightnessSettingAppliedToBacklight 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lbl::detail::ILblController" 6 "SwitchBacklightOn"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "SwitchBacklightOn 0.0.0+; SwitchBacklightOn 0.0.0+; SwitchBacklightOn 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lbl::detail::ILblController" 7 "SwitchBacklightOff"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "SwitchBacklightOff 0.0.0+; SwitchBacklightOff 0.0.0+; SwitchBacklightOff 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lbl::detail::ILblController" 8 "GetBacklightSwitchStatus"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "GetBacklightSwitchStatus 0.0.0+; GetBacklightSwitchStatus 0.0.0+; GetBacklightSwitchStatus 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lbl::detail::ILblController" 9 "EnableDimming"
  :unserved t :firmware "EnableDimming 0.0.0+; EnableDimming 0.0.0+; EnableDimming 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lbl::detail::ILblController" 10 "DisableDimming"
  :unserved t :firmware "DisableDimming 0.0.0+; DisableDimming 0.0.0+; DisableDimming 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lbl::detail::ILblController" 11 "IsDimmingEnabled"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "IsDimmingEnabled 0.0.0+; IsDimmingEnabled 0.0.0+; IsDimmingEnabled 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lbl::detail::ILblController" 12 "EnableAutoBrightnessControl"
  :unserved t :firmware "EnableAutoBrightnessControl 0.0.0+; EnableAutoBrightnessControl 0.0.0+; EnableAutoBrightnessControl 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lbl::detail::ILblController" 13 "DisableAutoBrightnessControl"
  :unserved t :firmware "DisableAutoBrightnessControl 0.0.0+; DisableAutoBrightnessControl 0.0.0+; DisableAutoBrightnessControl 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lbl::detail::ILblController" 14 "IsAutoBrightnessControlEnabled"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "IsAutoBrightnessControlEnabled 0.0.0+; IsAutoBrightnessControlEnabled 0.0.0+; IsAutoBrightnessControlEnabled 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lbl::detail::ILblController" 15 "SetAmbientLightSensorValue"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "SetAmbientLightSensorValue 0.0.0+; SetAmbientLightSensorValue 0.0.0+; SetAmbientLightSensorValue 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lbl::detail::ILblController" 16 "GetAmbientLightSensorValue"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "GetAmbientLightSensorValue 0.0.0+; GetAmbientLightSensorValue 0.0.0+; GetAmbientLightSensorValue 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lbl::detail::ILblController" 17 "SetBrightnessReflectionDelayLevel"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "SetBrightnessReflectionDelayLevel 0.0.0+; SetBrightnessReflectionDelayLevel 0.0.0+; SetBrightnessReflectionDelayLevel 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lbl::detail::ILblController" 18 "GetBrightnessReflectionDelayLevel"
  :args ((in-raw (bytes #x4 4)))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "GetBrightnessReflectionDelayLevel 0.0.0+; GetBrightnessReflectionDelayLevel 0.0.0+; GetBrightnessReflectionDelayLevel 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lbl::detail::ILblController" 19 "SetCurrentBrightnessMapping"
  :args ((in-raw (bytes #xC 4)))
  :unserved t :firmware "SetCurrentBrightnessMapping 0.0.0+; SetCurrentBrightnessMapping 0.0.0+; SetCurrentBrightnessMapping 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lbl::detail::ILblController" 20 "GetCurrentBrightnessMapping"
  :outs ((out-raw (bytes #xC 4)))
  :unserved t :firmware "GetCurrentBrightnessMapping 0.0.0+; GetCurrentBrightnessMapping 0.0.0+; GetCurrentBrightnessMapping 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lbl::detail::ILblController" 21 "SetCurrentAmbientLightSensorMapping"
  :args ((in-raw (bytes #xC 4)))
  :unserved t :firmware "SetCurrentAmbientLightSensorMapping 0.0.0+; SetCurrentAmbientLightSensorMapping 0.0.0+; SetCurrentAmbientLightSensorMapping 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lbl::detail::ILblController" 22 "GetCurrentAmbientLightSensorMapping"
  :outs ((out-raw (bytes #xC 4)))
  :unserved t :firmware "GetCurrentAmbientLightSensorMapping 0.0.0+; GetCurrentAmbientLightSensorMapping 0.0.0+; GetCurrentAmbientLightSensorMapping 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lbl::detail::ILblController" 23 "IsAmbientLightSensorAvailable"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "IsAmbientLightSensorAvailable 3.0.0+; IsAmbientLightSensorAvailable 3.0.0+; IsAmbientLightSensorAvailable 3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lbl::detail::ILblController" 24 "SetCurrentBrightnessSettingForVrMode"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "SetCurrentBrightnessSettingForVrMode 3.0.0+; SetCurrentBrightnessSettingForVrMode 3.0.0+; SetCurrentBrightnessSettingForVrMode 3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lbl::detail::ILblController" 25 "GetCurrentBrightnessSettingForVrMode"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "GetCurrentBrightnessSettingForVrMode 3.0.0+; GetCurrentBrightnessSettingForVrMode 3.0.0+; GetCurrentBrightnessSettingForVrMode 3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lbl::detail::ILblController" 26 "EnableVrMode"
  :unserved t :firmware "EnableVrMode 3.0.0+; EnableVrMode 3.0.0+; EnableVrMode 3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lbl::detail::ILblController" 27 "DisableVrMode"
  :unserved t :firmware "DisableVrMode 3.0.0+; DisableVrMode 3.0.0+; DisableVrMode 3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lbl::detail::ILblController" 28 "IsVrModeEnabled"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "IsVrModeEnabled 3.0.0+; IsVrModeEnabled 3.0.0+; IsVrModeEnabled 3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::lbl::detail::ILblController" 29 "IsAutoBrightnessControlSupported"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "IsAutoBrightnessControlSupported 7.0.0+; IsAutoBrightnessControlSupported 7.0.0+; IsAutoBrightnessControlSupported 7.0.0+" :layout "ns1/23.0.1")
