;;;; a64a64.lisp - A64 on A64 in the recompiler (rec_a64a64): the map, the emitters, the dispatch and a block run.
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :rec)

(defconstant +org+ #x8000000 "the code's address")
(defconstant +no-stop+ #xFFFFFFFFFFFFFFFF "no stop address")

(let ((plans (a64-a64-plans)))
  (unless plans
    (error "a64a64: no plans: the A64 host tiles cover none of the pair's instructions"))
  (unless (fboundp 'rec-native)
    (error "a64a64: no native dispatch (define-rec-guest)"))
  (format t "a64a64: ~D instruction(s) planned:~{ ~(~A~)~}~%"
          (length plans) (mapcar #'first plans)))

;;; ---- one block, recompiled against its interpreter ----------------------------------
;;
;; The block is the pair's planned instructions and a BRK; its run goes through the run loop
;; and the reference host code (rec-reference-run, what the lowered C does on the building
;; host), and the state must be the interpreter's.

(defun prog-word (name &rest fields)
  (apply #'isa-encode 'isa.a64::a64 name fields))

(defun block-state (cpu)
  (list (aref (a64-x cpu) 1) (aref (a64-x cpu) 2) (aref (a64-x cpu) 3)
        (a64-pc cpu) (a64-exc cpu)))

(defun a64a64-block-run ()
  (let ((interp (make-a64)) (recomp (make-a64)))
    (flet ((init (cpu)
             (setf (a64-pc cpu) +org+ (a64-npc cpu) +org+ (a64-exc cpu) 0)
             (setf (aref (a64-x cpu) 1) #x00F00000
                   (aref (a64-x cpu) 2) #xFFFFFFFF00000000
                   (aref (a64-x cpu) 3) #x0123456789ABCDEF)))
      (init interp)
      (init recomp)
      (with-isa (a64)
        (set-mem 32 +org+ (prog-word 'isa.a64::clz-int-32 :rd 1 :rn 1))
        (set-mem 32 (+ +org+ 4) (prog-word 'isa.a64::cls-int-32 :rd 2 :rn 2))
        (set-mem 32 (+ +org+ 8) (prog-word 'isa.a64::rbit-int-32 :rd 3 :rn 3))
        (set-mem 32 (+ +org+ 12) (prog-word 'isa.a64::brk :imm16 0)))
      (a64-run interp +no-stop+ 100)
      (rec-reset)
      (let ((before (rec-ran-native)))
        (rec-run recomp +no-stop+ 100)
        (let ((a (block-state interp)) (b (block-state recomp)))
          (unless (equal a b)
            (error "a64a64: the block's state differs from the interpreter's: ~S, not ~S" b a))
          (format t "a64a64 block: X1 ~X X2 ~X X3 ~X pc ~X exc ~D, ~D instruction(s) native (the interpreter's)~%"
                  (first b) (second b) (third b) (fourth b) (fifth b) (- (rec-ran-native) before)))))))

(a64a64-block-run)
