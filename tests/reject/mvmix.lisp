;; SPDX-License-Identifier: GPL-3.0-or-later
;; multiple values whose types do not join: a boolean and an integer in one place
(in-package :core)
(defvar *mm* 1)
(defun mm-pick (x) (declare (type (unsigned-byte 8) x)) (if (= x 0) (values 1 t) (values t 1)))
(define-entry main "main" () (multiple-value-bind (a b) (mm-pick *mm*) (host-write-dec (if a b 0))) (host-newline))
