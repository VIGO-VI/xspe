;;;; gpuslot.lisp - the GPU slots of a build of more than one device, and the split of a dispatch among them.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; docs/multigpu.md gives the design. A build of two slots or more (XSPE_GPUS, by default auto: sw and every GPU of
;;;; the system) loads this file and <build>/gen/gpuslots.lisp, one DEFGPUSLOT a slot; a build of one slot loads
;;;; neither (zero cost).
;;;;
;;;; A slot's price of a work item comes from its cost model alone, one rule for every host, the CPU's (sw) included:
;;;; the item is a list of (kind . count), kinds of core's vocabulary (*COST-SEM-KINDS*) that each ISA's DEFCOSTKINDS
;;;; puts in its classes (or the model's own classes, a Voodoo's :pixel); their units are COST-KIND-UNITS's, and the
;;;; time of a unit is
;;;;   :fadd   the model's :fadd-fs, the time of one fadd over the whole device (tools/costgen, the run's reference)
;;;;   :clock  the model's :clock-mhz, the graphics clock (a Voodoo)
;;;;   :cycle  the slot's :clock-mhz and :cores, else its CPU cluster's (sw, one slot a cluster of like cores:
;;;;           src/core/cputopo.lisp; configure reads them on a native build)
;;;; A model without the time of its unit, or without a class of the item, cannot price the work: the slot takes
;;;; no share of it, and the plan names why (GPU-SLOT-PRICE's second value). A :dynamic slot (the dynamic build
;;;; model) is priced at run time.
;;;;
;;;; The launch: the item list :launch, plus the model's measured fit of vkCmdDispatch and the CPU's round trip
;;;; of a submit and its wait (tools/vkcost) when it has them: the latency of the slot's link, an integrated GPU's
;;;; shorter than a discrete one's. The bytes of an item that the CPU's memory holds (:bytes) cross the link of a
;;;; GPU with its own memory (:link-mbps, its narrowest PCIe link); the CPU and an integrated GPU read them in
;;;; place. A model with no launch price at all is priced 0 and named once: it costs speed, never a wrong result.
;;;;
;;;; GPU-SPLIT is the run's split (and the build's, for a static pass): the items go to the slots so that all end
;;;; together, the slots in the order of their launch, a slot whose launch is later than the end of the ones
;;;; before it left out. It is in the static subset: a linear pass over at most +GPU-SLOTS-MAX+ slots.

(in-package :core)

(defconstant +gpu-slots-max+ 8 "the most slots a build has")

