;;;; cdc160a.lisp - the CDC 160-A: the 160's word with storage banks, two-word forms and the buffer channel.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; [CDC160ARM]: up to eight banks of 4096 words selected by the bank
;;;; controls r d i b; the modes M C S of two words (E = 00); the selective
;;;; complement in place of the 160's logical sum; an undefined code is a
;;;; pass.

(in-package :isa.cdc12)

(defcdc12 cdc160a
  :doc "CDC 160-A: eight banks, two-word forms, the buffer channel"
  :line :c160 :awidth 12 :wwidth 12 :banks 8 :pstep :ones :channels 1
  :features (:two-word :nop-undef :banks))
