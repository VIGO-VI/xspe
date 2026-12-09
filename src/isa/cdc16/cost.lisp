;;;; cost.lisp - CDC's 16-bit line's prices: an instruction's time, tenths of a microsecond ([C1700RM] appendix A).
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :isa.cdc16)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun cdc16-insn-cost-units (model name)
    (cdc16-cycles name model)))
