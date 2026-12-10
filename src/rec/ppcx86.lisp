;;;; ppcx86.lisp - PowerPC on x86-64: the emitters, state, step entry and run loops.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The glue of the PowerPC guest (src/isa/ppc) on the x86-64 host, with
;;;; its register map (ppcx86m.lisp): its DEFINE-REC-GUEST (guest.lisp),
;;;; its fetch, step body and run loops; the rest of src/rec (the code
;;;; cache, emission from plans, trampolines, the register map mechanism,
;;;; blocks) is guest-neutral.
;;;;
;;;; (rec-run cpu stop max) is a drop-in for (ppu-run cpu stop max)
;;;; (src/isa/ppc/exec.lisp), with the same contract: run until pc = STOP, an
;;;; exception is pending, or MAX instructions ran; -> the number run. It
;;;; runs recompiled blocks where that keeps the contract (STOP is not inside
;;;; the block, the block fits in what is left of MAX) and steps the
;;;; interpreter otherwise.
;;;;
;;;; The GameCube's Gekko runs its blocks through ppc.lisp's CPU-BLOCK, on
;;;; this host as on IA-32.

(in-package :rec)

;; the guest's names (its state, decoder and interpreter) in REC
(eval-when (:compile-toplevel :load-toplevel :execute)
  (use-package :isa.ppc :rec))

;;; ---- the state and the step entry ----------------------------------------------------
;; the block ends, hooks, fetch, step body and step entry are ppc.lisp's, every host's

;; The PPU as a guest of the recompiler (guest.lisp): its emitters from
;; (ppu-x86-tilings), its block ends and hooks, an interpreter entry per
;; instruction (ppu-step with the decoding done at translation time: a
;; block's call to one is a direct call that the host predicts, where
;; rec-step's decoding switch was an indirect jump it mostly did not), its
;; translator and lookup. The prefix rec keeps the names the tests and the
;; machine use (rec-native, rec-translate, rec_step_<index>); on the GameCube
;; unlinked, ending before code no block may hold (ppc.lisp, REC-PPU-GUEST).
(rec-ppu-guest (ppu-x86-tilings))

;; a block of PPU code: uint32_t (*)(ppu *cpu, uint8_t *mem) -> the
;; instructions run. A Lisp runs no machine code: the reference interprets
;; the guest instructions the block was made from, with the block's exit
;; rules (rec-reference-run), which is what the code must do; so ECL and
;; ctil --eval agree with the compiled program, whose blocks are real x86-64.
(defhost host-code-run ((entry u32) (cpu ppu)) u32
  (rec-reference-run entry cpu))

;; the blocks' links (hosts.lisp): the block at ENTRY and those its normal exits link to, within LEFT
;; instructions; the reference follows the cells as the exits' code does
(defhost host-code-run-chain ((entry u32) (cpu ppu) (left u32)) u32
  (rec-reference-chain entry cpu left))

;;; ---- run loops ------------------------------------------------------------------------

;; the address-keyed run loops, their links and their reference (guest.lisp, DEFINE-REC-RUN-LOOPS): from the
;; PPU's declarations, its step the interpreter's
(define-rec-run-loops :ppu :step ppu-step)

;;; ---- the HLE scheduler's step ---------------------------------------------------------

;; when the HLE is part of the build, its scheduler's step (sched-step, in
;; src/sys/ps3/lv2/sched.lisp: the ordinary instructions at pc) runs a block
(defmacro define-sched-step ()
  (let ((name (and (find-package :sys.ps3.lv2) (find-symbol "SCHED-STEP" :sys.ps3.lv2)))
        (insn (and (find-package :sys.ps3.lv2) (find-symbol "*SCHED-INSN*" :sys.ps3.lv2))))
    (when name
      `(defun ,name (cpu max)
         (declare (type ppu cpu) (type u64 max))
         (if (= *rec-enabled* 0)
             (progn (ppu-step cpu) 1)
             (let ((n (rec-run-one cpu #xFFFFFFFFFFFFFFFF (min max #xFFFFFFFF))))
               ;; a fault's report names the instruction that faulted (pc stays on it), not the
               ;; first of the block or chain the slice took the word of
               ,@(when insn `((unless (= (ppu-exc cpu) 0) (setq ,insn (rec-fetch (ppu-pc cpu))))))
               n))))))

(define-sched-step)

;;; ---- the GameCube ---------------------------------------------------------------------------
;;; Its runner, CPU-BLOCK, is ppc.lisp's, as on IA-32.

(define-gc-block)
