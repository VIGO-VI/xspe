;;;; eso32.lisp - the SUBLEQ model eso32: SUBLEQ on 32-bit cells, the esolangs.org I/O.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; [ESO-SUBLEQ]'s conventions as its interpreter [ESO-SUBLEQPY] runs them:
;;;; output at B = -1 with a branch to C, no input. 32-bit cells and 2^24 of
;;;; them: *our choice* (Python's integers have no width).
;;;; The properties are model.lisp's.

(in-package :isa.subleq)

(define-subleq-model eso32 :word 32 :mem-words 16777216 :io :eso :branch :leq
  :doc "SUBLEQ on 32-bit cells, the esolangs.org I/O")
