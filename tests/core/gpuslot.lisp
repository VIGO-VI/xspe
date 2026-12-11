;;;; gpuslot.lisp - the split of a dispatch among GPU slots (src/core/gpuslot.lisp, docs/multigpu.md).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The three builds of docs/multigpu.md, priced by the committed cost models: an RX 9060 XT with the Radeon
;;;; 610M (navi44 and raphael, measured), an Intel iGPU with an AMD dGPU (the Intel slot on the generic model,
;;;; which has no time of its unit: refused by name), and four Voodoo2s. Then GPU-SPLIT on lines worked by hand.

(in-package :core)

(defun show (title work ns &key (gran 1))
  "the plan of WORK at each of NS items; the notes once (they are the slots', not the size's)"
  (format t "~A~%" title)
  (let ((said nil))
    (dolist (n ns)
      (destructuring-bind (end shares notes) (gpu-plan work n :gran gran)
        (format t "  ~D items: ~{slot ~D ~D~^, ~}; ends at ~,1F us~%" n
                (loop for s in shares append (list (car s) (cdr s))) (/ end 1000000000.0))
        (unless said
          (setq said t)
          (dolist (w notes) (format t "    ~A~%" w)))))))

(defun slots (&rest specs)
  (setq *gpu-slots* nil)
  (let ((i 0))
    (dolist (s specs) (register-gpu-slot i s) (incf i))))

;; a compute item: 64 fadds and 8 imuls (a workgroup of 64 lanes, one group-of-64 a group)
(defparameter *kernel* '(:item ((:fadd . 64) (:imul . 8)) :launch () :groups 1))

(slots '(:host :amdgpu :model gfx1200 :cost navi44 :device "0000:03:00.0")
       '(:host :amdgpu :model gfx1036 :cost raphael :device "0000:11:00.0"))
(show "amdgpu RX 9060 XT + amdgpu Radeon 610M, a kernel of 64 fadd and 8 imul an item"
      *kernel* '(1 64 4096 1048576 67108864) :gran 64)

(slots '(:host :i915 :model tgl :cost generic-gpu :device "0000:00:02.0")
       '(:host :amdgpu :model gfx1201 :cost navi44 :device "0000:03:00.0"))
(show "i915 + amdgpu: the Intel slot on the generic model" *kernel* '(1048576) :gran 64)

(slots '(:host :voodoo :model voodoo2 :cost voodoo-v2) '(:host :voodoo :model voodoo2 :cost voodoo-v2)
       '(:host :voodoo :model voodoo2 :cost voodoo-v2) '(:host :voodoo :model voodoo2 :cost voodoo-v2))
(show "four Voodoo2s, a 640x480 frame of spans in scanline pairs (a pixel an item, a triangle's setup a launch)"
      '(:item ((:pixel . 1)) :launch ((:setup . 1))) '(1280 307200) :gran 1280)

;; GPU-SPLIT by hand (femtoseconds): slot 0 launch 0 and 1 an item, slot 1 launch 10 and 1 an item; 30 items end
;; at 20 (20 and 10); 6 items end at 6 on slot 0 alone (slot 1's launch, 10, is after it)
(let ((launch (make-array 8 :element-type 'u64 :initial-element 0))
      (per (make-array 8 :element-type 'u64 :initial-element 0))
      (out (make-array 8 :element-type 'u64 :initial-element 0)))
  (setf (aref launch 1) 10 (aref per 0) 1 (aref per 1) 1)
  (format t "split 30: ends ~D, ~D and ~D~%" (gpu-split 30 1 2 launch per out) (aref out 0) (aref out 1))
  (format t "split 6: ends ~D, ~D and ~D~%" (gpu-split 6 1 2 launch per out) (aref out 0) (aref out 1))
  ;; in groups of 4: 30 is 7 groups and 2: the shares are whole groups, the rest to the faster
  (setf (aref per 1) 2)
  (format t "split 30 by 4, slot 1 half as fast: ends ~D, ~D and ~D~%" (gpu-split 30 4 2 launch per out)
          (aref out 0) (aref out 1))
  (setf (aref per 0) 0)
  (format t "split 30, slot 0 out: ends ~D, ~D and ~D~%" (gpu-split 30 1 2 launch per out) (aref out 0) (aref out 1)))
