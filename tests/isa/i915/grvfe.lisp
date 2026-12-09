;;;; grvfe.lisp - grvfk.lisp's float kinds on the EU guest (the reference kernel).
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :present)

(defvar *gfkd* (isa.i915:make-i915-drm))

(let ((d *gfkd*))
  (when (and (= (isa.i915:i915-drm-open d) 1) (= (isa.i915:i915-drm-context d) 1)
             (= (isa.i915:i915-drm-alloc d #x10000) 0) (= (isa.i915:i915-drm-alloc d #x10000) 1)
             (= (isa.i915:i915-drm-alloc d #x10000) 2))
    (gfk-all d 800))
  (isa.i915:i915-drm-close d))
