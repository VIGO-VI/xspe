;;;; enc.lisp - the CDC 12-bit encodings: every encoder against ISA-ENCODE, decode round trips, lengths, refusals, prices.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; For every model and instruction: 20 random field values; the run-time
;;;; encoder's word equals ISA-ENCODE's; the decoder gives the instruction
;;;; back, or a more specific one that the values hit (the 160-A's LDI with
;;;; E = 00 is LDM: [CDC160ARM] 3-14 "the E portion of LDI ... cannot be
;;;; zero or the operation code is interpreted as LDM"); the model's LENGTH
;;;; of the first word is the table's words. An encoder refuses a field
;;;; too wide. Then the number of codes per model, and every row's price.
;;;; No independent assembler of these machines is at hand (the 160's and
;;;; the PP's are COMPASS's, not on this host): the codes are checked
;;;; against the manuals' tables in sem.lisp's cases and by eye.

(in-package :isa.cdc12)

(defvar *seed* 7)

(defun rnd (n)
  "a reproducible pseudo-random integer below N (an LCG: the same words on every Lisp)"
  (setq *seed* (mod (+ (* *seed* 1103515245) 12345) 2147483648))
  (mod (ash *seed* -8) n))

(defun mask-of (i) (insn-mask i))

(defun mfn (m suffix) (symbol-function (intern (format nil "~A-~A" m suffix) :isa.cdc12)))

(defun check-model (m)
  (let ((isa (cdc12-model-isa m)) (ok 0) (shadowed 0) (bad 0))
    (dolist (i (isa-insn-list isa))
      (dotimes (k 20)
        (let* ((vals (mapcar (lambda (f) (rnd (ash 1 (third f)))) (insn-fields i)))
               (plist (loop for f in (insn-fields i) for v in vals
                            append (list (intern (symbol-name (first f)) :keyword) v)))
               (w (apply #'isa-encode isa (insn-name i) plist))
               (e (apply (symbol-function (cdc12-encoder-name m (insn-name i))) vals))
               (idx (funcall (mfn isa "DECODE") w))
               (j (find idx (isa-insn-list isa) :key #'insn-index)))
          (cond ((/= e w) (incf bad) (format t "~(~A ~A~): encoder ~O, isa-encode ~O~%" m (insn-name i) e w))
                ((eq j i) (incf ok))
                ((and j (= (logand (mask-of j) (mask-of i)) (mask-of i)) (> (logcount (mask-of j)) (logcount (mask-of i))))
                 (incf shadowed))
                (t (incf bad) (format t "~(~A ~A~) ~O decodes as ~A~%" m (insn-name i) w (and j (insn-name j)))))
          (let ((len (funcall (mfn isa "LENGTH") (ldb (byte 12 12) w))))
            (unless (or (/= idx (insn-index i)) (= len (cdc12-words (insn-name i) m)))
              (incf bad) (format t "~(~A ~A~): length ~D~%" m (insn-name i) len))))))
    (format t "~(~8A~) ~3D codes; ~D round trips, ~D hit a more specific code, ~D wrong~%"
            m (length (isa-insn-list isa)) ok shadowed bad)))

(dolist (m (cdc12-models)) (check-model m))

;; refusals: a field too wide gives +ENC-REFUSED+, and the emitter writes nothing
(format t "pp6000-enc/ldc 100 0: ~:[stored~;refused~]~%" (= (pp6000-enc/ldc #o100 0) +enc-refused+))
(format t "cdc160a-enc/srj 10: ~:[stored~;refused~]~%" (= (cdc160a-enc/srj #o10) +enc-refused+))
(let ((code (make-array 16384 :element-type '(unsigned-byte 8) :initial-element 0)))
  (format t "emit ldc 12 3456 at 0 -> ~D, words ~4,'0O ~4,'0O; a refused word -> ~D~%"
          (cdc12-emit code 0 (pp6000-enc/ldc #o12 #o3456) 2)
          (logior (ash (aref code 0) 8) (aref code 1)) (logior (ash (aref code 2) 8) (aref code 3))
          (cdc12-emit code 4 +enc-refused+ 2)))

;; the prices: every code's time on its model
(dolist (m (cdc12-models))
  (format t "~(~A~) (~A):" m (if (eq (cdc12-model-prop m :line) :pp) "minor cycles" "storage cycles"))
  (dolist (i (isa-insn-list (cdc12-model-isa m)))
    (format t " ~(~A~)=~A" (insn-name i) (cdc12-insn-cost-units m (insn-name i))))
  (terpri))
