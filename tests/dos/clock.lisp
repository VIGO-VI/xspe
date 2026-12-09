;;;; clock.lisp - the dos resolute's real clock (host-real-usec) read in a tight loop: it never goes back.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; tests/dos/tests.cmake runs it in 86Box on the i486, which has no TSC: the clock is the loader's PIT
;;;; clock (dosload.S clock_read), where the count's wraps and the IRQ0 ticks meet. 300000 reads; it prints
;;;; the reads, the reads that went back (0), whether the clock moved, and whether each step was under
;;;; 20 ms (a tick counted twice is a step of 55 ms).
(defpackage :dosclk (:use :cl :core :lib :run))
(in-package :dosclk)

(define-entry main "main" ()
  (let* ((first (host-real-usec)) (last first) (back 0) (big 0) (n 300000))
    (declare (type u64 first last) (type u32 back big n))
    (dotimes (k n)
      (let ((now (host-real-usec)))
        (declare (type u64 now))
        (if (< now last)
            (setq back (+ back 1))
            (when (> (- now last) 20000) (setq big (+ big 1))))
        (setq last now)))
    (host-write-string "reads ") (host-write-dec n) (host-newline)
    (host-write-string "back ") (host-write-dec back) (host-newline)
    (host-write-string "moved ") (host-write-dec (if (> last first) 1 0)) (host-newline)
    (host-write-string "steps under 20 ms ") (host-write-dec (if (= big 0) 1 0)) (host-newline)
    0))
