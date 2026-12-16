;;;; wasm.lisp - the wasm host layer's slot naming, printed for a few instructions.
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :isel)

(defun named-writes (insn)
  "INSN's writes with each slot place named (WASM-SLOT-PLACE) and each value
   normalized (WASM-STACK-NORMAL)"
  (mapcar (lambda (w)
            (let ((k (car w)))
              (cons (if (and (consp k) (eq (car k) :reg))
                        (list :reg (wasm-slot-place (second k)))
                        k)
                    (wasm-stack-normal (cdr w)))))
          (guest-writes insn (guest-assumptions insn))))

(dolist (nm '("I32.ADD" "I32.CONST" "LOCAL.GET" "LOCAL.SET" "I32.LOAD"))
  (let ((i (find-insn 'isa.wasm::wasm (find-symbol nm :isa.wasm))))
    (format t "~A~%  ~S~%" nm (named-writes i))))

(print-wasm-wasm 'isa.wasm::wasm 'isa.wasm::wasm)
