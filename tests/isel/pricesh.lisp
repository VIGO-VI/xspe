;;;; pricesh.lisp - a plan priced as the recompiler emits it: a subplan that it repeats is lowered once in
;;;; its price, and the saving of several writes counts only what they share with each other.
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :isel)
(setq *print-pretty* nil)

(labels ((leaf (i) `(:leaf (:reg ,i)))
         (mul (a b) `(:op isa.x86::imul.r64.r/m64 :i64 (:i64 :i64) ,a ,b))
         (add (a b) `(:op isa.x86::add.r/m64.r64 :i64 (:i64 :i64) ,a ,b)))
  (let* ((twice (add (mul (leaf 0) (leaf 1)) (mul (leaf 0) (leaf 1))))
         (two (add (mul (leaf 0) (leaf 1)) (mul (leaf 0) (leaf 2))))
         (*x86-plan-costs* nil) (*x86-plan-blocks* nil))
    ;; 1. a product that the plan holds two times: one IMUL and one ADD
    (format t "a product used two times: ~D instructions, two products: ~D~%"
            (length (x86-plan-lower-mca twice :i64)) (length (x86-plan-lower-mca two :i64)))
    ;; 2. its price is less than the price of two different products
    (format t "the price of the product used two times is less: ~:[no~;yes~]~%"
            (< (x86-plan-cost twice :i64) (x86-plan-cost two :i64)))
    ;; 3. two writes of the same plan: the saving is what the second write shares with the first, and
    ;;    nothing for two writes that share nothing
    (let ((kind (lambda (w) (declare (ignore w)) :i64)))
      (format t "two writes of one plan save: ~:[nothing~;more than nothing~]~%"
              (plusp (x86-share-saving (list (cons 1 twice) (cons 2 twice)) kind)))
      (format t "two writes with nothing in common save: ~D~%"
              (x86-share-saving (list (cons 1 (mul (leaf 3) (leaf 4))) (cons 2 (mul (leaf 5) (leaf 6))))
                                kind)))))
