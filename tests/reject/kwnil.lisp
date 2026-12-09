;; SPDX-License-Identifier: GPL-3.0-or-later
;; a keyword or nil has no run-time type: a keyword is never nil
(in-package :core)
(defvar *kn* 1)
(defun kn-pick (x) (declare (type (unsigned-byte 8) x)) (if (= x 0) nil :one))
(define-entry main "main" () (host-write-dec (if (eq (kn-pick *kn*) :one) 1 0)) (host-newline))
