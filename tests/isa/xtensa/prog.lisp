;;;; prog.lisp - an Xtensa program, assembled by xtensa-assemble, run by the build's configuration (evaluated and lowered to C).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The program (from +org+, the entry of a qemu-xtensa ELF: the values
;;;; were checked there, tests/isa/xtensa/README in src/isa/xtensa):
;;;;
;;;;   a2  = 3 * 10 by a zero-overhead loop (LOOP), or by BNEZ without the Loop Option
;;;;   a4  = #x12345681, an L32R literal below the code
;;;;   a6  = a4 * 7 (MULL), stored at buf
;;;;   a8  = buf's halfword at +2 (L16UI), a9 its byte at +1 (L8UI): byte order
;;;;   a10 = 2 * 30 + 1 by a CALL8 to fn (ENTRY, RETW), with windows; else by CALL0
;;;;   a11 = a4 << 4 (SSL, SLL)
;;;;   a12 = a4's leading zeros (NSAU)
;;;;   a13 = 1 when BBSI does not branch on bit 0 (msbFirst: bit 31 in big-endian)
;;;;
;;;; then J to itself.

(in-package :isa.xtensa)

(defconstant +org+ #x10054)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defparameter *prog-forms*
    `((j start)
      (.align 4) lit (.word #x12345681) litbuf (.word buf)
      start
      (movi a2 0) (movi a3 10)
      ,@(if (xt-model-has :loop)
            '((loop a3 l1) (addi a2 a2 3) l1)
            '(l0 (addi a2 a2 3) (addi a3 a3 -1) (bnez a3 l0)))
      (l32r a4 lit)
      (movi a5 7) (mull a6 a4 a5)
      ,@(if (xt-model-has :windowed)
            '((or a10 a2 a2) (call8 fn))
            '((or a10 a2 a2) (call0 fn0)))
      (l32r a7 litbuf)
      (s32i a6 a7 0) (l16ui a8 a7 2) (l8ui a9 a7 1)
      (movi a3 4) (ssl a3) (sll a11 a4)
      (nsau a12 a4)
      (movi a13 0) (bbsi a4 0 skip) (movi a13 1) skip
      end (j end)
      (.align 4) fn
      ,@(when (xt-model-has :windowed)
          '((entry a1 32) (add a2 a2 a2) (addi a2 a2 1) (retw)))
      (.align 4) fn0 (add a10 a10 a10) (addi a10 a10 1) (ret)
      (.align 4) buf (.word 0))))

(defun show-reg (name v)
  (declare (type (unsigned-byte 32) v))
  (host-write-string " ")
  (host-write-string name)
  (host-write-string "=")
  (host-write-hex v 8))

(defvar *cpu* (make-xtensa))
(declaim (type xtensa *cpu*))

;; the bytes of FORMS stored from AT
(defmacro store-prog ()
  `(progn ,@(loop for b in (xtensa-assemble *prog-forms* +org+) for a from +org+
                  collect `(mem-write 8 ,a ,b :le))))

;; the address of END
(defmacro end-pc () (cdr (assoc 'end (xtensa-labels *prog-forms* +org+))))

(define-entry main "main" ()
  (let ((cpu *cpu*))
    (store-prog)
    (xtensa-start cpu +org+ #x7F000)
    (let ((n 0))
      (declare (type (unsigned-byte 32) n))
      (loop while (and (< n 200) (/= (xtensa-pc cpu) (end-pc)) (< (xtensa-stop cpu) 2))
            do (xtensa-step cpu) (setq n (+ n 1)))
      (host-write-string "ran ")
      (host-write-dec n)
      (host-write-string " stop ")
      (host-write-dec (xtensa-stop cpu)))
    (host-newline)
    (show-reg "a2" (aref (xtensa-ar cpu) 2))
    (show-reg "a4" (aref (xtensa-ar cpu) 4))
    (show-reg "a6" (aref (xtensa-ar cpu) 6))
    (show-reg "a8" (aref (xtensa-ar cpu) 8))
    (show-reg "a9" (aref (xtensa-ar cpu) 9))
    (show-reg "a10" (aref (xtensa-ar cpu) 10))
    (host-newline)
    (show-reg "a11" (aref (xtensa-ar cpu) 11))
    (show-reg "a12" (aref (xtensa-ar cpu) 12))
    (show-reg "a13" (aref (xtensa-ar cpu) 13))
    (show-reg "pc" (xtensa-pc cpu))
    (host-newline)))

#-ctil (main)
