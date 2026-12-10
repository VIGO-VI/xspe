;;;; audio-stream.lisp - the nn functions of the family audio-stream with no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;; Copyright 2026 the ScarletNX contributors
;;;;
;;;; Each function a DEFHOOK with no body (../hook.lisp): its prototype, and the versions it holds for; its own
;;;; code runs. First taken from ScarletNX's .hook files ([SCARLETNX]).

(in-package :sys.horizon.nn)

(defhook audio-open-input-event "_ZN2nn5audio15OpenInputStreamEPNS0_15InputStreamTypeEPNS_2os11SystemEventEPvmRKNS0_15AudioDeviceNameERKNS0_12StreamFormatEii"
  :family audio-stream :ret :u32 :args ((stream :addr) (event :addr) (work :addr) (size :u64) (device :addr) (format :addr) (capacity :i32) (threshold :i32)))

(defhook audio-open-input "_ZN2nn5audio15OpenInputStreamEPNS0_15InputStreamTypeEPvmRKNS0_15AudioDeviceNameERKNS0_12StreamFormatEi"
  :family audio-stream :ret :u32 :args ((stream :addr) (work :addr) (size :u64) (device :addr) (format :addr) (capacity :i32)))

(defhook audio-read-input "_ZN2nn5audio15ReadInputStreamEPNS0_15InputStreamTypeEPvi"
  :family audio-stream :ret :i32 :args ((stream :addr) (data :addr) (frames :i32)))

(defhook audio-stop-input "_ZN2nn5audio15StopInputStreamEPNS0_15InputStreamTypeE"
  :family audio-stream :ret :u32 :args ((stream :addr)))

(defhook audio-close-input "_ZN2nn5audio16CloseInputStreamEPNS0_15InputStreamTypeE"
  :family audio-stream :ret :void :args ((stream :addr)))

(defhook audio-open-stream-event "_ZN2nn5audio16OpenOutputStreamEPNS0_16OutputStreamTypeEPNS_2os11SystemEventEPvmRKNS0_15AudioDeviceNameERKNS0_12StreamFormatEii"
  :family audio-stream :ret :u32 :args ((stream :addr) (event :addr) (work :addr) (size :u64) (device :addr) (format :addr) (capacity :i32) (threshold :i32)))

(defhook audio-open-stream-event "_ZN2nn5audio16OpenOutputStreamEPNS0_16OutputStreamTypeEPNS_2os11SystemEventEPvmRKNS0_15AudioDeviceNameERKNS0_12StreamFormatEiiNS_4util10BitFlagSetILi32ENS0_16OutputStreamFlagEEE"
  :family audio-stream :ret :u32 :args ((stream :addr) (event :addr) (work :addr) (size :u64) (device :addr) (format :addr) (capacity :i32) (threshold :i32)))

(defhook audio-open-stream "_ZN2nn5audio16OpenOutputStreamEPNS0_16OutputStreamTypeEPvmRKNS0_15AudioDeviceNameERKNS0_12StreamFormatEiNS_4util10BitFlagSetILi32ENS0_16OutputStreamFlagEEE"
  :family audio-stream :ret :u32 :args ((stream :addr) (work :addr) (size :u64) (device :addr) (format :addr) (capacity :i32) (flags :u32)))

(defhook audio-purge-input "_ZN2nn5audio16PurgeInputStreamEPNS0_15InputStreamTypeE"
  :family audio-stream :ret :u32 :args ((stream :addr)))

(defhook audio-start-input "_ZN2nn5audio16StartInputStreamEPNS0_15InputStreamTypeE"
  :family audio-stream :ret :u32 :args ((stream :addr)))

(defhook audio-stop-stream "_ZN2nn5audio16StopOutputStreamEPNS0_16OutputStreamTypeE"
  :family audio-stream :ret :u32 :args ((stream :addr)))

(defhook audio-close-stream "_ZN2nn5audio17CloseOutputStreamEPNS0_16OutputStreamTypeE"
  :family audio-stream :ret :void :args ((stream :addr)))

(defhook audio-purge-stream "_ZN2nn5audio17PurgeOutputStreamEPNS0_16OutputStreamTypeE"
  :family audio-stream :ret :u32 :args ((stream :addr)))

(defhook audio-start-stream "_ZN2nn5audio17StartOutputStreamEPNS0_16OutputStreamTypeE"
  :family audio-stream :ret :u32 :args ((stream :addr)))

