;;;; nn-audio-device.lisp - the nn functions of the family nn-audio-device with no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;; Copyright 2026 the ScarletNX contributors
;;;;
;;;; Each function a DEFHOOK with no body (../hook.lisp): its prototype, and the versions it holds for; its own
;;;; code runs. First taken from ScarletNX's .hook files ([SCARLETNX]).

(in-package :sys.horizon.nn)

(defhook nnaudio-list-device-names "_ZN2nn5audio19ListAudioDeviceNameEPNS0_15AudioDeviceNameEi"
  :family nn-audio-device :ret :i32 :args ((names :addr) (count :i32))
  :a32 1)

(defhook nnaudio-list-device-names "_ZN2nn5audio25ListAudioOutputDeviceNameEPNS0_15AudioDeviceNameEi"
  :family nn-audio-device :ret :i32 :args ((names :addr) (count :i32)))

(defhook nnaudio-get-active-device-channel-count "_ZN2nn5audio21GetActiveChannelCountEv"
  :family nn-audio-device :ret :i32 :args ()
  :a32 1)

(defhook nnaudio-get-active-device-channel-count "_ZN2nn5audio41GetActiveAudioDeviceChannelCountForOutputEv"
  :family nn-audio-device :ret :i32 :args ()
  :a32 1)

(defhook nnaudio-get-active-device-name "_ZN2nn5audio24GetActiveAudioDeviceNameEPNS0_15AudioDeviceNameE"
  :family nn-audio-device :ret :void :args ((name :addr))
  :a32 1)

(defhook nnaudio-get-active-device-name "_ZN2nn5audio30GetActiveAudioOutputDeviceNameEPNS0_15AudioDeviceNameE"
  :family nn-audio-device :ret :void :args ((name :addr)))

(defhook nnaudio-get-device-output-volume "_ZN2nn5audio26GetAudioDeviceOutputVolumeEPKNS0_15AudioDeviceNameE"
  :family nn-audio-device :ret :f32 :args ((name :addr))
  :a32 1)

(defhook nnaudio-set-device-output-volume "_ZN2nn5audio26SetAudioDeviceOutputVolumeEPKNS0_15AudioDeviceNameEf"
  :family nn-audio-device :ret :void :args ((name :addr) (volume :f32))
  :a32 1)

(defhook nnaudio-acquire-device-notification "_ZN2nn5audio35AcquireAudioInputDeviceNotificationEPNS_2os11SystemEventE"
  :family nn-audio-device :ret :void :args ((event :addr)))

(defhook nnaudio-acquire-device-notification "_ZN2nn5audio36AcquireAudioOutputDeviceNotificationEPNS_2os11SystemEventE"
  :family nn-audio-device :ret :void :args ((event :addr)))

(defhook nnaudio-release-device-notification "_ZN2nn5audio35ReleaseAudioInputDeviceNotificationEPNS_2os11SystemEventE"
  :family nn-audio-device :ret :void :args ((event :addr)))

(defhook nnaudio-release-device-notification "_ZN2nn5audio36ReleaseAudioOutputDeviceNotificationEPNS_2os11SystemEventE"
  :family nn-audio-device :ret :void :args ((event :addr)))

(defhook nnaudio-acquire-device-switch-event "_ZN2nn5audio36AcquireAudioDeviceSwitchNotificationEPNS_2os11SystemEventE"
  :family nn-audio-device :ret :void :args ((event :addr))
  :a32 1)

(defhook nnaudio-acquire-device-input-event "_ZN2nn5audio38AcquireAudioDeviceNotificationForInputEPNS_2os11SystemEventE"
  :family nn-audio-device :ret :void :args ((event :addr))
  :a32 1)

(defhook nnaudio-acquire-device-output-event "_ZN2nn5audio39AcquireAudioDeviceNotificationForOutputEPNS_2os11SystemEventE"
  :family nn-audio-device :ret :void :args ((event :addr))
  :a32 1)

(defhook nnaudio-is-device-auto-tune "_ZN2nn5audio39IsDeviceOutputVolumeAutoTuneModeEnabledEv"
  :family nn-audio-device :ret :bool :args ())

(defhook nnaudio-set-device-auto-tune "_ZN2nn5audio40SetDeviceOutputVolumeAutoTuneModeEnabledEb"
  :family nn-audio-device :ret :void :args ((enabled :bool)))
