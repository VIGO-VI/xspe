;;;; model.lisp - the models of CDC's 12-bit line: the 160, the 160-A and the peripheral processors of the 6000 series and the Cyber 170.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; One description serves the line. The 160 [CDC160PM] is the ancestor;
;;;; the 160-A [CDC160ARM] keeps its instruction word (a 6-bit function F
;;;; and a 6-bit E), its one's complement accumulator and its addressing
;;;; modes, and adds the two-word forms (E = 00), the storage banks and
;;;; the buffer channel; the peripheral processor (PP) of the 6000 series
;;;; [C6000HR] and of the Cyber 170 [C170HR] keeps the word, the modes and
;;;; the arithmetic, gives the accumulator 18 bits, and numbers the
;;;; functions again (the 160's LDN is 04, the PP's 14). As for the
;;;; PDP-11 and the 6502, each model is its own ISA of one state (CDC12):
;;;; every model file loaded is a model of the build (XSPE_CDC12_MODELS),
;;;; and DEFC12 (ops.lisp) defines an instruction once per model whose
;;;; encoding table has it.
;;;;
;;;; The properties a body reads (model-value, model-has, feature-case):
;;;;
;;;;   :line     :c160 (the 160 and the 160-A) or :pp (the PPs): which
;;;;             table of functions, which jumps and which I/O
;;;;   :awidth   the accumulator's bits: 12 (the 160s), 18 (the PPs)
;;;;   :wwidth   the bits of a word of memory: 12
;;;;   :banks    the storage banks of 4096 words: 1, or 8 (the 160-A: the
;;;;             bank controls r d i b, [CDC160ARM] "Storage control")
;;;;   :pstep    how P advances: :ones (the 160-A: "if P contains 7777,
;;;;             advancing it by 1 will change the number to 0001",
;;;;             [CDC160ARM] 1-3), :binary (the PPs: modulo 4096, [DTCYBER]
;;;;             pp.c PpIncrement *(unverified against the PP manuals)*)
;;;;   :channels the channel numbers a PP's d selects (0 to n - 1)
;;;;
;;;; and the features
;;;;
;;;;   :lsum      the 160's logical sum (03, 14-17); the 160-A has the
;;;;              selective complement there [CDC160ARM] A-1
;;;;   :two-word  the 160-A's forms with E = 00: memory (M), constant (C),
;;;;              specific (S)
;;;;   :nop-undef an undefined function code is a pass ([CDC160ARM] A-2
;;;;              note 2: "executed as if they were a NOP")
;;;;   :mxn       the Cyber 170 PP's 261x (monitor exchange jump) and 262x
;;;;              (to MA) [C170HR] table 4-11
;;;;   :nohang    a Cyber 170 PP's channel instruction with bit 5 of d set
;;;;              does not hang on an inactive or active channel ([C170HR]
;;;;              4-73, 4-74)
;;;;
;;;; Everything is chosen at transpile time: the generated C has one
;;;; function per model and instruction and tests no model at run time.

(in-package :isa.cdc12)

(define-model-family cdc12)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun cdc12-models ()
    "the build's models of the line, as keywords, in load order"
    (mapcar (lambda (m) (intern (symbol-name m) :keyword)) (family-models 'cdc12 :cpu)))

  (defun cdc12-model-isa (m)
    "the ISA symbol of model M (:pp6000 -> PP6000), as DEFISA names it"
    (model-isa-of m (intern (symbol-name m) :isa.cdc12)))

  (defun cdc12-model-prop (m key &optional (default nil defaultp))
    "model M's property KEY (DEFAULT, or an error, when it has none)"
    (let ((v (getf (find-model m) key :none)))
      (cond ((not (eq v :none)) v)
            (defaultp default)
            (t (error "the CDC 12-bit model ~(~A~) has no ~S" m key)))))

  (defun cdc12-model-has (m feature)
    (and (member feature (model-features m)) t))

  (defun cdc12-sym (m suffix)
    "the symbol M-SUFFIX in ISA.CDC12: a model's own function (pp6000-step)"
    (intern (concatenate 'string (symbol-name m) "-" (string suffix)) :isa.cdc12)))

(defmacro with-cdc12-model ((m) &body body)
  "BODY with model M's ISA (M a keyword) in scope"
  `(with-isa (,(cdc12-model-isa m)) ,@body))

;; a model's ISA: its DEFMODEL and its DEFISA in one form (model/<name>.lisp).
;; The instruction word is 24 bits: the word at P in bits 23-12, the word
;; at P + 1 in bits 11-0 (read whether the instruction has a second word
;; or not: a one-word encoding leaves bits 11-0 undecoded)
(defmacro defcdc12 (name &rest props)
  `(progn
     (defmodel ,name :family cdc12 ,@props)
     (defisa ,name :width 24 :endian :big :state cdc12
       :doc ,(format nil "CDC 12-bit line, the model ~(~A~)" name))))
