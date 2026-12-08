;; SPDX-License-Identifier: GPL-3.0-or-later
;; an independent loop that assigns an outer variable: each worker would change a copy
(in-package :core)
(defun ind-sum (n)
  (declare (type (unsigned-byte 16) n))
  (let ((s 0))
    (declare (type (unsigned-byte 32) s))
    (dotimes (i n)
      (declare (independent))
      (host-write-udec i)
      (setq s (+ s i)))
    s))
(define-entry main "main" () (host-write-udec (ind-sum 4)) (host-newline))
