;;;; asm.lisp - a compile-time assembler for CDC's 16-bit line: one or two words an instruction, labels, data words.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; (cdc16-assemble MODEL PROGRAM ORIGIN) -> the 16-bit words and the
;;;; labels. PROGRAM's items:
;;;;
;;;;   label               a symbol: the address of the next word
;;;;   (:word N)           a data word
;;;;   (OP A [:q] [:i])    a storage reference to address A in the storage
;;;;                       mode (i 1, delta 0, the address in the second
;;;;                       word), indexed by Q and/or I
;;;;   (OP (:imm V) ...)   the constant mode: the operand V in the second word
;;;;   (OP (:low D) ...)   absolute: the low-core address D (1-FF), one word
;;;;   (OP (:rel L) ...)   relative: P + delta to label or address L, one word
;;;;   (OP (:ind D) ...)   indirect through low-core word D, one word
;;;;   (OP (:via L) ...)   through the word at L: the storage mode with bit
;;;;                       15 of the second word set (another indirect level)
;;;;   (OP :f v ...)       any instruction by its fields (the Cyber 18's
;;;;                       enhanced ones: :rb 6 :ra 1 :d 3, :w ADDR ...), its
;;;;                       words as the processor reads them (CDC16-LENGTH)
;;;;   (OP N)              a register reference, skip or shift: N its delta,
;;;;                       skip count or shift count; an interregister
;;;;                       instruction's N the bits LP XR A Q M (5 bits)
;;;;
;;;; An operand is an integer, a label, or (+ label n). Two passes.

(in-package :isa.cdc16)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun cdc16-asm-value (v labels width)
    (let ((x (cond ((and (symbolp v) v) (or (cdr (assoc v labels)) (error "cdc16-assemble: no label ~S" v)))
                   ((and (consp v) (eq (first v) '+)) (+ (cdc16-asm-value (second v) labels 16) (third v)))
                   (t v))))
      (unless (and (integerp x) (<= 0 x (1- (ash 1 width))))
        (error "cdc16-assemble: ~S (~S) does not fit ~D bits" v x width))
      x))

  (defun cdc16-asm-insn (isa name)
    (or (find (symbol-name name) (isa-insn-list isa)
              :key (lambda (i) (symbol-name (insn-name i))) :test #'string-equal)
        (error "cdc16-assemble: ~(~A~) has no ~A" isa name)))

  (defun cdc16-asm-storage-p (insn)
    (find 'wi (insn-fields insn) :key #'first :test #'string=))

  ;; -> the instruction's words (1 to 3) at ADDR. A field form's :d is a
  ;; number (its length depends on it): a label goes in :w
  (defun cdc16-asm-one (isa x addr labels)
    (let* ((i (cdc16-asm-insn isa (first x)))
           (name (insn-name i))
           (val (lambda (v w) (cond (labels (cdc16-asm-value v labels w)) ((integerp v) v) (t 0)))))
      (cond
        ((keywordp (second x))
         (let* ((args (loop for (k v) on (cdr x) by #'cddr
                            for f = (find (symbol-name k) (insn-fields i) :key (lambda (f) (symbol-name (first f)))
                                          :test #'string=)
                            do (unless f (error "cdc16-assemble: ~(~A~) has no field ~S" name k))
                            append (list k (funcall val v (third f)))))
                (word (apply #'isa-encode isa name args))
                (n (cdc16-length 1 (ldb (byte 16 32) word) (ldb (byte 16 16) word))))
           (subseq (list (ldb (byte 16 32) word) (ldb (byte 16 16) word) (ldb (byte 16 0) word)) 0 n)))
        ((cdc16-asm-storage-p i)
          (let* ((a (second x)) (flags (cddr x))
                 (q (if (member :q flags) 1 0)) (ix (if (member :i flags) 1 0))
                 (kind (if (consp a) (first a) :abs))
                 (arg (if (consp a) (second a) a)))
            (flet ((enc (r ii d w)
                     (ash (isa-encode isa name :r r :i ii :q q :x ix :d d :wi (ash w -15) :w (logand w #x7FFF)) -32)))
              (ecase kind
                (:abs (list (enc 0 1 0 0) (funcall val arg 15)))
                (:via (list (enc 0 1 0 0) (logior #x8000 (funcall val arg 15))))
                (:imm (list (enc 0 0 0 0) (funcall val arg 16)))
                (:low (list (enc 0 0 (funcall val arg 8) 0)))
                (:ind (list (enc 0 1 (funcall val arg 8) 0)))
                (:rel (let ((delta (if labels (- (cdc16-asm-value arg labels 16) addr) 1)))
                        (unless (<= -127 delta 127) (error "cdc16-assemble: ~S is ~D words away" arg delta))
                        (list (enc 1 0 (if (< delta 0) (logand #xFF (lognot (- delta))) delta) 0))))))))
        (t
          (let* ((fields (mapcar #'first (insn-fields i)))
                 (n (funcall val (or (second x) 0) 8))
                 (args (cond ((member 'k fields :test #'string=) (list :k n))
                             ((member 'sk fields :test #'string=) (list :sk n))
                             ((member 'lp fields :test #'string=)
                              (list :lp (ldb (byte 1 4) n) :xr (ldb (byte 1 3) n) :oa (ldb (byte 1 2) n)
                                    :oq (ldb (byte 1 1) n) :om (ldb (byte 1 0) n)))
                             ((member 'd fields :test #'string=) (list :d n))
                             (t nil))))
            (list (ash (apply #'isa-encode isa name args) -32)))))))

  (defun cdc16-assemble (model program origin)
    "the 16-bit words of PROGRAM for MODEL (a keyword) at ORIGIN, and its labels"
    (let ((isa (cdc16-model-isa model)))
      (labels ((pass (labels)
                 (let ((words nil) (addr origin) (out nil))
                   (dolist (x program)
                     (cond ((and x (symbolp x)) (push (cons x addr) out))
                           ((and (consp x) (eq (first x) :word))
                            (push (if labels (cdc16-asm-value (second x) labels 16) 0) words) (incf addr))
                           (t (dolist (w (cdc16-asm-one isa x addr labels))
                                (push w words) (incf addr)))))
                   (values (nreverse words) out))))
        (multiple-value-bind (w labels) (pass nil)
          (declare (ignore w))
          (pass (or labels '((%none . 0)))))))))
