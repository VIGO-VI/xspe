;;;; mac16.lisp - the Xtensa MAC16 Option: 16-bit multiplies into the 40-bit accumulator, with parallel loads of m0-m3.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; [XTISA] 4.3.7, the pages UMUL.AA.*, MUL.*, MULA.*, MULS.*, LDINC and
;;;; LDDEC of chapter 6, and the tables 7-221 to 7-231 (op0 = 4).
;;;;
;;;; An instruction multiplies half of its first operand m1 by half of its
;;;; second m2: bit 0 of "half" takes m1's bits 31..16 (else 15..0), bit 1
;;;; m2's ("MUL.AA.HL - for (half=1)": H names m1, L m2). The operands are
;;;; an AR (A) or a MAC16 register (D): as the first operand mx, MR[0 || x]
;;;; (m0 or m1); as the second my, MR[1 || y] (m2 or m3). The 40-bit
;;;; accumulator ACC is ACCHI[7:0] || ACCLO (state.lisp):
;;;;
;;;;   UMUL   ACC <- (0^24 || m1) * (0^24 || m2)
;;;;   MUL    ACC <- m1 * m2, signed, sign-extended to 40 bits
;;;;   MULA   ACC <- ACC + m1 * m2
;;;;   MULS   ACC <- ACC - m1 * m2
;;;;
;;;; ACCHI keeps bits 39..32 sign-extended to 32 bits, as RSR.ACCHI reads
;;;; them ([QEMUXT] translate.c, translate_mac16).
;;;;
;;;; The .LDINC and .LDDEC forms also load MR[w] from AR[s] + 4 (- 4) and
;;;; write that address back to AR[s]; mx is read before the load writes
;;;; mw ("the instruction uses the contents of mx as the source operand
;;;; prior to loading mx" [XTISA] 6, MULA.DA.*.LDINC). The load is done
;;;; first in the body, so that an exception it raises writes nothing.

(in-package :isa.xtensa)

;; the 40-bit accumulator, and its write
(defmacro acc40 () `(logior (ash (wrap 8 (reg acchi)) 32) (reg acclo)))
(defmacro set-acc40 (v)
  (let ((a (gensym "A")))
    `(let ((,a (wrap 40 ,v)))
       (set-reg acclo (wrap 32 ,a))
       (set-reg acchi (wrap 32 (sext 8 (ash ,a -32)))))))

;; the half of V that bit HI (0 or 1) names
(defmacro half16 (v hi) (if (= hi 1) `(bit-field ,v 16 16) `(wrap 16 ,v)))

;; ACC <- OP applied to M1's and M2's halves
(defmacro mac16-op (op half m1 m2)
  (let ((a `(half16 ,m1 ,(logand half 1))) (b `(half16 ,m2 ,(ash half -1))))
    (ecase op
      (:umul `(set-acc40 (* ,a ,b)))
      (:mul `(set-acc40 (* (sext 16 ,a) (sext 16 ,b))))
      (:mula `(set-acc40 (+ (acc40) (* (sext 16 ,a) (sext 16 ,b)))))
      (:muls `(set-acc40 (- (acc40) (* (sext 16 ,a) (sext 16 ,b))))))))

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defparameter *mac16-ops* '((:umul 0) (:mul 1) (:mula 2) (:muls 3)))
  (defparameter *mac16-halves* '("LL" "HL" "LH" "HH"))

  ;; each kind: its op2, its operands' r, s and t units, the forms of m1
  ;; and m2, the assembler's operands, the AR fields
  (defparameter *mac16-kinds*
    '((:aa 7 0 ss tt (reg ar ss) (reg ar tt) (ss tt) (ss tt))
      (:ad 3 0 ss ((0 1) (y 1) (0 2)) (reg ar ss) (reg m (+ 2 y)) (ss (:my y)) (ss))
      (:da 6 ((0 1) (x 1) (0 2)) 0 tt (reg m x) (reg ar tt) ((:mx x) tt) (tt))
      (:dd 2 ((0 1) (x 1) (0 2)) 0 ((0 1) (y 1) (0 2)) (reg m x) (reg m (+ 2 y)) ((:mx x) (:my y)) ())))

  ;; the load forms: kind, op2 for LDINC and LDDEC, the t unit, m2, the
  ;; assembler's last operand, the AR fields
  (defparameter *mac16-loads*
    '((:da 4 5 tt (reg ar tt) tt (ss tt))
      (:dd 0 1 ((0 1) (y 1) (0 2)) (reg m (+ 2 y)) (:my y) (ss))))

  (defun mac16-name (&rest parts)
    (intern (format nil "~{~A~^.~}" (mapcar #'string-upcase parts)) :isa.xtensa)))

(defmacro def-mac16 ()
  `(progn
     ,@(loop for (kind op2 r s tu m1 m2 asm ars) in *mac16-kinds*
             append (loop for (op opn) in *mac16-ops*
                          unless (and (eq op :umul) (not (eq kind :aa)))
                            append (loop for half below 4
                                         for name = (mac16-name op kind (nth half *mac16-halves*))
                                         collect `(defxt ,name (:rrr ,op2 ,(+ (* 4 opn) half) ,r ,s ,tu 4)
                                                    (:asm ,(string-downcase (symbol-name name)) ,@asm)
                                                    (:doc ,(format nil "~A ~(~A~) (MAC16)" name op))
                                                    (:feature :mac16) (:ar ,@ars)
                                                    (mac16-op ,op ,half ,m1 ,m2)))))
     ,@(loop for (kind inc dec tu m2 asm2 ars) in *mac16-loads*
             append (loop for (suffix op2 delta) in `(("LDINC" ,inc 4) ("LDDEC" ,dec -4))
                          append (loop for half below 4
                                       for name = (mac16-name :mula kind (nth half *mac16-halves*) suffix)
                                       collect `(defxt ,name (:rrr ,op2 ,(+ 8 half) ((0 1) (x 1) (w 2)) ss ,tu 4)
                                                  (:asm ,(string-downcase (symbol-name name)) (:mw w) ss (:mx x) ,asm2)
                                                  (:doc ,(format nil "~A: MULA and a load of mw (MAC16)" name))
                                                  (:feature :mac16) (:ar ,@ars)
                                                  (let ((v (wrap 32 (+ (reg ar ss) ,delta))))
                                                    (with-ea (a 32 v)
                                                      (let ((d (mem 32 a)))
                                                        (mac16-op :mula ,half (reg m x) ,m2)
                                                        (set-reg m w d)
                                                        (set-reg ar ss v))))))))))

(def-mac16)

;; LDINC and LDDEC mw, as
(defxt ldinc (:rrr 8 0 ((0 2) (w 2)) ss 0 4) (:asm "ldinc" (:mw w) ss) (:doc "LDINC mw, as") (:feature :mac16)
  (:ar ss)
  (let ((v (wrap 32 (+ (reg ar ss) 4))))
    (with-ea (a 32 v)
      (set-reg m w (mem 32 a))
      (set-reg ar ss v))))
(defxt lddec (:rrr 9 0 ((0 2) (w 2)) ss 0 4) (:asm "lddec" (:mw w) ss) (:doc "LDDEC mw, as") (:feature :mac16)
  (:ar ss)
  (let ((v (wrap 32 (- (reg ar ss) 4))))
    (with-ea (a 32 v)
      (set-reg m w (mem 32 a))
      (set-reg ar ss v))))
