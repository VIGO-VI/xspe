;;;; ops.lisp - the CDC 1700's instruction codes and times, and DEFC16, an instruction instantiated per model.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; [C1700RM] section 3 (formats, 3-3 to 3-19) and appendix A (times, in
;;;; microseconds; here tenths). The instruction word of DEFINSN is the
;;;; three words at P, P + 1 and P + 2, P's in bits 47-32, MSB first:
;;;;
;;;;   storage reference  F (4, 1-F), r i q x (the address mode), delta d
;;;;                      (8); the second word wi:1 w:15, used when d is 0
;;;;   register reference F 0, F1 (4), delta d (8)
;;;;   skip               F 0, F1 1, F2 (4), the skip count sk (4)
;;;;   interregister      F 0, F1 8, LP XR (2), the origins: A (1), Q and
;;;;                      M (2); the destinations A, Q, M (3): one
;;;;                      instruction per destination set
;;;;   shift              F 0, F1 F, left, A, Q (3 bits), the count k (5)
;;;;
;;;;
;;;; The Cyber 18 ([CY18HR] 4-10 to 4-21) gives meaning to the register
;;;; reference codes with a delta: F1 0 the enhanced skips, 4 the enhanced
;;;; storage reference (a second word F4 F5 delta, a third with delta 0),
;;;; 5 the field reference, 6 decrement and repeat, 7 the enhanced
;;;; interregister, B the miscellaneous instructions. Its SLS, EIN, IIN,
;;;; SPB, CPB and NOP are the codes with delta 0. Times: [CY18HR] appendix
;;;; C where its text is read; the basic set keeps the 1700's
;;;; *(unverified: the Cyber 18's are faster)*.
;;;;
;;;;   (c16op NAME ENCODING MODELS TIME)

(in-package :isa.cdc16)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defvar *cdc16-ops* nil "((name encoding models time) ...)")
  (defparameter *cdc16-all* '(:cdc1700 :cy18))
  (defun cdc16-encodings (&optional m)
    (remove-if-not (lambda (e) (or (null m) (member m (third e)))) (reverse *cdc16-ops*)))
  (defun cdc16-entry (name m)
    (find-if (lambda (e) (and (eq (first e) name) (member m (third e)))) *cdc16-ops*))
  (defun cdc16-encoding (name m) (second (cdc16-entry name m)))
  (defun cdc16-cycles (name m) (fourth (cdc16-entry name m)))
  (defun c16-bits (v n) (format nil "~v,'0B" n v))
  (defparameter *c16-rest-32* "-------------------------------- ")
  (defun c16-storage (f) (format nil "~A r:1 i:1 q:1 x:1 d:8 wi:1 w:15 ----------------" (c16-bits f 4)))
  (defun c16-register (f1) (format nil "0000 ~A d:8 ~A" (c16-bits f1 4) *c16-rest-32*))
  (defun c16-register0 (f1) (format nil "0000 ~A 00000000 ~A" (c16-bits f1 4) *c16-rest-32*))
  ;; the Cyber 18's
  (defun c16-enh (f45) (format nil "0000 0100 r:1 i:1 ra:3 rb:3 ~A d:8 w:16" (c16-bits f45 8)))
  (defun c16-enh0 (f45) (format nil "0000 0100 r:1 i:1 ra:3 000 ~A d:8 w:16" (c16-bits f45 8)))
  (defun c16-field (f3a) (format nil "0000 0101 r:1 i:1 ra:3 ~A fs:4 fl:4 d:8 w:16" (c16-bits f3a 3)))
  (defun c16-eskip (f2) (format nil "0000 0000 ~A sk:4 ~A" (c16-bits f2 4) *c16-rest-32*))
  (defun c16-drp (z) (declare (ignore z)) (format nil "0000 0110 ra:3 0 sk:4 ~A" *c16-rest-32*))
  (defun c16-xfr (f2a) (format nil "0000 0111 ra:3 ~A rb:3 ~A" (c16-bits f2a 2) *c16-rest-32*))
  (defun c16-misc0 (f3) (format nil "0000 1011 0000 ~A ~A" (c16-bits f3 4) *c16-rest-32*))
  (defun c16-miscr (f3) (format nil "0000 1011 ra:3 0 ~A ~A" (c16-bits f3 4) *c16-rest-32*))
  ;; the words of the instruction whose first two words are W1 W2: 1, 2,
  ;; or 3 (ENH: the Cyber 18's enhanced instructions)
  (defun cdc16-length (enh w1 w2)
    (let ((f (ldb (byte 4 12) w1)) (f1 (ldb (byte 4 8) w1)) (lo (ldb (byte 8 0) w1)))
      (cond ((/= f 0) (if (= lo 0) 2 1))
            ((= enh 0) 1)
            ((and (or (= f1 4) (= f1 5)) (/= lo 0)) (if (= (ldb (byte 8 0) w2) 0) 3 2))
            ((and (= f1 11) (or (= lo 2) (= lo 3))) 2)
            (t 1))))
  (defun c16-skip (f2) (format nil "0000 0001 ~A sk:4 ~A" (c16-bits f2 4) *c16-rest-32*))
  (defun c16-ireg (dst) (format nil "0000 1000 lp:1 xr:1 oa:1 oq:1 om:1 ~A ~A" (c16-bits dst 3) *c16-rest-32*))
  (defun c16-shift (lr) (format nil "0000 1111 ~A k:5 ~A" (c16-bits lr 3) *c16-rest-32*)))

(defmacro c16op (name encoding models time)
  `(eval-when (:compile-toplevel :load-toplevel :execute)
     (push (list ',name ,encoding ',(if (eq models :all) *cdc16-all* models) ,time) *cdc16-ops*)
     ',name))

(defmacro c16ops (models kind &rest rows)
  `(progn ,@(mapcar (lambda (r) `(c16op ,(first r) (,kind ,(second r)) ,models ,(third r))) rows)))

;; storage reference (F 1-F): 2.2 us, RAO 3.3, MUI 7.0, DVI 9.0, JMP 1.1
(c16ops :all c16-storage
  (jmp 1 11) (mui 2 70) (dvi 3 90) (stq 4 22) (rtj 5 22) (sta 6 22) (spa 7 22) (add 8 22)
  (sub 9 22) (and #xA 22) (eor #xB 22) (lda #xC 22) (rao #xD 33) (ldq #xE 22) (adq #xF 22))
;; register reference (F 0): 1.1 us, EXI, SPB, CPB 2.2; INP, OUT 1.1 to 10
(c16ops :all c16-register
  (inp 2 11) (out 3 11) (ina 9 11) (ena #xA 11) (enq #xC 11) (inq #xD 11) (exi #xE 22))
(c16ops (:cdc1700) c16-register
  (sls 0 11) (ein 4 11) (iin 5 11) (spb 6 22) (cpb 7 22) (nop #xB 11))
(c16ops (:cy18) c16-register0
  (sls 0 13) (ein 4 14) (iin 5 14) (spb 6 17) (cpb 7 17) (nop #xB 12))
;; skips (F 0, F1 1): 1.1 us
(c16ops :all c16-skip
  (saz 0 11) (san 1 11) (sap 2 11) (sam 3 11) (sqz 4 11) (sqn 5 11) (sqp 6 11) (sqm 7 11)
  (sws 8 11) (swn 9 11) (sov #xA 11) (sno #xB 11) (spe #xC 11) (snp #xD 11) (spf #xE 11) (snf #xF 11))
;; interregister (F 0, F1 8), by the destinations A Q M: 1.1 us
(c16ops :all c16-ireg
  (irn 0 11) (irm 1 11) (irq 2 11) (irqm 3 11) (ira 4 11) (iram 5 11) (iraq 6 11) (iraqm 7 11))
;; shifts (F 0, F1 F), bits 7-5 left, A, Q: 1.1 us and 0.2 a place
(c16ops :all c16-shift
  (qrs 1 11) (ars 2 11) (lrs 3 11) (qls 5 11) (als 6 11) (lls 7 11))

;; the Cyber 18's enhanced storage reference (F4 F5 in hex, [CY18HR] table
;; 4-9); SJE is SJ with Rb 0. Times: appendix C, those not read *(unverified)*
;; as the like instruction's
(c16ops (:cy18) c16-enh0 (sje #x50 45))
(c16ops (:cy18) c16-enh
  (sjr #x50 47) (arr #x80 54) (sbr #x90 55) (anr #xA0 54) (amr #xA1 57) (lrr #xC0 54)
  (srr #xC1 54) (lca #xC2 58) (sca #xC3 58) (orr #xD0 54) (omr #xD1 57) (cre #xE0 54)
  (cce #xE2 61))
;; field reference (F3a, table 4-10)
(c16ops (:cy18) c16-field
  (sfz 2 59) (sfn 3 59) (lfa 4 62) (sfa 5 72) (clf 6 66) (sef 7 66))
;; enhanced skips (F2, table 4-11): the register R4, R1, R2, R3 by bits 3-2,
;; the condition Z N P M by bits 1-0
(c16ops (:cy18) c16-eskip
  (s4z 0 12) (s4n 1 12) (s4p 2 12) (s4m 3 12) (s1z 4 12) (s1n 5 12) (s1p 6 12) (s1m 7 12)
  (s2z 8 12) (s2n 9 12) (s2p #xA 12) (s2m #xB 12) (s3z #xC 12) (s3n #xD 12) (s3p #xE 12) (s3m #xF 12))
;; decrement and repeat, the enhanced interregister (XFR: F2a 0)
(c16ops (:cy18) c16-drp (drp 0 15))
(c16ops (:cy18) c16-xfr (xfr 0 12))
;; miscellaneous (F3, table 4-12): with Ra 0, and with a register Ra
(c16ops (:cy18) c16-misc0
  (lmm 1 24) (lrg 2 138) (srg 3 138) (sio 4 22) (sps 5 39) (dmi 6 22) (cbp 7 22) (gpe 8 39)
  (gpo 9 39) (asc #xA 29) (apm #xB 22) (pm0 #xC 22) (pm1 #xD 22))
(c16ops (:cy18) c16-miscr
  (lub 0 22) (llb 1 22) (ems 2 22) (wpr 3 22) (rpr 4 22) (ecc 5 22))

;; (defc16 NAME options... body): NAME's semantics for every model whose table has it
(defmacro defc16 (name &rest options-and-body)
  (let ((opts nil) (body options-and-body))
    (loop while (and (consp (car body)) (keywordp (caar body)))
          do (push (pop body) opts))
    (setq opts (nreverse opts))
    (unless (find name *cdc16-ops* :key #'first)
      (error "DEFC16 ~S: no such code in ops.lisp" name))
    `(progn
       ,@(loop for m in (cdc16-models)
               for e = (cdc16-entry name m)
               when e
                 collect `(definsn ,(cdc16-model-isa m) ,name ,(second e) ,@opts
                            (block c16-sem ,@body 0)))
       ',name)))
