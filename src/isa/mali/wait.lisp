;;;; wait.lisp - how the Mali raw host's submission blocks (panfrost; kbase's job events): its waits in core's shared vocabulary.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; docs/hostisa.md. The ioctls are kmd.lisp's and drm.lisp's. Declared, not measured: no Mali here.

(in-package :isa.mali)

;; panfrost: a submit signals its out syncobj (exported as a sync file: :fd)
(defapicall :mali "DRM_IOCTL_PANFROST_SUBMIT" :kind :issue :writes (js) :gives done :fd t)
(defapicall :mali "DRM_IOCTL_PANFROST_WAIT_BO" :kind :wait :takes done :on :fence)
;; kbase: a job's completion is an event read from the device's fd
(defapicall :mali "KBASE_IOCTL_JOB_SUBMIT" :kind :issue :writes (js) :gives done)
(defapicall :mali "kbase-event-read" :kind :poll :takes done :fd t)
