;;;; lowerkmd.lisp - both loading paths lowered to C with the mali resolute, on a host with no Mali: what each refusal names.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; kbase's /dev/mali0 is absent; the render nodes there are (this host's i915) belong to no panthor or
;;;; panfrost: each is opened, asked its driver's name (DRM_IOCTL_VERSION) and closed.

(in-package :isa.mali)

(defvar *kb0* (make-kb))
(declaim (type kb *kb0*))
(defvar *pd0* (make-pd))
(declaim (type pd *pd0*))

(define-entry main "main" ()
  (let ((r (kb-open *kb0* "/dev/mali0")))
    (host-write-string "kbase open: ")
    (host-write-dec r)
    (host-newline)
    (kb-close *kb0*))
  (let ((r (pd-open *pd0*)))
    (host-write-string "panthor/panfrost open: ")
    (host-write-dec r)
    (host-newline)
    (pd-close *pd0*)))

#-ctil (main)
