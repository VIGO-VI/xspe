;;;; i915.lisp - the i915 raw host's scanout (XSPE_GPU=i915): DRM/KMS's atomic commit and page-flip event, host-only.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; docs/hostisa.md. The submission (execbuffer2, its fences) is src/isa/i915's (wait.lisp); the scanout is KMS, a
;;;; host-only API. Declared only: on fbsd-srv the UHD 630 drives the desktop and is never driven here, so nothing is
;;;; measured; the kit shows i915's frames through the window today (the screen resolute), and this table is the
;;;; one a raw scanout (no window system) will follow. The flip: DRM_IOCTL_MODE_ATOMIC with DRM_MODE_ATOMIC_NONBLOCK
;;;; | DRM_MODE_PAGE_FLIP_EVENT (an issue; the plane's FB_ID and the in-fence of the frame's batch), its event read
;;;; from the DRM fd (drm_event_vblank: the vblank's sequence and its stamp, CLOCK_MONOTONIC): the frame's stamp.
;;;; Its latch is the kernel's vblank evasion (intel_pipe_update_start, VBLANK_EVASION_TIME_US 100 us, Linux 6.x
;;;; drivers/gpu/drm/i915/display/intel_vblank.c): a real CRTC only.

(in-package :isel)

(defhostisa i915-kms
  :row ("XSPE_GPU" "i915")
  :clock :monotonic
  :resources ((crtc :surface) (fb :slots 2))
  :sources ((vblank :kind :periodic :fd t :latch 300000 :latch-real 300000 :latch-real-verified nil))
  :scanout (:source vblank :complete page-flip-event :poll read-drm-events :issue atomic-commit))

(defhostcmd i915-kms atomic-commit
  :kind :issue :operands ((fb :slot) (in-fence :fd)) :reads (fb) :writes (crtc) :gives flipped
  :holds (fb :until flipped))
(defhostcmd i915-kms page-flip-event :kind :wait :takes flipped :on :vblank :fd t)
(defhostcmd i915-kms read-drm-events :kind :poll :takes flipped :fd t)
