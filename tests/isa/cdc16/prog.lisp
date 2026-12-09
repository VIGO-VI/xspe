;;;; prog.lisp - a CDC 1700 program, assembled by cdc16-assemble, run by every model (evaluated and lowered to C).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The sum 10 + 9 + ... + 1 (55, 0037) by INQ and SQN to 300; 6 times -7
;;;; by MUI to 301 (FFD5); 1000 / 7 by DVI to 302 (quotient, 008E) and 303
;;;; (remainder, 6); a return jump to a subroutine that adds one to 300 by
;;;; RAO, back through its link word; then a selective stop (the switch on) at END, where the run stops.

(in-package :isa.cdc16)

(defconstant +org+ #x200)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defparameter *forms*
    '((ena 0) (enq 10)
      top (ira #b00110) (inq #xFE) (sqz 1) (jmp (:rel top))
      (sta #x300) (lda six) (mui seven) (sta #x301)
      (enq 0) (lda thou) (dvi svn) (sta #x302) (stq #x303)
      (rtj sub)
      end (sls 0)
      sub (:word 0) (rao #x300) (jmp (:via sub))
      six (:word 6) seven (:word #xFFF8) thou (:word 1000) svn (:word 7))))

(defun show (name v)
  (host-write-string " ")
  (host-write-string name)
  (host-write-string "=")
  (host-write-hex v 4))

(defmacro define-cpus ()
  `(progn ,@(loop for m in (cdc16-models)
                  for v = (intern (format nil "*CPU-~A*" m) :isa.cdc16)
                  collect `(defvar ,v (make-cdc16))
                  collect `(declaim (type cdc16 ,v)))))
(define-cpus)

(defmacro run-models ()
  `(progn
     ,@(loop for m in (cdc16-models)
             for ws = (cdc16-assemble m *forms* +org+)
             collect `(let ((cpu ,(intern (format nil "*CPU-~A*" m) :isa.cdc16)))
                        (dotimes (a #x400) (mem-write 16 (* 2 a) 0 :be))
                        ,@(loop for w in ws for a from +org+ collect `(mem-write 16 ,(* 2 a) ,w :be))
                        (setf (cdc16-keys cpu) +key-stop+)
                        (,(cdc16-sym m "START") cpu +org+)
                        (let ((n (,(cdc16-sym m "RUN") cpu #x7FFF 500)))
                          (host-write-string ,(format nil "~(~8A~) ran " m))
                          (host-write-dec n)
                          (host-write-string " stop ")
                          (host-write-dec (cdc16-stop cpu)))
                        (show "300" (mem-read 16 (* 2 #x300) :be))
                        (show "301" (mem-read 16 (* 2 #x301) :be))
                        (show "302" (mem-read 16 (* 2 #x302) :be))
                        (show "303" (mem-read 16 (* 2 #x303) :be))
                        (host-newline)))))

(define-entry main "main" ()
  (run-models))
