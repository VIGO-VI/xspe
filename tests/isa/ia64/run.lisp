;;;; run.lisp - helpers of the IA-64 tests: bundles in memory, a run, the checks.
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :isa.ia64)

(defvar *fails* 0)
(defvar *checks* 0)

(defun poke-bundles (at bundles)
  "BUNDLES (128-bit words) into memory from AT, little-endian; -> AT"
  (loop for b in bundles for a from at by 16
        do (mem-write 64 a (ldb (byte 64 0) b) :le)
           (mem-write 64 (+ a 8) (ldb (byte 64 64) b) :le))
  at)

(defun setup (bundles &key (ip #x1000) (sof 16) (sol 16) (sor 0))
  "a fresh CPU at IP with BUNDLES there, a frame of SOF registers (SOL locals, SOR rotating), the backing
   store at 0x80000; -> the CPU"
  (poke-bundles ip bundles)
  (let ((cpu (make-ia64)))
    (setf (aref (ia64-ar cpu) +ar-bspstore+) #x80000)
    (ia64-start cpu ip)
    (setf (ia64-cfm cpu) (ia64-frame-cfm sof sol sor))
    cpu))

(defun steps (cpu &optional (n 1))
  "up to N bundles of CPU, until an interruption is pending or it stops"
  (ia64-run cpu n)
  cpu)

(defun rgr (cpu n) (aref (ia64-gr cpu) n))
(defun rnat (cpu n) (aref (ia64-nat cpu) n))
(defun prb (cpu n) (ldb (byte 1 n) (ia64-pr cpu)))
(defun set-grs (cpu &rest pairs)
  "GRn <- v for each n v of PAIRS; -> CPU"
  (loop for (n v) on pairs by #'cddr do (setf (aref (ia64-gr cpu) n) (ldb (byte 64 0) v)))
  cpu)

(defun check (what got want)
  "one check: GOT equals WANT, or a line saying it does not"
  (incf *checks*)
  (unless (equal got want)
    (incf *fails*)
    (format t "FAIL ~A: ~S, want ~S~%" what got want))
  got)

(defun done ()
  (format t "~D checks, ~D failed~%" *checks* *fails*))
