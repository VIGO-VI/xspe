;;;; wasma64.lisp - wasm -> aarch64: the wasm stack machine on the a64 host, covered, not verified.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The guest side of src/isa/wasm on the a64 host layer (a64.lisp): wasm's
;;;; stack slots are named as registers (wasm.lisp: Sk, Pk, Ln) and the a64
;;;; tiles cover them. The value the cover is given is the instruction's
;;;; result at its declared width (WASM-NARROW, WASM-RESULT-WIDTH): the upper
;;;; bits of a wasm slot are unspecified for a narrower result, so a 32- or
;;;; 64-bit a64 computation fills it.
;;;;
;;;; Covered, not verified: verifying a stack host's plan is not written
;;;; (wasm.lisp).

(in-package :isel)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (export '(wasm-a64-tilings print-wasm-a64))

  (defun wasm-a64-guest-result (insn)
    "-> the register INSN writes (nil for a store), its value at the declared
     result width, and trap conditions; nil when it has no such result"
    (multiple-value-bind (key e traps) (wasm-insn-result insn)
      (when key
        (let* ((w (wasm-result-width insn))
               ;; the slots this instruction reads are W-bit values here
               (*uwidth-leaf* (lambda (x) (cond ((and (consp x) (eq (car x) :reg)) w)
                                               ((symbolp x) (third (find x (insn-fields insn) :key #'first)))
                                               (t nil)))))
          (values (if (eq (car key) :reg) (second key) nil)
                  (if (eq (car key) :reg)
                      (wasm-narrow e w)
                      (list (first e) (second e) (simp (third e)) (simp `(wrap ,(second e) ,(fourth e)))))
                  (mapcar (lambda (tr) (simp `(b2i ,tr))) traps))))))

  (defun verify-wasm-a64 (name plan dest traps samples)
    "VERIFY-INSN-PAIR of wasm instruction NAME's PLAN on the a64 host"
    (verify-insn-pair 'isa.wasm::wasm (isel-host :a64) name plan dest traps samples))

  (defun wasm-a64-tilings (guest host)
    "for each instruction of model GUEST with one result: (name cost plan dest
     guards traps), cost and plan nil when the tiles of host layer HOST cover none"
    (insn-pair-tilings guest (isel-host host) :result #'wasm-a64-guest-result
                       :uwidth (lambda (insn)
                                 (lambda (x)
                                   (cond ((and (consp x) (eq (car x) :reg))
                                          (wasm-result-width insn))
                                         ((symbolp x) (third (find x (insn-fields insn) :key #'first)))
                                         (t nil))))))

  (defun print-wasm-a64 (guest host &optional (samples 0))
    "every plan of GUEST on HOST (a host layer), verified on SAMPLES random runs when SAMPLES is above 0"
    (let ((ts (wasm-a64-tilings guest host)) (*print-pretty* nil))
      (format t "~(~A -> ~A~):~%" guest host)
      (dolist (x ts)
        (when (second x)
          (format t "~(~A~) [~D] -> ~(~A~):~{ ~(~A~)~}~@[ when~{ ~(~A~)~}~]~@[ verified ~A~]~%"
                  (first x) (second x) (or (fourth x) "memory") (plan-ssa (third x)) (fifth x)
                  (and (> samples 0)
                       (format nil "~D/~D"
                               (verify-wasm-a64 (first x) (third x) (fourth x) (sixth x) samples)
                               samples)))))
      (format t "~(~A~): ~D instructions with one result, ~D covered, ~A~%"
              guest (length ts) (count-if #'second ts)
              (if (> samples 0) (format nil "~D verified" (* samples (count-if #'second ts))) "none verified"))
      (format t "not covered:~{ ~(~A~)~}~%" (mapcar #'first (remove-if #'second ts))))))
