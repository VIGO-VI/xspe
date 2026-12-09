;;;; enc.lisp - the CDC 48-bit line's host role: an instruction's 24 bits at run time, from the same encodings.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; (M-enc/NAME b m) for each instruction of model M -> the 24-bit
;;;; instruction, or +ENC-REFUSED+ for a field too wide. (cdc48-emit code
;;;; pos insn) puts it at half-step POS of CODE (48-bit words, as the memory
;;;; holds them: 64 bits big-endian each, the upper instruction in bits
;;;; 47-24) -> the next position.

(in-package :isa.cdc48)

(defconstant +enc-refused+ #xFFFFFFFF)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun cdc48-encoder-name (model insn-name)
    (intern (concatenate 'string (symbol-name model) "-ENC/" (symbol-name insn-name)) :isa.cdc48)))

(defmacro define-cdc48-encoders ()
  `(progn
     ,@(loop for m in (cdc48-models)
             append (loop for i in (isa-insn-list (cdc48-model-isa m))
                          collect `(defun ,(cdc48-encoder-name m (insn-name i)) ,(mapcar #'first (insn-fields i))
                                     (declare ,@(mapcar (lambda (f) `(type (unsigned-byte 32) ,(first f))) (insn-fields i)))
                                     (the (unsigned-byte 32)
                                          (if (or nil ,@(mapcar (lambda (f) `(> ,(first f) ,(1- (ash 1 (third f)))))
                                                                (insn-fields i)))
                                              +enc-refused+
                                              (logior ,(insn-match i)
                                                      ,@(mapcar (lambda (f) `(ash ,(first f) ,(second f)))
                                                                (insn-fields i))))))))))

(define-cdc48-encoders)

(defun cdc48-emit (code pos insn)
  "INSN at half-step POS of CODE (8-byte big-endian words, the 48 bits low) -> the next position"
  (declare (type (simple-array (unsigned-byte 8) (16384)) code) (type (unsigned-byte 32) pos insn))
  (if (= insn +enc-refused+)
      pos
      (let* ((wa (* 8 (ash pos -1))) (sh (if (= (logand pos 1) 0) 24 0)) (w 0))
        (declare (type (unsigned-byte 64) w))
        (dotimes (k 8) (setq w (logior (ash w 8) (aref code (+ wa k)))))
        (setq w (logior (logand w (lognot (ash #xFFFFFF sh))) (ash insn sh)))
        (dotimes (k 8) (setf (aref code (+ wa k)) (ldb (byte 8 (* 8 (- 7 k))) w)))
        (+ pos 1))))

