;;;; cost.lisp - what a CDC 60-bit instruction takes: the functional unit's time, from ops.lisp's table.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The times are the 6600's in minor cycles of 100 ns (ops.lisp,
;;;; *(unverified)*); the 7600 and the 170s are priced alike until their
;;;; tables are read. Memory references (the SA forms' loads) and the
;;;; instruction stack are not in the row.

(in-package :isa.cdc60)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun cdc60-insn-cost-units (model name)
    (cdc60-cycles name model)))
