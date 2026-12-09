;;;; cs.lisp - csfill.lisp's kernel and batch against the reference kernel: the batch checked and traced, the kernel's words.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The reference runs no EU code: this test shows what the device is given (the kernel's instructions,
;;;; the commands of the dispatch with the walker's dwords) and that the batch check takes it.

(in-package :isa.i915)

(let ((d *csd*))
  (when (and (= (i915-drm-open d) 1) (= (i915-drm-context d) 1) (= (i915-drm-alloc d #x10000) 0)
             (= (i915-drm-alloc d #x10000) 1) (= (i915-drm-alloc d #x10000) 2))
    (let ((n (csfill-kernel)))
      (dotimes (k n)
        (format t "kernel ~2D: ~16,'0X ~16,'0X~%" k (eu-code-hi k) (eu-code-lo k)))
      (setf (aref *csfill-curbe* 0) 64 (aref *csfill-curbe* 1) #xC0FFEE15 (aref *csfill-curbe* 2) 15)
      (format t "run: ~D~%" (i915-cs-run d 0 1 2 n 2 *csfill-curbe*))))
  (i915-drm-close d))
