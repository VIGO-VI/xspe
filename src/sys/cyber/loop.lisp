;;;; loop.lisp - the barrel: each PP an instruction, the CP its share, a microsecond a round.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The PPs share one arithmetic section in turn (the barrel, [C6000HR]
;;;; section 1): here a round steps each PP once (an instruction, or one
;;;; word of a block transfer, or a wait on its channel) and then the CP
;;;; +CP-PER-ROUND+ instructions, and counts a microsecond. A PP is a
;;;; variable of its own (*PP0* ...), not an element of a vector: the run
;;;; time has no vectors of structures, and the round is unrolled over them.

(in-package :sys.cyber)

(defmacro pp-var (k) (intern (format nil "*PP~D*" k) :sys.cyber))

(defmacro define-pps ()
  `(progn ,@(loop for k below +pp-count+
                  collect `(defvar ,(intern (format nil "*PP~D*" k) :sys.cyber) (isa.cdc12:make-cdc12))
                  collect `(declaim (type isa.cdc12:cdc12 ,(intern (format nil "*PP~D*" k) :sys.cyber))))))
(define-pps)

;; BODY with P each PP and K its number, unrolled
(defmacro do-pps ((p k) &body body)
  `(progn ,@(loop for n below +pp-count+
                  collect `(let ((,p (pp-var ,n)) (,k ,n))
                             (declare (type isa.cdc12:cdc12 ,p) (type u32 ,k) (ignorable ,k))
                             ,@body))
          nil))

(defvar *cp* (isa.cdc60:make-cdc60))
(declaim (type isa.cdc60:cdc60 *cp*))

(declaim (type u64 *rounds* *pp-insns* *cp-insns* *round-limit*) (type u32 *cyber-stop*))
(defparameter *rounds* 0)
(defparameter *pp-insns* 0)
(defparameter *cp-insns* 0)
(defparameter *round-limit* 0)
(defparameter *cyber-stop* 0 "not 0: the run stops (a PP's error)")

(defun pp-by-number (n)
  "PP N"
  (declare (type u32 n))
  (let ((r *pp0*))
    (declare (type isa.cdc12:cdc12 r))
    (do-pps (p k) (when (= k n) (setq r p)))
    r))

(defun pp-pc (n) (declare (type u32 n)) (the u32 (isa.cdc12:cdc12-pc (pp-by-number n))))
(defun pp-a (n) (declare (type u32 n)) (the u32 (aref (isa.cdc12:cdc12-r (pp-by-number n)) 0)))
(defun pp-word (n a)
  "word A of PP N's memory"
  (declare (type u32 n a))
  (the u32 (logand (logior (ash (aref (isa.cdc12:cdc12-m (pp-by-number n)) (* 2 (logand a #o7777))) 8)
                           (aref (isa.cdc12:cdc12-m (pp-by-number n)) (+ 1 (* 2 (logand a #o7777)))))
                   #o7777)))

(defun cyber-round ()
  (do-pps (p k)
    (when (= (isa.cdc12:cdc12-stop p) isa.cdc12:+stop-run+)
      (pp-step p)
      (when (= (isa.cdc12:cdc12-wait p) 0) (setq *pp-insns* (+ *pp-insns* 1)))
      (when (/= (isa.cdc12:cdc12-exc p) 0)
        (setq *cyber-stop* (+ k 1)))))
  (let ((cp *cp*))
    (when (= (isa.cdc60:cdc60-stop cp) isa.cdc60:+stop-run+)
      (dotimes (i +cp-per-round+)
        (when (= (isa.cdc60:cdc60-stop cp) isa.cdc60:+stop-run+)
          (cp-step cp)
          (setq *cp-insns* (+ *cp-insns* 1))))))
  (setq *usec* (+ *usec* 1) *rounds* (+ *rounds* 1))
  nil)

(defun cyber-run (n)
  "N rounds, or until a stop"
  (declare (type u64 n))
  (dotimes (i n)
    (when (/= *cyber-stop* 0) (return))
    (cyber-round))
  nil)

(defun cyber-power-on ()
  (chan-reset)
  (setf (isa.cdc60:cdc60-stop *cp*) isa.cdc60:+stop-ps+
        (isa.cdc60:cdc60-cmwords *cp*) *cm-words*)
  (setq *rounds* 0 *pp-insns* 0 *cp-insns* 0 *usec* 0 *cyber-stop* 0)
  nil)