;; each DEFCOSTMODEL sets *COST-GPU* or *COST-CPU* to itself: the slots' models load after the build's own, and
;; <build>/gen/gpuslots.lisp puts the build's back
(defvar *gpu-cost-before-slots* *cost-gpu* "the build's GPU model before the slots' cost models load")
(defvar *cpu-cost-before-slots* *cost-cpu* "the build's CPU model before the slots' cost models load")

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defvar *gpu-slots* nil "the build's slots, in order: ((index :host H :model M :cost C :device D ...) ...)")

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

  (defun gpu-slot-cluster (slot)
    "the CPU cluster of an sw SLOT (src/core/cputopo.lisp), or nil"
    (let ((k (getf slot :cluster)))
      (and k (cpu-cluster k))))

  (defun gpu-slot-get (slot key)
    "KEY of SLOT, else of its CPU cluster"
    (or (getf slot key) (getf (gpu-slot-cluster slot) key)))

  (defun gpu-slot-model (slot)
    "the cost model of SLOT's props: its :cost; :cpu, an sw slot's, is its cluster's own model when the cluster has
     one (an E core's, a LITTLE core's), else the build's CPU model"
    (let ((c (getf slot :cost)))
      (if (eq c :cpu)
          (or (getf (gpu-slot-cluster slot) :cost) *cost-cpu*)
          c)))

  (defun gpu-unit-fs (model slot)
    "the time of one unit of MODEL on SLOT in femtoseconds, and nil with why when neither gives it:
     :fadd   the model's :fadd-fs (the whole device)
     :clock  the model's :clock-mhz (a Voodoo)
     :cycle  the slot's :clock-mhz and :cores (the CPU: one cycle over its cores: an SMT thread shares its core's vector units)"
    (let* ((m (find-cost-model model)) (props (costm-props m)) (name (costm-name m)))
      (case (costm-unit m)
        (:fadd (let ((fs (getf props :fadd-fs)))
                 (if fs (values fs nil) (values nil (format nil "~(~A~) has no :fadd-fs (a run with results.json)" name)))))
        (:clock (let ((mhz (getf props :clock-mhz)))
                  (if mhz (values (floor 1000000000 mhz) nil) (values nil (format nil "~(~A~) has no :clock-mhz" name)))))
        (:cycle (let ((mhz (gpu-slot-get slot :clock-mhz)) (cores (gpu-slot-get slot :cores)))
                  (cond ((and cores (= cores 0))
                         (values nil (format nil "the slot of ~(~A~) has no core left for work (the placement's)" name)))
                        ((and mhz cores)
                         (values (floor 1000000000 (* mhz cores)) nil))
                        (t
                         (values nil (format nil "the slot of ~(~A~) has no~:[ :clock-mhz~;~]~:[ :cores~;~]"
                                             name mhz cores))))))
        (t (values nil (format nil "~(~A~) is in ~(~S~), which has no time" name (costm-unit m)))))))

  (defun gpu-items-units (model items)
    "the units of ITEMS ((kind . count) ...), kinds of core's vocabulary or the model's own classes, under MODEL
     (COST-KIND-UNITS), and nil with why"
    (let ((sum 0))
      (dolist (it items (values sum nil))
        (multiple-value-bind (u why) (cost-kind-units model (car it))
          (unless u (return (values nil why)))
          (setq sum (+ sum (* (cdr it) u)))))))

  (defun gpu-slot-price (index work)
    "slot INDEX's price of WORK, a plist (:item ((kind . count) ...) :launch ((kind . count) ...) :groups N
     :bytes B): (launch-fs per-item-fs) as two integers, and a third value: the notes (why a part is priced 0).
     B is the bytes of one item in the CPU's memory (read and written): a slot of the CPU's memory (sw, an
     integrated GPU, :memory :shared) reads them in place, its model's :load prices that; a slot of its own memory
     (:memory :local) moves them over its link, :link-mbps. nil, with why, when the slot cannot run the work, or
     when it is priced at run time (:dynamic)"
    (let* ((slot (gpu-slot index))
           (model (gpu-slot-model slot))
           (m (and model (find-cost-model model nil))))
      (when (getf slot :dynamic)
        (return-from gpu-slot-price
          (values nil (format nil "slot ~D: dynamic, priced at run time (docs/multigpu.md, step 2)" index))))
      (unless m
        (return-from gpu-slot-price (values nil (format nil "slot ~D: no cost model ~(~A~) is loaded" index model))))
      (multiple-value-bind (fs why) (gpu-unit-fs m slot)
        (unless fs (return-from gpu-slot-price (values nil (format nil "slot ~D: ~A" index why))))
        (multiple-value-bind (per why) (gpu-items-units m (getf work :item))
          (unless per (return-from gpu-slot-price (values nil (format nil "slot ~D: ~A" index why))))
          (multiple-value-bind (lu why) (gpu-items-units m (getf work :launch))
            (unless lu (return-from gpu-slot-price (values nil (format nil "slot ~D: ~A" index why))))
            (let* ((groups (or (getf work :groups) 1))
                   (vk (and (costm-commands m)
                            (cost-command-price m "vkCmdDispatch" :counts (list :groups-of-64 (ceiling groups 64)))))
                   ;; the CPU's round trip of a submit and its wait (tools/vkcost): the latency of the slot's
                   ;; link as the CPU sees it, an iGPU's shorter than a dGPU's behind PCIe
                   (rt (and (costm-commands m)
                            (cost-command-price m "vkWaitForFences" :group "submit+wait round trip" :metric :cpu)))
                   (launch (round (+ (* lu fs) (* (+ (or vk 0) (or rt 0)) 1000000))))
                   (bytes (or (getf work :bytes) 0))
                   (shared (or (eq (getf slot :host) :sw) (eq (getf slot :memory) :shared)))
                   (mbps (getf slot :link-mbps))
                   (move (if (and (> bytes 0) (not shared) mbps) (floor (* bytes 1000000000) mbps) 0))
                   (notes nil))
              (when (and (null vk) (null rt) (zerop lu))
                (push (format nil "slot ~D: ~(~A~) has no measured launch, priced 0" index (costm-name m)) notes))
              (when (and (> bytes 0) (not shared) (null mbps))
                (push (format nil "slot ~D: no link to the CPU's memory is known, its bytes priced 0" index) notes))
              (values launch (+ (max 1 (round (* per fs))) move) (nreverse notes)))))))))

