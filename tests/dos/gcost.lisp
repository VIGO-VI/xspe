;;;; gcost.lisp - the synth analysis's cost on the 486: 1 s of frames (44100) through SYN-FEED, timed.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Not a test (its times change from run to run): docs/audio.md, "Synth hosts", gives the command, which builds
;;;; it as tests/dos/tests.cmake builds dos_synout_opl2, with this file in place of synout.lisp. It prints the
;;;; time of a loop that reads a 440 Hz sine, then of the same loop that gives each frame to the analysis: the
;;;; difference is the analysis's cost for 1 s of audio.
(defpackage :dosgc (:use :cl :core :lib :run))
(in-package :dosgc)
(declaim (type (simple-array s32 (100)) *sig*))
(defmacro sig-lit () `(make-array 100 :element-type 's32 :initial-contents
  ',(loop for i below 100 collect (round (* 8192d0 (sin (/ (* 2d0 3.141592653589793d0 i) 100.227d0)))))))
(defparameter *sig* (sig-lit))
(define-entry main "main" ()
  (let ((t0 (host-real-usec)) (t1 0) (t2 0) (acc 0))
    (declare (type u64 t0 t1 t2) (type s32 acc))
    (dotimes (k 44100) (setq acc (+ acc (aref *sig* (mod k 100)))))
    (setq t1 (host-real-usec))
    (dotimes (k 44100) (let ((x (aref *sig* (mod k 100)))) (lib::syn-feed x x)))
    (setq t2 (host-real-usec))
    (host-write-string "loop us ") (host-write-dec (- t1 t0)) (host-newline)
    (host-write-string "feed us ") (host-write-dec (- t2 t1)) (host-newline)
    (host-write-string "blocks ") (host-write-dec (floor 44100 2048)) (host-write-string " partials ") (host-write-dec lib::*syn-an*) (host-newline)
    (host-write-string "acc ") (host-write-dec acc) (host-newline))
  0)
