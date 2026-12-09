;;;; ops.lisp - the CDC 60-bit CP's instruction codes per model, from [C170HR]'s descriptions, and DEFC60, an instruction instantiated per model.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The codes are typed from [C170HR] section 4 ("CP instruction
;;;; descriptions", 4-6 to 4-27) and their lengths checked against
;;;; [DTCYBER] cpu.c decodeCpuOpcode and cpOp01Length. The instruction is
;;;; 30 bits, MSB first: fm (6), i, j, k (3 each) for a 15-bit instruction,
;;;; whose low 15 bits are undecoded; fm, i, j and K (the field q, 18
;;;; bits) for a 30-bit one. jk is j and k as one 6-bit count.
;;;;
;;;;   (c60op NAME CODE SHAPE MODELS TIME)
;;;;
;;;; Names are COMPASS's where one is a name here (RJ, JP, BX ...); the
;;;; branches on X and B take a J (JZR for ZR, JEQ for EQ ...), the forms of
;;;; one mnemonic a suffix (BXAND for BXi Xj*Xk, SA-BK for SAi Bj+K), 014 and
;;;; 015 are RXE and WXE (34 is RX), 465 DMV (42 is DM).
;;;;
;;;; CODE the octal fm, or (fm i) for the codes of three digits (013); SHAPE one of
;;;; :ijk :ij :ik :jk :ijq :iq :jq :q :none :ijk-word (the CMU's direct
;;;; forms: 15 bits here, the rest of the word read from the state);
;;;; MODELS :all or a list; TIME the 6600's in minor cycles of 100 ns, from
;;;; the functional units' times [C6000HR] *(unverified: the manual's
;;;; timing table not read; the commonly cited 6600 unit times)*.

