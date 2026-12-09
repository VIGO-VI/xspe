;;;; enc.lisp - the CDC 48-bit encodings: every encoder against ISA-ENCODE, decode round trips, refusals, the emitter, prices.
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :isa.cdc48)

(defvar *seed* 11)
(defun rnd (n)
  (setq *seed* (mod (+ (* *seed* 1103515245) 12345) 2147483648))
  (mod (ash *seed* -8) n))
(defun mfn (m suffix) (symbol-function (intern (format nil "~A-~A" m suffix) :isa.cdc48)))

(dolist (m (cdc48-models))
  (let ((isa (cdc48-model-isa m)) (ok 0) (bad 0))
    (dolist (i (isa-insn-list isa))
      (dotimes (k 20)
        (let* ((b (rnd 8)) (mm (rnd 32768))
               (w (isa-encode isa (insn-name i) :b b :m mm))
               (e (funcall (symbol-function (cdc48-encoder-name m (insn-name i))) b mm))
               (j (find (funcall (mfn isa "DECODE") w) (isa-insn-list isa) :key #'insn-index)))
          (if (and (= e w) (eq j i)) (incf ok) (progn (incf bad) (format t "~(~A ~A~) ~O~%" m (insn-name i) w))))))
    (format t "~(~8A~) ~D codes; ~D round trips, ~D wrong~%" m (length (isa-insn-list isa)) ok bad)))

(format t "cdc1604-enc/lda 0 100000: ~:[stored~;refused~]~%" (= (cdc1604-enc/lda 0 #o100000) +enc-refused+))
(let ((code (make-array 16384 :element-type '(unsigned-byte 8) :initial-element 0)))
  (let* ((p1 (cdc48-emit code 0 (cdc1604-enc/lda 0 #o200)))
         (p2 (cdc48-emit code p1 (cdc1604-enc/add 1 #o201)))
         (p3 (cdc48-emit code p2 +enc-refused+)))
    (format t "emit: positions ~D ~D ~D (refused), word 0 = ~16,'0O~%" p1 p2 p3
            (let ((w 0)) (dotimes (k 8 w) (setq w (logior (ash w 8) (aref code k))))))))

(dolist (m (cdc48-models))
  (format t "~(~A~) (tenths of a microsecond):" m)
  (dolist (i (isa-insn-list (cdc48-model-isa m)))
    (format t " ~(~A~)=~A" (insn-name i) (cdc48-insn-cost-units m (insn-name i))))
  (terpri))
