;;;; asm.lisp - a compile-time assembler of the CDC 12-bit line, from the DEFINSN encodings of a model.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; A program is a list: a symbol is a label, an integer a word, and a list
;;;; (mnemonic operand...) an instruction of the model, its operands its
;;;; fields in the encoding's order (d or x then y, then m). An operand is
;;;; an integer, a label (its address), or
;;;;
;;;;   (fwd L)   L - P: the 160's forward modes (LDF 3 ...)
;;;;   (back L)  P - L: the backward modes
;;;;   (rel L)   L - P as a PP's 6-bit one's complement increment (UJN ...)
;;;;
;;;; Each value must fit its field; the assembler refuses what the encoding
;;;; cannot hold and a mnemonic the model does not have. The words are
;;;; ISA-ENCODE's over the model's encoding, the one the decoder reads.
;;;; Compile-time code (full CL).

(in-package :isa.cdc12)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun cdc12-asm-insn (model mnemonic)
    (let ((isa (cdc12-model-isa model)))
      (or (find mnemonic (isa-insn-list isa) :key (lambda (i) (symbol-name (insn-name i))) :test #'string-equal)
          (error "cdc12-assemble: ~(~A~) has no ~A" model mnemonic))))

  (defun cdc12-asm-value (v pc labels width)
    (flet ((lab (s) (if (symbolp s)
                        (or (cdr (assoc s labels)) (error "cdc12-assemble: no label ~S" s))
                        s)))
      (let ((x (cond ((and (consp v) (eq (first v) 'fwd)) (- (lab (second v)) pc))
                     ((and (consp v) (eq (first v) 'back)) (- pc (lab (second v))))
                     ((and (consp v) (eq (first v) 'rel))
                      (let ((k (- (lab (second v)) pc)))
                        (unless (<= -31 k 31) (error "cdc12-assemble: ~S is ~D words away" v k))
                        (if (< k 0) (logxor (- k) #o77) k)))
                     (t (lab v)))))
        (unless (and (integerp x) (<= 0 x (1- (ash 1 width))))
          (error "cdc12-assemble: ~S (~S) does not fit ~D bits" v x width))
        x)))

  (defun cdc12-assemble (model program origin)
    "the words of PROGRAM for MODEL (a keyword) placed at ORIGIN, and its labels ((label . address) ...)"
    (let ((labels nil) (pc origin) (words nil))
      (flet ((len (x) (if (integerp x) 1 (cdc12-words (insn-name (cdc12-asm-insn model (symbol-name (first x)))) model))))
        (dolist (x program)
          (if (and x (symbolp x)) (push (cons x pc) labels) (incf pc (len x))))
        (setq pc origin)
        (dolist (x program (values (nreverse words) labels))
          (cond ((and x (symbolp x)))
                ((integerp x)
                 (unless (<= 0 x #o7777) (error "cdc12-assemble: the word ~S" x))
                 (push x words) (incf pc))
                (t (let* ((i (cdc12-asm-insn model (symbol-name (first x))))
                          (fields (insn-fields i))
                          (n (cdc12-words (insn-name i) model)))
                     (unless (= (length fields) (length (rest x)))
                       (error "cdc12-assemble: ~A takes ~D operands" (first x) (length fields)))
                     (let* ((plist (loop for f in fields for v in (rest x)
                                         append (list (intern (symbol-name (first f)) :keyword)
                                                      (cdc12-asm-value v pc labels (third f)))))
                            (w (apply #'isa-encode (cdc12-model-isa model) (insn-name i) plist)))
                       (push (ldb (byte 12 12) w) words)
                       (when (= n 2) (push (ldb (byte 12 0) w) words))
                       (incf pc n)))))))))

  (defun cdc12-poke (cpu at words)
    "WORDS into CPU's memory (bank 0) from AT, at compile time and in a test"
    (loop for w in words for a from at
          do (let ((b (* 2 (logand a #o77777))))
               (setf (aref (cdc12-m cpu) b) (ldb (byte 8 8) w)
                     (aref (cdc12-m cpu) (1+ b)) (ldb (byte 8 0) w))))
    at)

  (defun cdc12-peek (cpu a)
    "the word at A (bank in bits 14-12) of CPU's memory"
    (let ((b (* 2 (logand a #o77777))))
      (logior (ash (aref (cdc12-m cpu) b) 8) (aref (cdc12-m cpu) (1+ b))))))
