;;;; model.lisp - CDC's 16-bit line's models: the family, its accessors and DEFCDC16.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; One description of the 1700's instruction set ([C1700RM]), each model
;;;; its own ISA on the one state CDC16. The 1704 and the 1714 share the
;;;; basic set; the Cyber 18's processor ([CY18HR]) runs the same set and
;;;; adds the enhanced instructions, the model still to come (README.md).

(in-package :isa.cdc16)

(define-model-family cdc16)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun cdc16-models ()
    (mapcar (lambda (m) (intern (symbol-name m) :keyword)) (family-models 'cdc16 :cpu)))
  (defun cdc16-model-isa (m) (model-isa-of m (intern (symbol-name m) :isa.cdc16)))
  (defun cdc16-model-prop (m key &optional (default nil defaultp))
    (let ((v (getf (find-model m) key :none)))
      (cond ((not (eq v :none)) v)
            (defaultp default)
            (t (error "the CDC 16-bit model ~(~A~) has no ~S" m key)))))
  (defun cdc16-sym (m suffix)
    (intern (concatenate 'string (symbol-name m) "-" (string suffix)) :isa.cdc16)))

(defmacro with-cdc16-model ((m) &body body)
  `(with-isa (,(cdc16-model-isa m)) ,@body))

;; a model's ISA: the words at P, P + 1 and P + 2 as one 48-bit instruction
;; word, P's in bits 47-32 (exec.lisp)
(defmacro defcdc16 (name &rest props)
  `(progn
     (defmodel ,name :family cdc16 ,@props)
     (defisa ,name :width 48 :endian :big :state cdc16
       :doc ,(format nil "CDC 16-bit line, the model ~(~A~)" name))))
