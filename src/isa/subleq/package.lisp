;;;; package.lisp - the ISA.SUBLEQ package: SUBLEQ, the one-instruction computer, and its relatives; the state contract.
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(defpackage :isa.subleq
  (:use :cl :core)
  (:export
    ;; CPU models (model.lisp, model/*.lisp)
    #:subleq-models #:subleq-model-isa #:subleq-sym #:with-subleq-model #:subleq-model-value
    #:sq8 #:sq16 #:sq32 #:sq64 #:eso32 #:sn32
    ;; the state (state.lisp): one struct for every model
    #:subleq #:make-subleq #:subleq-p #:copy-subleq #:subleq-pc #:subleq-npc #:subleq-exc #:subleq-bad
    #:+exc-none+ #:+exc-halt+ #:+exc-address+ #:+sq-base+
    #:subleq-word #:subleq-set-word #:subleq-output #:subleq-input
    ;; the guest role (exec.lisp), per model: sq32-step, sq32-run, sq32-execute, sq32-decode
    #:subleq-halted-p
    ;; the assembler and the disassembler (asm.lisp)
    #:subleq-assemble #:subleq-assemble-text #:subleq-read-numbers #:subleq-disassemble
    #:subleq-encode #:subleq-fields))
