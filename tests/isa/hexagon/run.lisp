;;;; run.lisp - helpers of the Hexagon tests: a program in memory, packets of a model, the checks.
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :isa.hexagon)

(defvar *fails* 0)
(defvar *checks* 0)

(defun mfn (m suffix)
  "the function M-SUFFIX of model M (a keyword): v73-step ..."
  (symbol-function (intern (format nil "~A-~A" m suffix) :isa.hexagon)))

(defun poke-words (at words)
  "WORDS (32-bit) into memory from AT, little-endian"
  (loop for w in words for a from at by 4 do (mem-write 32 a w :le))
  at)

(defun peek32 (a) (mem-read 32 a :le))

(defun setup (m packets &key (pc #x1000) (sp #x8000))
  "a fresh CPU of model M at PC (R29 = SP), PACKETS (hex-assemble) at PC; -> the CPU"
  (poke-words pc (hex-assemble m packets pc))
  (let ((cpu (make-hexagon)))
    (funcall (mfn m "START") cpu pc sp)
    cpu))

(defun packets (m cpu &optional (n 1))
  (funcall (mfn m "RUN") cpu n)
  cpu)

(defun rr (cpu n) (aref (hex-r cpu) n))
(defun set-rr (cpu n v) (setf (aref (hex-r cpu) n) (ldb (byte 32 0) v)))
(defun pp (cpu n) (aref (hex-p cpu) n))
(defun set-pp (cpu n v) (setf (aref (hex-p cpu) n) v))
(defun cc (cpu n) (aref (hex-c cpu) n))
(defun set-cc (cpu n v) (setf (aref (hex-c cpu) n) (ldb (byte 32 0) v)))

(defun want (m what got expected)
  (incf *checks*)
  (format t "~(~4A~) ~44A ~8,'0X~:[  WRONG, want ~8,'0X~;~]~%" m what got (= got expected) expected)
  (unless (= got expected) (incf *fails*)))

(defun summary ()
  (format t "~D checks, ~D wrong~%" *checks* *fails*))
