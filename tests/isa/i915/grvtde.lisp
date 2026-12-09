;;;; grvtde.lisp - grvtdk.lisp's cases on the EU guest (the reference kernel).
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :present)

(defvar *gtdd* (isa.i915:make-i915-drm))

(let ((d *gtdd*))
  (when (and (= (isa.i915:i915-drm-open d) 1) (= (isa.i915:i915-drm-context d) 1)
             (= (isa.i915:i915-drm-alloc d #x10000) 0) (= (isa.i915:i915-drm-alloc d #x10000) 1)
             (= (isa.i915:i915-drm-alloc d #x40000) 2))
    (gtd-cases d))
  (isa.i915:i915-drm-close d))
