;;;; exec.lisp - AVM2 executor, decoder, instruction length, step and run loop.
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :isa.avm2)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (let ((missing (remove-if (lambda (r) (member (avm2-op-mnemonic r) *avm2-defined*)) (avm2-optab))))
    (when missing
      (error "AVM2 optab rows without DEFAVM2: ~{~(~A~)~^ ~}" (mapcar #'avm2-op-mnemonic missing))))

  (defun avm2-opcodes-of (shape)
    (loop for r in (avm2-optab)
          when (eq (avm2-op-ops r) shape)
            collect (avm2-op-opcode r))))

(defun avm2-illegal (cpu insn)
  (declare (type avm2 cpu) (ignore insn))
  (with-isa (avm2) (raise :illegal :address (avm2-pc cpu))))

(define-executor avm2-execute avm2 :illegal avm2-illegal)
(define-decoder avm2-decode avm2)

(defun avm2-u30-len (pc cend)
  "byte length of the u30 operand at PC (< CEND) without touching *ABC-POS* or *ABC-ERR*"
  (declare (type (unsigned-byte 32) pc cend))
  (with-isa (avm2)
    (cond ((>= pc cend) 0)
          ((< (mem 8 pc) #x80) 1)
          ((>= (+ pc 1) cend) 1)
          ((< (mem 8 (+ pc 1)) #x80) 2)
          ((>= (+ pc 2) cend) 2)
          ((< (mem 8 (+ pc 2)) #x80) 3)
          ((>= (+ pc 3) cend) 3)
          ((< (mem 8 (+ pc 3)) #x80) 4)
          ((>= (+ pc 4) cend) 4)
          (t 5))))

(defmacro define-avm2-length ()
  `(progn
     (defun avm2-insn-len-of (pc op cend)
       (declare (type (unsigned-byte 32) pc cend) (type (unsigned-byte 8) op))
       (with-isa (avm2)
         (case op
           (,(avm2-opcodes-of :none) 1)
           (,(append (avm2-opcodes-of :u8) (avm2-opcodes-of :s8)) 2)
           (,(avm2-opcodes-of :s24) 4)
           (,(avm2-opcodes-of :u30)
            (wrap 32 (+ 1 (avm2-u30-len (+ pc 1) cend))))
           (,(avm2-opcodes-of :u30x2)
            (let ((l1 (avm2-u30-len (+ pc 1) cend)))
              (declare (type (unsigned-byte 32) l1))
              (wrap 32 (+ 1 l1 (avm2-u30-len (+ pc 1 l1) cend)))))
           (,(avm2-opcodes-of :debug)
            (let ((l1 (avm2-u30-len (+ pc 2) cend)))
              (declare (type (unsigned-byte 32) l1))
              (wrap 32 (+ 3 l1 (avm2-u30-len (+ pc 3 l1) cend)))))
           (,(avm2-opcodes-of :switch)
            (let ((cnt (abc-u30-at (+ pc 4) cend)))
              (wrap 32 (+ (- *abc-pos* pc) (* 3 (+ 1 cnt))))))
           (otherwise 1))))
     (defun avm2-insn-length (cpu)
       (declare (type avm2 cpu))
       (with-isa (avm2)
         (let ((pc (insn-pc)))
           (declare (type (unsigned-byte 32) pc))
           (avm2-insn-len-of pc (mem 8 pc) (avm2-cend cpu)))))))

(define-avm2-length)

(defun avm2-step (cpu)
  (declare (type avm2 cpu))
  (with-isa (avm2)
    (let ((pc (insn-pc))
          (cend (avm2-cend cpu)))
      (declare (type (unsigned-byte 32) pc cend))
      (if (>= pc cend)
          (progn
            (avm2-leave-frame cpu +t-undef+ 0))
          (let* ((op (mem 8 pc))
                 (len (avm2-insn-len-of pc op cend)))
            (step-begin len)
            (avm2-execute cpu op)
            ;; the machine answers any other exception
            (cond ((= (avm2-exc cpu) 0) (step-end))
                  ((= (avm2-exc cpu) +exc-throw+) (avm2-deliver cpu))
                  (t nil))))))
  nil)

(define-isa-run-loop avm2-run :state avm2 :step avm2-step 
  ;; the machine collects between two instructions
  :until (or (/= (avm2-halt cpu) +halt-run+) (/= (avm2-exc cpu) 0) (/= *gch-want* 0)))
