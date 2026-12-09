;;;; grvtddev.lisp - grvtdk.lisp's cases on the device (the target i915_grvtddev).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Its "texels" lines of the decoders built must be tests/golden/present_texdecgpu.out's, the Vulkan
;;;; device's: each texel against core's decoder.

(in-package :present)

(defvar *gtdd* (isa.i915:make-i915-drm))

(define-entry main "main" ()
  (let ((d *gtdd*) (ok 0))
    (declare (type (unsigned-byte 32) ok))
    (when (and (= (isa.i915:i915-drm-open d) 1) (= (isa.i915:i915-drm-check-chip d) 1)
               (= (isa.i915:i915-drm-context d) 1)
               (= (isa.i915:i915-drm-alloc d #x10000) 0) (= (isa.i915:i915-drm-alloc d #x10000) 1)
               (= (isa.i915:i915-drm-alloc d #x40000) 2))
      (setq ok (gtd-cases d)))
    (host-write-string (if (= ok 1) "i915: texdec PASS" "i915: texdec FAIL"))
    (host-newline)
    (isa.i915:i915-drm-close d)))
