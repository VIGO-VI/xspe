;;;; exec.lisp - AVM1 executor, decoder, instruction length, step and run loop.
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :isa.avm1)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (let ((missing (remove-if (lambda (r) (member (avm1-op-mnemonic r) *avm1-defined*)) (avm1-optab))))
    (when missing
      (error "AVM1 optab rows without DEFAVM1: ~{~(~A~)~^ ~}" (mapcar #'avm1-op-mnemonic missing)))))

(defun avm1-unknown (cpu insn)
  "skip an action code outside the table, as Flash does [RUFFLE
core/src/avm1/activation.rs action_unknown]: length 1 below #x80, else 3 + u16"
  (declare (type avm1 cpu) (ignore insn))
  nil)

(define-executor avm1-execute avm1 :illegal avm1-unknown)
(define-decoder avm1-decode avm1)

(defun avm1-insn-length (cpu)
  (declare (type avm1 cpu))
  (with-isa (avm1)
    (let* ((pc (insn-pc))
           (op (mem 8 pc)))
      (declare (type (unsigned-byte 32) pc) (type (unsigned-byte 8) op))
      (if (< op #x80)
          1
          (wrap 32 (+ 3 (mem 16 (+ pc 1))))))))

(defun avm1-step (cpu)
  (declare (type avm1 cpu))
  (with-isa (avm1)
    (let ((pc (insn-pc))
          (cend (avm1-cend cpu)))
      (declare (type (unsigned-byte 32) pc cend))
      (if (>= pc cend)
          (if (= (avm1-try-complete cpu) 1)
              nil
              (let ((d (avm1-depth cpu)))
                (if (> d 0)
                    (let* ((nd (- d 1))
                           (ctor (aref *avm1-ctor* nd))
                           (thiso (aref *avm1-this* nd)))
                      (declare (type (unsigned-byte 16) nd) (type (unsigned-byte 8) ctor)
                               (type (unsigned-byte 32) thiso))
                      (setf (avm1-depth cpu) nd
                            (avm1-cend cpu) (aref (avm1-fcend cpu) nd)
                            (avm1-cp cpu) (aref (avm1-fcp cpu) nd)
                            (avm1-cplen cpu) (aref (avm1-fcplen cpu) nd)
                            (avm1-tdepth cpu) (aref (avm1-ftdepth cpu) nd))
                      (with-isa (avm1)
                        (if (and (= ctor 1) (/= thiso 0))
                            (push-tv +t-obj+ (wrap 64 thiso))
                            (push-tv +t-undef+ 0)))
                      (setf (avm1-pc cpu) (aref (avm1-fpc cpu) nd)
                            (avm1-npc cpu) (aref (avm1-fpc cpu) nd)))
                    (setf (avm1-halt cpu) +halt-end+))))
          (let ((op (mem 8 pc))
                (len (avm1-insn-length cpu)))
            (step-begin len)
            (avm1-execute cpu op)
            (when (= (avm1-exc cpu) 0)
              (step-end))))))
  nil)

(define-isa-run-loop avm1-run :state avm1 :step avm1-step :until (or (/= (avm1-halt cpu) +halt-run+) (/= (avm1-exc cpu) 0)))
