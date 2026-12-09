;;;; hid.lisp - the dos input back end (tools/ctil/resolute/dos/hiddos.c) in 86Box: keys typed through the 8042
;;;; and the loader's IRQ 1 come back as their HID usages; no gameport, no second slot.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; tests/dos/tests.cmake runs it with dos86.py --keys-after "hid: ready" --keys 1e,30,148,1c (86Box's codes:
;;;; set 1, 100h the E0h prefix): A, B, Up, Enter, each pressed and released. It samples slot 0 (which opens the
;;;; keyboard and the gameport), says it is ready, then prints each key event (usage, down) until 8 have come or
;;;; 60 s have passed; Escape is not printed (dos86.py presses it at the BIOS's prompt, which may reach the program).
;;;; Then slot 1's sample (0: no stick on the board's port) and whether slot 0 is connected (1: the keyboard).
(defpackage :doshid (:use :cl :core :lib :run))
(in-package :doshid)

(define-entry main "main" ()
  (let* ((s0 (host-hid-sample 0)) (start (host-real-usec)) (n 0))
    (declare (type u64 s0 start) (type u32 n))
    (host-write-string "hid: ready") (host-newline)
    (loop while (and (< n 8) (< (- (host-real-usec) start) 60000000)) do
      (let ((e (host-key-event)))
        (declare (type u32 e))
        (when (and (/= e 0) (/= (logand e #xFFFF) #x29))
          (setq n (+ n 1))
          (host-write-string "key ") (host-write-hex (logand e #xFFFF) 2)
          (host-write-string (if (logbitp 16 e) " down" " up")) (host-newline))))
    (host-write-string "events ") (host-write-dec n) (host-newline)
    (host-write-string "slot 1 ") (host-write-hex (host-hid-sample 1) 9) (host-newline)
    (host-write-string "slot 0 connected ") (host-write-dec (logand (ash s0 -32) 1)) (host-newline)
    0))
