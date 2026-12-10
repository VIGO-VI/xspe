;;;; mcaregs.lisp - register pressure in the DAG prices: MCA-DAG-COST's
;;;; spills, FUSE-COVER with registers against a Common Lisp reference, the
;;;; register classes of x86 forms, and the price of a plan that needs more
;;;; registers than the map has.
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :isel)
(setq *print-pretty* nil)

(defvar *mr-seed* 20261207)
(defun mr-rnd (n)
  (setq *mr-seed* (mod (+ (* *mr-seed* 1103515245) 12345) 2147483648))
  (mod (ash *mr-seed* -8) n))

;; 1. MCA-DAG-COST with registers on random blocks: a block with spills costs
;;    more than with no registers limit
(let ((more 0) (n 0) (spilled 0))
  (dotimes (it 300)
    (let* ((len (1+ (mr-rnd 30)))
           (insns (loop for i below len
                        collect (list (1+ (mr-rnd 5)) (* 0.25 (1+ (mr-rnd 4))) (1+ (mr-rnd 2)) (1+ (mr-rnd 4095))
                                      (if (and (> i 0) (> (mr-rnd 3) 0)) (mr-rnd i) -1)
                                      (if (and (> i 0) (> (mr-rnd 3) 0)) (mr-rnd i) -1)
                                      (if (and (> i 0) (> (mr-rnd 3) 0)) (mr-rnd i) -1)
                                      0 0 0 nil (mr-rnd 4))))
           (regs (list 1.0 (1+ (mr-rnd 4)) (1+ (mr-rnd 4)) (mr-rnd 3)))
           (c (mca-dag-cost 6 320 96 12 insns regs))
           (u (mca-dag-cost 6 320 96 12 insns)))
      (incf n)
      (when (plusp (eighth c))
        (incf spilled)
        (when (> (first c) (first u)) (incf more)))))
  (format t "mca spills: ~D of ~D blocks, ~D of them cost more~%" spilled n more))

;; 2. FUSE-COVER's live and spills (fusecore.lisp) against a reference, on the
;;    engine's cover: half of the graphs with no fusion, half with a fused
;;    multiply-add and 3-input LUT cuts (a covered node's operands read through
;;    its root)
(defun mr-cover-live (nodes by)
  "the reference of the cover's live registers: the registers that NODES,
   covered as BY says (a node's absorbing root, or -1), need at once -> (live1
   live2), with MCA-SU-NEED's order of the operands. Every node of these graphs
   is of class 1 (no float flag)."
  (let* ((v (if (vectorp nodes) nodes (coerce nodes 'vector)))
         (n (length v))
         (need (make-array n :initial-element 0))
         (seen (make-array n :initial-element nil))
         (best 0))
    (flet ((owner (i) (if (>= (elt by i) 0) (elt by i) i))
           (op (i) (nth 0 (svref v i))))
      (dotimes (i n)
        (when (and (< (elt by i) 0) (not (eq (op i) :const)))
          (let ((kids nil))
            (dotimes (j (1+ i))
              (when (and (= (owner j) i) (not (member (op j) '(:const :var))))
                (dolist (a (list (nth 1 (svref v j)) (nth 2 (svref v j)) (nth 3 (svref v j))))
                  (when (and (integerp a) (<= 0 a) (< a j))
                    (let ((oa (owner a)))
                      (when (and (< oa i) (not (eq (op oa) :const)))
                        (pushnew oa kids)))))))
            (setq kids (reverse kids))
            (setf (svref need i)
                  (mca-su-need (mapcar (lambda (k) (cons (if (svref seen k) 1 (svref need k)) 1)) kids) t))
            (setq best (max best (svref need i)))
            (dolist (k kids) (setf (svref seen k) t)))))
      (list best 0))))

(let ((same 0) (n 0) (absorbed 0)
      (fusions (list (list '(:add (:mul (:pvar 0) (:pvar 1)) (:pvar 2)) 0 1.0 3 '(0 0 0) '(0 0 0) '(0 0 0) 0 0)
                     (list nil 3 1.0 0 nil nil nil 0 0))))
  (dotimes (it 200)
    (let* ((len (+ 2 (mr-rnd 25)))
           (nodes (coerce
                   (loop for i below len
                         collect (if (or (< i 2) (zerop (mr-rnd 5)))
                                     (if (zerop (mr-rnd 2))
                                         (list :var -1 -1 -1 0 1.0 -1 0 0)
                                         (list :const -1 -1 -1 (mr-rnd 100) 0.0 -1 0 0))
                                     (list (svref #(:add :xor :mul :and :or) (mr-rnd 5)) (mr-rnd i) (mr-rnd i) -1 0 1.0 -1
                                           (if (zerop (mr-rnd 6)) 1 0) 0)))
                   'vector))
           (r (fuse-cover nodes (and (oddp it) fusions) (list 2.0 3 3)))
           (live (mr-cover-live nodes (fourth r))))
      (incf n)
      (incf absorbed (count-if (lambda (b) (>= b 0)) (fourth r)))
      (when (and (equal (fifth r) live)
                 (eql (sixth r) (max 0 (- (first live) 3))))
        (incf same))))
  (format t "fuse parity: ~D of ~D covers (~D nodes absorbed)~%" same n absorbed))

;; 3. the register class of what an x86 form writes
(format t "classes: ~S~%"
        (mapcar (lambda (f) (cons f (x86-mca-result-class f)))
                '(isa.x86::add.r/m64.r64 isa.x86::cmp.r/m64.r64 isa.x86::vaddsd.xmm.xmm.xmm/m64
                  isa.x86::kandw.k.k.k isa.x86::mov.r/m64.r64)))

;; 4. a plan that needs more general registers than the map has: a balanced
;;    sum of sixteen products of guest registers (five registers in the best
;;    order), priced with 4, 5 and 8 registers and with none
(labels ((leaf (i) `(:leaf (:reg ,i)))
         (mul (a b) `(:op isa.x86::imul.r64.r/m64 :i64 (:i64 :i64) ,a ,b))
         (add (a b) `(:op isa.x86::add.r/m64.r64 :i64 (:i64 :i64) ,a ,b))
         (tree (lo hi) (if (= (- hi lo) 1)
                           (mul (leaf lo) (leaf (+ lo 16)))
                           (let ((mid (floor (+ lo hi) 2))) (add (tree lo mid) (tree mid hi))))))
  (let* ((plan (tree 0 16))
         (insns (x86-plan-lower-mca plan :i64)))
    (format t "wide plan: ~D forms, needs ~S~%" (length insns) (mca-live insns))
    (dolist (regs '(nil (1.0 8 16 7) (1.0 5 16 7) (1.0 4 16 7)))
      (let* ((*x86-plan-registers* regs) (*x86-plan-costs* nil)
             (um (x86-model-mca *cost-cpu*))
             (r (mca-dag-cost (first um) (second um) (third um) (fourth um) insns regs)))
        (format t "  registers ~S: price ~D, spills ~D~%" regs (x86-plan-cost plan :i64) (eighth r))))))
