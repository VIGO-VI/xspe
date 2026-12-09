;;;; fmout.lisp - the DOS host's real OPL (host-synth-*): found, a note's writes kept until the ring plays them.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; tests/dos/tests.cmake runs it in 86Box with a card (muted) and BLASTER set (dos_fmout_*): the host
;;;; (tools/ctil/resolute/dos/oplhost.c) finds the OPL at 388h. It prints the model it opened (3 a YMF262,
;;;; 2 a YM3812, 0 none), the writes kept after a note's 11 writes at the ring's start (11: the ring has not
;;;; played their frame), and those kept after 1.5 s of frames with the key-off's write at 1 s (0: each made
;;;; when the card played its frame).
(defpackage :dosfm (:use :cl :core :lib :run))
(in-package :dosfm)

(defun note (on)
  (declare (type u32 on))
  (let ((at (aout-pos)))
    (declare (type u64 at))
    (if (= on 1)
        (progn
          (host-synth-write #x01 #x20 at)
          (host-synth-write #x20 #x01 at) (host-synth-write #x40 #x10 at) (host-synth-write #x60 #xF0 at) (host-synth-write #x80 #x77 at)
          (host-synth-write #x23 #x01 at) (host-synth-write #x43 #x00 at) (host-synth-write #x63 #xF0 at) (host-synth-write #x83 #x77 at)
          (host-synth-write #xA0 #x98 at) (host-synth-write #xB0 #x31 at))
        (host-synth-write #xB0 #x11 at)))
  nil)

(define-entry main "main" ()
  (let ((ok (aout-start 44100)) (m 0))
    (declare (type u32 ok m))
    (setq m (if (= (host-synth-open 3) 1) 3 (if (= (host-synth-open 2) 1) 2 0)))
    (host-write-string "fm ") (host-write-dec m) (host-newline)
    (when (and (= ok 1) (> m 0))
      (let ((rate (aout-rate)))
        (declare (type u32 rate))
        (note 1)
        (host-write-string "kept ") (host-write-dec (host-synth-pending)) (host-newline)
        (dotimes (k rate) (aout-frame 0 0))
        (note 0)
        (dotimes (k (+ (floor rate 2) 4096)) (aout-frame 0 0))
        (host-write-string "kept after ") (host-write-dec (host-synth-pending)) (host-newline)))
    0))
