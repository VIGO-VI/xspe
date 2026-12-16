;;;; wasmppc.lisp - wasm -> PowerPC: the wasm stack machine on the ppc host, covered, not verified.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The guest side of src/isa/wasm on the ppc host layer (ppc.lisp): wasm's
;;;; stack slots are named as registers (wasm.lisp: Sk, Pk, Ln) and the PPU
;;;; tiles cover them. The value the cover is given is the instruction's
;;;; result at its declared width (WASM-NARROW, WASM-RESULT-WIDTH).
;;;;
;;;; Covered, not verified: verifying a stack host's plan is not written
;;;; (wasm.lisp).

(in-package :isel)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (export '(wasm-ppc-tilings print-wasm-ppc))

  (defun wasm-ppc-guest-result (insn)
    "-> the register INSN writes (nil for a store), its value at the declared
     result width, and trap conditions; nil when it has no such result"
    (multiple-value-bind (key e traps) (wasm-insn-result insn)
      (when key
        (let ((*uwidth-leaf* nil))
          (values (if (eq (car key) :reg) (second key) nil)
                  (if (eq (car key) :reg)
                      (wasm-narrow e (wasm-result-width insn))
                      (list (first e) (second e) (simp (third e)) (simp `(wrap ,(second e) ,(fourth e)))))
                  (mapcar (lambda (tr) (simp `(b2i ,tr))) traps))))))

  (defun wasm-ppc-tilings (guest host)
    "for each instruction of model GUEST with one result: (name cost plan dest
     guards traps), cost and plan nil when the tiles of host layer HOST cover none"
    (insn-pair-tilings guest (isel-host host) :result #'wasm-ppc-guest-result))

  (defun print-wasm-ppc (guest host)
    "every plan of GUEST on HOST (a host layer), and why the others have none"
    (let ((ts (wasm-ppc-tilings guest host)) (*print-pretty* nil))
      (format t "~(~A -> ~A~):~%" guest host)
      (dolist (x ts)
        (when (second x)
          (format t "~(~A~) [~D] -> ~(~A~):~{ ~(~A~)~}~@[ when~{ ~(~A~)~}~]~%"
                  (first x) (second x) (or (fourth x) "memory") (plan-ssa (third x)) (fifth x))))
      (format t "~(~A~): ~D instructions with one result, ~D covered, none verified~%"
              guest (length ts) (count-if #'second ts))
      (format t "not covered:~{ ~(~A~)~}~%" (mapcar #'first (remove-if #'second ts))))))
