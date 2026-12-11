;;;; g13g.lisp - the AGX model g13g: the Apple M1's GPU (G13G, revision A0), as the Asahi driver reports it.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; What DRM_IOCTL_ASAHI_GET_PARAMS's group 0 (struct drm_asahi_params_global, [MESAAGX]
;;;; include/drm-uapi/asahi_drm.h) holds for this GPU, as the guest device answers it (dev.lisp) and the raw
;;;; host checks it (drm.lisp). :generation 13, :variant G (71, the base die), :revision 0 (A0): Mesa's
;;;; drm-shim device (src/asahi/drm-shim/asahi_noop.c) and its name rule (src/asahi/lib/agx_device.c: "Apple M1
;;;; (G13G A0)"). :vm-start, :vm-end and the timestamp frequency are the drm-shim's. :chip-id #x8103, one die,
;;;; one cluster of 8 cores, 1278 MHz and :vm-kernel-min-size are the M1's *(unverified)*: no M1 here to read
;;;; them from, and Mesa reads none of them for a compute dispatch. :simd-width is a SIMD group's threads
;;;; (Mesa's api_subgroup_size 32). UNVERIFIED: no run on Apple hardware.

(in-package :isa.agx)

(defmodel g13g :family agx :isa agx :role :gpu
  :doc "Apple M1 GPU (G13G A0) as the Asahi DRM driver reports it"
  :generation 13 :variant 71 :revision 0 :chip-id #x8103 :num-dies 1 :num-clusters 1 :cores-per-cluster 8
  :max-frequency-khz 1278000 :core-mask #xFF :vm-start #x4000 :vm-end #x7FFFFF8000
  :vm-kernel-min-size #x800000000 :max-commands 64 :max-attachments 64 :timestamp-hz 1000000000
  :simd-width 32)
