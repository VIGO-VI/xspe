;;;; sbout.lisp - the audio state's ring on a Sound Blaster under MS-DOS: opened, filled, paced by the card.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; tests/dos/tests.cmake runs it in 86Box with a card (muted) and BLASTER set (dos_sbout_*): the host
;;;; (tools/ctil/resolute/dos/sbhost.c) finds the DSP, the mixer writes 2 s of a quiet 440 Hz square wave,
;;;; and the card's DMA plays it. It prints whether the ring opened, the rate, the frames dropped (0: the card
;;;; paces, no period is dropped), and whether the run took the time the frames take at the card's rate (the
;;;; frames written, less the ring the card had not played, within 10 % of the time on the real clock).
(defpackage :dossb (:use :cl :core :lib :run))
(in-package :dossb)

(define-entry main "main" ()
  (let ((ok (aout-start 44100)))
    (declare (type u32 ok))
    (host-write-string "open ") (host-write-dec ok) (host-newline)
    (when (= ok 1)
      (let* ((rate (aout-rate)) (n (* 2 rate)) (half (floor rate 880)) (t0 0) (t1 0))
        (declare (type u32 rate n half) (type u64 t0 t1))
        (host-write-string "rate ") (host-write-dec rate) (host-newline)
        ;; the ring's first fill does not wait: the time counts from there
        (dotimes (k 4096) (aout-frame (if (< (mod k (* 2 half)) half) 2000 -2000) 0))
        (setq t0 (host-real-usec))
        (dotimes (k n)
          (let ((v (if (< (mod k (* 2 half)) half) 2000 -2000)))
            (declare (type s32 v))
            (aout-frame v v)))
        (setq t1 (host-real-usec))
        (host-write-string "dropped ") (host-write-dec (aout-dropped)) (host-newline)
        (let ((want (floor (* (- n 1024) 1000000) rate)) (took (- t1 t0)))
          (declare (type u64 want took))
          (host-write-string "paced ")
          (host-write-dec (if (and (> (* took 10) (* want 9)) (< (* took 10) (* want 11))) 1 0))
          (host-newline))))
    0))
