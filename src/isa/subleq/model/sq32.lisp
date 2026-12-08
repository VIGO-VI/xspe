;;;; sq32.lisp - the SUBLEQ model sq32: SUBLEQ on 32-bit cells, the Mazonka-Kolodin I/O.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; [MK2011] section 2 on cells of 32 bits, the int of [SQRUN]. 2^24 cells
;;;; (64 MiB): *our choice*, as [SQRUN]'s memory grows without a bound.
;;;; The properties are model.lisp's.

(in-package :isa.subleq)

(define-subleq-model sq32 :word 32 :mem-words 16777216 :io :mk :branch :leq
  :doc "SUBLEQ on 32-bit cells, the Mazonka-Kolodin I/O")
