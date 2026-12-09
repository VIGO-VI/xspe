;;;; c12.lisp - CDC 12-bit -> CDC 12-bit: each model on itself, the 160 on the 160-A and on the 6000's PP; every covering checked on random state.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
(in-package :isel)
;; the one's complement axioms (host-cdc.lisp), each instance proved
(let ((*print-pretty* nil))
  (dolist (w '(12 18 60))
    (let ((m (1- (ash 1 w))))
      (dolist (x (list (list 'oc-ones `(ones ,w) `(- (ash 1 ,w) 1) nil)
                       (list 'oc-xor-ones `(wrap ,w (logxor x ,m)) `(wrap ,w (lognot x)) '((x . 72)))
                       (list 'oc-sub-borrow `(wrap ,w (- (wrap ,w a) (wrap ,w b) (b2i (< (wrap ,w a) (wrap ,w b)))))
                             `(wrap ,w (+ (wrap ,w a) (lognot (wrap ,w b)) (- 1 (b2i (< (wrap ,w a) (wrap ,w b))))))
                             '((a . 72) (b . 72)))))
        (format t "~(~A~) at ~D bits: ~(~A~)~%" (first x) w
                (car (prove-same (second x) (third x) :fields (fourth x))))))))
(print-c12-c12 'isa.cdc12::cdc160 'isa.cdc12::cdc160 50)
(print-c12-c12 'isa.cdc12::cdc160a 'isa.cdc12::cdc160a 50)
(print-c12-c12 'isa.cdc12::pp6000 'isa.cdc12::pp6000 50)
(print-c12-c12 'isa.cdc12::pp170 'isa.cdc12::pp170 50)
(print-c12-c12 'isa.cdc12::cdc160 'isa.cdc12::cdc160a 50)
(print-c12-c12 'isa.cdc12::cdc160 'isa.cdc12::pp6000 50)
