;;;; cost.lisp - what each WebAssembly instruction costs: the generic CPU model, by what its semantics do.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; wasm has no cost model of its own: its numbers would be measurements of
;;;; a wasm engine, and no engine is measured (docs/cost.md). It prices its
;;;; instructions with core's GENERIC-CPU (src/core/cost/generic.lisp), the
;;;; median of ucas's x86-64 cores per kind of operation, through the
;;;; operations each DEFWASM body performs (COST-SEM-ENTRY, src/core/cost.lisp):
;;;; I32.ADD is an :alu, I32.DIV a :div32, F32.SQRT an :fsqrt32, I32.LOAD a
;;;; :load, BR a :branch, MEMORY.COPY a :load and a :store. An instruction
;;;; gains a price when it gains semantics, with no table here; one without
;;;; semantics has none.

(in-package :isa.wasm)

(defun wasm-insn-cost (insn &optional (model 'generic-cpu))
  "-> the cost-entry of wasm instruction INSN (an insn-info or its name) under
   MODEL, a model of kinds, and the kind it is priced as; nil when INSN has no
   semantics"
  (let ((i (if (symbolp insn) (find-insn 'wasm insn) insn)))
    (when (insn-body i)
      (cost-sem-entry (insn-body i) model))))

(defun wasm-insn-cost-units (insn &optional (model 'generic-cpu))
  "INSN's price as the matcher sums it (COST-UNITS); nil without semantics"
  (cost-units (wasm-insn-cost insn model)))
