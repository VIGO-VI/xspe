;;;; needs.lisp - a machine whose build's mode needs one of its files (needs.cmake)
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The build is lle (the build model below). --rom is needed in lle, and --keys only in mle: a run without --rom
;;;; is refused before the machine boots (src/run/machine.lisp, "The options a mode needs"), and a run without
;;;; --keys is not. It boots nothing and says the options' indices.

(in-package :core)
(defmodel build :family build :role :build :machine :needtest :mode :lle :modes (:lle :mle) :features ())

(defpackage :needtest
  (:use :cl :core :lib :run))

(in-package :needtest)

(declaim (type u32 *opt-rom* *opt-keys*) (type u64 *opt-test-frames*))
(defparameter *opt-rom* arg-none)
(defparameter *opt-keys* arg-none)
(defparameter *opt-test-frames* 0)

(define-machine-options "IMAGE: anything (the test machine boots nothing)"
  (:path "--rom" *opt-rom* "FILE" "a ROM image, needed in lle" :needs (:lle))
  (:path "--keys" *opt-keys* "FILE" "a keys file, needed in mle" :needs (:mle)))

(defun machine-boot ()
  (host-write-string "boot: rom ")
  (host-write-udec *opt-rom*)
  (host-write-string " keys ")
  (host-write-udec (if (= *opt-keys* arg-none) 0 *opt-keys*))
  (host-newline)
  0)

(defun machine-frames () *opt-test-frames*)

(defun machine-run (until)
  (declare (type u64 until) (ignorable until))
  (setq *opt-test-frames* (+ *opt-test-frames* 1))
  +run-go+)

(define-machine-entry)
