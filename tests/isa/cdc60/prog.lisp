;;;; prog.lisp - a CDC 60-bit program, assembled by cdc60-assemble, run by every model (evaluated and lowered to C).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The sum 10 + 9 + ... + 1 (55, octal 67) by IX and NZ at 200; 3.0 times
;;;; 4.0 (PX, NX, FM) at 201; 1.0 / 3.0 rounded (RD) at 202; a return jump
;;;; to a subroutine that adds 1 to X6, stored at 203; then a jump to END,
;;;; where the run stops. Every model gives the same words.

(in-package :isa.cdc60)

(defconstant +org+ #o100)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defparameter *forms*
    '((sb-bk 1 0 1) (sx-bk 6 0 0) (sx-bk 7 0 #o12)
      top (ix 6 6 7) (sx-xb 7 7 0) (sx-xk 7 7 #o777776) (jnz 7 top)
      (sa-bk 6 0 #o200)
      (sx-bk 1 0 3) (px 1 0 1) (nx 1 0 1) (sx-bk 2 0 4) (px 2 0 2) (nx 2 0 2) (fm 7 1 2) (sa-bk 7 0 #o201)
      (sx-bk 1 0 1) (px 1 0 1) (nx 1 0 1) (sx-bk 2 0 3) (px 2 0 2) (nx 2 0 2) (rd 7 1 2) (sa-bk 7 0 #o202)
      (rj sub) (sa-bk 6 0 #o203)
      end (jp 0 end)
      sub (:word 0) (sx-xk 6 6 1) (jp 0 sub))))

(defun show (name v)
  (host-write-string " ")
  (host-write-string name)
  (host-write-string "=")
  (host-write-hex (ldb (byte 28 32) v) 7)
  (host-write-hex (ldb (byte 32 0) v) 8))

(defmacro define-cpus ()
  `(progn ,@(loop for m in (cdc60-models)
                  for v = (intern (format nil "*CPU-~A*" m) :isa.cdc60)
                  collect `(defvar ,v (make-cdc60))
                  collect `(declaim (type cdc60 ,v)))))
(define-cpus)

(defmacro store-program (m)
  (let ((ws (cdc60-assemble m *forms* +org+)))
    `(progn (dotimes (a #o300) (mem-write 64 (* 8 a) 0 :be))
            ,@(loop for w in ws for a from +org+ collect `(mem-write 64 ,(* 8 a) ,w :be)))))

(defmacro run-models ()
  `(progn
     ,@(loop for m in (cdc60-models)
             for end = (cdr (assoc 'end (nth-value 1 (cdc60-assemble m *forms* +org+))))
             collect `(let ((cpu ,(intern (format nil "*CPU-~A*" m) :isa.cdc60)))
                        (store-program ,m)
                        (setf (cdc60-fl cpu) #o10000)
                        (,(cdc60-sym m "START") cpu +org+)
                        (let ((n (,(cdc60-sym m "RUN") cpu ,end 500)))
                          (host-write-string ,(format nil "~(~9A~) ran " m))
                          (host-write-dec n)
                          (host-write-string " stop ")
                          (host-write-dec (cdc60-stop cpu)))
                        (show "200" (mem-read 64 (* 8 #o200) :be))
                        (show "201" (mem-read 64 (* 8 #o201) :be))
                        (show "202" (mem-read 64 (* 8 #o202) :be))
                        (show "203" (mem-read 64 (* 8 #o203) :be))
                        (host-newline)))))

(define-entry main "main" ()
  (run-models))

#-ctil (main)
