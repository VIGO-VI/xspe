;;;; fcheck.lisp - the CDC 60-bit floating point on many operands, printed in a form [DTCYBER]'s float.c can be run on: the cross-check.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Each line: OP A B RESULT SHIFT (octal), OP f d r (sum, double, rounded:
;;;; 30 32 34), m D M (product, double, rounded: 40 42 41), q Q (quotient,
;;;; rounded: 44 45), n z (normalize, round normalize: 24 25), u (unpack:
;;;; 26), p (pack: 27, B the exponent). The operands are reproducible
;;;; (an LCG): normalized and unnormalized numbers of near and far
;;;; exponents of both signs, the zeros, the infinite and indefinite forms,
;;;; integers (exponent fields 0). The cross-check feeds the first three
;;;; columns to a harness linking DtCyber's float.c and shift.c (README.md,
;;;; "Cross-check") and compares the last two; the 6600's limits (F175 0)
;;;; here, the 175's in fcheck175.

(in-package :isa.cdc60)

(defvar *seed* 12345)
(defvar *f175* 0)

(defun rnd (n)
  (setq *seed* (mod (+ (* *seed* 6364136223846793005) 1442695040888963407) (ash 1 64)))
  (mod (ash *seed* -20) n))

(defun specials ()
  (list 0 +m60+ (ash #o3777 48) (ash #o4000 48) (ash #o1777 48) (ash #o6000 48)
        (ash #o7777 48) (logior (ash #o2000 48) (ash 1 47)) (logxor (logior (ash #o2000 48) (ash 1 47)) +m60+)
        1 5 (logxor 5 +m60+) (logior (ash #o3776 48) (ash 1 47)) (logior (ash 1 48) (ash 1 47))))

(defun operand ()
  (let ((k (rnd 10)))
    (cond ((< k 1) (nth (rnd (length (specials))) (specials)))
          ((< k 2) (rnd (ash 1 60)))
          ((< k 3) (rnd (ash 1 48)))
          (t (let* ((e (+ #o2000 (- (rnd 200) 100)))
                    (c (logior (if (< (rnd 4) 3) (ash 1 47) 0) (rnd (ash 1 47))))
                    (v (logior (ash e 48) c)))
               (if (= (rnd 2) 0) v (logxor v +m60+)))))))

(defun near (a)
  "an operand whose exponent is near A's"
  (let* ((s (f60-sign a)) (u (logxor a s))
         (e (min #o3776 (max 1 (+ (ldb (byte 12 48) u) (- (rnd 9) 4)))))
         (c (logior (ash 1 47) (rnd (ash 1 47))))
         (v (logior (ash e 48) c)))
    (if (= (rnd 2) 0) v (logxor v +m60+))))

(defun show (op a b r sh)
  (format t "~A ~20,'0O ~20,'0O ~20,'0O ~6,'0O~%" op a b r sh))

(defun run-fcheck (n)
  (dotimes (i n)
    (let* ((a (operand)) (b (if (< (rnd 3) 2) (near a) (operand))))
      (show "f" a b (cdc60-fadd a b 0 0 *f175*) 0)
      (show "d" a b (cdc60-fadd a b 0 1 *f175*) 0)
      (show "r" a b (cdc60-fadd a b 1 0 *f175*) 0)
      (show "m" a b (cdc60-fmul a b 0 0 *f175*) 0)
      (show "D" a b (cdc60-fmul a b 0 1 *f175*) 0)
      (show "M" a b (cdc60-fmul a b 1 0 *f175*) 0)
      (show "q" a b (cdc60-fdiv a b 0) 0)
      (show "Q" a b (cdc60-fdiv a b 1) 0)
      (multiple-value-bind (r s) (cdc60-normalize a 0) (show "n" a b r s))
      (multiple-value-bind (r s) (cdc60-normalize a 1) (show "z" a b r s))
      (multiple-value-bind (r s) (cdc60-unpack a) (show "u" a b r s))
      (show "p" a (ldb (byte 18 0) b) (cdc60-pack a (ldb (byte 18 0) b)) 0))))

(run-fcheck 300)
