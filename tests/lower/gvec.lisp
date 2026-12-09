;;;; gvec.lisp - simple-vector globals, lowered: their element type from their value
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;; A global whose value is a simple-vector needs no declaim: structs of one name are its
;; elements (stored in the array, as a struct slot is), integers as wide as every element
;; needs (64 bits, signed when one is negative). A declaimed (simple-vector N) takes the
;; same type. Each element is read and changed through svref and its accessors.
(in-package :core)
(defstruct gv-pt (x 0 :type (unsigned-byte 32)) (y 0 :type (signed-byte 16)))
(defvar *gv-pts* (vector (make-gv-pt :x 1 :y -1) (make-gv-pt :x 2) (make-gv-pt :x 3 :y 7)))
(defvar *gv-ints* (vector 5 -6 70000))
(declaim (type (simple-vector 2) *gv-two*))
(defvar *gv-two* (vector (make-gv-pt :x 10) (make-gv-pt :x 20)))
(defun gv-sum ()
  (let ((s 0))
    (declare (type (signed-byte 64) s))
    (dotimes (i 3) (setq s (+ s (gv-pt-x (svref *gv-pts* i)) (gv-pt-y (svref *gv-pts* i)))))
    s))
(define-entry main "main" ()
  (host-write-dec (gv-sum)) (host-newline)
  (setf (gv-pt-x (svref *gv-pts* 1)) 100)
  (host-write-dec (gv-sum)) (host-newline)
  (dotimes (i 3) (host-write-dec (svref *gv-ints* i)) (host-write-string " "))
  (host-newline)
  (host-write-dec (+ (gv-pt-x (svref *gv-two* 0)) (gv-pt-x (svref *gv-two* 1)))) (host-newline))
