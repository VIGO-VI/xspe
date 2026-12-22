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
;;;; Verified on samples: VERIFY-PLANS holds each covered plan to the
;;;; interpreter's value on 4 sampled states, the destination slot and memory
;;;; compared. The emission of a stack host's plan is not checked (wasm.lisp).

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

  (defun wasm-wasm-tilings (guest host)
    "for each instruction of model GUEST with one result: (name cost plan dest
     guards traps), cost and plan nil when the tiles of model HOST cover none"
    (insn-pair-tilings guest (wasm-host host) :result #'wasm-guest-result
                       :uwidth (lambda (insn)
                                 (lambda (x) (cond ((and (consp x) (eq (car x) :reg)) 128)
                                                   ((symbolp x) (third (find x (insn-fields insn) :key #'first)))
                                                   (t nil))))))

  (defun wasm-slot-index-env (form slots)
    "the bindings of the wasm stack and local names for the verifier's index
     eval: Sk is sp - k, Pk is sp + k, Lk is lp + k, the names in FORM too"
    (let ((sp (car (find "SP" slots :key (lambda (x) (symbol-name (car x))) :test #'string=)))
          (lp (car (find "LP" slots :key (lambda (x) (symbol-name (car x))) :test #'string=)))
          (out nil))
      (labels ((add (x k)
                 (let* ((c (char (symbol-name x) 0))
                        (f (case c
                             (#\S `(- ,sp ,k))
                             (#\P `(+ ,sp ,k))
                             (#\L (and lp `(+ ,lp ,k))))))
                   (when (and f (not (assoc x out)))
                     (push (cons x f) out))))
               (walk (x)
                 (cond ((consp x) (walk (car x)) (walk (cdr x)))
                       ((symbolp x)
                        (let* ((n (symbol-name x))
                               (c (and (> (length n) 1) (char n 0)))
                               (k (and c (member c '(#\S #\P #\L)) (digit-char-p (char n 1))
                                       (parse-integer n :start 1 :junk-allowed t))))
                          (when k (add x k)))))))
        (dotimes (k 16)
          (add (intern (format nil "S~D" k) :isa.wasm) k)
          (add (intern (format nil "P~D" k) :isa.wasm) k)
          (when lp (add (intern (format nil "L~D" k) :isa.wasm) k)))
        (walk form))
      (nreverse out)))

  (defun wasm-verify-slot (name value)
    "a sampled slot value the verifier can use: sp and lp inside the slot file"
    (let ((n (symbol-name name)))
      (if (or (string= n "SP") (string= n "LP"))
          (+ 8 (mod value 504))
          value)))

  (defun wasm-plan-shared (plan)
    "the subplans of PLAN met more than once, by EQ (a stack emission that
     recomputes an operand emits each of these again)"
    (let ((seen (make-hash-table :test 'eq)) (shared nil))
      (labels ((walk (x)
                 (when (consp x)
                   (if (gethash x seen)
                       (pushnew x shared :test #'eq)
                       (progn (setf (gethash x seen) t)
                              (walk (car x)) (walk (cdr x)))))))
        (walk plan))
      shared))

  (defun wasm-effectful-p (x)
    "does X name a store or a call?"
    (cond ((member x '(:store :sstore :call)) t)
          ((consp x) (if (eq (car x) 'quote)
                         nil
                         (or (wasm-effectful-p (car x)) (wasm-effectful-p (cdr x)))))
          (t nil)))

  (defun wasm-emission-unsafe-p (plan)
    "would recomputing PLAN's shared operands repeat an effect?"
    (let ((bad nil))
      (dolist (y (wasm-plan-shared plan))
        (when (wasm-effectful-p y) (setq bad t)))
      bad))

  (defun wasm-verify-tiling (guest host x samples)
    "the samples of X's plan (a tiling of GUEST on HOST) that agree with the interpreter"
    (and (second x)
         (verify-insn-pair guest host (first x) (third x) (fourth x) (sixth x) samples
                           :slots (guest-slots guest)
                           :clobbered (list (find-symbol "SP" :isa.wasm) (find-symbol "NPC" :isa.wasm))
                           :slot-value #'wasm-verify-slot
                           :index-env (wasm-slot-index-env (list (third x) (fourth x)) (guest-slots guest)))))

  (defun print-wasm-wasm (guest host &key (samples 4))
    "every plan of GUEST on HOST (model ISAs), and why the others have none,
     each plan verified on SAMPLES states"
    (let* ((ts (wasm-wasm-tilings guest host))
           (ht (wasm-host host))
           (vs (mapcar (lambda (x) (wasm-verify-tiling guest ht x samples)) ts))
           (*print-pretty* nil))
      (format t "~(~A -> ~A~): ~D ~(~A~) stack tiles, ~D moves to a local (prices: 1, 2 for a trap)~%"
              guest host (length (wasm-tiles host)) host (length (wasm-moves host)))
      (dolist (x ts)
        (when (second x)
          (format t "~(~A~) [~D] -> ~(~A~):~{ ~(~A~)~}~@[ when~{ ~(~A~)~}~]~%"
                  (first x) (second x) (or (fourth x) "memory") (plan-ssa (third x)) (fifth x))))
      (format t "~(~A~): ~D instructions with one result, ~D covered, ~D verified of ~D samples, ~D emission-unsafe~%"
              guest (length ts) (count-if #'second ts)
              (count-if (lambda (k) (eql k samples)) vs) samples
              (count-if (lambda (x) (and (second x) (wasm-emission-unsafe-p (third x)))) ts))
      (format t "not covered:~{ ~(~A~)~}~%" (mapcar #'first (remove-if #'second ts))))))
