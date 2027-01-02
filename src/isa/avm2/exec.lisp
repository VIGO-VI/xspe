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
  (let ((lut (make-list 256 :initial-element 1)))
    (dolist (r (avm2-optab))
      (let* ((op (avm2-op-opcode r))
             (code (case (avm2-op-ops r)
                     (:none 1)
                     ((:u8 :s8) 2)
                     (:s24 4)
                     (:u30 16)
                     (:u30x2 17)
                     (:debug 18)
                     (:switch 19)
                     (otherwise 1))))
        (setf (nth op lut) code)))
    `(progn
       (defparameter *avm2-op-len-lut*
         (make-array 256 :element-type '(unsigned-byte 8) :initial-contents ',lut))
       (declaim (type (simple-array (unsigned-byte 8) (256)) *avm2-op-len-lut*))
       (defun avm2-insn-len-of (pc op cend)
         "Byte length of AVM2 instruction OP at PC (< CEND), driven by *AVM2-OP-LEN-LUT*."
         (declare (type (unsigned-byte 32) pc cend) (type (unsigned-byte 8) op))
         (let ((sh (aref *avm2-op-len-lut* op)))
           (declare (type (unsigned-byte 8) sh))
           (if (< sh 16)
               sh
               (with-isa (avm2)
                 (cond
                   ((= sh 16) ; :u30
                    (let ((p1 (+ pc 1)))
                      (declare (type (unsigned-byte 32) p1))
                      (if (and (< p1 cend) (< (mem 8 p1) #x80))
                          2
                          (wrap 32 (+ 1 (avm2-u30-len p1 cend))))))
                   ((= sh 17) ; :u30x2
                    (let* ((p1 (+ pc 1))
                           (l1 (if (and (< p1 cend) (< (mem 8 p1) #x80))
                                   1
                                   (avm2-u30-len p1 cend)))
                           (p2 (+ p1 l1))
                           (l2 (if (and (< p2 cend) (< (mem 8 p2) #x80))
                                   1
                                   (avm2-u30-len p2 cend))))
                      (declare (type (unsigned-byte 32) p1 l1 p2 l2))
                      (wrap 32 (+ 1 l1 l2))))
                   ((= sh 18) ; :debug
                    (let ((l1 (avm2-u30-len (+ pc 2) cend)))
                      (declare (type (unsigned-byte 32) l1))
                      (wrap 32 (+ 3 l1 (avm2-u30-len (+ pc 3 l1) cend)))))
                   (t ; :switch
                    (let ((cnt (abc-u30-at (+ pc 4) cend)))
                      (wrap 32 (+ (- *abc-pos* pc) (* 3 (+ 1 cnt)))))))))))
       (defun avm2-insn-length (cpu)
         (declare (type avm2 cpu))
         (with-isa (avm2)
           (let ((pc (insn-pc)))
             (declare (type (unsigned-byte 32) pc))
             (avm2-insn-len-of pc (mem 8 pc) (avm2-cend cpu))))))))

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
                 (sh (aref *avm2-op-len-lut* op))
                 (len (cond ((< sh 16) sh)
                            ((and (= sh 16) (< (+ pc 1) cend))
                             (if (< (mem 8 (+ pc 1)) #x80)
                                 2
                                 (if (and (< (+ pc 2) cend) (< (mem 8 (+ pc 2)) #x80))
                                     3
                                     (avm2-insn-len-of pc op cend))))
                            ((and (= sh 17) (< (+ pc 2) cend))
                             (let ((l1 (if (< (mem 8 (+ pc 1)) #x80)
                                           1
                                           (if (< (mem 8 (+ pc 2)) #x80) 2 0))))
                               (declare (type (unsigned-byte 8) l1))
                               (if (and (/= l1 0) (< (+ pc l1 1) cend)
                                        (< (mem 8 (+ pc l1 1)) #x80))
                                   (wrap 32 (+ 2 l1))
                                   (avm2-insn-len-of pc op cend))))
                            (t (avm2-insn-len-of pc op cend)))))
            (declare (type (unsigned-byte 8) sh))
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
