;;;; c48c48.lisp - CDC 48-bit guests on a CDC 48-bit host (each model on itself), covered under b 0 and verified.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; As c12c12.lisp: each guest instruction with one result under b 0 (A,
;;;; Q or a store), its value covered by the host's tiles (the tree cover
;;;; or the e-graph's, the cheaper), each plan checked on random state.

(in-package :isel)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (export '(c48-c48-tilings verify-c48 print-c48-c48))

  (defun c48-target (key)
    (case (c48-place key)
      (:a (list :rf 'isa.cdc48::gpr 0))
      (:q (list :rf 'isa.cdc48::gpr 1))
      (t '(:store))))

  (defun c48-c48-tilings (guest host)
    "for each instruction of model GUEST with one result: (name cost plan
     target), cost and plan nil when the tiles of model HOST cover none"
    (let ((h (c48-host host)) (out nil))
      (with-isel-host (h)
        (dolist (insn (isa-insn-list guest) (nreverse out))
          (multiple-value-bind (key e) (c48-insn-result insn)
            (when key
              (let* ((target (c48-target key))
                     (kind (c48-place key))
                     (leaves (loop for f in (insn-fields insn)
                                   unless (eq (first f) 'isa.cdc48::b) collect (cons (first f) (third f)))))
                (multiple-value-bind (cost plan)
                    (one-write-result insn
                                      (lambda (i) (list (list (c48-assume i) (list (cons target (simp (c48-memory-model e guest)))) nil)))
                                      (c48-strategy kind leaves))
                  (push (list (insn-name insn) cost plan target) out)))))))))

  (defun c48-strategy (kind leaves)
    "the tree cover and the e-graph's, the cheaper (c12c12.lisp's C12-STRATEGY)"
    (lambda (tg x assume guards-fn)
      (declare (ignore tg assume guards-fn))
      (multiple-value-bind (tc tp) (cover x kind leaves (make-hash-table :test 'equal))
        (multiple-value-bind (ec ep) (let ((*field-widths* leaves)) (eg-tile (static-split x) kind))
          (if (and ec (or (null tc) (< ec tc))) (values ec ep) (values tc tp))))))

  (defun verify-c48 (guest host name plan target samples)
    "how many of SAMPLES random runs of GUEST's NAME under b 0 agree with PLAN on HOST's tiles"
    (let ((insn (find-insn guest name)))
      (values (verify-plans insn (list (cons target plan)) samples :assume (c48-assume insn)
                            :host (c48-host host)))))

  (defun print-c48-c48 (guest host &optional (samples 0))
    "every plan of model GUEST on model HOST, verified on SAMPLES random inputs"
    (let ((ts (c48-c48-tilings guest host)) (*print-pretty* nil))
      (format t "~(~A -> ~A~): ~D ~(~A~) tiles (prices: the manual's averages)~%"
              guest host (length (c48-tiles host)) host)
      (dolist (x ts)
        (when (second x)
          (format t "~(~A~) [~D]~{ ~(~A~)~}~@[ verified ~A~]~%" (first x) (second x) (plan-ssa (third x))
                  (and (> samples 0)
                       (format nil "~D/~D" (verify-c48 guest host (first x) (third x) (fourth x) samples) samples)))))
      (format t "~(~A~): ~D instructions with one result under b 0, ~D covered~%" guest (length ts) (count-if #'second ts))
      (format t "not covered:~{ ~(~A~)~}~%" (mapcar #'first (remove-if #'second ts)))
      (format t "~D others: no one result (faults, index registers, P, two places)~%"
              (count-if-not (lambda (i) (find (insn-name i) ts :key #'first)) (isa-insn-list guest))))))
