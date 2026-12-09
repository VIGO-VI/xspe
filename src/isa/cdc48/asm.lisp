;;;; asm.lisp - a compile-time assembler for the CDC 48-bit line: two instructions a word, labels, data words.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; (cdc48-assemble MODEL PROGRAM ORIGIN) -> the 48-bit words and the
;;;; labels. PROGRAM: (NAME b m) instructions, two to a word, the upper
;;;; first; a symbol is a label, which starts a new word (a jump goes to a
;;;; step's upper instruction); (:word N) a data word; (:upper) ends the
;;;; word here. A word's lower half left empty holds ENI 0 0, a pass. An
;;;; operand is an integer, a label, or (+ label n). Two passes.

(in-package :isa.cdc48)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun cdc48-asm-value (v labels width)
    (let ((x (cond ((and (symbolp v) v) (or (cdr (assoc v labels)) (error "cdc48-assemble: no label ~S" v)))
                   ((and (consp v) (eq (first v) '+)) (+ (cdc48-asm-value (second v) labels 15) (third v)))
                   (t v))))
      (unless (and (integerp x) (<= 0 x (1- (ash 1 width))))
        (error "cdc48-assemble: ~S (~S) does not fit ~D bits" v x width))
      x))

  (defun cdc48-assemble (model program origin)
    "the 48-bit words of PROGRAM for MODEL (a keyword) at word ORIGIN, and its labels"
    (let ((isa (cdc48-model-isa model)))
      (labels ((pass (labels)
                 (let ((words nil) (cur 0) (half 0) (addr origin) (out nil))
                   (flet ((flush ()
                            (when (= half 1)
                              (push (logior cur (ash #o50 18)) words) (setq cur 0 half 0) (incf addr))))
                     (dolist (x program)
                       (cond ((and x (symbolp x)) (flush) (push (cons x addr) out))
                             ((equal x '(:upper)) (flush))
                             ((and (consp x) (eq (first x) :word))
                              (flush) (push (if labels (cdc48-asm-value (second x) labels 48) 0) words) (incf addr))
                             (t
                              (let* ((i (or (find (symbol-name (first x)) (isa-insn-list isa)
                                                  :key (lambda (i) (symbol-name (insn-name i))) :test #'string-equal)
                                            (error "cdc48-assemble: ~(~A~) has no ~A" model (first x))))
                                     (w (if labels
                                            (isa-encode isa (insn-name i)
                                                        :b (cdc48-asm-value (second x) labels 3)
                                                        :m (cdc48-asm-value (third x) labels 15))
                                            0)))
                                (if (= half 0)
                                    (setq cur (ash w 24) half 1)
                                    (progn (push (logior cur w) words) (setq cur 0 half 0) (incf addr)))))))
                     (flush))
                   (values (nreverse words) out))))
        (multiple-value-bind (w labels) (pass nil)
          (declare (ignore w))
          (pass (or labels '((%none . 0)))))))))
