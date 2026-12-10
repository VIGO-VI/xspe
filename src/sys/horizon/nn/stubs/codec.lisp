;;;; codec.lisp - the nn functions of the family codec with no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;; Copyright 2026 the ScarletNX contributors
;;;;
;;;; Each function a DEFHOOK with no body (../hook.lisp): its prototype, and the versions it holds for; its own
;;;; code runs. First taken from ScarletNX's .hook files ([SCARLETNX]).

(in-package :sys.horizon.nn)

(defhook codec-decoder-reset "_ZN2nn5codec24ResetHardwareOpusDecoderEPNS0_23HardwareOpusDecoderTypeE"
  :family codec :ret :void :args ((decoder :addr))
  :a32 1)

(defhook codec-decoder-finalize "_ZN2nn5codec27FinalizeHardwareOpusDecoderEPNS0_23HardwareOpusDecoderTypeE"
  :family codec :ret :void :args ((decoder :addr))
  :a32 1)

(defhook codec-decoder-init "_ZN2nn5codec29InitializeHardwareOpusDecoderEPNS0_23HardwareOpusDecoderTypeEiiNS_8TimeSpanEPNS0_30HardwareOpusDecoderManagerTypeE"
  :family codec :ret :u32 :args ((decoder :addr) (rate :i32) (channels :i32) (frame :i64) (manager :addr)))

(defhook codec-manager-execute "_ZN2nn5codec34ExecuteHardwareOpusDecoderDecodingEPNS0_30HardwareOpusDecoderManagerTypeE"
  :family codec :ret :u32 :args ((manager :addr)))

(defhook codec-manager-finalize "_ZN2nn5codec34FinalizeHardwareOpusDecoderManagerEPNS0_30HardwareOpusDecoderManagerTypeE"
  :family codec :ret :void :args ((manager :addr)))

(defhook codec-decoder-enqueue "_ZN2nn5codec36EnqueueOpusDataToHardwareOpusDecoderEPNS0_23HardwareOpusDecoderTypeEPmPKvm"
  :family codec :ret :u32 :args ((decoder :addr) (consumed :addr) (data :addr) (size :u64)))

(defhook codec-manager-init "_ZN2nn5codec36InitializeHardwareOpusDecoderManagerEPNS0_30HardwareOpusDecoderManagerTypeEPNS_2os15SystemEventTypeEiiNS_8TimeSpanEiiPvm"
  :family codec :ret :u32 :args ((manager :addr) (event :addr) (rate :i32) (channels :i32) (frame :i64) (decoders :i32) (buffers :i32) (work :addr)))

(defhook codec-manager-work-size "_ZN2nn5codec43GetHardwareOpusDecoderManagerWorkBufferSizeEiiNS_8TimeSpanEii"
  :family codec :ret :u64 :args ((rate :i32) (channels :i32) (frame :i64) (decoders :i32) (buffers :i32)))

(defhook codec-manager-free-buffers "_ZN2nn5codec46GetHardwareOpusDecoderManagerFreeIoBufferCountEPKNS0_30HardwareOpusDecoderManagerTypeE"
  :family codec :ret :i32 :args ((manager :addr)))

(defhook codec-decoder-waiting "_ZN2nn5codec47GetHardwareOpusDecoderWaitingDecodeRequestCountEPKNS0_23HardwareOpusDecoderTypeE"
  :family codec :ret :i32 :args ((decoder :addr)))

(defhook codec-decoder-dequeue "_ZN2nn5codec48DequeuePcmInterleavedDataFromHardwareOpusDecoderEPNS0_23HardwareOpusDecoderTypeEPiPsm"
  :family codec :ret :u32 :args ((decoder :addr) (samples :addr) (out :addr) (size :u64)))

(defhook codec-decoder-completed "_ZN2nn5codec49GetHardwareOpusDecoderCompletedDecodeRequestCountEPKNS0_23HardwareOpusDecoderTypeE"
  :family codec :ret :i32 :args ((decoder :addr)))

(defhook codec-decoder-executing "_ZN2nn5codec49GetHardwareOpusDecoderExecutingDecodeRequestCountEPKNS0_23HardwareOpusDecoderTypeE"
  :family codec :ret :i32 :args ((decoder :addr)))
