;;;; hostdiff.lisp - x86's integer, AES, carry-less and F16C vector semantics against this machine's CPU.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The cases hostdiff.c had the host CPU compute (hostcases.lisp, loaded
;;;; before this file) run through the generated forms: the operands in
;;;; registers 0 and 1 (their low 128 bits the xmm registers, the high the
;;;; ymmh ones), the immediate, MXCSR as the case says; the destination's
;;;; width of the result and the MXCSR after are compared. Prints the cases
;;;; per form and the differences (at most 20).

(in-package :isa.x86)

(defun host-run (name csr a b imm)
  "run the form NAME on a fresh state: its destination's value and the MXCSR after"
  (let* ((f (find-x86-form (intern name :isa.x86))) (cpu (make-x86))
         (ops (remove-if-not #'x86-explicit-p (x86f-operands f)))
         (regs (remove-if (lambda (o) (eq (third o) 'imm)) ops))
         (dest (first ops))
         ;; the sources from register 1, or 0 when the destination is no source of three registers
         (next (if (and (eq (fifth dest) :w) (= (length regs) 3)) 0 1))
         (args nil))
    (dolist (o ops)
      (cond ((eq (third o) 'imm) (push imm args))
            ((eq o dest) (push 0 args))
            (t (push next args) (setq next (+ next 1)))))
    (setq args (reverse args))
    (loop for v in (list a b) for k from 0
          do (setf (aref (x86-xmm cpu) k) (ldb (byte 128 0) v) (aref (x86-ymmh cpu) k) (ldb (byte 128 128) v)))
    (setf (x86-mxcsr cpu) csr)
    (apply (x86f-fn f) cpu args)
    (values (ldb (byte (fourth dest) 0)
                 (logior (aref (x86-xmm cpu) 0) (ash (aref (x86-ymmh cpu) 0) 128)))
            (fourth dest)
            (x86-mxcsr cpu))))

(let ((bad 0) (shown 0) (seen nil))
  (dolist (c (reverse *host-cases*))
    (destructuring-bind (name csr a b imm r after) c
      (multiple-value-bind (got w mx) (host-run name csr a b imm)
        (let ((e (assoc name seen :test #'string=)))
          (if e (incf (cdr e)) (push (cons name 1) seen)))
        (unless (and (= got (ldb (byte w 0) r)) (= mx after))
          (incf bad)
          (when (< shown 20)
            (incf shown)
            (format t "~A mxcsr ~X a ~64,'0X b ~64,'0X imm ~D: ~64,'0X ~X, the CPU ~64,'0X ~X~%"
                    name csr a b imm got mx (ldb (byte w 0) r) after))))))
  (dolist (e (reverse seen))
    (format t "~A ~D~%" (car e) (cdr e)))
  (format t "~D cases, ~D differ~%" (length *host-cases*) bad))
