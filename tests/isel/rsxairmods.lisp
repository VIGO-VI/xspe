;;;; rsxairmods.lisp - the RSX AIR translator applies source and result modifiers (isel_rsxairmods).
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :isel)

(let* ((rs (make-rsx-air-shade))
       (prog (make-array 2176 :element-type '(unsigned-byte 32) :initial-element 0))
       (insn (isa.rsx::vp-assemble :vec 'isa.rsx::vmul :vres t :dst 0
                                   :src0 (isa.rsx::vp-src-bits :input 0 :swz "wzyx" :neg t)
                                   :src1 (isa.rsx::vp-src-bits :temp 0)
                                   :abs0 t :cct t :cond 1 :end t)))
  (dotimes (k 4)
    (setf (aref prog k) (ldb (byte 32 (* 32 (- 3 k))) insn)))
  (setf (rsr-harness rs) 1 (rsk-output-mask (rsr-key rs)) #xFFFFFFFF)
  (let* ((n (rsx-air-vp-translate rs prog 0))
         (failed (isa.air::ais-failed (rsr-sh rs))))
    (format t "rsxairmods: vertex module ~D bytes, failures ~D, failed ~D~%"
            n (rsr-failures rs) failed)
    (when (or (= n 0) (/= (rsr-failures rs) 0) (/= failed 0))
      (error "rsxairmods: the modified vertex program did not translate"))))

(let* ((rs (make-rsx-air-shade))
       (address #x1000)
       (words (isa.rsx::fp-memory-words
               (list (isa.rsx::fp-assemble 'isa.rsx::mul :dst 0 :mask "xy"
                                           :src0 (isa.rsx::fp-src-bits :input 1 :swz "wzyx" :neg t)
                                           :src1 (isa.rsx::fp-src-bits :input 0)
                                           :abs0 t :p0 2 :scale 1 :prec 2 :sat t
                                           :setcc t :ccm 0 :cond "eq" :end t)))))
  (loop for w in words for a from address by 4 do (core:mem-write 32 a w))
  (setf (rsr-harness rs) 1 (rsk-targets (rsr-key rs)) 1
        (rsk-shader-control (rsr-key rs)) #x40)
  (let* ((n (rsx-air-fp-translate rs address))
         (failed (isa.air::ais-failed (rsr-sh rs))))
    (format t "rsxairmods: fragment module ~D bytes, failures ~D, failed ~D~%"
            n (rsr-failures rs) failed)
    (when (or (= n 0) (/= (rsr-failures rs) 0) (/= failed 0))
      (error "rsxairmods: the modified fragment program did not translate"))))

;; H2 is R1, which the 32-bit colour epilogue does not read, and R4 is used only as R: no
;; register is both R and H, so the half source and destination lower without a mixed refusal
(let* ((rs (make-rsx-air-shade))
       (address #x2000)
       (words (isa.rsx::fp-memory-words
               (list (isa.rsx::fp-assemble 'isa.rsx::mul :dst 2 :half t :mask "xy"
                                           :src0 (isa.rsx::fp-src-bits :temp 2 :half t)
                                           :src1 (isa.rsx::fp-src-bits :temp 4)
                                           :end t)))))
  (loop for w in words for a from address by 4 do (core:mem-write 32 a w))
  (setf (rsr-harness rs) 1 (rsk-targets (rsr-key rs)) 1
        (rsk-shader-control (rsr-key rs)) #x40)
  (let* ((n (rsx-air-fp-translate rs address))
         (failed (isa.air::ais-failed (rsr-sh rs))))
    (format t "rsxairmods: fragment half module ~D bytes, failures ~D, failed ~D~%"
            n (rsr-failures rs) failed)
    (when (or (= n 0) (/= (rsr-failures rs) 0) (/= failed 0))
      (error "rsxairmods: the half source or destination did not translate"))))
