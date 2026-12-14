;;;; usseair_low.lisp - the USSE AIR emitter's array form, emitted to C and run (usseair_low).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; A pair translates a program while it runs, and emitted code has no function value, so the
;;;; operands reach the plans through an array (USSEAIR-PLAN-SRC). This runs that form in the kit:
;;;; for a single-step plan it must return an id, write exactly one instruction, and take at least
;;;; one of its operands from the array. Which plans are tried is decided when this file is
;;;; translated (the plans are build-time data), so no plan list is read in the kit. The leaf
;;;; emitter's operand order is checked in the interpreter (isel_usseair_emit), where a closure
;;;; exists.

(in-package :isel)

(defvar *usseair-low-sh* (isa.air:make-air-shader))
(defvar *usseair-low-src* (make-array 4 :element-type 'u32 :initial-element 0))
(defvar *usseair-low-cpu* (isa.usse::make-usse)
  "a scratch invocation: a word field's binding reads it (the translator passes the one it decodes with)")
(defvar *usseair-low-before* 0)
(defvar *usseair-low-r* 0)

(defun usseair-low-from-array-p (sh i src)
  "1 when instruction I takes an operand from SRC (a plan that read no source would not)"
  (declare (type isa.air:air-shader sh) (type u32 i) (type (simple-array u32 (4)) src))
  (let ((a0 (aref (isa.air::ash-inst-a0 sh) i)) (a1 (aref (isa.air::ash-inst-a1 sh) i))
        (a2 (aref (isa.air::ash-inst-a2 sh) i)) (found 0))
    (declare (type u32 a0 a1 a2))
    (dotimes (k 4)
      (when (or (= a0 (aref src k)) (= a1 (aref src k)) (= a2 (aref src k)))
        (setq found 1)))
    found))

;; one straight-line block per plan, the operation as a literal in the call: a symbol is not a
;; value in emitted code, and the plan list is build-time data
(eval-when (:compile-toplevel :load-toplevel :execute)
  (defmacro usseair-low-checks (sh src n ok)
    (let ((forms nil) (count 0))
      (dolist (p (usseair-plans))
        (let ((static 0))
          (dolist (s (fourth p)) (when (eq (second s) :static) (setq static 1)))
          (when (and (fourth p) (= static 0) (null (cdr (fourth p))) (< count 3))
            (push `(progn
                     (setq *usseair-low-before* (isa.air::ash-inst-n ,sh))
                     (setq *usseair-low-r* (usseair-plan-src ,sh
                                                             ,(insn-index (find-insn 'isa.usse::usse (first p)))
                                                             ,src *usseair-low-cpu* 0))
                     (when (and (/= *usseair-low-r* 0)
                                (= (isa.air::ash-inst-n ,sh) (+ *usseair-low-before* 1))
                                (= (usseair-low-from-array-p ,sh *usseair-low-before* ,src) 1))
                       (setq ,ok (+ ,ok 1)))
                     (setq ,n (+ ,n 1)))
                  forms)
            (incf count))))
      `(progn ,@(nreverse forms)))))

(define-entry main "main" ()
  (let ((sh *usseair-low-sh*) (src *usseair-low-src*) (n 0) (ok 0))
    (declare (type isa.air:air-shader sh) (type (simple-array u32 (4)) src)
             (type u32 n ok))
    (isa.air::ais-begin-compute sh)
    (setf (aref src 0) (isa.air::ais-const-i32 sh 11) (aref src 1) (isa.air::ais-const-i32 sh 22)
          (aref src 2) (isa.air::ais-const-i32 sh 33) (aref src 3) (isa.air::ais-const-i32 sh 44))
    (usseair-low-checks sh src n ok)
    (host-write-string "usseair low: plans ") (host-write-udec n)
    (host-write-string " from the array ") (host-write-udec ok)
    (host-newline)
    (if (and (> n 0) (= ok n)) 0 1)))
