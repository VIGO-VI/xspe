;;;; lowsgpu.lisp - sgpu's steps lowered to C with the amdgpu resolute, on a host with no Xclipse: what each refusal names.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; sgpu has no resolute of its own: its node is amdgpu's. Off Linux every
;;;; open says ENOSYS (tools/ctil/resolute/amdgpu), on a Linux host without
;;;; an amdgpu node there is none to open: either way the amdgpu scan names
;;;; the range it tried, then sgpu says it found no Xclipse.

(in-package :isa.rdna)

(defvar *sgpu0* (make-amdgpu))
(declaim (type amdgpu *sgpu0*))

(define-entry main "main" ()
  (let ((ok (sgpu-open *sgpu0*)))
    (host-write-string "sgpu open: ")
    (host-write-dec ok)
    (host-newline)))

#-ctil (main)
