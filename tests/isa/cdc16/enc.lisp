;;;; enc.lisp - the CDC 16-bit encodings: every encoder against ISA-ENCODE, decode round trips, refusals, the emitter, prices.
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :isa.cdc16)

(defvar *seed* 11)
(defun rnd (n)
  (setq *seed* (mod (+ (* *seed* 1103515245) 12345) 2147483648))
  (mod (ash *seed* -8) n))
(defun mfn (m suffix) (symbol-function (intern (format nil "~A-~A" m suffix) :isa.cdc16)))

(dolist (m (cdc16-models))
  (let ((isa (cdc16-model-isa m)) (ok 0) (bad 0))
    (dolist (i (isa-insn-list isa))
      (dotimes (k 20)
        (let* ((vals (mapcar (lambda (f) (rnd (ash 1 (third f)))) (insn-fields i)))
               (w (apply #'isa-encode isa (insn-name i)
                         (loop for f in (insn-fields i) for v in vals
                               append (list (intern (symbol-name (first f)) :keyword) v))))
               (e (apply (symbol-function (cdc16-encoder-name m (insn-name i))) vals))
               (j (find (funcall (mfn isa "DECODE") w) (isa-insn-list isa) :key #'insn-index)))
          (if (and (= e w) (eq j i)) (incf ok) (progn (incf bad) (format t "~(~A ~A~) ~X~%" m (insn-name i) w))))))
    (format t "~(~8A~) ~D codes; ~D round trips, ~D wrong~%" m (length (isa-insn-list isa)) ok bad)))

(format t "cdc1700-enc/ena 100: ~:[stored~;refused~]~%" (= (cdc1700-enc/ena #x100) +enc-refused+))
(let ((code (make-array 16384 :element-type '(unsigned-byte 8) :initial-element 0)))
  (let* ((p1 (cdc16-emit code 0 (cdc1700-enc/lda 0 1 0 0 0 0 #x300)))
         (p2 (cdc16-emit code p1 (cdc1700-enc/ena 5)))
         (p3 (cdc16-emit code p2 +enc-refused+)))
    (format t "emit: positions ~D ~D ~D (refused), words ~{~2,'0X~}~%" p1 p2 p3
            (loop for k below 6 collect (aref code k)))))

(dolist (m (cdc16-models))
  (format t "~(~A~) (tenths of a microsecond):" m)
  (dolist (i (isa-insn-list (cdc16-model-isa m)))
    (format t " ~(~A~)=~A" (insn-name i) (cdc16-insn-cost-units m (insn-name i))))
  (terpri))
