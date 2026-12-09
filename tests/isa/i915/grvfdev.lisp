;;;; grvfdev.lisp - grvfk.lisp's float kinds on the device (the target i915_grvfdev).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Every lane of an exact kind must be GRV-FOLD's: the EU's float arithmetic as the kit's IEEE
;;;; primitives, its NaN results made the kit's quiet NaN, its denormals kept (cr0.0).

(in-package :present)

(defvar *gfkd* (isa.i915:make-i915-drm))

(define-entry main "main" ()
  (let ((d *gfkd*) (ok 0))
    (declare (type u32 ok))
    (when (and (= (isa.i915:i915-drm-open d) 1) (= (isa.i915:i915-drm-check-chip d) 1)
               (= (isa.i915:i915-drm-context d) 1)
               (= (isa.i915:i915-drm-alloc d #x10000) 0) (= (isa.i915:i915-drm-alloc d #x10000) 1)
               (= (isa.i915:i915-drm-alloc d #x1000000) 2))
      (setq ok (gfk-all d 200000)))
    (host-write-string (if (= ok 1) "i915: grvf PASS" "i915: grvf FAIL"))
    (host-newline)
    (isa.i915:i915-drm-close d)))
