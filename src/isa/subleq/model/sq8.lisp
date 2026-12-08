;;;; sq8.lisp - the SUBLEQ model sq8: SUBLEQ on 8-bit cells, the Mazonka-Kolodin I/O.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; [MK2011] section 2 on cells of 8 bits: addresses 0 to 127, all the
;;;; cells a non-negative 8-bit address reaches.
;;;; The properties are model.lisp's.

(in-package :isa.subleq)

(define-subleq-model sq8 :word 8 :mem-words 128 :io :mk :branch :leq
  :doc "SUBLEQ on 8-bit cells, the Mazonka-Kolodin I/O")
