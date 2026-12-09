;;;; alu.lisp - the Mali ALU semantics (src/isa/mali/alu.lisp): what is described, the table against the ISA's tables, values no judge is needed for.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Prints every semantics (its sources' kinds, its modifiers, the fact it is written from) with the model's
;;;; instructions for it, and the problems MALI-ALU-CHECK finds in *MALI-ALU-ENCODINGS* against the model's
;;;; tables (none expected). Then values arithmetic fixes, through the ways alumap.lisp says Mesa writes an
;;;; operation, in each mode: the modifiers (abs, neg, swizzles and widens, clamp, round, not), the compares'
;;;; result types, the shifts' amounts, the flush, (undefined 32) where NIR has poison; and every way Mesa writes
;;;; an operation gives one value. NIR's constant folding judges the rest (alujudge.lisp, REGEN mode).

(in-package :isa.mali)

(format t "model ~(~A~), v~D (~:[Valhall~;Bifrost~])~%" (mali-model) (mali-arch) (bi-model-p))
(let ((n 0) (absent nil))
  (dolist (s (mali-sem-list))
    (incf n)
    (let ((on (mali-alu-on-model (msem-name s))))
      (unless on (push (msem-name s) absent))
      (format t "  ~A (~{~(~A~)~^ ~}~:[~;; ~:*~{~(~A~)~^ ~}~]) as ~:[none~;~:*~{~A~^ ~}~]: ~A~%" (msem-name s)
              (msem-srcs s) (msem-mods s) on (msem-fact s))))
  (format t "~D semantics; none on this model:~:[ none~;~:*~{ ~A~}~]~%" n (reverse absent)))
(let ((problems (mali-alu-check)))
  (dolist (p problems) (format t "  table problem: ~A~%" p))
  (format t "~D problems of the table against the model's ISA~%" (length problems))
  (when problems (error "*mali-alu-encodings* disagrees with the model's tables")))

;;; ---- values arithmetic fixes ----------------------------------------------------------------------------

(defvar *at-bad* 0)

(defun at-value (op w want &rest srcs)
  "every way the model writes OP at width W, on SRCS, gives WANT (:undefined: (undefined w))"
  (dolist (way (mali-alu-ways-of op w))
    (setq *undefined* 0)
    (let* ((v (funcall (third way) (first srcs) (or (second srcs) 0) (or (third srcs) 0)))
           (undef (/= *undefined* 0))
           (ok (if (eq want :undefined) undef (and (not undef) (= v want)))))
      (setq *undefined* 0)
      (unless ok (incf *at-bad*))
      (format t "  ~A at ~D bits of~{ ~X~} (~A, mode ~D): ~X~:[~; (undefined)~]~:[ WANTED ~X~;~]~%" op w srcs
              (first way) *mali-judge-ftz* v undef ok want))))

