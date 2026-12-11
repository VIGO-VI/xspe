;;;; gpuslot.lisp - the GPU slots of a build of more than one device, and the split of a dispatch among them.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; docs/multigpu.md gives the design. A build with XSPE_GPUS of two slots or more loads this file and
;;;; <build>/gen/gpuslots.lisp, one DEFGPUSLOT a slot; a build of one device loads neither (zero cost).
;;;;
;;;; A slot's price of a work item comes from its cost model alone, one rule for every host: the item is a list of
;;;; (class . count) in the model's classes, each class's reciprocal throughput (COST-RTP) is in the model's unit,
;;;; and the model gives the time of its unit:
;;;;   :fadd   :fadd-fs, the time of one fadd over the whole device (tools/costgen, from the run's reference test)
;;;;   :clock  :clock-mhz, the graphics clock (a Voodoo)
;;;; A model without the time of its unit, or without a class of the item, cannot price the work: the slot takes
;;;; no share of it, and the plan names why (GPU-SLOT-PRICE's second value).
;;;;
;;;; The launch: the item list :launch in the same classes (a Voodoo's triangle setup), plus the model's measured
;;;; fit of vkCmdDispatch (tools/vkcost) when it has one. A model with no launch price at all is priced 0 and
;;;; named once: it costs speed, never a wrong result.
;;;;
;;;; GPU-SPLIT is the run's split (and the build's, for a static pass): the items go to the slots so that all end
;;;; together, the slots in the order of their launch, a slot whose launch is later than the end of the ones
;;;; before it left out. It is in the static subset: a linear pass over at most +GPU-SLOTS-MAX+ slots.

(in-package :core)

(defconstant +gpu-slots-max+ 8 "the most slots a build has")

(defvar *gpu-cost-before-slots* *cost-gpu*
  "the build's GPU model before the slots' cost models load (each DEFCOSTMODEL of role :gpu sets *COST-GPU*):
   <build>/gen/gpuslots.lisp puts it back")

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defvar *gpu-slots* nil "the build's slots, in order: ((index :host H :model M :cost C :device D) ...)")

  (defun register-gpu-slot (index props)
    (unless (and (integerp index) (<= 0 index) (< index +gpu-slots-max+))
      (error "defgpuslot: slot ~S is not one of 0 to ~D" index (- +gpu-slots-max+ 1)))
    (when (assoc index *gpu-slots*)
      (error "defgpuslot: slot ~D given twice" index))
    (unless (getf props :host)
      (error "defgpuslot ~D: no :host" index))
    (setq *gpu-slots* (sort (cons (cons index props) (copy-list *gpu-slots*)) #'< :key #'car))
    index)

  (defun gpu-slot (index)
    (or (cdr (assoc index *gpu-slots*)) (error "no GPU slot ~D (the build has ~D)" index (length *gpu-slots*))))

  (defun gpu-unit-fs (model)
    "the time of one unit of MODEL in femtoseconds, and nil with why when the model does not give it"
    (let* ((m (find-cost-model model)) (props (costm-props m)))
      (case (costm-unit m)
        (:fadd (let ((fs (getf props :fadd-fs)))
                 (if fs (values fs nil) (values nil (format nil "~(~A~) has no :fadd-fs (a run with results.json)" (costm-name m))))))
        (:clock (let ((mhz (getf props :clock-mhz)))
                  (if mhz (values (floor 1000000000 mhz) nil)
                      (values nil (format nil "~(~A~) has no :clock-mhz" (costm-name m))))))
        (t (values nil (format nil "~(~A~) is in ~(~S~), which has no time" (costm-name m) (costm-unit m)))))))

  (defun gpu-items-units (model items)
    "the units of ITEMS ((class . count) ...) under MODEL, and nil with the class it lacks"
    (let ((sum 0))
      (dolist (it items (values sum nil))
        (let ((e (cost-class-entry model (car it))))
          (unless (and e (cost-rtp e))
            (return (values nil (format nil "~(~A~) has no class ~(~S~)" (costm-name (find-cost-model model)) (car it)))))
          (setq sum (+ sum (* (cdr it) (cost-rtp e))))))))

  (defun gpu-slot-price (index work)
    "slot INDEX's price of WORK, a plist (:item ((class . count) ...) :launch ((class . count) ...) :groups N):
     (launch-fs per-item-fs) as two integers, and a third value: nil, or why the launch is priced 0. nil, with
     why, when the slot cannot run the work"
    (let* ((model (getf (gpu-slot index) :cost))
           (m (find-cost-model model nil)))
      (unless m
        (return-from gpu-slot-price (values nil (format nil "slot ~D: no cost model ~(~A~) is loaded" index model))))
      (multiple-value-bind (fs why) (gpu-unit-fs m)
        (unless fs (return-from gpu-slot-price (values nil (format nil "slot ~D: ~A" index why))))
        (multiple-value-bind (per why) (gpu-items-units m (getf work :item))
          (unless per (return-from gpu-slot-price (values nil (format nil "slot ~D: ~A" index why))))
          (multiple-value-bind (lu why) (gpu-items-units m (getf work :launch))
            (unless lu (return-from gpu-slot-price (values nil (format nil "slot ~D: ~A" index why))))
            (let* ((groups (or (getf work :groups) 1))
                   (vk (and (costm-commands m)
                            (cost-command-price m "vkCmdDispatch" :counts (list :groups-of-64 (ceiling groups 64)))))
                   (launch (round (+ (* lu fs) (* (or vk 0) 1000000))))
                   (none (and (null vk) (zerop lu)
                              (format nil "slot ~D: ~(~A~) has no measured launch, priced 0"
                                      index (costm-name m)))))
              (values launch (max 1 (round (* per fs))) none))))))))

;; the run's split: N items in whole GRAN; slot k's launch LAUNCH[k] and its price of one item PER[k] (femtoseconds,
;; PER[k] 0: the slot does not take part) -> OUT[k], its items, and the end in femtoseconds
(defun gpu-split (n gran nslots launch per out)
  (declare (type u64 n gran) (type u32 nslots)
           (type (simple-array u64 (8)) launch per out))
  (let ((order (make-array 8 :element-type 'u32 :initial-element 0))
        (m 0) (best-k 0) (best-t 0.0d0) (sum-r 0.0d0) (sum-ar 0.0d0))
    (declare (type u32 m best-k) (type double-float best-t sum-r sum-ar))
    (dotimes (k 8) (setf (aref out k) 0))
    ;; the slots that take part, by launch (an insertion sort of at most 8)
    (dotimes (k nslots)
      (when (> (aref per k) 0)
        (let ((j m))
          (declare (type u32 j))
          (loop while (and (> j 0) (> (aref launch (aref order (- j 1))) (aref launch k)))
                do (setf (aref order j) (aref order (- j 1))) (setq j (- j 1)))
          (setf (aref order j) k)
          (setq m (+ m 1)))))
    (when (= m 0)
      (return-from gpu-split 0))
    ;; the end with the first i+1 of them: T = (n + sum a/c) / sum 1/c; the next slot helps only if its launch
    ;; is earlier than T
    (dotimes (i m)
      (let* ((k (aref order i))
             (r (/ 1.0d0 (coerce (aref per k) 'double-float))))
        (declare (type u32 k) (type double-float r))
        (setq sum-r (+ sum-r r) sum-ar (+ sum-ar (* (coerce (aref launch k) 'double-float) r)))
        (let ((tt (/ (+ (coerce n 'double-float) sum-ar) sum-r)))
          (declare (type double-float tt))
          (when (or (= i 0) (< tt best-t))
            (setq best-t tt best-k (+ i 1))))
        (when (and (< (+ i 1) m)
                   (>= (coerce (aref launch (aref order (+ i 1))) 'double-float) best-t))
          (return))))
    ;; the shares, in whole GRAN; the rest to the fastest of them
    (let ((given 0) (fast (aref order 0)))
      (declare (type u64 given) (type u32 fast))
      (dotimes (i best-k)
        (let* ((k (aref order i))
               (items (/ (- best-t (coerce (aref launch k) 'double-float)) (coerce (aref per k) 'double-float)))
               (whole (* gran (floor (max 0.0d0 items) (coerce gran 'double-float)))))
          (declare (type u32 k) (type double-float items) (type u64 whole))
          (when (> whole (- n given)) (setq whole (- n given)))
          (setf (aref out k) whole)
          (setq given (+ given whole))
          (when (< (aref per k) (aref per fast)) (setq fast k))))
      (setf (aref out fast) (+ (aref out fast) (- n given))))
    ;; the end: the latest slot's
    (let ((end 0))
      (declare (type u64 end))
      (dotimes (k nslots)
        (when (> (aref out k) 0)
          (let ((e (+ (aref launch k) (* (aref out k) (aref per k)))))
            (declare (type u64 e))
            (when (> e end) (setq end e)))))
      end)))

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun gpu-plan (work n &key (gran 1))
    "the build's plan of WORK over N items (a constant): (end-fs shares notes), SHARES ((slot . items) ...) of the
     slots that take part, NOTES the reasons of the slots left out or priced 0 (once each)"
    (let ((launch (make-array 8 :element-type 'u64 :initial-element 0))
          (per (make-array 8 :element-type 'u64 :initial-element 0))
          (out (make-array 8 :element-type 'u64 :initial-element 0))
          (notes nil))
      (dolist (s *gpu-slots*)
        (multiple-value-bind (l p why) (gpu-slot-price (car s) work)
          (if l
              (setf (aref launch (car s)) l (aref per (car s)) p)
              (push p notes))
          (when (and l why) (push why notes))))
      (let ((end (gpu-split n gran (length *gpu-slots*) launch per out)))
        (list end
              (loop for s in *gpu-slots* when (> (aref out (car s)) 0) collect (cons (car s) (aref out (car s))))
              (nreverse notes))))))

(defmacro defgpuslot (index &rest props)
  "GPU slot INDEX of the build: :host (an XSPE_GPU host), :model (its ISA's model), :cost (its cost model),
   :device (its PCI address, or nil). <build>/gen/gpuslots.lisp has one a slot (docs/multigpu.md)"
  `(eval-when (:compile-toplevel :load-toplevel :execute)
     (register-gpu-slot ,index ',props)))
