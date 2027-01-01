;;;; traits.lisp - ABC trait lookup (src/isa/avm2/state.lisp).
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :isa.avm2)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defparameter *traits-abc-bytes*
    (avm2-abc-bytes
      :strings '("" "m" "s" "C")
      :namespaces '((22 1))
      :multinames '((7 1 2) (7 1 3) (7 1 4))
      :methods (list '(:nparams 0 :locals 2 :maxstack 2 :code ((returnvoid))))
      :classes (list '(:name 3 :super 0 :init 0
                       :itraits ((:method 1 0) (:slot 2 1 0 0)))))))

(defconstant +traits-abc-size+ (length *traits-abc-bytes*))
(defmacro def-traits-arr ()
  `(progn
     (declaim (type (simple-array (unsigned-byte 8) (,+traits-abc-size+)) *traits-abc*))
     (defparameter *traits-abc*
       (make-array ,+traits-abc-size+ :element-type '(unsigned-byte 8)
                   :initial-contents ',*traits-abc-bytes*))))
(def-traits-arr)

(defconstant +traits-ea+ #x100000)
(defconstant +traits-ix+ #x200000)

(defun try-trait (tp nt end mn what)
  (declare (type (unsigned-byte 32) tp nt end mn))
  (host-write-string what)
  (host-write-udec (avm2-trait-find tp nt end mn))
  (host-write-string " kind=") (host-write-udec *tr-kind*)
  (host-write-string " method=") (host-write-udec *tr-method*)
  (host-write-string " slot=") (host-write-udec *tr-slot*)
  (host-newline)
  nil)

(defun main ()
  (put-table +traits-ea+ *traits-abc* 0 +traits-abc-size+)
  (host-write-dec (abc-parse +traits-ea+ +traits-abc-size+ +traits-ix+ #x10000))
  (host-newline)
  (host-write-string "classes=")
  (host-write-udec (mem-read 32 (+ +traits-ix+ abc-ix-nclass)))
  (host-newline)
  (let ((inst (mem-read 32 (+ +traits-ix+ abc-ix-insts))))
    (let ((tp (mem-read 32 (+ inst abc-i-traits)))
          (nt (mem-read 32 (+ inst abc-i-ntraits)))
          (end (+ +traits-ea+ +traits-abc-size+)))
      (try-trait tp nt end 1 "method m: ")
      (try-trait tp nt end 2 "slot s: ")
      (try-trait tp nt end 3 "missing: ")))
  0)

#-ctil (main)
