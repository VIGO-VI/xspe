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
;;;;   (c16op NAME ENCODING MODELS TIME)

(in-package :isa.cdc16)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defvar *cdc16-ops* nil "((name encoding models time) ...)")
  (defparameter *cdc16-all* '(:cdc1700))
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
  (sls 0 11) (inp 2 11) (out 3 11) (ein 4 11) (iin 5 11) (spb 6 22) (cpb 7 22) (ina 9 11)
  (ena #xA 11) (nop #xB 11) (enq #xC 11) (inq #xD 11) (exi #xE 22))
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
