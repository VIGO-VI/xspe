;; SPDX-License-Identifier: GPL-3.0-or-later
;; #' of a local function: no value at run time
(in-package :core)
(defun ff-call (f x) (funcall f x))
(define-entry main "main" () (flet ((sq (x) (* x x))) (host-write-dec (ff-call #'sq 3))) (host-newline))