(in-package :isa.cdc60)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defvar *cdc60-ops* nil "((name encoding models time parcels) ...), the last defined first")

  (defun c60-bits (v n) (format nil "~v,'0B" n v))

  (defun c60-encoding (code shape)
    "the 30-bit encoding string and its parcels (1 or 2)"
    (let* ((three (consp code))
           (head (if three
                     (concatenate 'string (c60-bits (first code) 6) " " (c60-bits (second code) 3))
                     (c60-bits code 6)))
           (rest (ecase shape
                   (:ijk "i:3 j:3 k:3")
                   (:ij "i:3 j:3 ---")
                   (:ik "i:3 --- k:3")
                   (:i "i:3 ------")
                   (:jk (if three "j:3 k:3" "i:3 jk:6"))
                   (:j (if three "j:3 ---" (error "c60-encoding: :j needs a 3-digit code")))
                   (:k "--- k:3")
                   (:none (if three "------" "---------"))
                   (:ijq "i:3 j:3 q:18")
                   (:iq "i:3 --- q:18")
                   (:jq (if three "j:3 q:18" "--- j:3 q:18"))
                   (:q (if three "--- q:18" "--- --- q:18"))))
           (long (member shape '(:ijq :iq :jq :q))))
      (values (concatenate 'string head " " rest (if long "" " ---------------"))
              (if long 2 1))))

  (defun cdc60-encodings (&optional m)
    (remove-if-not (lambda (e) (or (null m) (member m (third e)))) (reverse *cdc60-ops*)))

  (defun cdc60-entry (name m)
    (find-if (lambda (e) (and (eq (first e) name) (member m (third e)))) *cdc60-ops*))

  (defun cdc60-encoding (name m) (second (cdc60-entry name m)))
  (defun cdc60-parcels (name m) (fifth (cdc60-entry name m)))
  (defun cdc60-cycles (name m) (fourth (cdc60-entry name m)))

  (defparameter *cdc60-all* '(:cdc6600 :cdc7600 :cyber173 :cyber175 :cyber865)))

(defmacro c60op (name code shape models time)
  (multiple-value-bind (enc parcels) (c60-encoding code shape)
    `(eval-when (:compile-toplevel :load-toplevel :execute)
       (push (list ',name ,enc ',(if (eq models :all) *cdc60-all* models) ,time ,parcels) *cdc60-ops*)
       ',name)))

(defmacro c60ops (models &rest rows)
  `(progn ,@(mapcar (lambda (r) `(c60op ,(first r) ,(second r) ,(third r) ,models ,(fourth r))) rows)))

;;; ---- branch unit: 00-07 ------------------------------------------------------------

(c60ops :all
  (ps #o00 :none 1)
  (rj (#o01 0) :q 14)
  (jp #o02 :iq 14)
  (jzr (#o03 0) :jq 9) (jnz (#o03 1) :jq 9) (jpl (#o03 2) :jq 9) (jng (#o03 3) :jq 9)
  (jir (#o03 4) :jq 9) (jor (#o03 5) :jq 9) (jdf (#o03 6) :jq 9) (jid (#o03 7) :jq 9)
  (jeq #o04 :ijq 8) (jne #o05 :ijq 8) (jge #o06 :ijq 8) (jlt #o07 :ijq 8))

;; the extended memory and exchange instructions: 011 RL and 012 WL (block
;; copies), 013 XJ, 014 RX and 015 WX (one word), 016 RC (the clock)
(c60ops :all (rl (#o01 1) :jq 0) (wl (#o01 2) :jq 0))
(c60ops (:cdc6600 :cyber173 :cyber175 :cyber865 :cdc7600) (xj (#o01 3) :jq 0))
(c60ops (:cdc7600 :cyber865) (rxe (#o01 4) :jk 0) (wxe (#o01 5) :jk 0))
(c60ops (:cyber865) (rc (#o01 6) :j 0))

;;; ---- boolean unit: 10-17 ------------------------------------------------------------

(c60ops :all
  (bx #o10 :ij 3) (bxand #o11 :ijk 3) (bxor #o12 :ijk 3) (bxxor #o13 :ijk 3)
  (bxnot #o14 :ik 3) (bxandn #o15 :ijk 3) (bxorn #o16 :ijk 3) (bxxorn #o17 :ijk 3))

;;; ---- shift unit: 20-27, 43 ----------------------------------------------------------

(c60ops :all
  (lx #o20 :jk 3) (ax #o21 :jk 3) (lxb #o22 :ijk 4) (axb #o23 :ijk 4)
  (nx #o24 :ijk 4) (zx #o25 :ijk 4) (ux #o26 :ijk 3) (px #o27 :ijk 3)
  (mx #o43 :jk 3))

;;; ---- add units: 30-37 ---------------------------------------------------------------

(c60ops :all
  (fx #o30 :ijk 4) (fxs #o31 :ijk 4) (dx #o32 :ijk 4) (dxs #o33 :ijk 4)
  (rx #o34 :ijk 4) (rxs #o35 :ijk 4) (ix #o36 :ijk 3) (ixs #o37 :ijk 3))

;;; ---- multiply, divide: 40-47 --------------------------------------------------------

(c60ops :all
  (fm #o40 :ijk 10) (rm #o41 :ijk 10) (dm #o42 :ijk 10)
  (fd #o44 :ijk 29) (rd #o45 :ijk 29)
  (no #o46 :ijk 1) (cx #o47 :ik 8))

;; the CMU, 464-467: IM (30 bits) and the direct forms, whose descriptor is
;; the rest of the word ([C170HR] 4-26, 4-27)
(c60ops (:cyber173) (im (#o46 4) :jq 0) (dmv (#o46 5) :none 0) (cc (#o46 6) :none 0) (cu (#o46 7) :none 0))
;; without a CMU, 464-467 are an error exit ([DTCYBER] cpu.c cpOp46)
(eval-when (:compile-toplevel :load-toplevel :execute)
  (push (list 'nocmu "100110 1-- --- --- ---------------" '(:cdc6600 :cdc7600 :cyber175 :cyber865) 1 1)
        *cdc60-ops*))

;;; ---- increment units: 50-77 ---------------------------------------------------------

(c60ops :all
  (sa-ak #o50 :ijq 3) (sa-bk #o51 :ijq 3) (sa-xk #o52 :ijq 3) (sa-xb #o53 :ijk 3)
  (sa-ab #o54 :ijk 3) (sa-amb #o55 :ijk 3) (sa-bb #o56 :ijk 3) (sa-bmb #o57 :ijk 3)
  (sb-ak #o60 :ijq 3) (sb-bk #o61 :ijq 3) (sb-xk #o62 :ijq 3) (sb-xb #o63 :ijk 3)
  (sb-ab #o64 :ijk 3) (sb-amb #o65 :ijk 3) (sb-bb #o66 :ijk 3) (sb-bmb #o67 :ijk 3)
  (sx-ak #o70 :ijq 3) (sx-bk #o71 :ijq 3) (sx-xk #o72 :ijq 3) (sx-xb #o73 :ijk 3)
  (sx-ab #o74 :ijk 3) (sx-amb #o75 :ijk 3) (sx-bb #o76 :ijk 3) (sx-bmb #o77 :ijk 3))

;;; ---- DEFC60 ------------------------------------------------------------------------

;; (defc60 NAME options... body): NAME's semantics for every model whose
;; table has it, a DEFINSN of the model's ISA, BODY in a block C60-SEM
(defmacro defc60 (name &rest options-and-body)
  (let ((opts nil) (body options-and-body))
    (loop while (and (consp (car body)) (keywordp (caar body)))
          do (push (pop body) opts))
    (setq opts (nreverse opts))
    (unless (find name *cdc60-ops* :key #'first)
      (error "DEFC60 ~S: no such code in ops.lisp" name))
    `(progn
       ,@(loop for m in (cdc60-models)
               for e = (cdc60-entry name m)
               when e
                 collect `(definsn ,(cdc60-model-isa m) ,name ,(second e) ,@opts
                            (block c60-sem ,@body 0)))
       ',name)))
