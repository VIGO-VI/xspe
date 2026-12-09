;;;; run.lisp - helpers of the CDC 60-bit tests: a program in central memory, steps of a model, checks.
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :isa.cdc60)

(defvar *fails* 0)
(defvar *checks* 0)

(defun mfn (m suffix) (symbol-function (intern (format nil "~A-~A" m suffix) :isa.cdc60)))

(defun clear-cm (n) (dotimes (a n) (cdc60-set-cm a 0)))

(defun setup (m forms &key (p #o100) (fl #o10000))
  "a CP of model M with FORMS assembled at word P, RA 0, FL FL; -> the CP"
  (clear-cm #o400)
  (let ((cpu (make-cdc60)))
    (setf (cdc60-fl cpu) fl)
    (loop for w in (cdc60-assemble m forms p) for a from p do (cdc60-set-cm a w))
    (funcall (mfn m "START") cpu p)
    cpu))

(defun steps (m cpu &optional (n 1))
  (dotimes (i n) (funcall (mfn m "STEP") cpu))
  cpu)

(defun x (cpu i) (aref (cdc60-x cpu) i))
(defun set-xr (cpu i v) (setf (aref (cdc60-x cpu) i) v))
(defun b (cpu i) (aref (cdc60-b cpu) i))
(defun set-br (cpu i v) (setf (aref (cdc60-b cpu) i) v))
(defun a (cpu i) (aref (cdc60-a cpu) i))
(defun pw (cpu) (ash (cdc60-pc cpu) -2))

(defun want (m what got expected)
  (incf *checks*)
  (format t "~(~9A~) ~44A ~20,'0O~:[  WRONG, want ~20,'0O~;~]~%" m what got (eql got expected) expected)
  (unless (eql got expected) (incf *fails*)))

(defmacro with-case ((m forms &key (steps 1) (p #o100)) setup &body checks)
  `(let ((cpu (setup ,m ',forms :p ,p)))
     (declare (ignorable cpu))
     ,@setup
     (steps ,m cpu ,steps)
     ,@checks))

(defun summary () (format t "~D checks, ~D wrong~%" *checks* *fails*))
