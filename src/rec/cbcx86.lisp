;;;; cbcx86.lisp - the C bitcode on x86-64: the emitters, the step entries and the run loops.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The glue of the cbc guest (src/isa/cbc: what tools/xcc lowers C to) on
;;;; the x86-64 host, with its register map (cbcx86m.lisp): its
;;;; DEFINE-REC-GUEST (guest.lisp), its fetch, step body and run loops; the
;;;; rest of src/rec is guest-neutral. The PowerPC's glue (ppcx86.lisp) is
;;;; its model: blocks of words keyed by their address, memory the flat
;;;; memory. What differs: a word is 8 bytes (the recompiler takes the
;;;; guest's width, DEFCONTROL :insn-bytes), and the bitcode has no HLE: its
;;;; system calls (sys, src/isa/cbc/sys.lisp) run in the interpreter, which
;;;; calls the resolute.
;;;;
;;;; (rec-run cpu stop max) is a drop-in for (cbc-run cpu max), with a stop
;;;; address: run until pc = STOP, an exception is pending (halt and exit
;;;; are :breakpoint), or MAX instructions ran -> the number run. With
;;;; *rec-enabled* 0 (--interp) it interprets.

(in-package :rec)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (use-package :isa.cbc :rec))

;; in the native memory mode (XSPE_CBC_NATIVE, src/isa/cbc/state.lisp) the memory is the wide space whole at
;; base 0: a plan's access is [membase + addr], and an ahead-of-time object's runtime gives membase 0
;; (tools/cbcaot)
(defmacro define-cbc-rec-space ()
  (when (member :cbc-native (core::build-features))
    '(define-rec-wide-space isa.cbc::cbc)))
(define-cbc-rec-space)

;;; ---- the emitters, from (cbc-x86-tilings) ----------------------------------------------

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun cbc-hook-p (insn)
    "the bitcode has no HLE hooks"
    (declare (ignore insn))
    nil)

  (defun cbc-ends-block-p (insn)
    "does INSN change the flow of control: a branch, a call, a jump through a register (they write
     npc), halt, or sys (it leaves the machine)?"
    (labels ((npc-p (x)
               (cond ((symbolp x) (and x (string= (symbol-name x) "CBC-NPC")))
                     ((atom x) nil)
                     ((eq (car x) 'quote) nil)
                     (t (or (npc-p (car x)) (npc-p (cdr x)))))))
      (or (member (symbol-name (insn-name insn)) '("SYS" "HCALL" "HALT") :test #'string=)
          (npc-p (isel::insn-canon insn))))))

(defmacro cbc-step-body (fn)
  "one cbc instruction (its function FN) as cbc-step runs it, the decoding done: true when the block
   must be left (an exception, or the instruction went elsewhere than the next one)"
  `(with-isa (cbc)
     (let ((pc (cbc-pc cpu)))
       (step-begin)
       (,fn cpu insn)
       (when (= (cbc-exc cpu) 0)
         (step-end))
       (or (/= (cbc-exc cpu) 0) (/= (cbc-pc cpu) (wrap 64 (+ pc 8)))))))

;;; ---- the state and the step entry ----------------------------------------------------

;; the ahead-of-time translator (aot.lisp) reads the image's words instead
(declaim (notinline rec-fetch))
(defun rec-fetch (addr)
  "the instruction word at ADDR: 64 bits, little-endian, as cbc-step fetches it"
  (declare (type u64 addr))
  (cbc-fetch addr))

;; the interpreter for one instruction, called from recompiled code for a word no instruction
;; decodes: one step at (cbc-pc cpu), which raises :illegal; true when the block must be left
(define-entry rec-step "rec_step" (cpu insn)
  (declare (type cbc cpu) (type u64 insn) (ignore insn))
  (cbc-step-leaves cpu))

;; cbc as a guest of the recompiler (guest.lisp): its emitters from (cbc-x86-tilings), its block
;; ends, an interpreter entry per instruction, its translator and lookup, its blocks linked
(define-rec-guest :cbc :isa cbc :prefix rec :decode cbc-decode :fetch rec-fetch
  :plans (cbc-x86-tilings) :ends-block-p cbc-ends-block-p :hook-p cbc-hook-p
  :step cbc-step-body :step-default rec-step :chain t)

;; a block of cbc code: uint32_t (*)(cbc *cpu, uint8_t *mem) -> the instructions run. A Lisp runs no
;; machine code: the reference interprets the guest instructions the block was made from, with the
;; block's exit rules (rec-reference-run), which is what the code must do
(defhost host-code-run ((entry u32) (cpu cbc)) u32
  (rec-reference-run entry cpu))

(defhost host-code-run-chain ((entry u32) (cpu cbc) (left u32)) u32
  (rec-reference-chain entry cpu left))

;;; ---- run loops ------------------------------------------------------------------------

;; the address-keyed run loops, their links and their reference (guest.lisp, DEFINE-REC-RUN-LOOPS)
(define-rec-run-loops :cbc :step cbc-step)