(defhook audio-write-stream "_ZN2nn5audio17WriteOutputStreamEPNS0_16OutputStreamTypeEPKvi"
  :family audio-stream :ret :i32 :args ((stream :addr) (data :addr) (frames :i32)))

(defhook audio-input-gain "_ZN2nn5audio18GetInputStreamGainEPKNS0_15InputStreamTypeE"
  :family audio-stream :ret :f32 :args ((stream :addr)))

(defhook audio-set-input-gain "_ZN2nn5audio18SetInputStreamGainEPNS0_15InputStreamTypeEfNS_8TimeSpanE"
  :family audio-stream :ret :void :args ((stream :addr) (gain :f32) (fade :i64)))

(defhook audio-input-state "_ZN2nn5audio19GetInputStreamStateEPKNS0_15InputStreamTypeE"
  :family audio-stream :ret :u32 :args ((stream :addr)))

(defhook audio-set-stream-gain "_ZN2nn5audio19SetOutputStreamGainEPNS0_16OutputStreamTypeEfNS_8TimeSpanE"
  :family audio-stream :ret :void :args ((stream :addr) (gain :f32) (fade :i64)))

(defhook audio-input-format "_ZN2nn5audio20GetInputStreamFormatEPKNS0_15InputStreamTypeE"
  :family audio-stream :ret :addr :args ((stream :addr)))

(defhook audio-stream-state "_ZN2nn5audio20GetOutputStreamStateEPKNS0_16OutputStreamTypeE"
  :family audio-stream :ret :u32 :args ((stream :addr)))

(defhook audio-list-virtual-inputs "_ZN2nn5audio23ListVirtualInputDevicesEPNS0_15AudioDeviceNameEi"
  :family audio-stream :ret :i32 :args ((names :addr) (count :i32)))

(defhook audio-stream-statistics "_ZN2nn5audio24GetInputStreamStatisticsEPNS0_15InputStreamTypeEb"
  :family audio-stream :ret :void :args ((stream :addr) (reset :bool)))

(defhook audio-stream-statistics "_ZN2nn5audio25GetOutputStreamStatisticsEPNS0_16OutputStreamTypeEb"
  :family audio-stream :ret :void :args ((stream :addr) (reset :bool)))

(defhook audio-default-virtual-input "_ZN2nn5audio28GetDefaultVirtualInputDeviceEPNS0_15AudioDeviceNameE"
  :family audio-stream :ret :u32 :args ((name :addr)))

(defhook audio-input-free-frames "_ZN2nn5audio28GetInputStreamFreeFrameCountEPKNS0_15InputStreamTypeE"
  :family audio-stream :ret :i32 :args ((stream :addr)))

(defhook audio-default-virtual-output "_ZN2nn5audio29GetDefaultVirtualOutputDeviceEPNS0_15AudioDeviceNameE"
  :family audio-stream :ret :u32 :args ((name :addr)))

(defhook audio-stream-free-frames "_ZN2nn5audio29GetOutputStreamFreeFrameCountEPKNS0_16OutputStreamTypeE"
  :family audio-stream :ret :i32 :args ((stream :addr)))

(defhook audio-input-filled-frames "_ZN2nn5audio30GetInputStreamFilledFrameCountEPKNS0_15InputStreamTypeE"
  :family audio-stream :ret :i32 :args ((stream :addr)))

(defhook audio-stream-filled-frames "_ZN2nn5audio31GetOutputStreamFilledFrameCountEPKNS0_16OutputStreamTypeE"
  :family audio-stream :ret :i32 :args ((stream :addr)))

(defhook audio-virtual-input-properties "_ZN2nn5audio31GetVirtualInputDevicePropertiesEPNS0_23VirtualDevicePropertiesERKNS0_15AudioDeviceNameE"
  :family audio-stream :ret :u32 :args ((props :addr) (name :addr)))

(defhook audio-input-capacity-frames "_ZN2nn5audio32GetInputStreamCapacityFrameCountEPKNS0_15InputStreamTypeE"
  :family audio-stream :ret :i32 :args ((stream :addr)))

(defhook audio-virtual-output-properties "_ZN2nn5audio32GetVirtualOutputDevicePropertiesEPNS0_23VirtualDevicePropertiesERKNS0_15AudioDeviceNameE"
  :family audio-stream :ret :u32 :args ((props :addr) (name :addr)))
