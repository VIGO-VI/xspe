;;;; asm.lisp - a compile-time assembler of the CDC 60-bit CP: instructions packed into 60-bit words from a model's encodings.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; A program is a list: a symbol is a label (it starts a new word, the rest
;;;; of the last one filled with passes, 46000, as COMPASS forces upper), a
;;;; list (mnemonic operand...) an instruction, its operands its fields in
;;;; the encoding's order (i j k, jk, q), and (:word n) a 60-bit data word
;;;; (also on a new word). An operand is an integer, a label (its word
;;;; address) or (+ label n). A 30-bit instruction that does not fit the
;;;; word's remaining parcels starts the next word, as does what follows an
;;;; RJ (its return is the next word). Values must fit their
;;;; fields. Compile-time code (full CL).
;;;;
;;;; (cdc60-cm addr) and (cdc60-set-cm addr v): a word of the flat memory
;;;; at compile time and in tests.

(in-package :isa.cdc60)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun cdc60-asm-insn (model mnemonic)
    (or (find mnemonic (isa-insn-list (cdc60-model-isa model))
              :key (lambda (i) (symbol-name (insn-name i))) :test #'string-equal)
        (error "cdc60-assemble: ~(~A~) has no ~A" model mnemonic)))

  (defun cdc60-asm-value (v labels width)
    (let ((x (cond ((and (symbolp v) v) (or (cdr (assoc v labels)) (error "cdc60-assemble: no label ~S" v)))
                   ((and (consp v) (eq (first v) '+)) (+ (cdc60-asm-value (second v) labels 30) (third v)))
                   (t v))))
      (unless (and (integerp x) (<= 0 x (1- (ash 1 width))))
        (error "cdc60-assemble: ~S (~S) does not fit ~D bits" v x width))
      x))

  (defun cdc60-assemble (model program origin)
    "the 60-bit words of PROGRAM for MODEL (a keyword) at word ORIGIN, and its labels"
    (labels ((pass1 (labels)
               ;; -> words and labels, LABELS the addresses known
               (let ((words nil) (cur 0) (parcel 0) (addr origin) (out-labels nil))
                 (flet ((flush ()
                          (when (> parcel 0)
                            (loop while (< parcel 4)
                                  do (setq cur (logior cur (ash #o46000 (* 15 (- 3 parcel)))) parcel (1+ parcel)))
                            (push cur words) (setq cur 0 parcel 0) (incf addr))))
                   (dolist (x program)
                     (cond ((and x (symbolp x)) (flush) (push (cons x addr) out-labels))
                           ((and (consp x) (eq (first x) :word)) (flush) (push (cdc60-asm-value (second x) labels 60) words) (incf addr))
                           (t
                            (let* ((i (cdc60-asm-insn model (symbol-name (first x))))
                                   (n (cdc60-parcels (insn-name i) model))
                                   (fields (insn-fields i)))
                              (unless (= (length fields) (length (rest x)))
                                (error "cdc60-assemble: ~A takes ~D operands" (first x) (length fields)))
                              (when (> (+ parcel n) 4) (flush))
                              (let* ((plist (loop for f in fields for v in (rest x)
                                                  append (list (intern (symbol-name (first f)) :keyword)
                                                               (if labels (cdc60-asm-value v labels (third f)) 0))))
                                     (w (apply #'isa-encode (insn-isa i) (insn-name i) plist))
                                     (bits (if (= n 2) w (ash w -15))))
                                (setq cur (logior cur (ash bits (* 15 (- 4 parcel n)))) parcel (+ parcel n))
                                (when (= parcel 4) (push cur words) (setq cur 0 parcel 0) (incf addr))
                                ;; the return of RJ is the next word: what follows starts it
                                (when (string-equal (symbol-name (insn-name i)) "RJ") (flush)))))))
                   (flush))
                 (values (nreverse words) out-labels))))
      (multiple-value-bind (w labels) (pass1 nil)
        (declare (ignore w))
        (multiple-value-bind (words l2) (pass1 (or labels '((%none . 0))))
          (values words l2)))))

  (defun cdc60-cm (a) (wrap 60 (mem-read 64 (* 8 a) :be)))
  (defun cdc60-set-cm (a v) (mem-write 64 (* 8 a) (wrap 60 v) :be) v))
