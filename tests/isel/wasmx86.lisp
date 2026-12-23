;;;; wasmx86.lisp - wasm -> x86-64: the width view's cover, printed.
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :isel)

;; the wasm operand-register convention: a binary instruction reads stack
;; slots (sp - 2) and (sp - 1), deepest first, into S2 and S1 (the forms are
;; the guest's own: a simplified index is a different leaf)
(defun wasm-operand-assume (insn traps gwrite)
  (declare (ignore insn gwrite))
  (let ((place (core::exct-place (find-exceptions 'isa.wasm:wasm nil))))
    `(and ,@(mapcar (lambda (tr) `(not ,tr)) traps) (= ,place 0)
          (= (:reg isa.wasm::S2) (:reg (+ (wrap 32 (- (:rf isa.wasm::sp) 2)) 0)))
          (= (:reg isa.wasm::S1) (:reg (+ (wrap 32 (- (:rf isa.wasm::sp) 2)) 1))))))

;; the wasm ISA's cost model (V8) loads after the x86 one and sets *COST-CPU*;
;; the plans printed here are x86's, so price them with the test's x86v4 model
(let ((*cost-cpu* 'isa.x86::x86v4))
  (print-wasm-host 'isa.wasm::wasm :x86))

;; two controls: the right plan proves, and the wrong one must not
(let* ((host (isel-host :x86))
       (rows (insn-pair-tilings 'isa.wasm::wasm host :uwidth t :result #'wasm-host-result))
       (r (find-if (lambda (x) (and (second x) (string-equal (string (first x)) "i64.add"))) rows))
       (q (find-if (lambda (x) (and (second x) (string-equal (string (first x)) "i64.sub"))) rows)))
  (destructuring-bind (name cost plan dest guards traps) r
    (format t "i64.add's plan: ~S~%"
            (second (first (prove-insn-pair 'isa.wasm::wasm host (list (list name cost plan dest guards traps))
                                           :assume-fn #'wasm-operand-assume))))
    (format t "i64.add's plan for i64.sub (false): ~S~%"
            (second (first (prove-insn-pair 'isa.wasm::wasm host (list (list name cost (third q) dest guards traps))
                                           :assume-fn #'wasm-operand-assume))))))
