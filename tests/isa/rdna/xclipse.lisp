;;;; xclipse.lisp - an Xclipse model (src/isa/rdna/model/xclipse*.lisp): its properties, its gfx11 table, sgpu's identity on the reference kernel.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; 1. The model's properties, and the chip sgpu.lisp names by its chip_rev.
;;;; 2. Its table is RDNA 3's: NULL at 124, a VOPD word decodes in two halves.
;;;; 3. The amdgpu steps on the reference kernel's :sgpu mode (sgpu's answers
;;;;    with this model's values): open, DEV_INFO, HW_IP_INFO (10.0, though the
;;;;    shader core is gfx11), the identity check.

(in-package :isa.rdna)

(let ((m (find-model (isa-model 'rdna))))
  (format t "model ~(~A~): ~A~%" (isa-model 'rdna) (getf m :doc))
  (dolist (k '(:gfx :opcodes :soc :soc-id :codename :regmap :device-id :kmd-family :chip-rev :external-rev
               :cp-gfx :se :sh-per-se :cu-per-sh :cus :wgps :rbs :tccs :max-mhz))
    (let ((v (getf m k :none)))
      (format t "  ~(~A~) ~A~%" k (if (integerp v) (format nil "~D (#x~X)" v v) v))))
  (format t "  chip by chip_rev: Xclipse ~D~%"
          (second (assoc (ldb (byte 16 16) (getf m :chip-rev)) *sgpu-chips*))))

(format t "NULL ~D, M0 ~D~%" +src-null+ +src-m0+)
(let* ((lo #xC9100501) (hi #x00020104)
       (y (rdna-decode lo hi)) (x (rdna-vopd-x lo hi)))
  (format t "VOPD ~8,'0X ~8,'0X: ~(~A~) :: ~(~A~), ~D dwords~%" lo hi
          (first (nth x (rdna-encodings))) (first (nth y (rdna-encodings))) (rdna-insn-dwords lo hi)))

(setq *amdgpu-ref-mode* :sgpu *amdgpu-ref-trace* nil)
(let ((g (make-amdgpu)))
  (format t "sgpu-open: ~D~%" (sgpu-open g))
  (format t "device ~4,'0X family ~D chip_rev ~8,'0X external_rev ~X CUs ~D HW IP ~D.~D (discovery ~D)~%"
          (amdgpu-device-id g) (amdgpu-family g) (amdgpu-chip-rev g) (amdgpu-external-rev g) (amdgpu-cu-count g)
          (amdgpu-gc-major g) (amdgpu-gc-minor g) (amdgpu-ip-disc-ver g))
  (amdgpu-close g))

;; a device that is another Xclipse than the build's model, and one of no known chip: refused by name
(let ((g (make-amdgpu)))
  (setf (amdgpu-device-id g) #x73A0 (amdgpu-family g) 147)
  (dolist (rev '(#x04600200 #x05600100))
    (setf (amdgpu-chip-rev g) rev)
    (format t "chip_rev ~8,'0X: sgpu-check ~D~%" rev (sgpu-check g))))
