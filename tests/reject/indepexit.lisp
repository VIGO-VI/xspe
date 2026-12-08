;; SPDX-License-Identifier: GPL-3.0-or-later
;; an independent loop that leaves itself: its iterations are not independent
(in-package :core)
(declaim (type (simple-array (unsigned-byte 32) (8)) *ix*))
(defvar *ix* (make-array 8 :element-type '(unsigned-byte 32) :initial-element 0))
(defun ind-find (k)
  (declare (type (unsigned-byte 32) k))
  (dotimes (i 8)
    (declare (independent))
    (when (= (aref *ix* i) k) (return-from ind-find i)))
  8)
(define-entry main "main" () (host-write-udec (ind-find 4)) (host-newline))
