;;;; synout.lisp - a chip build's audio on DOS (synhost.c, oplhost.c): a chord's notes as the chip's writes, paced.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Built for one chip (the build model of tests/lib/aud<chip>.lisp before LIB: XSPE_AUDIO_HOST opl2, opl3 or
;;;; speaker) and run in 86Box with only that chip (tests/dos/tests.cmake: an AdLib, a Sound Blaster 16's OPL3, or
;;;; no card: the PC speaker), muted. It prints whether the output opened (0: the host has not the chip the build
;;;; is for), the writes kept after the chord's key-on (all of them: the ring has not played their frame), then,
;;;; after 1 s of frames, the key-off, 0.5 s and the ring's frames more: the writes kept (0), the synth's writes
;;;; (src/lib/synth.lisp) and whether the clock paced the 1.5 s (the run took 1.3 s to 4 s).
(defpackage :dossyn (:use :cl :core :lib :run))
(in-package :dossyn)

(defparameter *w* (make-aud-wt))
(defparameter *wi* (make-aud-wti))

(define-entry main "main" ()
  (let ((ok (aout-start 0)))
    (declare (type u32 ok))
    (host-write-string "open ") (host-write-dec ok) (host-newline)
    (when (= ok 1)
      (let ((rate (aout-rate)) (t0 (host-real-usec)))
        (declare (type u32 rate) (type u64 t0))
        (setf (aud-wt-voices *w*) 4 (aref (aud-wti-mode *wi*) 1) +wt-loop+ (aref (aud-wti-lend *wi*) 1) 1000
              (aref (aud-wti-rate *wi*) 1) 22050)
        (aud-wt-key-on *w* 0 *wi* 1 60 127 0)
        (aud-wt-key-on *w* 1 *wi* 1 64 127 0)
        (aud-wt-key-on *w* 2 *wi* 1 67 127 0)
        (aout-synth-notes *w* *wi*)
        (host-write-string "kept ") (host-write-dec (if (> (host-synth-pending) 0) 1 0)) (host-newline)
        (dotimes (k rate) (aout-frame 0 0))
        (dotimes (v 3) (aud-wt-key-off *w* *wi* v))
        (aout-synth-notes *w* *wi*)
        (dotimes (k (+ (floor rate 2) 4096)) (aout-frame 0 0))
        (let ((ms (floor (- (host-real-usec) t0) 1000)))
          (declare (type u64 ms))
          (host-write-string "kept after ") (host-write-dec (host-synth-pending)) (host-newline)
          (host-write-string "writes ") (host-write-dec lib::*syn-writes*) (host-newline)
          (host-write-string "paced ") (host-write-dec (if (and (>= ms 1300) (<= ms 4000)) 1 0)) (host-newline))))
    0))
