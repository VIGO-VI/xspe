;;;; rsxairtv.lisp - the RSX AIR translator samples a vertex texture (isel_rsxairtv).
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :isel)

(let* ((rs (make-rsx-air-shade))
       (prog (make-array 2176 :element-type '(unsigned-byte 32) :initial-element 0))
       ;; o0 = the position from attribute 0; o1 = vtxl of vertex unit 16 at attribute 3's
       ;; coordinates (level in w, from source 1's bits 2..3)
       (insns (list (isa.rsx::vp-assemble :vec 'isa.rsx::vmov :vres t :dst 0 :isrc 0
                                          :src0 (isa.rsx::vp-src-bits :input 0))
                    (isa.rsx::vp-assemble :vec 'isa.rsx::vtxl :vres t :dst 1 :isrc 3
                                          :src0 (isa.rsx::vp-src-bits :input 0) :end t))))
  (loop for insn in insns for base from 0 by 4 do
    (dotimes (k 4)
      (setf (aref prog (+ base k)) (ldb (byte 32 (* 32 (- 3 k))) insn))))
  (setf (rsr-harness rs) 1
        (rsk-output-mask (rsr-key rs)) 3
        (aref (rsk-vtex-kind (rsr-key rs)) 0) 1)
  (let* ((n (rsx-air-vp-translate rs prog 0))
         (sh (rsr-sh rs)))
    (format t "rsxairtv: module ~D bytes, failures ~D~%" n (rsr-failures rs))
    (format t "rsxairtv: sampler units ~X~%"
            (isa.air::sif-sampler-used (isa.air::ash-iface sh)))
    (dotimes (i (isa.air::ash-param-n sh))
      (format t "rsxairtv: param ~D kind ~D slot ~D~%" i
              (aref (isa.air::ash-param-kind sh) i) (aref (isa.air::ash-param-slot sh) i)))
    (when (or (= n 0) (/= (rsr-failures rs) 0))
      (error "rsxairtv: the vertex texture did not translate"))))
