;;;; prog.lisp - a CDC 12-bit program, assembled by cdc12-assemble, run by every model (evaluated and lowered to C).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The 160s: the sum 10 + 9 + ... + 1 = 55 (octal 67) at 40, by a loop of
;;;; LDD ADD STD SBN NZB, then 55 * 10 (MUT, 1046) at 42, a forward jump
;;;; on -0 (not taken: 1 at 43), HLT. The PPs: the same sum with SOD and
;;;; NJN, SHN 3, RJM to a subroutine that adds one to 40 (56, octal 70) and
;;;; leaves by the LJM before its entry, then 40 and 1 2 3 4 to central word
;;;; 1 (LDC, CWD), and a UJN that ends the run at END. Every model of a line
;;;; gives the same words.

(in-package :isa.cdc12)

(defconstant +org+ #o100)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defparameter *c160-forms*
    '((ldn 0) (std #o40) (ldn #o12) (std #o41)
      top (ldd #o40) (add #o41) (std #o40) (ldd #o41) (sbn 1) (std #o41) (nzb (back top))
      (ldd #o40) (mut) (std #o42)
      (lcn 0) (zjf (fwd skip)) (ldn 1) (std #o43)
      skip (hlt 0)))
  (defparameter *c160a-forms*
    '((ldn 0) (std #o40) (ldn #o12) (std #o41)
      top (ldd #o40) (add #o41) (std #o40) (ldd #o41) (sbn 1) (std #o41) (nzb (back top))
      (ldd #o40) (mut) (std #o42)
      (lcn 0) (zjf (fwd skip)) (ldn 1) (std #o43)
      skip (hlt)))
  (defparameter *pp-forms*
    '((ldn 0) (std #o40) (ldn #o12) (std #o41)
      top (ldd #o40) (add #o41) (std #o40) (sod #o41) (njn (rel top))
      (ldd #o40) (shn 3) (std #o42)
      (rjm 0 sub)
      (ldn 1) (std #o43) (ldn 2) (std #o44) (ldn 3) (std #o45) (ldn 4) (std #o46)
      (ldd #o40) (std #o42)
      (ldc 0 1) (cwd #o42)
      end (ujn 0)
      ;; the exit: LJM whose m word RJM writes, at SUB; the entry at SUB + 1
      exit #o0100 sub 0 (aod #o40) (ujn (rel exit)))))

(defun show (name v)
  (declare (type (unsigned-byte 32) v))
  (host-write-string " ")
  (host-write-string name)
  (host-write-string "=")
  (host-write-hex v 5))

(defmacro define-cpus ()
  `(progn
     ,@(loop for m in (cdc12-models)
             for v = (intern (format nil "*CPU-~A*" m) :isa.cdc12)
             collect `(defvar ,v (make-cdc12))
             collect `(declaim (type cdc12 ,v)))))
(define-cpus)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun prog-forms (m)
    (case (cdc12-model-prop m :line) (:pp *pp-forms*) (t (if (eq m :cdc160) *c160-forms* *c160a-forms*)))))

;; the words of model M's program stored in CPU's memory from +ORG+
(defmacro store-words (m)
  (let ((ws (cdc12-assemble m (prog-forms m) +org+)))
    `(progn ,@(loop for w in ws for a from +org+
                    collect `(setf (aref (cdc12-m cpu) ,(* 2 a)) ,(ldb (byte 8 8) w)
                                   (aref (cdc12-m cpu) ,(1+ (* 2 a))) ,(ldb (byte 8 0) w))))))

(defmacro word-at (a) `(logior (ash (aref (cdc12-m cpu) ,(* 2 a)) 8) (aref (cdc12-m cpu) ,(1+ (* 2 a)))))

(defmacro run-models ()
  `(progn
     ,@(loop for m in (cdc12-models)
             for end = (if (eq (cdc12-model-prop m :line) :pp)
                           (cdr (assoc 'end (nth-value 1 (cdc12-assemble m *pp-forms* +org+))))
                           #o7777)
             collect `(let ((cpu ,(intern (format nil "*CPU-~A*" m) :isa.cdc12)))
                        (store-words ,m)
                        (,(cdc12-sym m "START") cpu +org+)
                        (let ((n (,(cdc12-sym m "RUN") cpu ,end 500)))
                          (host-write-string ,(format nil "~(~8A~) ran " m))
                          (host-write-dec n)
                          (host-write-string " stop ")
                          (host-write-dec (cdc12-stop cpu)))
                        (show "a" (aref (cdc12-r cpu) 0))
                        (show "p" (cdc12-pc cpu))
                        (show "40" (word-at #o40))
                        (show "42" (word-at #o42))
                        (show "43" (word-at #o43))
                        ,@(when (eq (cdc12-model-prop m :line) :pp)
                            `((host-write-string " cm1=")
                              (host-write-hex (ldb (byte 32 32) (mem-read 64 8 :be)) 8)
                              (host-write-hex (ldb (byte 32 0) (mem-read 64 8 :be)) 8)))
                        (host-newline)))))

(define-entry main "main" ()
  (run-models))

#-ctil (main)
