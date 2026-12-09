;;;; c60c60.lisp - CDC 60-bit guests on a CDC 60-bit host (each model on itself, the 6600's code on the 865), covered and verified.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; As p11p11.lisp: INSN-PAIR-TILINGS (the tree cover and the search's
;;;; strategies, the e-graph among them) covers each guest instruction's
;;;; X result with the host model's tiles, VERIFY-INSN-PAIR runs the guest's
;;;; interpreter and the plan on random state.

(in-package :isel)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (export '(c60-c60-tilings verify-c60 print-c60-c60))

  (defun c60-guest-result (insn)
    (multiple-value-bind (key e) (c60-insn-result insn)
      (when key
        (values (if (eq (car key) :reg) (second key) nil) (width-normal e insn) nil nil))))

  (defun c60-c60-tilings (guest host)
    (insn-pair-tilings guest (c60-host host) :result #'c60-guest-result :uwidth t))

  (defun verify-c60 (guest host name plan dest samples)
    (verify-insn-pair guest (c60-host host) name plan dest nil samples))

  (defun print-c60-c60 (guest host &optional (samples 0))
    "every plan of GUEST on HOST (model ISAs), verified on SAMPLES random inputs"
    (let ((ts (c60-c60-tilings guest host)) (*print-pretty* nil))
      (format t "~(~A -> ~A~): ~D ~(~A~) tiles (prices: the 6600's unit times)~%"
              guest host (length (c60-tiles host)) host)
      (dolist (x ts)
        (when (second x)
          (format t "~(~A~) [~D]~{ ~(~A~)~}~@[ when~{ ~(~A~)~}~]~@[ verified ~A~]~%"
                  (first x) (second x) (plan-ssa (third x)) (fifth x)
                  (and (> samples 0)
                       (format nil "~D/~D" (verify-c60 guest host (first x) (third x) (fourth x) samples) samples)))))
      (format t "~(~A~): ~D instructions with one X result or a store, ~D covered~%"
              guest (length ts) (count-if #'second ts))
      (format t "not covered:~{ ~(~A~)~}~%" (mapcar #'first (remove-if #'second ts)))
      (format t "~D others: no result to cover (floating point calls, A and B, control flow)~%"
              (count-if-not (lambda (i) (find (insn-name i) ts :key #'first)) (isa-insn-list guest))))))
