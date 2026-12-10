;;;; gs.lisp - the nn functions of the family gs with no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;; Copyright 2026 the ScarletNX contributors
;;;;
;;;; Each function a DEFHOOK with no body (../hook.lisp): its prototype, and the versions it holds for; its own
;;;; code runs. First taken from ScarletNX's .hook files ([SCARLETNX]).

(in-package :sys.horizon.nn)

(defhook gs-read-user-image-nv12 "_ZN2nn2gs3sdk17ReadUserImageNv12EPvmmS2_mmRKNS_3gsv22CpuUserImageDescriptorEPKvtttt"
  :family gs :ret :u32 :args ((dst-y :addr) (size-y :u64) (pitch-y :u64) (dst-uv :addr) (size-uv :u64) (pitch-uv :u64) (descriptor :addr) (src :addr)))
