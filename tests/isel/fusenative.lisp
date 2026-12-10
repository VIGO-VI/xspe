;;;; fusenative.lisp - the fusion cover as ctil runs it, against its Lisp, and its checks.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; 1. The cover as ctil runs it, the C it lowered from src/isel/fusecore.lisp (docs/ctil.md,
;;;;    "Engines"), against the same engine evaluated as Lisp (%NATIVES off): the same random graphs
;;;;    and fusions both ways (pattern fusions, a shift as a multiply, source and result modifiers,
;;;;    LUT cuts, the price of registers), every answer compared, each float by its bits.
;;;; 2. What the cover must answer (the checks of what was tests/ctil/fuse_test.c): tree fusion,
;;;;    a shared node not duplicated, a pinned node kept, an operand width from the demanded bits,
;;;;    source modifiers, 3-input LUT cuts and the critical path; both ways.
;;;; 3. A graph past the engine's nodes: no cover.

(in-package :isel)
(setq *print-pretty* nil)
#-ctil (defun %natives (on) (declare (ignore on)) t)

(defvar *fn-seed* 1)
(defun fn-rnd (n) (setq *fn-seed* (mod (+ (* *fn-seed* 1103515245) 12345) 2147483648)) (mod (ash *fn-seed* -8) n))

(defun fn-canon (r)
  "a cover's answer with each float as its bits, for EQUAL"
  (if r
      (list (f32-bits (first r)) (map 'list #'f32-bits (second r)) (coerce (third r) 'list)
            (coerce (fourth r) 'list) (fifth r) (sixth r))
      :none))

(defparameter *fn-fusions*
  (list
   ;; imad: a * b + c
   (list '(:add (:mul (:pvar 0) (:pvar 1)) (:pvar 2)) 0 1.0 3 '(0 0 0) '(0 0 0) '(0 0 0) 0 0)
   ;; lea: (a << 2) + b, the shift a multiply by 4 too
   (list '(:add (:shl (:pvar 0) 2) (:pvar 1)) 0 0.7 2 '(0 0) '(0 0) '(0 0) 0 0)
   ;; a shift by a constant operand
   (list '(:shl (:pvar 0) (:pvar 1)) 0 0.3 2 '(0 2) '(0 6) '(0 0) 0 0)
   ;; andn: ~a & b
   (list '(:and (:not (:pvar 0)) (:pvar 1)) 0 1.1 2 '(0 0) '(0 0) '(0 0) 0 0)
   ;; a negation free in the users of classes 1 and 2
   (list '(:neg (:pvar 0)) 0 0.0 1 '(0) '(0) '(0) 6 0)
   ;; a result modifier: a saturating min of what class 1 makes
   (list '(:min (:pvar 0) 255) 0 0.4 1 '(0) '(0) '(0) 0 2)
   ;; 0 - a
   (list '(:sub 0 (:pvar 0)) 0 0.2 1 '(3) '(0) '(0) 0 0)
   ;; a select of an operand of any kind
   (list '(:sel (:pvar 0) (:pvar 1) (:pvar 2)) 0 0.9 3 '(3 0 0) '(0 0 0) '(0 1 0) 0 0)
   ;; LUTs of 3 and of 4 inputs
   (list nil 3 1.0 0 nil nil nil 0 0)
   (list nil 4 1.3 0 nil nil nil 0 0)))

(defun fn-random (seed)
  "a random graph and a random part of the fusions -> the cover, its floats as bits"
  (setq *fn-seed* seed)
  (let* ((len (+ 2 (fn-rnd 90)))
         (ops #(:add :sub :mul :and :or :xor :shl :shr :neg :not :min :max :sel :wrap :div :mod :add :mul :sub))
         (nodes (loop for i below len
                      collect (if (or (< i 2) (zerop (fn-rnd 5)))
                                  (if (zerop (fn-rnd 2))
                                      (list :var -1 -1 -1 0 (* 0.5 (fn-rnd 3)) (1- (fn-rnd 4)) 0 0)
                                      (list :const -1 -1 -1 (case (fn-rnd 3) (0 (ash 1 (fn-rnd 8))) (1 (svref #(0 2 4 255 -1 3) (fn-rnd 6))) (t (- (fn-rnd 300) 20)))
                                            0.0 -1 0 0))
                                  (let ((op (svref ops (fn-rnd (length ops)))))
                                    (list op (fn-rnd i) (fn-rnd i) (if (eq op :sel) (fn-rnd i) -1) 0
                                          (svref #(1.0 0.25 0.1 1.5 3.3 0.7) (fn-rnd 6)) (1- (fn-rnd 4))
                                          (if (zerop (fn-rnd 6)) 1 0) (if (eq op :wrap) (1+ (fn-rnd 64)) 0))))))
         (fusions (loop for f in *fn-fusions* when (zerop (fn-rnd 2)) collect f))
         (regs (case (fn-rnd 3) (0 nil) (1 (list 2.0 (1+ (fn-rnd 4)) (1+ (fn-rnd 3)))) (t (list 0.35 3 0)))))
    (fn-canon (fuse-cover (if (zerop (fn-rnd 2)) nodes (coerce nodes 'vector)) fusions regs))))

(defun fn-fixed ()
  "covers that random graphs seldom give: each fusion where it fits, or just does not"
  (let ((v '(:var -1 -1 -1 0 0.0 1 0 0)))
    (flet ((f (k) (list (nth k *fn-fusions*))))
      (mapcar (lambda (g) (fn-canon (fuse-cover (first g) (second g) (third g))))
              (list
               ;; lea from a shift by 2, and from a multiply by 4
               (list (list v v '(:const -1 -1 -1 2 0.0 -1 0 0) '(:shl 0 2 -1 0 1.0 1 0 0) '(:add 3 1 -1 0 1.0 1 1 0)) (f 1))
               (list (list v v '(:const -1 -1 -1 4 0.0 -1 0 0) '(:mul 2 0 -1 0 1.0 1 0 0) '(:add 1 3 -1 0 1.0 1 1 0)) (f 1))
               ;; andn, its operands commuted
               (list (list v v '(:not 0 -1 -1 0 1.0 1 0 0) '(:and 1 2 -1 0 1.0 1 1 0)) (f 3))
               ;; a min of what class 1 makes (fused), and of what class 2 makes (not)
               (list (list v v '(:add 0 1 -1 0 1.0 1 0 0) '(:const -1 -1 -1 255 0.0 -1 0 0) '(:min 2 3 -1 0 1.0 1 1 0)) (f 5))
               (list (list v v '(:add 0 1 -1 0 1.0 2 0 0) '(:const -1 -1 -1 255 0.0 -1 0 0) '(:min 2 3 -1 0 1.0 1 1 0)) (f 5))
               ;; 0 - a
               (list (list v '(:const -1 -1 -1 0 0.0 -1 0 0) '(:sub 1 0 -1 0 1.0 1 1 0)) (f 6))
               ;; all of them, with registers
               (list (list v v '(:const -1 -1 -1 4 0.0 -1 0 0) '(:mul 2 0 -1 0 1.0 1 0 0) '(:not 3 -1 -1 0 1.0 1 0 0)
                           '(:and 1 4 -1 0 1.0 1 0 0) '(:const -1 -1 -1 255 0.0 -1 0 0) '(:min 5 6 -1 0 1.0 1 1 0))
                     *fn-fusions* '(1.5 1 1)))))))

(defun fn-all () (append (loop for seed from 1 to 300 collect (fn-random seed)) (fn-fixed)))

;; ---- 2. the checks, through the entries ----------------------------------------------------

(defvar *fn-checks* nil)
(defun fn-check (name ok) (push (cons name (and ok t)) *fn-checks*))
(defun fn-f (x) (ldb (byte 32 0) (f32-bits (float x 1.0))))
(defun fn-near (bits x) (< (abs (- (bits-f32 bits) x)) 1e-5))

(defun fn-graph (nodes)
  "the nodes (op a0 a1 own pinned cls) into the engine"
  (fusg-start (length nodes))
  (loop for (op a0 a1 own pinned cls) in nodes for i from 0
        do (fusg-node i (fuse-op-code op) a0 a1 -1 0 (or cls -1) (or pinned 0))
           (fusg-own i (fn-f (or own 0.0)))))

(defun fn-imad (&optional (bits 0))
  "the fusion a * b + c (A and B of BITS bits when not 0), price 1, latency LAT"
  (let* ((p0 (fusg-pattern +fusk-var+ 0 -1 -1 0)) (p1 (fusg-pattern +fusk-var+ 1 -1 -1 0))
         (p2 (fusg-pattern +fusk-var+ 2 -1 -1 0)) (m (fusg-pattern +fusk-mul+ p0 p1 -1 0))
         (root (fusg-pattern +fusk-add+ m p2 -1 0))
         (q (fusg-fusion 0 (fn-f 1.0) 3 root 0 0)))
    (fusg-operand q 0 +fusk-p-int+ bits 0)
    (fusg-operand q 1 +fusk-p-int+ bits 0)
    (fusg-fusion-more q 0 (fn-f (if (= bits 0) 4.0 2.0)) 0)
    q))

(defun fn-neg ()
  "a negation free in the users of class 1"
  (fusg-fusion 0 (fn-f 0.0) 1 (fusg-pattern +fusk-neg+ (fusg-pattern +fusk-var+ 0 -1 -1 0) -1 -1 0) 2 0))

(defun fn-checks ()
  (setq *fn-checks* nil)
  (let ((three '((:var -1 -1) (:var -1 -1) (:var -1 -1))))
    ;; one use of a * b inside the add: fused, cost 1; the path counts the fusion's latency once
    (fn-graph (append three '((:mul 0 1 1.0) (:add 3 2 1.0 1))))
    (fn-imad)
    (let ((tot (fusg-cover 0 0 0)))
      (fn-check "single-use a*b+c fuses to cost 1.0" (fn-near tot 1.0))
      (fn-check "mul absorbed into add" (and (= (fusg-fz 4) 0) (= (fusg-by 3) 4) (fn-near (fusg-eff 3) 0.0))))
    (loop for i below 5 for lat in '(0 0 0 3.0 1.0) do (fusg-latency i (fn-f lat)))
    (fn-check "cover path counts fused imad latency once (4.0)" (fn-near (fusg-path 1) 4.0))
    (fn-check "cover path without the fusions: the root's own latency (1.0)" (fn-near (fusg-path 0) 1.0))
    ;; a * b shared by the add and the xor: not absorbed, cost 3
    (fn-graph (append three '((:mul 0 1 1.0) (:add 3 2 1.0 1) (:xor 3 2 1.0 1))))
    (fn-imad)
    (fn-check "shared mul is not duplicated nor absorbed (cost 3.0)" (fn-near (fusg-cover 0 0 0) 3.0))
    (fn-check "shared mul has by -1" (and (= (fusg-by 3) -1) (= (fusg-fz 4) -1)))
    ;; a pinned a * b: not absorbed, cost 2
    (fn-graph (append three '((:mul 0 1 1.0 1) (:add 3 2 1.0 1))))
    (fn-imad)
    (fn-check "pinned mul is not absorbed (cost 2.0)" (fn-near (fusg-cover 0 0 0) 2.0))
    (fn-check "pinned mul has by -1" (= (fusg-by 3) -1))
    ;; u16 * u16 + c: not with no range and all bits demanded
    (fn-graph (append three '((:mul 0 1 1.0) (:add 3 2 1.0 1))))
    (fn-imad 16)
    (fn-check "u16 fusion blocked without range or low-16 demand" (fn-near (fusg-cover 0 0 0) 2.0))
    ;; the low 16 bits demanded through a wrap at 16 (FUSE-DEMANDED's masks): the u16 fusion
    (fn-graph (append three '((:mul 0 1 1.0) (:add 3 2 1.0) (:wrap 4 -1 0.0 1))))
    (dotimes (i 5) (fusg-demand i #xffff))
    (fusg-demand 5 #xffffffff)
    (fn-imad 16)
    (fn-check "u16 fusion fires via demanded low-16 bits" (fn-near (fusg-cover 0 0 0) 1.0))
    ;; the same from a range of each operand
    (fn-graph (append three '((:mul 0 1 1.0) (:add 3 2 1.0 1))))
    (fusg-range 0 0 65535)
    (fusg-range 1 0 1000)
    (fn-imad 16)
    (fn-check "u16 fusion fires via the operands' ranges" (fn-near (fusg-cover 0 0 0) 1.0))
    ;; a negation used only by a user of class 1: free
    (fn-graph '((:var -1 -1) (:var -1 -1) (:neg 0 -1 1.0 0 0) (:add 2 1 1.0 1 1)))
    (fn-neg)
    (fn-check "source modifier neg folds free into cls=1 user" (fn-near (fusg-cover 0 0 0) 1.0))
    ;; used by a user of class 2, not in its users: not free
    (fn-graph '((:var -1 -1) (:var -1 -1) (:neg 0 -1 1.0 0 0) (:xor 2 1 1.0 1 2)))
    (fn-neg)
    (fn-check "source modifier blocked by disallowed user class" (fn-near (fusg-cover 0 0 0) 2.0))
    ;; ((a & b) ^ ~c) | (a & c): one LUT of 3 inputs
    (fn-graph (append three '((:and 0 1 1.0) (:not 2 -1 1.0) (:xor 3 4 1.0) (:and 0 2 1.0) (:or 5 6 1.0 1))))
    (fusg-fusion 3 (fn-f 1.0) 0 0 0 0)
    (fn-check "3-input 5-op bitwise cone collapses to 1 LUT3 (cost 1.0)" (fn-near (fusg-cover 0 0 0) 1.0))
    (fn-check "all interior logic nodes absorbed by LUT3 root"
              (and (= (fusg-fz 7) 0) (every (lambda (i) (= (fusg-by i) 7)) '(3 4 5 6))))
    ;; (a & b) ^ (c | d): 4 inputs, two LUTs of 3
    (fn-graph '((:var -1 -1) (:var -1 -1) (:var -1 -1) (:var -1 -1) (:and 0 1 1.0) (:or 2 3 1.0) (:xor 4 5 1.0 1)))
    (fusg-fusion 3 (fn-f 1.0) 0 0 0 0)
    (fn-check "4-input bitwise cone requires 2 LUT3s (cost 2.0)" (fn-near (fusg-cover 0 0 0) 2.0)))
  (reverse *fn-checks*))

(let* ((c (progn (%natives t) (list (fn-all) (fn-checks) (fn-fixed))))
       (l (progn (%natives nil) (prog1 (list (fn-all) (fn-checks) nil) (%natives t))))
       (covers (remove :none (first c))))
  (format t "fusenative: ~D covers, 300 of them random (~D nodes absorbed, ~D with spills); the C and the Lisp ~:[differ~;agree~]~%"
          (length covers)
          (reduce #'+ (mapcar (lambda (r) (count-if (lambda (b) (>= b 0)) (fourth r))) covers))
          (count-if (lambda (r) (plusp (sixth r))) covers)
          (equal (first c) (first l)))
  (dolist (k (second c))
    (unless (cdr k) (format t "FAIL: ~A~%" (car k))))
  (format t "fuse checks: ~D of ~D; the C and the Lisp ~:[differ~;agree~]~%"
          (count-if #'cdr (second c)) (length (second c)) (equal (second c) (second l)))
  (format t "fixed covers: ~S~%" (mapcar (lambda (r) (list (first r) (fourth r))) (third c))))

;; 3. past the engine's nodes: no cover, and one line on stderr
(format t "past the capacity: ~S~%"
        (fuse-cover (loop for i below (1+ +fusk-nodes+) collect (list :var -1 -1 -1 0 1.0 -1 1 0)) nil))
