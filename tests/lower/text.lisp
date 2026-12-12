;; SPDX-License-Identifier: GPL-3.0-or-later
;; lowering: the console's text (docs/ctil.md, "Text"): runs of FORMAT T, WRITE-STRING, WRITE-LINE, WRITE-CHAR,
;; PRINC, TERPRI and FRESH-LINE, and of the text hosts (HOST-WRITE-*), each run one buffer; ~D ~X ~O ~B ~R with
;; widths, pad characters and ~V, signed and unsigned at the 64-bit ends, ~A of a string and of an integer, ~C,
;; ~%, ~&, ~~ and a tilde-newline; an argument that itself prints, after the text before it; printed by the
;; lowered program and by ECL alike (tests/golden/lower_text.out)
(in-package :core)
(declaim (type (unsigned-byte 64) *u*) (type (signed-byte 64) *s*) (type (unsigned-byte 8) *w* *c*))
(defvar *u* 0)
(defvar *s* 0)
(defvar *w* 0)
(defvar *c* 0)

(defun name-of (k)
  (declare (type (unsigned-byte 8) k))
  (case k (0 "zero") (1 "one") (t "many")))

(defun noisy (k)
  (declare (type (unsigned-byte 8) k))
  (write-string "<noisy>")
  (+ k 1))

(defun line (u s)
  (declare (type (unsigned-byte 64) u) (type (signed-byte 64) s))
  (format t "u=~D s=~D x=~X o=~O b=~B~%" u s u u (logand u 255))
  (format t "[~8D] [~8,'0X] [~12,'*D] [~V,'0X]~%" u (logand u #xFFFF) s *w* (logand u #xFFF))
  (format t "~3R ~36R~%" (logand u 1023) u))

(define-entry main "main" ()
  (fresh-line)
  (write-string "text: ") (write-line "begin")
  (setq *u* 0 *s* 0 *w* 1) (line *u* *s*)
  (setq *u* 18446744073709551615 *s* -9223372036854775808 *w* 20) (line *u* *s*)
  (setq *u* 1234567890123 *s* -42 *w* 0) (line *u* *s*)
  (setq *u* 99999999 *s* 100000000 *w* 9) (line *u* *s*)
  (setq *c* 65)
  (format t "~A ~A ~A ~C~C~~ ~
             done~&" (name-of 1) (name-of 7) *s* #\x (code-char *c*))
  (fresh-line)
  (princ *u*) (princ " ") (princ "end") (write-char #\.) (terpri)
  (host-write-string "hosts: ") (host-write-hex 255 4) (host-write-string " ") (host-write-dec -7)
  (host-write-string " ") (host-write-udec 7) (host-write-char 33) (host-newline)
  (format t "order: a ~D b ~A c~%" (noisy 1) (name-of (noisy 0)))
  nil)
#-ctil (main)
