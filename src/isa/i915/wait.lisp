;;;; wait.lisp - how the i915 raw host's DRM submission blocks: its waits in core's shared vocabulary (DEFAPICALL).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; docs/hostisa.md. The ioctls are drm.lisp's; this file says which return at once and which wait. Declared, not
;;;; measured: the UHD 630 of fbsd-srv drives the desktop and is never used here. The scanout (KMS's atomic commit
;;;; with a page-flip event) is DRM/KMS, a host-only API: src/hostisa/gpu/i915.lisp.

(in-package :isa.i915)

(defapicall :i915 "DRM_IOCTL_I915_GEM_EXECBUFFER2"
  :kind :issue :operands ((batch :slot)) :writes (engine) :gives done)   ; with I915_EXEC_FENCE_OUT a sync file: :fd
(defapicall :i915 "DRM_IOCTL_I915_GEM_WAIT" :kind :wait :takes done :on :fence)
(defapicall :i915 "DRM_IOCTL_SYNCOBJ_WAIT" :kind :wait :takes done :on :fence)
