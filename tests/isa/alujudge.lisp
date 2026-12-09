;;;; alujudge.lisp - a GPU ISA's ALU semantics judged by NIR's constant folding: the judge adreno's and mali's share.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; tests/isa/nirfold.c, linked with Mesa's own libnir, folds the NIR operations an ISA's Mesa compiler turns
;;;; into ALU instructions (the ISA's nirops.txt), on edge values and random ones, in the denormal mode the
;;;; ISA's driver runs shaders in, and writes the NIR-FOLD forms below. Each is computed through the
;;;; instructions the compiler writes for the operation, in every way it writes it on a chip like the model,
;;;; and each way must give NIR's value:
;;;;   the bits        an integer or a boolean; a float that is no NaN
;;;;   a NaN           where NIR's is one: which NaN an instruction gives is a device's read (NIR's is the
;;;;                   building machine's)
;;;;   a function      a KIND of :fn, :fn32 or :fn16: NIR's value is the C library's, the reference's the
;;;;                   core's, each the real function rounded: the same bits or two units in the last place
;;;;                   apart at most (counted together: how many are the same depends on the library)
;;;;   poison          NIR calls the result poison (a float converted outside the integer's range): the
;;;;                   semantics must say (undefined w) there, and nowhere else
;;;; The ISA's file (adreno's alumap.lisp, mali's alumap.lisp) gives the hooks below; a value the hook
;;;; *EXPLAIN* names a reason for is counted under that reason, which the ISA's end file prints.
;;;; Every disagreement is printed where it is found.
;;;;
;;;;   *WAYS-OF*      (lambda (op w)) -> ((way-name kind function) ...): the ways the ISA writes NIR operation OP
;;;;                  at width W, FUNCTION of (s0 s1 s2); KIND :int, :f32, :f16, :f (the width's float), :fn32,
;;;;                  :fn16, :fn
;;;;   *MODE*         (lambda (fp32-flush fp16-flush)): refuses folds made in a mode the model does not run
;;;;   *EXPLAIN*      (lambda (op w srcs want got)) -> a reason (a keyword) the values differ and are right, or nil
;;;;   (judge-report label)   the counts, one line (the ISA's end file adds its own)

(defpackage :nir-judge
  (:use :cl :core)
  (:export #:nir-fold #:nir-fold-mode #:*ways-of* #:*mode* #:*explain* #:judge-count #:judge-ops
           #:judge-ways #:judge-unwritten #:judge-report #:judge-fold-mode))

(in-package :nir-judge)

(defvar *ways-of* nil)
(defvar *mode* nil)
(defvar *explain* (lambda (op w srcs want got) (declare (ignore op w srcs want got)) nil))

(defvar *aj* (list :folds 0 :values 0 :bits 0 :nan 0 :fn 0 :poison 0 :bad 0))
(defvar *aj-ops* nil "the operations judged, each once")
(defvar *aj-ways* nil "((way . values) ...): how many values each way gave")
(defvar *aj-unwritten* nil "((op . folds) ...): the operations no way writes on a chip like the model")
(defvar *aj-said* 0)
(defvar *aj-bad-ops* nil "((op . count) ...) of the disagreements")
(defvar *aj-mode* nil "(fp32-flush fp16-flush) of the folds")

(defun judge-count (k) (or (getf *aj* k) 0))
(defun judge-ops () *aj-ops*)
(defun judge-ways () *aj-ways*)
(defun judge-unwritten () *aj-unwritten*)
(defun judge-fold-mode () *aj-mode*)

(defun aj-count (k)
  (if (getf *aj* k) (incf (getf *aj* k)) (setq *aj* (append *aj* (list k 1)))))

(defun aj-bump (key alist-symbol)
  (let ((c (assoc key (symbol-value alist-symbol) :test #'string=)))
    (if c (incf (cdr c)) (set alist-symbol (append (symbol-value alist-symbol) (list (cons key 1)))))))

(defun aj-bad (way op w srcs want got why)
  (aj-count :bad)
  (aj-bump op '*aj-bad-ops*)
  (when (< (incf *aj-said*) 40)
    (format t "~A at ~D bits of~{ ~X~}, ~A: NIR ~:[~X~;poison~*~], here ~X (~A)~%" op w srcs way (eq want :poison) want
            got why)))

(defun aj-fmt-nan-p (bits x)
  (if (= bits 32) (fnan-p :f32 x) (fnan-p :f16 x)))

(defun aj-ulps (bits a b)
  "how many values of the format lie between the floats A and B (their patterns as signed magnitudes)"
  (flet ((line (x) (let ((m (ldb (byte (1- bits) 0) x))) (if (logbitp (1- bits) x) (- m) m))))
    (abs (- (line a) (line b)))))

(defun nir-fold-mode (fp32-flush fp16-flush)
  "the folds that follow were made with 32-bit and 16-bit denormals flushed (1) or kept (0)"
  (setq *aj-mode* (list fp32-flush fp16-flush))
  (funcall *mode* fp32-flush fp16-flush))

(defun aj-judge (way kind fn op w srcs want)
  (let* ((fbits (ecase kind ((:f32 :fn32) 32) ((:f16 :fn16) 16) ((:f :fn) w) (:int nil)))
         (got (progn (setq *undefined* 0)
                     (funcall fn (first srcs) (or (second srcs) 0) (or (third srcs) 0))))
         (undef (/= *undefined* 0)))
    (setq *undefined* 0)
    (aj-count :values)
    (aj-bump way '*aj-ways*)
    (cond ((eq want :poison)
           (if undef (aj-count :poison) (aj-bad way op w srcs want got "no (undefined w) where NIR has poison")))
          (undef (aj-bad way op w srcs want got "(undefined w) where NIR has a value"))
          ((and fbits (aj-fmt-nan-p fbits want))
           (if (aj-fmt-nan-p fbits got) (aj-count :nan) (aj-bad way op w srcs want got "NIR's is a NaN")))
          ((and (member kind '(:fn :fn32 :fn16)) (not (aj-fmt-nan-p fbits got)) (<= (aj-ulps fbits got want) 2))
           (aj-count :fn))
          ((= got want) (aj-count :bits))
          (t (let ((why (funcall *explain* op w srcs want got)))
               (if why (aj-count why) (aj-bad way op w srcs want got "the values differ")))))))

(defun nir-fold (op w srcs want)
  (aj-count :folds)
  (pushnew op *aj-ops* :test #'string=)
  (let ((ways (funcall *ways-of* op w)))
    ;; an operation no way writes on a chip like the model is counted by name
    (unless ways (aj-bump op '*aj-unwritten*))
    (dolist (way ways)
      (aj-judge (first way) (second way) (third way) op w srcs want))))

(defun judge-report (label)
  "LABEL, then the counts: one line"
  (format t "~A: ~D folds of ~D NIR operations, ~D values judged ~
             (~{~A~^; ~}): ~D the same bits, ~D a NaN for a NaN, ~D values of functions the same or within two ~
             units in the last place, ~D poison and undefined here; ~D disagree~:{ (~A ~D)~}~%"
          label (judge-count :folds) (length *aj-ops*) (judge-count :values)
          (mapcar (lambda (c) (format nil "~A ~D" (car c) (cdr c))) *aj-ways*)
          (judge-count :bits) (judge-count :nan) (judge-count :fn) (judge-count :poison) (judge-count :bad)
          (mapcar (lambda (c) (list (car c) (cdr c))) *aj-bad-ops*)))
