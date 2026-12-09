;;;; enc.lisp - the Xtensa encodings against llvm-mc (encref.lisp), and each word decoded back to its instruction.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; In a little-endian configuration each form of *encref* assembles to
;;;; the bytes llvm-mc gave, and the program *encprog* to its bytes. In a
;;;; big-endian one (llvm-mc has none) each form's word decodes to its own
;;;; instruction: the decoder and the assembler agree on the reversed units.
;;;; In both, the word of each form decodes to the form's instruction.

(in-package :isa.xtensa)

(defvar *enc-wrong* 0)
(defvar *enc-n* 0)

(defun insn-index-of (name)
  (insn-index (find name (isa-insn-list 'xtensa) :key #'insn-name :test #'xt-same-p)))

(defun word-of (bytes)
  "the 24-bit word whose first bytes are BYTES, in the configuration's order"
  (let ((b (append bytes (list 0 0 0))))
    (if (big-p)
        (logior (ash (first b) 16) (ash (second b) 8) (third b))
        (logior (first b) (ash (second b) 8) (ash (third b) 16)))))

(defun hex-bytes (l) (format nil "~{~2,'0X~^ ~}" l))

(dolist (e *encref*)
  (let ((form (first e)) (want-bytes (rest e)))
    (when (find (first form) (isa-insn-list 'xtensa) :key #'insn-name :test #'xt-same-p)
      (incf *enc-n*)
      (let* ((got (xtensa-assemble (list form) 0))
             (idx (xtensa-decode (word-of got))))
        (unless (or (big-p) (equal got want-bytes))
          (incf *enc-wrong*)
          (format t "~(~S~): ~A, llvm-mc ~A  WRONG~%" form (hex-bytes got) (hex-bytes want-bytes)))
        (unless (= idx (insn-index-of (first form)))
          (incf *enc-wrong*)
          (format t "~(~S~): ~A decodes to index ~D  WRONG~%" form (hex-bytes got) idx))))))
(format t "~D forms, ~D wrong~%" *enc-n* *enc-wrong*)

(defun prog-insns-there-p ()
  (every (lambda (f) (or (symbolp f) (member (first f) '(.word .align))
                         (find (first f) (isa-insn-list 'xtensa) :key #'insn-name :test #'xt-same-p)))
         *encprog*))

(when (and (not (big-p)) (prog-insns-there-p))
  (let ((got (xtensa-assemble *encprog* 0)))
    (if (equal got *encprog-bytes*)
        (format t "the program: ~D bytes as llvm-mc's~%" (length got))
        (progn
          (format t "the program differs from llvm-mc's~%")
          (loop for a from 0 for g in got for w in *encprog-bytes*
                unless (= g w) do (format t "  at ~4,'0X: ~2,'0X, llvm-mc ~2,'0X~%" a g w))))))
