;;;; prog.lisp - a CDC 1604 program, assembled by cdc48-assemble, run by every model (evaluated and lowered to C).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The sum 10 + 9 + ... + 1 (55) by IJP to 200; 6 times -7 by MUI to 201;
;;;; 1000 / 7 by DVI to 202 (quotient) and 203 (remainder); a return jump
;;;; (SLJ 4) to a subroutine that adds one to 200 by RAO; then the fault
;;;; stop 00 at END, where the run stops.

(in-package :isa.cdc48)

(defconstant +org+ #o100)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defparameter *forms*
    '((ena 0 0) (eni 1 10)
      top (ina 1 0) (ijp 1 top)
      (sta 0 #o200) (lda 0 six) (mui 0 seven) (sta 0 #o201)
      (lda 0 thou) (enq 0 0) (dvi 0 svn) (sta 0 #o202) (stq 0 #o203)
      (slj 4 sub)
      end (:word 0)
      sub (:word 0) (rao 0 #o200) (slj 0 sub)
      six (:word 6) seven (:word #o7777777777777770) thou (:word 1000) svn (:word 7))))

(defun show (name v)
  (host-write-string " ")
  (host-write-string name)
  (host-write-string "=")
  (host-write-hex v 12))

(defmacro define-cpus ()
  `(progn ,@(loop for m in (cdc48-models)
                  for v = (intern (format nil "*CPU-~A*" m) :isa.cdc48)
                  collect `(defvar ,v (make-cdc48))
                  collect `(declaim (type cdc48 ,v)))))
(define-cpus)

(defmacro run-models ()
  `(progn
     ,@(loop for m in (cdc48-models)
             for ws = (cdc48-assemble m *forms* +org+)
             collect `(let ((cpu ,(intern (format nil "*CPU-~A*" m) :isa.cdc48)))
                        (dotimes (a #o300) (mem-write 64 (* 8 a) 0 :be))
                        ,@(loop for w in ws for a from +org+ collect `(mem-write 64 ,(* 8 a) ,w :be))
                        (,(cdc48-sym m "START") cpu +org+)
                        (let ((n (,(cdc48-sym m "RUN") cpu #o7777 500)))
                          (host-write-string ,(format nil "~(~8A~) ran " m))
                          (host-write-dec n)
                          (host-write-string " stop ")
                          (host-write-dec (cdc48-stop cpu)))
                        (show "200" (mem-read 64 (* 8 #o200) :be))
                        (show "201" (mem-read 64 (* 8 #o201) :be))
                        (show "202" (mem-read 64 (* 8 #o202) :be))
                        (show "203" (mem-read 64 (* 8 #o203) :be))
                        (host-newline)))))

(define-entry main "main" ()
  (run-models))
