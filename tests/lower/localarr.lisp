;; SPDX-License-Identifier: GPL-3.0-or-later
;; lowering: local arrays, (make-array N :element-type 'T :initial-element K) at run time (docs/lisp.md, "Local
;; arrays"): a constant N as a fixed array in the C block, an N known only at run time as a C99 variable-length
;; array, whose size bounds each index and LENGTH; elements written, read and summed; printed by the lowered
;; program and by ctil --eval alike (tests/golden/lower_localarr.out)
(in-package :core)
(declaim (type (unsigned-byte 16) *n*))
(defvar *n* 0)

(defun fixed (x)
  "a fixed array of 8 bytes, 0 at first: two written, all summed"
  (declare (type (unsigned-byte 32) x))
  (let ((b (make-array 8 :element-type '(unsigned-byte 8))) (s 0))
    (declare (type (unsigned-byte 16) s))
    (setf (aref b 0) (logand x 255))
    (setf (aref b 7) 7)
    (dotimes (i 8) (setq s (+ s (aref b i))))
    s))

(defun vla-sum (n)
  "N elements of 3, each plus its index, summed: 3N + N(N-1)/2"
  (declare (type (unsigned-byte 16) n))
  (let ((v (make-array n :element-type '(unsigned-byte 32) :initial-element 3)) (s 0))
    (declare (type (unsigned-byte 64) s))
    (dotimes (i (length v)) (setf (aref v i) (+ (aref v i) i)))
    (dotimes (i (length v)) (setq s (+ s (aref v i))))
    s))

(defun vla-signed (n)
  "N signed elements of -2, the last set to 100: their sum"
  (declare (type (unsigned-byte 16) n))
  (let ((v (make-array n :element-type '(signed-byte 16) :initial-element -2)) (s 0))
    (declare (type (signed-byte 64) s))
    (setf (aref v (1- (length v))) 100)
    (dotimes (i (length v)) (setq s (+ s (aref v i))))
    s))

(defun show (n)
  (declare (type (unsigned-byte 16) n))
  (host-write-dec (vla-sum n)) (host-write-string " ") (host-write-dec (vla-signed n)) (host-newline))

(define-entry main "main" ()
  (host-write-dec (fixed 5)) (host-newline)
  (host-write-dec (fixed 300)) (host-newline)
  (setq *n* 1) (show *n*)
  (setq *n* 10) (show *n*)
  (setq *n* 300) (show *n*)
  (setq *n* 16384) (show *n*)
  nil)
#-ctil (main)
