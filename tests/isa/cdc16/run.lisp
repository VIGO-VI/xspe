;;;; run.lisp - the CDC 16-bit tests' harness: a CPU with a program at 200, steps, registers, checks.
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :isa.cdc16)

(defvar *fails* 0)
(defvar *checks* 0)

(defun mfn (m suffix) (symbol-function (intern (format nil "~A-~A" m suffix) :isa.cdc16)))
(defun st (a) (mem-read 16 (* 2 a) :be))
(defun set-st (a v) (mem-write 16 (* 2 a) (logand v #xFFFF) :be) v)

(defun setup (m forms &key (p #x200))
  (dotimes (a #x400) (set-st a 0))
  (let ((cpu (make-cdc16)))
    (loop for w in (cdc16-assemble m forms p) for a from p do (set-st a w))
    (funcall (mfn m "START") cpu p)
    cpu))

(defun steps (m cpu &optional (n 1)) (dotimes (i n) (funcall (mfn m "STEP") cpu)) cpu)
(defun ra (cpu) (aref (cdc16-r cpu) 0))
(defun rq (cpu) (aref (cdc16-r cpu) 1))
(defun rm (cpu) (aref (cdc16-m cpu) 0))
(defun set-ra (cpu v) (setf (aref (cdc16-r cpu) 0) v))
(defun set-rq (cpu v) (setf (aref (cdc16-r cpu) 1) v))
(defun set-rm (cpu v) (setf (aref (cdc16-m cpu) 0) v))

(defun want (m what got expected)
  (incf *checks*)
  (format t "~(~8A~) ~44A ~4,'0X~:[  WRONG, want ~4,'0X~;~]~%" m what got (eql got expected) expected)
  (unless (eql got expected) (incf *fails*)))

(defmacro with-case ((m forms &key (steps 1) (p #x200)) setup &body checks)
  `(let ((cpu (setup ,m ',forms :p ,p)))
     (declare (ignorable cpu))
     ,@setup
     (steps ,m cpu ,steps)
     ,@checks))

(defun summary () (format t "~D checks, ~D wrong~%" *checks* *fails*))
