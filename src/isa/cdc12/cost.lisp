;;;; cost.lisp - what a CDC 12-bit instruction takes on its model: the manuals' timing tables as facts.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The times are ops.lisp's, each row's from its manual: the 160s' in
;;;; storage cycles of 6.4 us ([CDC160PM] "Instruction repertoire",
;;;; [CDC160ARM] A-1), the PPs' in minor cycles of 100 ns ([C170HR] table
;;;; 4-11; the indexed forms *(unverified)*). A wait on a channel or the
;;;; length of a block (INP, IAM, CRM ...) is not in the row: the row is the
;;;; least time. The price isel sums (docs/cost.md) is the row's count.

(in-package :isa.cdc12)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun cdc12-insn-cost-units (model name)
    "the price of instruction NAME on MODEL (a keyword): its time in the model's unit, nil without a row"
    (cdc12-cycles name model)))
