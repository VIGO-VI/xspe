;;;; a64a64low.lisp - A64 on A64, lowered to C and run (rec_a64a64low): one block translated.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The rec_a64a64 test's block, in the lowered program: the pair's planned instructions and a BRK are
;;;; written, and the recompiler translates them. It does not run the block: the lowered program's run loop
;;;; jumps to the A64 machine code it emitted (the crash at the block's address would be the proof of that),
;;;; which only an A64 machine can execute. The execution, through the reference host code, is rec_a64a64's.
;;;;
;;;; The A64 state is a global, as tests/rec/a64diff.lisp's is: a struct made at run time is not in the static
;;;; subset, one made at load time is.

(in-package :rec)

(defconstant +org+ #x8000000 "the code's address")

(defvar *recomp* (make-a64))

;; the word at build time: ISA-ENCODE takes &rest, which the run time does not
(defmacro prog-word (name &rest fields)
  `',(apply #'isa-encode 'isa.a64::a64 name fields))

(define-entry main "main" ()
  (host-wmem-reserve 39)
  (host-wmem-write32 +org+ (prog-word isa.a64::clz-int-32 :rd 1 :rn 1))
  (host-wmem-write32 (+ +org+ 4) (prog-word isa.a64::cls-int-32 :rd 2 :rn 2))
  (host-wmem-write32 (+ +org+ 8) (prog-word isa.a64::rbit-int-32 :rd 3 :rn 3))
  (host-wmem-write32 (+ +org+ 12) (prog-word isa.a64::brk :imm16 0))
  (setf (a64-pc *recomp*) +org+ (a64-npc *recomp*) +org+)
  (rec-reset)
  (rec-translate +org+)
  (host-write-string "a64a64 lowered: translated a block at ")
  (host-write-hex +org+ 8)
  (host-write-string ", ") (host-write-udec *rec-blocks*) (host-write-string " block(s)")
  (host-newline))

#-ctil (main)
