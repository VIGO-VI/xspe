;;;; enc.lisp - the CDC 60-bit encodings: every encoder against ISA-ENCODE, decode round trips, lengths, refusals, prices.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; For every model and instruction: 20 random field values; the run-time
;;;; encoder's word equals ISA-ENCODE's; the decoder gives the instruction
;;;; back (or a more specific one the values hit: 46 NO's i = 4 to 7 are the
;;;; CMU's codes or NOCMU); the model's LENGTH of the upper 15 bits is the
;;;; table's parcels. Then refusals, the emitter, and every row's price.
;;;; The codes and lengths were checked against [DTCYBER] cpu.c's
;;;; decodeCpuOpcode and cpOp01Length; no COMPASS is at hand.

(in-package :isa.cdc60)

(defvar *seed* 7)

(defun rnd (n)
  (setq *seed* (mod (+ (* *seed* 1103515245) 12345) 2147483648))
  (mod (ash *seed* -8) n))

(defun mfn (m suffix) (symbol-function (intern (format nil "~A-~A" m suffix) :isa.cdc60)))

(defun check-model (m)
  (let ((isa (cdc60-model-isa m)) (ok 0) (shadowed 0) (bad 0))
    (dolist (i (isa-insn-list isa))
      (dotimes (k 20)
        (let* ((vals (mapcar (lambda (f) (rnd (ash 1 (third f)))) (insn-fields i)))
               (plist (loop for f in (insn-fields i) for v in vals
                            append (list (intern (symbol-name (first f)) :keyword) v)))
               (w (apply #'isa-encode isa (insn-name i) plist))
               (e (apply (symbol-function (cdc60-encoder-name m (insn-name i))) vals))
               (idx (funcall (mfn isa "DECODE") w))
               (j (find idx (isa-insn-list isa) :key #'insn-index)))
          (cond ((/= e w) (incf bad) (format t "~(~A ~A~): encoder ~O, isa-encode ~O~%" m (insn-name i) e w))
                ((eq j i) (incf ok))
                ((and j (= (logand (insn-mask j) (insn-mask i)) (insn-mask i))
                      (> (logcount (insn-mask j)) (logcount (insn-mask i))))
                 (incf shadowed))
                (t (incf bad) (format t "~(~A ~A~) ~O decodes as ~A~%" m (insn-name i) w (and j (insn-name j)))))
          (when (eq j i)
            (let ((len (funcall (mfn isa "LENGTH") (ash w -15))))
              (unless (= len (cdc60-parcels (insn-name i) m))
                (incf bad) (format t "~(~A ~A~): length ~D~%" m (insn-name i) len)))))))
    (format t "~(~9A~) ~3D codes; ~D round trips, ~D hit a more specific code, ~D wrong~%"
            m (length (isa-insn-list isa)) ok shadowed bad)))

(dolist (m (cdc60-models)) (check-model m))

(format t "cdc6600-enc/sa-bk 1 2 1000000: ~:[stored~;refused~]~%" (= (cdc6600-enc/sa-bk 1 2 #o1000000) +enc-refused+))
(let ((code (make-array 16384 :element-type '(unsigned-byte 8) :initial-element 0)))
  ;; BX1 X2, SA1 B2+7 (30 bits), BX3 X4 fill word 0; the next SA1 starts word 1; then a
  ;; 30-bit one at parcel 3 does not fit (refused: the position stays)
  (let* ((p1 (cdc60-emit code 0 (cdc6600-enc/bx 1 2) 1))
         (p2 (cdc60-emit code p1 (cdc6600-enc/sa-bk 1 2 7) 2))
         (p3 (cdc60-emit code p2 (cdc6600-enc/bx 3 4) 1))
         (p4 (cdc60-emit code p3 (cdc6600-enc/sa-bk 1 2 7) 2))
         (p5 (cdc60-emit code 7 (cdc6600-enc/sa-bk 1 2 7) 2)))
    (format t "emit: positions ~D ~D ~D ~D, at parcel 3 ~D (refused), word 0 = ~20,'0O~%" p1 p2 p3 p4 p5
            (let ((w 0)) (dotimes (k 8 w) (setq w (logior (ash w 8) (aref code k))))))))

(dolist (m (cdc60-models))
  (format t "~(~A~) (minor cycles):" m)
  (dolist (i (isa-insn-list (cdc60-model-isa m)))
    (format t " ~(~A~)=~A" (insn-name i) (cdc60-insn-cost-units m (insn-name i))))
  (terpri))
