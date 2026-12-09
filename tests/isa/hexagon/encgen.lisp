;;;; encgen.lisp - the sample packets of the encoding test: two per instruction of the build's first model, printed for llvm-mc.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Each instruction's encoding (gen/) with its fields from a fixed
;;;; pseudo-random sequence: the registers it names all different, a
;;;; pair's field even, a control register one LLVM accepts, the bits not
;;;; decoded 0. A packet is the instruction alone, or after the producers
;;;; its .new operands need (llvm-mc refuses a .new without one): a
;;;; compare writing the predicate (p<u>=cmp.eq(r0,r0)), then for an N
;;;; field a transfer writing a register (r<k>=#0) just before it, the N
;;;; field 2 (one back); an instruction that must be extended after an
;;;; extender of random bits. A sub-instruction is in a duplex word: in slot 0,
;;;; with the first sub-instruction of the group the duplex class puts in
;;;; slot 1. Printed: one line per packet, its words in hex, then the
;;;; instruction's name (encref.py's input, enc.lisp's packets).

(in-package :isa.hexagon)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defvar *enc-seed* 20261208)
  (defun enc-rnd (n)
    (setq *enc-seed* (mod (+ (* *enc-seed* 1103515245) 12345) 2147483648))
    (mod (ash *enc-seed* -8) n))

  (defun enc-spec (i letter)
    "the register operand of I whose field is LETTER, or nil"
    (find-if (lambda (r) (string= (string-downcase (subseq (symbol-name (second r)) 0 1)) letter)) (hx i :regs)))

  (defun enc-regs-of (spec v)
    "the GPR numbers operand SPEC names with field value V"
    (destructuring-bind (kind id width &rest r) spec
      (declare (ignore r))
      (if (eq kind :r)
          (let ((n (hex-reg-number-of width (= (length (symbol-name id)) 2) v)))
            (if (= (length (symbol-name id)) 2) (list n (1+ n)) (list n)))
          nil)))

  (defun hex-reg-number-of (width pair v)
    (cond ((= width 16) (if (< v 8) v (+ v 8)))
          ((and (= width 8) pair) (if (< v 4) (* 2 v) (+ (* 2 v) 8)))
          (t v)))

  (defun enc-fixed (i)
    (let ((w 0))
      (dolist (tok (hex-split (hx i :encoding)) w)
        (if (position #\: tok)
            (setq w (ash w (parse-integer tok :start (1+ (position #\: tok)))))
            (loop for c across tok do (setq w (+ (* w 2) (if (char= c #\1) 1 0))))))))

  (defun enc-fill (i)
    "a word of I: its fixed bits, its fields from the sequence (the header's rules)"
    (dotimes (try 200 (error "encgen: no fields for ~S" (car i)))
      (let ((w (enc-fixed i)) (used nil) (ok t))
        (dolist (f (hex-enc-fields (hx i :encoding)))
          (let* ((spec (and (= (length (first f)) 1) (enc-spec i (first f))))
                 (pair (and spec (= (length (symbol-name (second spec))) 2)))
                 (v (enc-rnd (ash 1 (second f)))))
            (when (and spec (eq (first spec) :c))
              (setq v (if pair (nth (enc-rnd 4) '(0 2 6 12)) (nth (enc-rnd 11) '(0 1 2 3 6 7 8 10 12 13 17)))))
            (when (and spec (eq (first spec) :n)) (setq v 2))
            (when (and pair (eq (first spec) :r) (= (third spec) 32)) (setq v (logandc2 v 1)))
            (when (and spec (eq (first spec) :r))
              (dolist (r (enc-regs-of spec v))
                (when (member r used) (setq ok nil))
                (push r used)))
            (setq w (dpb v (byte (second f) (third f)) w))))
        (when ok (return (values w used))))))

  (defun enc-uses (sem name)
    "does the semantics tree SEM name NAME (a symbol's name)?"
    (cond ((symbolp sem) (string= (symbol-name sem) name))
          ((consp sem) (or (enc-uses (car sem) name) (enc-uses (cdr sem) name)))
          (t nil)))

  (defun enc-duplex (i insns)
    "a duplex word with sub-instruction I in slot 0, its partner's registers apart from I's"
    (let* ((g (hex-sub-group i))
           (c (loop for c below 15 when (= (ldb (byte 4 (* 4 c)) +duplex-slot0+) g) return c))
           (h (ldb (byte 4 (* 4 c)) +duplex-slot1+))
           (partner (find-if (lambda (x) (and (hex-sub-p x) (= (hex-sub-group x) h))) insns)))
      (dotimes (try 200 (error "encgen: no duplex for ~S" (car i)))
        (multiple-value-bind (w0 u0) (enc-fill i)
          (multiple-value-bind (w1 u1) (enc-fill partner)
            (unless (intersection u0 u1)
              (return (logior (ash (ldb (byte 3 1) c) 29) (ash (ldb (byte 13 0) w1) 16)
                              (ash (ldb (byte 1 0) c) 13) (ldb (byte 13 0) w0)))))))))

  (defun enc-pred-producers (i w)
    "the compares a packet needs before I (word W) for its .new predicates"
    (let ((ps nil))
      (dolist (r (hx i :regs))
        (when (and (eq (first r) :p) (fourth r))
          (pushnew (hex-field-value i w (string-downcase (subseq (symbol-name (second r)) 0 1))) ps)))
      (when (enc-uses (hx i :sem) "FLSBNEW0") (pushnew 0 ps))
      (when (enc-uses (hx i :sem) "FLSBNEW1") (pushnew 1 ps))
      (mapcar (lambda (u) (hex-asm-insn 'c2_cmpeq (list :d u :s 0 :t 0) 0 nil)) (reverse ps))))

  (defun enc-packet (i insns)
    "the words of a packet sampling I"
    (let* ((sub (hex-sub-p i))
           (w (if sub (enc-duplex i insns) (enc-fill i)))
           (used (if sub nil (nth-value 1 (enc-fill i))))
           (pre (enc-pred-producers i w)))
      (declare (ignore used))
      (when (find :n (hx i :regs) :key #'first)
        (let ((k (loop for r from 1 below 28
                       unless (member r (loop for spec in (hx i :regs) for f = (string-downcase (subseq (symbol-name (second spec)) 0 1))
                                              append (enc-regs-of spec (or (hex-field-value i w f) 0))))
                         return r)))
          (setq pre (append pre (list (hex-asm-insn 'a2_tfrsi (list :d k :i 0) 0 nil))))))
      (when (and (not sub) (enc-uses (hx i :sem) "FMUST_IMMEXT"))
        (setq pre (append pre (list (hex-asm-insn 'a4_ext (list :i (ash (enc-rnd (ash 1 26)) 6)) 0 nil)))))
      (let ((ws (append pre (list w))))
        (loop for x in ws for n from 1
              collect (cond ((and sub (= n (length ws))) x)
                            ((= n (length ws)) (dpb 3 (byte 2 14) x))
                            (t (dpb 1 (byte 2 14) x)))))))

  (defun enc-samples (m)
    "((words name) ...): two per instruction of model M, not the HVX ones"
    (let ((insns (remove-if #'hex-hvx-p (hex-model-insns m))) (out nil))
      (dolist (i insns (nreverse out))
        (unless (or (eq (hx i :class) :pseudo) (hex-attr-p i :it-extender))
          (dotimes (k 2)
            (push (list (enc-packet i insns) (car i)) out)))))))

(defmacro enc-sample-list ()
  `',(enc-samples (first (hexagon-models))))

(dolist (s (enc-sample-list))
  (format t "~{~8,'0X ~}~A~%" (first s) (second s)))
