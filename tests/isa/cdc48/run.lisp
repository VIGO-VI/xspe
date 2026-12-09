;;;; run.lisp - the CDC 48-bit tests' harness: a CPU with a program at 100, steps, registers, checks.
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :isa.cdc48)

(defvar *fails* 0)
(defvar *checks* 0)

(defun mfn (m suffix) (symbol-function (intern (format nil "~A-~A" m suffix) :isa.cdc48)))
(defun st (a) (wrap 48 (mem-read 64 (* 8 a) :be)))
(defun set-st (a v) (mem-write 64 (* 8 a) (wrap 48 v) :be) v)

(defun setup (m forms &key (p #o100))
  (dotimes (a #o400) (set-st a 0))
  (let ((cpu (make-cdc48)))
    (loop for w in (cdc48-assemble m forms p) for a from p do (set-st a w))
    (funcall (mfn m "START") cpu p)
    cpu))

(defun steps (m cpu &optional (n 1)) (dotimes (i n) (funcall (mfn m "STEP") cpu)) cpu)
(defun ra (cpu) (aref (cdc48-r cpu) 0))
(defun rq (cpu) (aref (cdc48-r cpu) 1))
(defun set-ra (cpu v) (setf (aref (cdc48-r cpu) 0) v))
(defun set-rq (cpu v) (setf (aref (cdc48-r cpu) 1) v))
(defun rb (cpu i) (aref (cdc48-b cpu) i))
(defun set-rb (cpu i v) (setf (aref (cdc48-b cpu) i) v))

(defun want (m what got expected)
  (incf *checks*)
  (format t "~(~8A~) ~44A ~16,'0O~:[  WRONG, want ~16,'0O~;~]~%" m what got (eql got expected) expected)
  (unless (eql got expected) (incf *fails*)))

(defmacro with-case ((m forms &key (steps 1) (p #o100)) setup &body checks)
  `(let ((cpu (setup ,m ',forms :p ,p)))
     (declare (ignorable cpu))
     ,@setup
     (steps ,m cpu ,steps)
     ,@checks))

(defun summary () (format t "~D checks, ~D wrong~%" *checks* *fails*))
