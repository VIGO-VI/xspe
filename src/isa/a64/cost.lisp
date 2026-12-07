;;;; cost.lisp - what each A64 instruction costs: the generic CPU model, by what its semantics do.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; A64 has no cost model of its own yet (docs/cost.md). It prices its
;;;; instructions with core's GENERIC-CPU (src/core/cost/generic.lisp), the
;;;; median of ucas's x86-64 cores per kind of operation, through the
;;;; operations each DEFA64 body performs (COST-SEM-ENTRY, src/core/cost.lisp).

(in-package :isa.a64)

(defun a64-insn-cost (insn &optional (model 'generic-cpu))
  "-> the cost-entry of A64 instruction INSN (an insn-info or its name) under
   MODEL, a model of kinds, and the kind it is priced as; nil when INSN has no
   semantics"
  (let ((i (if (symbolp insn) (find-insn 'a64 insn) insn)))
    (when (insn-body i)
      (cost-sem-entry (insn-body i) model 'a64))))

(defun a64-insn-cost-units (insn &optional (model 'generic-cpu))
  "INSN's price as the matcher sums it (COST-UNITS); nil without semantics"
  (cost-units (a64-insn-cost insn model)))
