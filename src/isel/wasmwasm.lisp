;;;; wasmwasm.lisp - wasm guests on a wasm host (each model on itself), covered, not verified.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The pairs of src/isa/wasm with itself, the host side wasm.lisp's stack
;;;; tiles: one description in both roles (docs/isa.md). For each guest
;;;; instruction with one result besides sp (a slot, a local, or a store),
;;;; the guest side gives its value with the slots named as wasm.lisp names
;;;; them (Sk, Pk, Ln, a field); the generic matcher covers it with the
;;;; host's tiles. A stack slot of the guest is a register of the host.
;;;;
;;;; Not verified: the emission of a stack host's plan (its operands pushed in
;;;; order) and its check are not written (wasm.lisp). The value of each plan
;;;; IS verified on samples: VERIFY-PLANS holds it to the interpreter's on
;;;; random states, the destination register and memory compared.

(in-package :isel)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (export '(wasm-wasm-tilings print-wasm-wasm))

  (defun wasm-guest-result (insn)
    "-> the register INSN writes (nil for a store), its value and trap
     conditions with the slots named, in the host's terms; nil when it has
     no such result"
    (multiple-value-bind (key e traps) (wasm-insn-result insn)
      (when key
        (let ((*uwidth-leaf* (lambda (x) (cond ((and (consp x) (eq (car x) :reg)) 128)
                                               ((symbolp x) (third (find x (insn-fields insn) :key #'first)))
                                               (t nil)))))
          (values (if (eq (car key) :reg) (second key) nil)
                  (if (eq (car key) :reg)
                      (simp `(wrap 128 ,e))
                      (list (first e) (second e) (simp (third e)) (simp `(wrap ,(second e) ,(fourth e)))))
                  (mapcar (lambda (tr) (simp `(b2i ,tr))) traps))))))

  (defun wasm-wasm-tilings (guest host &key samples)
    "for each instruction of model GUEST with one result: (name cost plan dest
     guards traps verified), cost and plan nil when the tiles of model HOST
     cover none, verified the samples of its plan that agree with the
     interpreter (nil without SAMPLES)"
    (let ((ts (insn-pair-tilings guest (wasm-host host) :result #'wasm-guest-result
                                :uwidth (lambda (insn)
                                          (lambda (x) (cond ((and (consp x) (eq (car x) :reg)) 128)
                                                            ((symbolp x) (third (find x (insn-fields insn) :key #'first)))
                                                            (t nil)))))))
      (if samples
          (mapcar (lambda (x)
                    (append x (list (and (second x)
                                         (verify-insn-pair guest (wasm-host host) (first x) (third x)
                                                           (fourth x) (sixth x) samples
                                                           :slots (guest-slots guest))))))
                  ts)
          ts)))

  (defun print-wasm-wasm (guest host &key (samples 4))
    "every plan of GUEST on HOST (model ISAs), and why the others have none,
     each plan verified on SAMPLES states"
    (let ((ts (wasm-wasm-tilings guest host :samples samples)) (*print-pretty* nil))
      (format t "~(~A -> ~A~): ~D ~(~A~) stack tiles, ~D moves to a local (prices: 1, 2 for a trap)~%"
              guest host (length (wasm-tiles host)) host (length (wasm-moves host)))
      (dolist (x ts)
        (when (second x)
          (format t "~(~A~) [~D] -> ~(~A~):~{ ~(~A~)~}~@[ when~{ ~(~A~)~}~]~%" 
                  (first x) (second x) (or (fourth x) "memory") (plan-ssa (third x)) (fifth x))))
      (format t "~(~A~): ~D instructions with one result, ~D covered, ~D verified of ~D samples~%"
              guest (length ts) (count-if #'second ts)
              (count-if (lambda (x) (eql (nth 6 x) samples)) ts) samples)
      (format t "not covered:~{ ~(~A~)~}~%" (mapcar #'first (remove-if #'second ts))))))
