;;;; cost.lisp - the CDC 48-bit line's prices: an instruction's average time, tenths of a microsecond ([C1604RM] 2-7 to 2-10).
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :isa.cdc48)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun cdc48-insn-cost-units (model name)
    (cdc48-cycles name model)))
