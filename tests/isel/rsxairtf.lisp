;;;; rsxairtf.lisp - the RSX AIR translator finishes a fragment program (isel_rsxairtf).
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :isel)

(let* ((rs (make-rsx-air-shade))
       (address #x1000)
       (words (isa.rsx::fp-memory-words
               (list (isa.rsx::fp-assemble 'isa.rsx::mov :dst 0
                                           :src0 (isa.rsx::fp-src-bits :input 1)
                                           :end t)))))
  (loop for w in words for a from address by 4 do (core:mem-write 32 a w))
  (setf (rsr-harness rs) 1 (rsk-targets (rsr-key rs)) 1
        (rsk-shader-control (rsr-key rs)) #x40)
  (let ((n (rsx-air-fp-translate rs address)))
    (format t "rsxairtf: module ~D bytes, failures ~D~%" n (rsr-failures rs))
    (when (or (= n 0) (/= (rsr-failures rs) 0))
      (error "rsxairtf: the fragment program did not translate"))))
