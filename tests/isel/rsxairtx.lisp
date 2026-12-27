;;;; rsxairtx.lisp - the RSX AIR translator samples a 2D texture (isel_rsxairtx).
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :isel)

(defvar *air-out-dir* nil "When bound to a directory path, write tx.air there.")

(let* ((rs (make-rsx-air-shade))
       (address #x1000)
       (words (isa.rsx::fp-memory-words
               (list (isa.rsx::fp-assemble 'isa.rsx::tex :dst 0 :tex 0 :attr 0
                                           :src0 (isa.rsx::fp-src-bits :input 0) :end t)))))
  (loop for w in words for a from address by 4 do (core:mem-write 32 a w))
  (setf (rsr-harness rs) 1
        (rsk-targets (rsr-key rs)) 1
        (rsk-shader-control (rsr-key rs)) #x40
        (aref (rsk-tex-kind (rsr-key rs)) 0) 1
        (aref (rsk-tex-control (rsr-key rs)) 0) 0)
  (let ((n (rsx-air-fp-translate rs address)))
    (format t "rsxairtx: module ~D bytes, failures ~D~%" n (rsr-failures rs))
    (when (and *air-out-dir* (/= n 0))
      (let* ((bc (isa.air::ash-bc (rsr-sh rs)))
             (buf (isa.air::air-bc-bytes bc))
             (len (isa.air::air-bc-length bc)))
        (with-open-file (f (concatenate 'string *air-out-dir* "/tx.air")
                           :direction :output :if-exists :supersede
                           :element-type '(unsigned-byte 8))
          (dotimes (i len) (write-byte (aref buf i) f)))))
    (when (or (= n 0) (/= (rsr-failures rs) 0))
      (error "rsxairtx: the texture fragment did not translate"))))
