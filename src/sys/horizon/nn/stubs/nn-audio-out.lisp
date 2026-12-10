;;;; nn-audio-out.lisp - the nn functions of the family nn-audio-out with no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;; Copyright 2026 the ScarletNX contributors
;;;;
;;;; Each function a DEFHOOK with no body (../hook.lisp): its prototype, and the versions it holds for; its own
;;;; code runs. First taken from ScarletNX's .hook files ([SCARLETNX]).

(in-package :sys.horizon.nn)

(defhook nnaudio-open-out "_ZN2nn5audio12OpenAudioOutEPNS0_8AudioOutEPKcRKNS0_17AudioOutParameterE"
  :family nn-audio-out :ret :u32 :args ((out :addr) (name :addr) (params :addr))
  :layouts ((nn-audio-audio-out 0)))

(defhook nnaudio-open-out-event "_ZN2nn5audio12OpenAudioOutEPNS0_8AudioOutEPNS_2os11SystemEventEPKcRKNS0_17AudioOutParameterE"
  :family nn-audio-out :ret :u32 :args ((out :addr) (event :addr) (name :addr) (params :addr))
  :layouts ((nn-audio-audio-out 0)))

(defhook nnaudio-stop-out "_ZN2nn5audio12StopAudioOutEPNS0_8AudioOutE"
  :family nn-audio-out :ret :void :args ((out :addr))
  :a32 1)

(defhook nnaudio-close-out "_ZN2nn5audio13CloseAudioOutEPNS0_8AudioOutE"
  :family nn-audio-out :ret :void :args ((out :addr))
  :layouts ((nn-audio-audio-out 0)))

(defhook nnaudio-list-outs "_ZN2nn5audio13ListAudioOutsEPNS0_12AudioOutInfoEi"
  :family nn-audio-out :ret :i32 :args ((infos :addr) (count :i32))
  :a32 1)

(defhook nnaudio-start-out "_ZN2nn5audio13StartAudioOutEPNS0_8AudioOutE"
  :family nn-audio-out :ret :u32 :args ((out :addr))
  :a32 1)

(defhook nnaudio-get-out-state "_ZN2nn5audio16GetAudioOutStateEPKNS0_8AudioOutE"
  :family nn-audio-out :ret :u32 :args ((out :addr))
  :layouts ((nn-audio-audio-out 0)))

(defhook nnaudio-get-out-volume "_ZN2nn5audio17GetAudioOutVolumeEPKNS0_8AudioOutE"
  :family nn-audio-out :ret :f32 :args ((out :addr))
  :a32 1)

(defhook nnaudio-set-out-volume "_ZN2nn5audio17SetAudioOutVolumeEPNS0_8AudioOutEf"
  :family nn-audio-out :ret :void :args ((out :addr) (volume :f32))
  :a32 1)

(defhook nnaudio-open-default-out-event "_ZN2nn5audio19OpenDefaultAudioOutEPNS0_8AudioOutEPNS_2os11SystemEventERKNS0_17AudioOutParameterE"
  :family nn-audio-out :ret :u32 :args ((out :addr) (event :addr) (params :addr))
  :layouts ((nn-audio-audio-out 0)))

(defhook nnaudio-open-default-out "_ZN2nn5audio19OpenDefaultAudioOutEPNS0_8AudioOutERKNS0_17AudioOutParameterE"
  :family nn-audio-out :ret :u32 :args ((out :addr) (params :addr))
  :layouts ((nn-audio-audio-out 0)))

(defhook nnaudio-register-buffer-event "_ZN2nn5audio19RegisterBufferEventEPNS0_8AudioOutEPNS_2os11SystemEventE"
  :family nn-audio-out :ret :void :args ((out :addr) (event :addr))
  :a32 1)

(defhook nnaudio-append-out-buffer "_ZN2nn5audio20AppendAudioOutBufferEPNS0_8AudioOutEPNS0_14AudioOutBufferE"
  :family nn-audio-out :ret :bool :args ((out :addr) (buffer :addr))
  :a32 1)

(defhook nnaudio-flush-out-buffers "_ZN2nn5audio20FlushAudioOutBuffersEPNS0_8AudioOutE"
  :family nn-audio-out :ret :bool :args ((out :addr))
  :a32 1)

(defhook nnaudio-contains-out-buffer "_ZN2nn5audio22ContainsAudioOutBufferEPKNS0_8AudioOutEPKNS0_14AudioOutBufferE"
  :family nn-audio-out :ret :bool :args ((out :addr) (buffer :addr))
  :a32 1)

(defhook nnaudio-get-out-buffer-count "_ZN2nn5audio22GetAudioOutBufferCountEPKNS0_8AudioOutE"
  :family nn-audio-out :ret :i32 :args ((out :addr))
  :a32 1)

(defhook nnaudio-get-released-out-buffer "_ZN2nn5audio25GetReleasedAudioOutBufferEPNS0_8AudioOutE"
  :family nn-audio-out :ret :addr :args ((out :addr))
  :a32 1)

(defhook nnaudio-get-out-played-sample-count "_ZN2nn5audio28GetAudioOutPlayedSampleCountEPKNS0_8AudioOutE"
  :family nn-audio-out :ret :i64 :args ((out :addr))
  :a32 1)