(dolist (mode (if (bi-model-p) '(0) '(0 1 2)))
  (setq *mali-judge-ftz* mode)
  (format t "flush-to-zero mode ~D~%" mode)
  (let ((f (lambda (flushed kept) (if (= mode 0) kept flushed))))
    ;; floats
    (at-value "fadd" 32 #xBF800000 #x3F800000 #xC0000000)           ; 1 + -2 = -1
    (at-value "fadd" 16 #xBC00 #x3C00 #xC000)
    (at-value "fneg" 32 #x80000000 #x00000000)                      ; +0 + -0 would be +0: neg then FADD x, -0
    (at-value "fneg" 32 (funcall f #x80000000 #x80000001) #x00000001)  ; a denormal: flushed, or kept
    (at-value "fneg" 16 #x8000 #x0000)                              ; -0 through the :h11 of bi_negzero
    (at-value "fabs" 16 (if (= mode 2) 0 1) #x8001)                 ; 16-bit denormals flushed in mode 2 only
    (at-value "fsat" 32 #x3F800000 #x40400000)                      ; 3 -> 1
    (at-value "fsat" 32 0 #x7FC00000)                               ; a NaN -> 0
    (at-value "fsat" 32 0 #x80000000)                               ; -0 -> +0
    (at-value "fsat_signed" 32 #xBF800000 #xC0400000)               ; -3 -> -1
    (at-value "fclamp_pos" 32 0 #xC0400000)
    (at-value "fmul" 32 #x80000000 #x80000000 #x3F800000)           ; -0 * 1 = -0 (FMA x, y, -0)
    (at-value "fmul" 32 #x00000000 #x80000000 #x80000000)           ; -0 * -0 = +0
    (at-value "ffma" 32 #x337FFFFE #x3F800001 #x3F7FFFFF #xBF800000) ; fused: 2^-24 - 2^-47 (unfused: 0)
    (at-value "fmin" 32 #x3F800000 #x7FC00000 #x3F800000)           ; a NaN gives the other
    (at-value "fmax" 32 #x00000000 #x80000000 #x00000000)           ; -0 < +0
    (at-value "flt_pan" 32 0 #x3F800000 #x7FC00000)
    (at-value "fneu_pan" 32 #xFFFFFFFF #x3F800000 #x7FC00000)       ; m1: every bit
    (at-value "fge_pan" 16 #xFFFF #x4000 #x4000)
    (at-value "ffloor" 32 #xC0000000 #xBFC00000)                    ; -1.5 -> -2
    (at-value "ffloor" 32 (funcall f #x80000000 #xBF800000) #x80000001)  ; a negative denormal: -0 flushed, -1 kept
    (at-value "fceil" 16 #x4000 #x3E00)                             ; 1.5 -> 2
    (at-value "fround_even" 32 #x40000000 #x40200000)               ; 2.5 -> 2
    (at-value "ftrunc" 32 #xBF800000 #xBFF00000)
    ;; integers
    (at-value "iadd" 32 0 #xFFFFFFFF 1)
    (at-value "iadd_sat" 32 #x7FFFFFFF #x7FFFFFFF 1)
    (at-value "uadd_sat" 16 #xFFFF #xFFFF 1)
    (at-value "isub_sat" 32 #x80000000 #x80000000 1)
    (at-value "usub_sat" 32 0 0 1)
    (at-value "ineg" 32 #x80000000 #x80000000)
    (at-value "imul" 32 #xFFFFFFFE #xFFFFFFFF 2)
    (at-value "imul" 16 #x0001 #xFFFF #xFFFF)
    (at-value "iabs" 32 #x80000000 #x80000000)
    (at-value "imin" 32 #xFFFFFFFF #xFFFFFFFF 1)
    (at-value "umin" 32 1 #xFFFFFFFF 1)
    (at-value "imax" 16 #x7FFF #x8000 #x7FFF)
    (at-value "ilt_pan" 32 #xFFFFFFFF #x80000000 0)
    (at-value "ult_pan" 32 0 #x80000000 0)
    (at-value "bcsel_pan" 32 #x22 #xFFFFFFFF #x22 #x33)
    (at-value "bcsel_pan" 32 #x33 0 #x22 #x33)
    (at-value "inot" 32 #xFFFF0000 #x0000FFFF)
    (at-value "ixor" 16 #x0FF0 #x00FF #x0F0F)
    (at-value "ishl" 32 #x80000000 1 31)
    (at-value "ishl" 32 2 1 33)                                     ; the amount's low 5 bits
    (at-value "ishr" 32 #xFFFFFFFF #x80000000 31)
    (at-value "ushr" 32 1 #x80000000 31)
    (at-value "b2i32" 1 1 1)
    ;; conversions
    (at-value "f2f32" 16 #x3F800000 #x3C00)
    (at-value "f2f32" 16 (if (= mode 2) 0 #x33800000) #x0001)       ; the smallest half: flushed in mode 2
    (at-value "f2f16_rtne" 32 #x3C00 #x3F801000)                    ; a tie: to even
    (at-value "f2f16_rtz" 32 #x7BFF #x7F7FFFFF)                     ; toward zero: the largest half
    (at-value "f2f16_rtne" 32 #x7C00 #x7F7FFFFF)                    ; to nearest: infinity
    (at-value "f2i32" 32 #xFFFFFFFE #xC0200000)                     ; -2.5 -> -2
    (at-value "f2i32" 32 :undefined #x7FC00000)                     ; a NaN: poison to NIR
    (at-value "f2u32" 32 :undefined #xBF800000)                     ; -1 to an unsigned integer
    (at-value "f2i32" 16 #xFFFFFFFE #xC100)                         ; -2.5 as a half
    (at-value "i2f32" 32 #x4B800000 #x01000001)                     ; 2^24 + 1: a tie, to even
    (at-value "u2f32" 32 #x4F800000 #xFFFFFFFF)
    (at-value "i2i32" 16 #xFFFF8000 #x8000)
    (at-value "u2u32" 16 #x00008000 #x8000)
    (at-value "i2i16" 32 #x5678 #x12345678)))

(format t "~D values not as wanted~%" *at-bad*)
(when (> *at-bad* 0) (error "~D values not as wanted" *at-bad*))
