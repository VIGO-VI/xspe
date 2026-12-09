;;;; lowerkmd.lisp - the steps lowered to C with the mali resolute, on a host with no Mali: the refusal names the node and why.
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :isa.mali)

(defvar *kb0* (make-kb))
(declaim (type kb *kb0*))

(define-entry main "main" ()
  (let ((r (kb-open *kb0* "/dev/mali0")))
    (host-write-string "mali open: ")
    (host-write-dec r)
    (host-newline)
    (when (= r 1)
      (host-write-string "handshake: ")
      (host-write-dec (kb-handshake *kb0*))
      (host-newline))
    (kb-close *kb0*)))

#-ctil (main)
