;;;; c12c12.lisp - CDC 12-bit guests on a CDC 12-bit host (each model on itself, the 160's code on the 160-A and on a PP), covered and verified.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The pairs of src/isa/cdc12 with itself, as m65m65.lisp is the 6502's
;;;; and p11p11.lisp the PDP-11's: the guest side reads each instruction's
;;;; semantics as an expression to cover (C12-INSN-RESULT: A or one word
;;;; stored), the host side (c12.lisp) the host model's semantics as
;;;; tiles, the tree cover and the e-graph (egraph.lisp, with the one's
;;;; complement axioms of host-cdc.lisp) cover the one with the other, and
;;;; VERIFY-C12 runs the guest instruction (its interpreter function) and
;;;; the plan (the host tiles' bodies) on random state and compares what
;;;; they write. Both models' words are 12 bits in the same memory; a
;;;; guest's A is the host's A, so a 12-bit guest's sums on an 18-bit host
;;;; (the 160 on a PP) differ in the adder's width and are not covered: the
;;;; matcher finds no tile of that meaning, as it should.

(in-package :isel)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (export '(c12-c12-tilings verify-c12 print-c12-c12))

  (defun c12-target (key)
    (if (eq (car key) :reg) (list :rf 'isa.cdc12::gpr 0) '(:store)))

  (defun c12-c12-tilings (guest host)
    "for each instruction of model GUEST with one result: (name cost plan
     target), cost and plan nil when the tiles of model HOST cover none"
    (let ((h (c12-host host)) (out nil))
      (with-isel-host (h)
        (dolist (insn (isa-insn-list guest) (nreverse out))
          (multiple-value-bind (key e) (c12-insn-result insn)
            (when key
              (let* ((target (c12-target key))
                     (kind (if (eq (car key) :reg) :a :effect))
                     (leaves (mapcar (lambda (f) (cons (first f) (third f))) (insn-fields insn))))
                (multiple-value-bind (cost plan)
                    (one-write-result insn
                                      (lambda (i) (list (list (guest-assumptions i) (list (cons target (simp (c12-memory-model e guest)))) nil)))
                                      (c12-strategy kind leaves))
                  (push (list (insn-name insn) cost plan target) out)))))))))

  (defun c12-strategy (kind leaves)
    "the tree cover and the e-graph's (EG-TILE: the expression saturated
     with the axioms, egraph.lisp's and the one's complement ones of
     host-cdc.lisp, tiled over its classes), the cheaper; LEAVES ((field .
     width) ...) the free operands, and the e-graph's field widths"
    (lambda (tg x assume guards-fn)
      (declare (ignore tg assume guards-fn))
      (multiple-value-bind (tc tp) (cover x kind leaves (make-hash-table :test 'equal))
        (multiple-value-bind (ec ep) (let ((*field-widths* leaves)) (eg-tile (static-split x) kind))
          (if (and ec (or (null tc) (< ec tc))) (values ec ep) (values tc tp))))))

  (defun verify-c12 (guest host name plan target samples)
    "how many of SAMPLES random runs of GUEST's instruction NAME agree with
     PLAN on HOST's tiles (VERIFY-PLANS)"
    (let ((insn (find-insn guest name)))
      (values (verify-plans insn (list (cons target plan)) samples :assume (guest-assumptions insn)
                            :host (c12-host host)))))

  (defun print-c12-c12 (guest host &optional (samples 0))
    "every plan of model GUEST on model HOST, verified on SAMPLES random inputs"
    (let ((ts (c12-c12-tilings guest host)) (*print-pretty* nil))
      (format t "~(~A -> ~A~): ~D ~(~A~) tiles (prices: the host's times)~%"
              guest host (length (c12-tiles host)) host)
      (dolist (x ts)
        (when (second x)
          (format t "~(~A~) [~D]~{ ~(~A~)~}~@[ verified ~A~]~%" (first x) (second x) (plan-ssa (third x))
                  (and (> samples 0)
                       (format nil "~D/~D" (verify-c12 guest host (first x) (third x) (fourth x) samples) samples)))))
      (format t "~(~A~): ~D instructions with one result, ~D covered~%" guest (length ts) (count-if #'second ts))
      (format t "not covered:~{ ~(~A~)~}~%" (mapcar #'first (remove-if #'second ts)))
      (format t "~D others: no result to cover (P, a channel, the central memory, a loop, two places)~%"
              (count-if-not (lambda (i) (find (insn-name i) ts :key #'first)) (isa-insn-list guest))))))
