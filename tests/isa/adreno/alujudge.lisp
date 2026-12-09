;;;; alujudge.lisp - ir3's ALU semantics (src/isa/adreno/alu.lisp), judged by NIR's constant folding.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; tests/isa/nirfold.c, linked with Mesa's own libnir ([MESAFD]), folds every NIR operation that Mesa's
;;;; ir3 compiler turns into ALU instructions (nirops.txt), on edge values and random ones, as turnip's shaders
;;;; are folded (32-bit denormals flushed; 16-bit ones too where the model flushes them), and writes the
;;;; NIR-FOLD forms below. Each is computed here through the instructions emit_alu writes for the operation,
;;;; in every way it writes it on a chip like the model (alumap.lisp's ALU-WAYS), and each way must give
;;;; NIR's value:
;;;;   the bits        an integer or a boolean; a float that is no NaN
;;;;   a NaN           where NIR's is one: which NaN an instruction gives is a device's read (NIR's is the
;;;;                   building machine's)
;;;;   a function      rcp, rsq, sqrt, log2, exp2, sin, cos: NIR's value is the C library's, the reference's
;;;;                   the core's, each the real function rounded: the same bits or two units in the last
;;;;                   place apart at most (counted together: how many are the same depends on the library)
;;;;   poison          NIR calls the result poison (a float converted outside the integer's range): the
;;;;                   semantics must say (undefined w) there, and nowhere else
;;;; Two operations are counted apart, each with its reason printed by alujudge-end.lisp: imadsh_mix16,
;;;; whose fold gives the third operand alone (README.md's erratum M-6; the value must be the low half of
;;;; the first operand times the high half of the second, shifted up 16, plus the third), and
;;;; fquantize2f16 on a model that keeps 16-bit denormals.
;;;; The judge itself is tests/isa/alujudge.lisp (shared with mali's); this file gives it adreno's hooks.
;;;; Every disagreement is printed where it is found.

(in-package :isa.adreno)

(defun aj-mode (fp32-flush f16-flush)
  "the folds were made as turnip runs shaders: 32-bit denormals flushed, 16-bit ones as the model has them"
  (unless (= fp32-flush 1)
    (error "the folds were made with 32-bit denormals kept (nirfold's FP32-FLUSH 0); turnip flushes them"))
  (unless (eq (= f16-flush 1) (ir3-f16-flushes-p))
    (error "the folds were made with 16-bit denormals ~:[kept~;flushed~] (nirfold's FP16-FLUSH ~D); the model ~(~A~) ~
            has them ~:[kept~;flushed~]" (= f16-flush 1) f16-flush (adreno-model) (ir3-f16-flushes-p))))

(defun aj-ways-of (op w)
  (mapcar (lambda (way) (list (first way) (second (alu-entry op (second way))) (alu-function op w (second way))))
          (alu-ways-of op)))

(defun aj-explain (op w srcs want got)
  (declare (ignore w))
  (cond ((string= op "imadsh_mix16")
         ;; NIR's fold: the third operand. The instruction's value: the product's middle term, added to it.
         (and (= want (third srcs))
              (= got (ldb (byte 32 0) (+ (ash (* (ldb (byte 16 0) (first srcs)) (ash (second srcs) -16)) 16)
                                         (third srcs))))
              :m6))
        ((and (string= op "fquantize2f16") (not (ir3-f16-flushes-p))
              (fsubnormal-p :f16 (fcvt :f16 :f32 :rne (fdaz :f32 (first srcs)))) (= (logand want #x7FFFFFFF) 0))
         :quantize)))

(setq nir-judge:*ways-of* #'aj-ways-of nir-judge:*mode* #'aj-mode nir-judge:*explain* #'aj-explain)
