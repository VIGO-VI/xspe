;;;; sem.lisp - SUBLEQ's one instruction, for each model: subtract, and branch on the result.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; [ESO-SUBLEQ]: "The execution of an instruction of this form subtracts
;;;; the value in memory address A from the value in memory address B,
;;;; storing the result into memory address B. If the result stored into
;;;; memory address B is less than or equal to zero, the execution jumps to
;;;; the memory address C; otherwise it continues to the next instruction."
;;;; [MK2011] section 2 gives the same, with the I/O at address -1.
;;;;
;;;; The instruction is three cells, A B C at pc, pc+1, pc+2. Its word for
;;;; the decoder is A and B, two cells, A in the low bits ("b:W a:W"); C is
;;;; the third cell, which the body reads at pc+2 before it writes Mem[B]
;;;; ("Jump address is taken before instruction execution", [MZSQ]). C is
;;;; not in the word because three 64-bit cells are 192 bits, and ctil's
;;;; integers at run time stop at 128 (docs/ctil.md, "Integers"): sq64's
;;;; word would not fit. The step (exec.lisp) checks that the three cells
;;;; are in the memory before it reads them, so the body's read of C is in it.
;;;;
;;;; An operand outside the memory (and not the I/O address of the model) is
;;;; an address error, raised before anything is written. The negative jump
;;;; is not an exception here: the instruction branches there, and the next
;;;; step halts (exec.lisp).

(in-package :isa.subleq)

;; to C when the result R is the model's branch condition: <= 0 (SUBLEQ) or < 0 (SUBNEG)
(defmacro branch-on (r c &environment env)
  `(when ,(if (eq (static-value '(model-value :branch) env) :leq)
              `(or (= ,r 0) (negative-p ,r))
              `(negative-p ,r))
     (branch-to ,c)))

;; the plain instruction: Mem[B] -= Mem[A], then the branch
(defmacro subtract-branch (a b c)
  `(if (not (and (cell-ok-p ,a) (cell-ok-p ,b)))
       (raise :address-error :address (if (cell-ok-p ,a) ,b ,a) :access :load)
       (let ((r (wrap (word-bits) (- (cell ,b) (cell ,a)))))
         (set-cell ,b r)
         (branch-on r ,c))))

;; the body for the model in scope: its I/O convention (model.lisp) around SUBTRACT-BRANCH
(defmacro subleq-body (&environment env)
  (let ((io (static-value '(model-value :io) env)))
    `(let ((c (cell (+ (insn-pc) 2)))
           (ones (wrap (word-bits) -1)))
       ,(if (eq io :mk)
            ;; [MK2011]: A = -1 reads the input into B; B = -1 writes Mem[A] out; neither branches
            `(cond ((= a ones)
                    (if (= b ones)
                        (subleq-out cpu (wrap 8 (subleq-in cpu)))
                        (if (cell-ok-p b)
                            (set-cell b (wrap (word-bits) (subleq-in cpu)))
                            (raise :address-error :address b :access :store))))
                   ((= b ones)
                    (if (cell-ok-p a)
                        (subleq-out cpu (wrap 8 (cell a)))
                        (raise :address-error :address a :access :load)))
                   (t (subtract-branch a b c)))
            ;; [ESO-SUBLEQPY]: B = -1 writes Mem[A] out, and the result counts as 0: the branch
            `(if (= b ones)
                 (if (cell-ok-p a)
                     (progn (subleq-out cpu (wrap 8 (cell a)))
                            (branch-to c))
                     (raise :address-error :address a :access :load))
                 (subtract-branch a b c))))))

;; the instruction, once for each model of the build
(defmacro defsubleq ()
  `(progn
     ,@(mapcar (lambda (m)
                 (let ((w (subleq-model-value m :word)))
                   `(definsn ,(subleq-model-isa m) subleq ,(format nil "b:~D a:~D" w w)
                      (:asm "subleq" a b)
                      (:doc ,(if (eq (subleq-model-value m :branch) :lt)
                                 "Subtract and branch if negative (SUBNEG): Mem[B] -= Mem[A]; < 0: to C"
                                 "Subtract and branch if less than or equal to zero: Mem[B] -= Mem[A]; <= 0: to C"))
                      (subleq-body))))
               (subleq-models))))

(defsubleq)
