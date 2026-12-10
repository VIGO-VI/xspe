;;;; ppci386.lisp - the PPU on IA-32: the emitters, the state, the step entry and the run loops.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The glue of the PPU (src/isa/ppc) on the IA-32 host (a PS3 DOS build,
;;;; XSPE_MACHINE_INTERP off), with its register map (ppci386m.lisp); the
;;;; rest of src/rec is guest-neutral. As ppcx86.lisp, links included: a
;;;; block's normal exit goes on to the next block through its cell
;;;; (:chain t; hosts.lisp; emit.lisp's rec-emit-link, its IA-32 way; the
;;;; runtime's host_code_run_chain, tools/ctil/resolute/dos).
;;;;
;;;; The emitters come from the isel's plans (src/isel/ppci386.lisp,
;;;; PPU-I386-TILINGS: a register as two 32-bit halves, each variant proved);
;;;; an instruction with none (the FPU, VMX, 64-bit products and shifts, a
;;;; write of XER's high word) runs in the interpreter, called from the
;;;; block (emit.lisp, rec-emit-fallback).
;;;; Guest memory is [address + host-mem-base] (emit.lisp, rec-x86-mem).
;;;;
;;;; (rec-run cpu stop max) is a drop-in for (ppu-run cpu stop max), with
;;;; ppcx86.lisp's contract.

(in-package :rec)

;; the guest's names (its state, decoder and interpreter) in REC
(eval-when (:compile-toplevel :load-toplevel :execute)
  (use-package :isa.ppc :rec))

;;; ---- the emitters, from (ppu-x86-tilings) ------------------------------------------

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun ppu-hook-p (insn)
    "does INSN call the HLE's hooks (sc, an HLE thunk)? Those come only first
     in a block: a run loop that dispatches them itself (the loader's) then
     sees each one before it runs a block"
    (let ((hooks (list (find-symbol "LV2-SYSCALL" :isa.ppc) (find-symbol "HLE-TRAP" :isa.ppc))))
      (some (lambda (w)
              (let ((k (car w)))
                (and (consp k) (eq (car k) :effect) (member (second k) hooks))))
            (ppu-writes insn))))

  (defun ppu-ends-block-p (insn)
    "does INSN (may) change the flow of control: write npc, or call the HLE?
     Ending blocks there only avoids translating dead code: any instruction
     that branches leaves the block at run time"
    (or (ppu-hook-p insn)
        (some (lambda (w)
                (let ((k (car w)))
                  (and (consp k) (eq (car k) :place) (consp (second k)) (eq (car (second k)) 'ppu-npc))))
              (ppu-writes insn)))))

(defmacro ppu-step-body (fn)
  "one PPU instruction (its function FN) as ppu-step runs it, the decoding
   done: true when the block must be left (an exception, or the instruction
   went elsewhere than the next one; on the GameCube, ppc.lisp's)"
  `(with-isa (ppu)
     (let ((pc (ppu-pc cpu)))
       (gc-step-before cpu)
       (step-begin)
       (,fn cpu insn)
       (when (= (ppu-exc cpu) 0)
         (step-end))
       (or (/= (ppu-exc cpu) 0) (/= (ppu-pc cpu) (wrap 64 (+ pc 4))) (gc-step-leave-p cpu ,fn)))))


;;; ---- the state and the step entry ----------------------------------------------------

(defun rec-fetch (addr)
  "the instruction word at ADDR (ppc.lisp, REC-CODE-READ)"
  (declare (type u64 addr))
  (rec-code-read addr))

;; a GPR half (ppci386m.lisp): 0-31 a register's low word, 32-63 its high word, in the state's
;; 64-bit element (little-endian on the host: the low word first)
(defun rec-gpr-off (g)
  "the offset of guest GPR half G in the state"
  (declare (type u16 g))
  (if (< g 32)
      (+ (slot-offset ppu gpr) (* 8 g))
      (+ (slot-offset ppu gpr) (* 8 (- g 32)) 4)))

;; the interpreter for one instruction, called from recompiled code: one
;; step at (ppu-pc cpu); true when the block must be left (an exception,
;; or the instruction went elsewhere than the next one). INSN is the word
;; at pc, decoded already.
(define-entry rec-step "rec_step" (cpu insn)
  (declare (type ppu cpu) (type u32 insn) (ignore insn))
  (let ((pc (ppu-pc cpu)))
    (ppu-step cpu)
    (or (/= (ppu-exc cpu) 0) (/= (ppu-pc cpu) (wrap 64 (+ pc 4))))))

;; The PPU as a guest of the recompiler (guest.lisp), as on x86-64
;; (ppcx86.lisp), its plans the IA-32 ones (ppc.lisp, REC-PPU-GUEST).
(rec-ppu-guest (ppu-i386-tilings))

;; a block of PPU code: uint32_t (*)(ppu *cpu) -> the instructions run. A
;; Lisp runs no machine code: the reference interprets the guest
;; instructions the block was made from, with the block's exit rules.
(defhost host-code-run ((entry u32) (cpu ppu)) u32
  (rec-reference-run entry cpu))

;; the blocks' links (hosts.lisp): the block at ENTRY and those its normal exits link to, within LEFT
;; instructions; the reference follows the cells as the exits' code does
(defhost host-code-run-chain ((entry u32) (cpu ppu) (left u32)) u32
  (rec-reference-chain entry cpu left))

;;; ---- run loops (ppcx86.lisp's) -----------------------------------------------------------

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

;;; ---- the GameCube (ppc.lisp) ---------------------------------------------------------

(define-gc-block)
