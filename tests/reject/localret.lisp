;; SPDX-License-Identifier: GPL-3.0-or-later
;; a function that returns a local array (MAKE-ARRAY at run time): its storage is in the function's C block,
;; and ends with it
(in-package :core)
(defun bytes (x)
  (declare (type (unsigned-byte 8) x))
  (let ((b (make-array 4 :element-type '(unsigned-byte 8))))
    (setf (aref b 0) x)
    b))
(define-entry main "main" () (host-write-dec (aref (bytes 5) 0)) nil)
