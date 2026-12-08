;;;; run.lisp - helpers of the CDC 12-bit tests: a program in memory, a step of a model, the checks.
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :isa.cdc12)

(defvar *fails* 0)
(defvar *checks* 0)

(defun mfn (m suffix)
  "the function M-SUFFIX of model M (a keyword): pp6000-step ..."
  (symbol-function (intern (format nil "~A-~A" m suffix) :isa.cdc12)))

(defun setup (m words &key (p #o100))
  "a fresh processor of model M at P, WORDS at P; -> the processor"
  (let ((cpu (make-cdc12)))
    (cdc12-poke cpu p words)
    (funcall (mfn m "START") cpu p)
    cpu))

(defun steps (m cpu &optional (n 1))
  (dotimes (i n) (funcall (mfn m "STEP") cpu))
  cpu)

(defun ra (cpu) (aref (cdc12-r cpu) 0))
(defun set-ra (cpu v) (setf (aref (cdc12-r cpu) 0) v))

(defun want (m what got expected)
  (incf *checks*)
  (format t "~(~8A~) ~46A ~7,'0O~:[  WRONG, want ~7,'0O~;~]~%" m what got (eql got expected) expected)
  (unless (eql got expected) (incf *fails*)))

(defmacro with-case ((m forms &key (steps 1) (p #o100)) setup &body checks)
  `(let ((cpu (setup ,m (cdc12-assemble ,m ',forms ,p) :p ,p)))
     (declare (ignorable cpu))
     ,@setup
     (steps ,m cpu ,steps)
     ,@checks))

(defun summary ()
  (format t "~D checks, ~D wrong~%" *checks* *fails*))
