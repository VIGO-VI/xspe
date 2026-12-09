;;;; wait.lisp - how the Adreno raw host's submission blocks (KGSL and msm): its waits in core's shared vocabulary.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; docs/hostisa.md. The ioctls are kmd.lisp's. Declared, not measured: no Adreno here.

(in-package :isa.adreno)

;; KGSL: a command gives a timestamp; its wait blocks; KGSL_TIMESTAMP_EVENT gives a sync file for it (:fd)
(defapicall :adreno "IOCTL_KGSL_GPU_COMMAND" :kind :issue :writes (ring) :gives done)
(defapicall :adreno "IOCTL_KGSL_DEVICE_WAITTIMESTAMP_CTXTID" :kind :wait :takes done :on :fence)
(defapicall :adreno "IOCTL_KGSL_TIMESTAMP_EVENT" :kind :issue :takes done :gives done-fd :fd t)
;; msm: a submit gives a fence (with MSM_SUBMIT_FENCE_FD_OUT a sync file: :fd); its wait blocks
(defapicall :adreno "DRM_IOCTL_MSM_GEM_SUBMIT" :kind :issue :writes (ring) :gives done :fd t)
(defapicall :adreno "DRM_IOCTL_MSM_WAIT_FENCE" :kind :wait :takes done :on :fence)
