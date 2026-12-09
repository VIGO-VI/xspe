;;;; enc.lisp - CDC's 16-bit line's host role: an instruction's words at run time, from the same encodings.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; (M-enc/NAME fields...) for each instruction of model M -> the 48-bit
;;;; instruction word (the first word in bits 47-32, the second in 31-16),
;;;; or +ENC-REFUSED+ for a field too wide. (cdc16-emit code pos insn) puts
;;;; its words at word POS of CODE (16-bit words, big-endian, as the
;;;; memory holds them): one, or two for a storage reference with delta 0
;;;; -> the next position.

(in-package :isa.cdc16)

(defconstant +enc-refused+ #xFFFFFFFFFFFFFFFF)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun cdc16-encoder-name (model insn-name)
    (intern (concatenate 'string (symbol-name model) "-ENC/" (symbol-name insn-name)) :isa.cdc16)))

(defmacro define-cdc16-encoders ()
  `(progn
     ,@(loop for m in (cdc16-models)
             append (loop for i in (isa-insn-list (cdc16-model-isa m))
                          collect `(defun ,(cdc16-encoder-name m (insn-name i)) ,(mapcar #'first (insn-fields i))
                                     (declare ,@(mapcar (lambda (f) `(type (unsigned-byte 32) ,(first f))) (insn-fields i)))
                                     (the (unsigned-byte 64)
                                          (if (or nil ,@(mapcar (lambda (f) `(> ,(first f) ,(1- (ash 1 (third f)))))
                                                                (insn-fields i)))
                                              +enc-refused+
                                              (logior ,(insn-match i)
                                                      ,@(mapcar (lambda (f) `(ash (the (unsigned-byte 64) ,(first f)) ,(second f)))
                                                                (insn-fields i))))))))))

(define-cdc16-encoders)

(defun cdc16-emit (code pos insn)
  "INSN's words at word POS of CODE (16-bit big-endian words) -> the next position"
  (declare (type (simple-array (unsigned-byte 8) (16384)) code) (type (unsigned-byte 32) pos)
           (type (unsigned-byte 64) insn))
  (if (= insn +enc-refused+)
      pos
      (let* ((w1 (ldb (byte 16 32) insn)) (w2 (ldb (byte 16 16) insn))
             (n (if (and (/= (ldb (byte 4 12) w1) 0) (= (ldb (byte 8 0) w1) 0)) 2 1)))
        (setf (aref code (* 2 pos)) (ldb (byte 8 8) w1) (aref code (+ (* 2 pos) 1)) (ldb (byte 8 0) w1))
        (when (= n 2)
          (setf (aref code (+ (* 2 pos) 2)) (ldb (byte 8 8) w2) (aref code (+ (* 2 pos) 3)) (ldb (byte 8 0) w2)))
        (+ pos n))))
