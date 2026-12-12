;;;; keypad.lisp - the keyboard as slot 0's pad, solved (src/lib/hidkeys.lisp), written as the C table the back ends read.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Run by buildgen.cmake (ctil --eval after CORE, LIB and src/lib/hidkeys.lisp): tools/ctil/resolute/hid/hidkeypad.h,
;;;; which hid.h's ctil_hid_keypad reads (the sdl3 and dos back ends). The header is committed, so a build needs no
;;;; solve; the test lib_hidkeypad solves again and requires the committed table to be exactly what the solver
;;;; makes. Each row: a key's usage, what it serves (0 an abstract button, the index its bit; 1 a stick axis's
;;;; minus side, 2 its plus side, the index the axis) and the control's name.

(in-package :lib)

(format t "/* hidkeypad.h - the keyboard as slot 0's pad: made by tools/isagen/keypad.lisp from src/lib/hidkeys.lisp's~%")
(format t " * solve (lib_hidkeypad checks it). Do not edit. */~%")
(format t "static const struct {~%	unsigned short usage;~%	unsigned char kind, index;~%} ctil_hid_keypad_keys[] = {~%")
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
