;;;; a64x86.lisp - A64 on x86-64: the pair's guest, with the plans of src/isel/a64x86.lisp.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The glue the A64 guest shares with its hosts is a64.lisp's (the wide space, the block ends,
;;;; the step entry, the run loops, Horizon's run). This file adds the guest of this pair: its
;;;; emitters from (a64-x86-tilings), its translator and lookup, its blocks linked. Its register
;;;; map is a64x86m.lisp. docs/rec.md, "A64".

(in-package :rec)

;; A64 as a guest of the recompiler (guest.lisp): its emitters from (a64-x86-tilings), its
;; block ends, an interpreter entry per instruction (rec_step_<index>: a direct call the host
;; predicts), its translator and lookup, its blocks linked
(define-rec-guest :a64 :isa a64 :prefix rec :decode a64-decode :fetch rec-fetch
  :plans (a64-x86-tilings) :ends-block-p a64-ends-block-p :hook-p a64-hook-p
  :step a64-step-body :step-default rec-step :chain t)

(define-a64-runs)
