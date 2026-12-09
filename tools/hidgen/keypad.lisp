;;;; keypad.lisp - the keyboard as slot 0's pad, solved (src/lib/hidkeys.lisp), written as a C table for a back end.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Run by gen.cmake (ctil --eval, after CORE, LIB and hidkeys.lisp): the header
;;;; <build>/gen/hidkeypad.h, for hid.h's ctil_hid_keypad once the solve replaces its table (not yet: docs/hid.md). Each row: a key's usage, what it
;;;; serves (0 an abstract button, its bit; 1 a stick axis's minus side, 2 its plus side, the axis) and the index.

(in-package :lib)

(format t "/* hidkeypad.h - the keyboard as slot 0's pad: made by tools/hidgen/keypad.lisp from src/lib/hidkeys.lisp's~%")
(format t " * solve at build time. Do not edit. */~%")
(format t "static const struct { unsigned short usage; unsigned char kind, index; } ctil_hid_keypad[] = {~%")
(dolist (p (hid-solve-keypad))
  (let ((a (hid-control (cdr p))))
    (multiple-value-bind (kind index)
        (case (second a)
          (:button (values 0 (third a)))
          (:trigger (values 0 (car (third a))))
          (:dir (values (if (< (cdr (third a)) 0) 1 2) (car (third a))))
          (t (error "keypad: ~S is not a button or a direction" (cdr p))))
      (format t "	{0x~2,'0X, ~D, ~D}, /* ~(~A~) */~%" (car p) kind index (cdr p)))))
(format t "};~%")
