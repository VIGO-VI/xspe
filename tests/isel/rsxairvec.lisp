;; SPDX-License-Identifier: GPL-3.0-or-later
;; The AIR translator's vector functions (DEFVECs: src/isa/rsx/vp.lisp's and fp.lisp's operand
;; values, src/core/shade.lisp's masked and conditional write; src/isel/guest-rsx.lisp's
;; RSX-AIR-VEC-* plans): each function's cover and its value against the function, on every
;; choice and on special and random vectors

(in-package :isel)

(setq *print-pretty* nil)

;; *SEED* is tile.lisp's (isel, loaded first: a DEFVAR here never set it), so these samples continue its sequence
(defun rnd32 ()
  (setq *seed* (ldb (byte 64 0) (+ (* *seed* 6364136223846793005) 1442695040888963407)))
  (ldb (byte 32 16) *seed*))

(defparameter *lane-specials*
  '(#x00000000 #x80000000 #x3F800000 #xBF800000 #x7F800000 #xFF800000 #x7FC00000 #x00000001 #x80000001
    #x477FE000 #x47800000 #x3F000000 #xC0000000)
  "zeros, ones, infinities, a NaN, denormals, the f16 bounds, 1/2, -2")

(defun rnd-vec ()
  (flet ((one () (if (= (mod (rnd32) 3) 0) (nth (mod (rnd32) (length *lane-specials*)) *lane-specials*) (rnd32))))
    (vec4-bits (one) (one) (one) (one))))

(defun same-vec (a b)
  "the same vector: each lane equal bits, or both NaNs"
  (dotimes (k 4 t)
    (let ((x (lane 32 a k)) (y (lane 32 b k)))
      (unless (or (= x y) (and (fnan-p :f32 x) (fnan-p :f32 y))) (return nil)))))

;;; 1. each vector function's cover computes it, on every choice
(defun choices (ranges)
  (if (null ranges)
      (list nil)
      (loop for v in (cdr (first ranges)) append (mapcar (lambda (c) (cons v c)) (choices (rest ranges))))))

(defparameter *sels* '(#b11100100 #b00000000 #b11111111 #b00011011 #b10010011 #b01001110))

(defparameter *vec-choices*
  `((isa.rsx::vp-operand-value (isa.rsx::sel ,@*sels*) (isa.rsx::abs 0 1) (isa.rsx::neg 0 1))
    (isa.rsx::fp-operand-value (isa.rsx::sel ,@*sels*) (isa.rsx::prec 0 1 2 3 4 5) (isa.rsx::abs 0 1)
                               (isa.rsx::neg 0 1))
    (core::shade-write-merge (core::mask 0 1 5 10 15) (core::csel #b11100100 #b00011011)
                             (core::code 0 1 2 3 4 5 6 7) (core::condp 0 1))))

(dolist (entry *vec-choices*)
  (destructuring-bind (name &rest ranges) entry
    (multiple-value-bind (cost plan params) (rsx-air-vec-plan name)
      (let ((vecs (mapcar #'first (remove-if-not (lambda (p) (eq (second p) 'vec4)) params))) (cases 0) (bad nil))
        (dolist (c (choices ranges))
          (dotimes (r 6)
            (let* ((vv (mapcar (lambda (v) (list v (rnd-vec))) vecs))
                   (bindings (append vv (mapcar #'list (mapcar #'first ranges) c)))
                   (args (mapcar (lambda (p) (second (assoc (first p) bindings))) params))
                   (want (apply (symbol-function name) args))
                   (got (rsx-air-vec-value plan bindings)))
              (incf cases)
              (unless (or bad (same-vec want got)) (setq bad (list c want got))))))
        (format t "~(~A~): cost ~D, ~D choices x vectors, the cover computes it on all~:[~;~:*, but not at ~S~]~%"
                name cost cases bad)))))
