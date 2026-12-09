;; SPDX-License-Identifier: GPL-3.0-or-later
;; a FLET function that assigns a variable of the function around it: the lifted function has a copy
(in-package :core)
(defun fs-count (n)
  (declare (type (unsigned-byte 8) n))
  (let ((c 0))
    (declare (type (unsigned-byte 16) c))
    (flet ((bump () (setq c (+ c 1))))
      (dotimes (i n) (bump))
      c)))
(define-entry main "main" () (host-write-dec (fs-count 3)) (host-newline))
