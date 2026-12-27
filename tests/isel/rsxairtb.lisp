;;;; rsxairtb.lisp - the RSX AIR translator follows a branch (isel_rsxairtb).
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :isel)

(let* ((rs (make-rsx-air-shade))
       (prog (make-array 2176 :element-type '(unsigned-byte 32) :initial-element 0))
       (insns (list
               (isa.rsx::vp-assemble :vec 'isa.rsx::vadd :vres t :dst 0
                                     :src0 (isa.rsx::vp-src-bits :input 0)
                                     :src1 (isa.rsx::vp-src-bits :input 1))
               (isa.rsx::vp-assemble :sca 'isa.rsx::sbri :target 3 :cond 7)
               (isa.rsx::vp-assemble :vec 'isa.rsx::vadd :vres t :dst 0
                                     :src0 (isa.rsx::vp-src-bits :input 0)
                                     :src1 (isa.rsx::vp-src-bits :input 0))
               (isa.rsx::vp-assemble :vec 'isa.rsx::vadd :vres t :dst 1
                                     :src0 (isa.rsx::vp-src-bits :input 0)
                                     :src1 (isa.rsx::vp-src-bits :input 1) :end t))))
  (setf (rsr-harness rs) 1 (rsk-output-mask (rsr-key rs)) #xFFFFFFFF)
  (loop for i in insns for s from 0
        do (dotimes (k 4) (setf (aref prog (+ (* 4 s) k)) (ldb (byte 32 (* 32 (- 3 k))) i))))
  (let ((n (rsx-air-vp-translate rs prog 0)))
    (format t "rsxairtb: module ~D bytes, failures ~D~%" n (rsr-failures rs))
    (when (or (= n 0) (/= (rsr-failures rs) 0))
      (error "rsxairtb: the branch program did not translate"))))
