;;;; sq64.lisp - the SUBLEQ model sq64: SUBLEQ on 64-bit cells, the Mazonka-Kolodin I/O.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; [MK2011] section 2 on cells of 64 bits. 2^24 cells (128 MiB): *our
;;;; choice*. The cells of the host role (src/isel/sq.lisp) are of this width.
;;;; The properties are model.lisp's.

(in-package :isa.subleq)

(define-subleq-model sq64 :word 64 :mem-words 16777216 :io :mk :branch :leq
  :doc "SUBLEQ on 64-bit cells, the Mazonka-Kolodin I/O")
