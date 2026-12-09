;;;; alujudge.lisp - the Mali ALU semantics (src/isa/mali/alu.lisp), judged by NIR's constant folding.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; tests/isa/nirfold.c, linked with Mesa's own libnir ([MESABI]), folds every NIR operation of nirops.txt
;;;; on edge values and random ones, in one of the denormal modes the model runs shaders in, and the shared
;;;; judge (tests/isa/alujudge.lisp) computes each through the ways alumap.lisp says Mesa writes it on the
;;;; model. The modes: Valhall's shader descriptor has PRESERVE_SUBNORMALS (folds made with nothing
;;;; flushed), DX11 (32-bit ones flushed) and ALWAYS (both) (panvk_vX_shader.c's shader_ftz_mode). Mesa
;;;; leaves Bifrost's clause header at flush_to_zero 0 (bifrost.h's BIFROST_FTZ_DISABLE): the G52 is judged
;;;; with nothing flushed.

(in-package :isa.mali)

(defun mali-aj-mode (fp32-flush fp16-flush)
  (let ((mode (cond ((and (= fp32-flush 0) (= fp16-flush 0)) 0)
                    ((and (= fp32-flush 1) (= fp16-flush 0)) 1)
                    ((and (= fp32-flush 1) (= fp16-flush 1)) 2)
                    (t (error "folds with 16-bit denormals flushed and 32-bit ones kept: Valhall has no such mode ~
                               (pan_compiler.c) and Mesa sets none on Bifrost")))))
    (when (and (bi-model-p) (/= mode 0))
      (error "the model ~(~A~) is Bifrost: Mesa leaves the clause header's flush_to_zero at 0, folds flushing ~
              denormals judge nothing it runs" (mali-model)))
    (setq *mali-judge-ftz* mode)))

(setq nir-judge:*ways-of* #'mali-alu-ways-of nir-judge:*mode* #'mali-aj-mode)
