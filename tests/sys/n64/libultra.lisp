;;;; libultra.lisp - libultra's patterns (src/sys/n64/libultra.lisp): their words, and the tree's scan against the naive one.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; 1. MIPS-SIGPAT gives exactly the words [OPTN64]'s corpus has (core/hle/oshle.s) for bzero and bcopy.
;;;; 2. Each function planted (its words, its wildcards random) at random places of 8192 random words, with
;;;;    near misses (one word's cared-for bit flipped): the tree's scan finds what the naive scan finds.
;;;; 3. The declarations: :via and :install as declared, the platform's defaults otherwise.

(in-package :sys.n64.libultra)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defparameter *lut-seed* 99)
  (defun lut-rand ()
    (setq *lut-seed* (ldb (byte 32 0) (+ (* *lut-seed* 1664525) 1013904223)))
    *lut-seed*)
  (defparameter *lut-optn64*
    '((#x00041823 #x28a1000c #x1420001d #x00000000 #x30630003 #x10600003 #x00a32823 #xa8800000 #x00832021)
      (#x28a1000c #x1420001d #x00041823 #x30630003 #x10600003 #x00a32823 #xa8800000 #x00832021)
      (#x10c0001b #x00a03821 #x10850019 #x00000000 #x00a4082a #x14200007 #x00000000 #x00861020 #x00a2082a
       #x10200003 #x00000000 #x1000005c)
      (#x10c0001a #x00a03825 #x10850018 #x00a4082a #x54200008 #x28c10010 #x00861020 #x00a2082a #x50200004
       #x28c10010 #x1000005b)))
  (defun lut-segment ()
    (let ((seg (loop repeat 8192 collect (lut-rand))) (sigs (reverse *libultra-sigs*)))
      (dotimes (i 80)
        (let* ((p (second (nth (mod (lut-rand) (length sigs)) sigs)))
               (at (mod (lut-rand) (- 8192 16)))
               (ws (mapcar (lambda (w) (logior (first w) (logand (lut-rand) (logand #xFFFFFFFF (lognot (second w)))))) p)))
          (when (= (mod i 4) 3)
            (let* ((k (mod (lut-rand) (length p))) (m (second (nth k p))))
              (unless (= m 0)
                (setf (nth k ws) (logxor (nth k ws) (ash 1 (loop for b below 32 when (logbitp b m) return b)))))))
          (loop for w in ws for k from 0 do (setf (nth (+ at k) seg) w))))
      seg)))

(defmacro lut-words-check ()
  `(progn
     ,@(loop for name in '("bzero" "bzero" "bcopy" "bcopy")
             for want in *lut-optn64*
             for got in (mapcar #'second (reverse *libultra-sigs*))
             collect `(format t "~A: ~D words, ~A~%" ,name ,(length want)
                              ,(if (equal want (mapcar #'first got))
                                   (if (every (lambda (w) (= (second w) #xFFFFFFFF)) got) "optn64's words, all bits" "optn64's words, masked")
                                   "DIFFERENT from optn64's")))
     ,@(loop for d in (hook-decls-of :mips-o32)
             collect `(format t "~A: ~(~S~) ~(~S~) via ~(~S~) install ~(~S~) clobbers ~S~%" ,(first d) ,(getf (second d) :ret)
                              ',(mapcar #'second (getf (second d) :args)) ,(getf (second d) :via) ,(getf (second d) :install)
                              ',(getf (second d) :clobbers)))))

(lut-words-check)

(defmacro lut-define ()
  `(progn
     (declaim (type (simple-array (unsigned-byte 32) (8192)) *lut-seg*))
     (defparameter *lut-seg* (make-array 8192 :element-type '(unsigned-byte 32) :initial-contents ',(lut-segment)))))

(lut-define)
(defmacro lut-rd (a) `(aref *lut-seg* (floor ,a 4)))
(define-libultra-matcher lut lut-rd)

(defun lut-run ()
  (let ((n (lut-scan 0 32768 1)) (same 1)
        (pats (make-array 64 :element-type '(unsigned-byte 32) :initial-element 0))
        (addrs (make-array 64 :element-type '(unsigned-byte 64) :initial-element 0)))
    (declare (type (unsigned-byte 32) n same))
    (dotimes (i n) (setf (aref pats i) (aref *lut-hit-pat* i) (aref addrs i) (aref *lut-hit-addr* i)))
    (let ((m (lut-scan 0 32768 0)))
      (declare (type (unsigned-byte 32) m))
      (unless (= m n) (setq same 0))
      (dotimes (i (min n m))
        (unless (and (= (aref pats i) (aref *lut-hit-pat* i)) (= (aref addrs i) (aref *lut-hit-addr* i)))
          (setq same 0)))
      (format t "libultra: naive ~D hits, tree ~D hits, ~A~%" n m (if (= same 1) "the same" "DIFFERENT")))))

(lut-run)

;; the pattern syntax: `_` and `%name` operands, `*` and (* n) words
(defmacro lut-syntax ()
  `(progn ,@(mapcar (lambda (w) `(format t "  ~8,'0X/~8,'0X~{ ~(~A~)@~D:~D~}~%" ,(first w) ,(second w) ',(apply #'append (third w))))
                    (mips-sigpat :vr4300 '((lui %r _) * (lw 2 _ %r) (* 2) (addiu 29 29 _) (jr 31))))))
(format t "syntax:~%")
(lut-syntax)