(defvar *gpu-split-order* (make-array 8 :element-type 'u32 :initial-element 0)
  "GPU-SPLIT's slots in the order of their launch: its scratch, so that a split allocates nothing")

;; the run's split: N items in whole GRAN; slot k's launch LAUNCH[k] and its price of one item PER[k] (femtoseconds,
;; PER[k] 0: the slot does not take part) -> OUT[k], its items, and the end in femtoseconds
(defun gpu-split (n gran nslots launch per out)
  (declare (type u64 n gran) (type u32 nslots)
           (type (simple-array u64 (8)) launch per out))
  (let ((order *gpu-split-order*)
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
             (r (/ 1.0d0 (float (aref per k) 1d0))))
        (declare (type u32 k) (type double-float r))
        (setq sum-r (+ sum-r r) sum-ar (+ sum-ar (* (float (aref launch k) 1d0) r)))
        (let ((tt (/ (+ (float n 1d0) sum-ar) sum-r)))
          (declare (type double-float tt))
          (when (or (= i 0) (< tt best-t))
            (setq best-t tt best-k (+ i 1))))
        (when (and (< (+ i 1) m)
                   (>= (float (aref launch (aref order (+ i 1))) 1d0) best-t))
          (return))))
    ;; the shares, in whole GRAN; the rest to the fastest of them
    (let ((given 0) (fast (aref order 0)))
      (declare (type u64 given) (type u32 fast))
      (dotimes (i best-k)
        (let* ((k (aref order i))
               (items (/ (- best-t (float (aref launch k) 1d0)) (float (aref per k) 1d0)))
               (whole (* gran (floor (max 0.0d0 items) (float gran 1d0)))))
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
  (defun gpu-slots-place (placement work)
    "each sw slot's :cores from PLACEMENT (TOPO-PLACE's): the cores that the thread WORK (the sw slots' workers)
     got on the slot's cluster, 0 when it got none there (its cluster's cores went to the guest's threads)"
    (setq *gpu-slots*
          (mapcar (lambda (s)
                    (let ((k (getf (cdr s) :cluster)))
                      (if (and (eq (getf (cdr s) :host) :sw) k)
                          (let ((n 0))
                            (dolist (p placement)
                              (when (and (eq (first p) work) (eql (second p) k))
                                (setq n (+ n (length (third p))))))
                            (cons (car s) (list* :cores n (cdr s))))
                          s)))
                  *gpu-slots*)))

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
          (when l (dolist (w why) (push w notes)))))
      (let ((end (gpu-split n gran (length *gpu-slots*) launch per out)))
        (list end
              (loop for s in *gpu-slots* when (> (aref out (car s)) 0) collect (cons (car s) (aref out (car s))))
              (nreverse notes))))))

(defmacro defgpuslot (index &rest props)
  "GPU slot INDEX of the build: :host (an XSPE_GPU host), :model (its ISA's model), :cost (its cost model),
   :device (its PCI address, or nil). <build>/gen/gpuslots.lisp has one a slot (docs/multigpu.md)"
  `(eval-when (:compile-toplevel :load-toplevel :execute)
     (register-gpu-slot ,index ',props)))
