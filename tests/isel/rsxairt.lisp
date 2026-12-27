;;;; rsxairt.lisp - the RSX AIR translator finishes a straight-line vertex program (isel_rsxairt).
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :isel)

(let* ((rs (make-rsx-air-shade))
       (prog (make-array 2176 :element-type '(unsigned-byte 32) :initial-element 0))
       (insn (isa.rsx::vp-assemble :vec 'isa.rsx::vadd :vres t :dst 0
                                   :src0 (isa.rsx::vp-src-bits :input 0)
                                   :src1 (isa.rsx::vp-src-bits :input 1) :end t)))
  (setf (rsr-harness rs) 1 (rsk-output-mask (rsr-key rs)) #xFFFFFFFF)
  (let ((n (rsx-air-vp-translate rs prog 0)))
    (format t "rsxairt: module ~D bytes, failures ~D~%" n (rsr-failures rs))
    (when (or (= n 0) (/= (rsr-failures rs) 0))
      (error "rsxairt: the vertex program did not translate"))))
