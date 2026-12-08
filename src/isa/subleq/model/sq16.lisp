;;;; sq16.lisp - the SUBLEQ model sq16: SUBLEQ on 16-bit cells, the Mazonka-Kolodin I/O.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; [MK2011] section 2 on cells of 16 bits: addresses 0 to 32767, all the
;;;; cells a non-negative 16-bit address reaches.
;;;; The properties are model.lisp's.

(in-package :isa.subleq)

(define-subleq-model sq16 :word 16 :mem-words 32768 :io :mk :branch :leq
  :doc "SUBLEQ on 16-bit cells, the Mazonka-Kolodin I/O")
