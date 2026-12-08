;;;; sn32.lisp - the SUBLEQ model sn32: SUBNEG on 32-bit cells, the Mazonka-Kolodin I/O.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; SUBNEG (SBN), [OISC-WP] "Subtract and branch if negative": SUBLEQ with
;;;; the branch on a result below zero. The I/O of [MK2011], which SUBNEG's
;;;; sources do not define: *our choice*, to run the same programs.
;;;; The properties are model.lisp's.

(in-package :isa.subleq)

(define-subleq-model sn32 :word 32 :mem-words 16777216 :io :mk :branch :lt
  :doc "SUBNEG on 32-bit cells, the Mazonka-Kolodin I/O")
