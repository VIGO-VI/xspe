;; The flat e-graph as ctil runs it, the C it lowered from src/isel/fegcore.lisp (docs/ctil.md,
;; "Engines"), against the same engine evaluated as Lisp (%NATIVES off): the same random expressions,
;; rules and budgets both ways, and every answer compared: each saturation's cheapest term, its cost,
;; the classes, nodes and rounds, the alternatives; each equivalence.
(in-package :isel)
#-ctil (defun %natives (on) (declare (ignore on)) t)
(setq *print-pretty* nil)

(defvar *fn-seed* 1)
(defun fn-rnd (n) (setq *fn-seed* (mod (+ (* *fn-seed* 1103515245) 12345) 2147483648)) (mod (ash *fn-seed* -8) n))

(defun fn-expr (depth)
  "a random FEG expression of DEPTH levels at most, over four variables"
  (if (or (= depth 0) (= (fn-rnd 4) 0))
      (case (fn-rnd 5)
        (0 (nth (fn-rnd 6) '(0 1 -1 3 255 #x80000000)))
        (1 (- (fn-rnd 2000) 1000))
        (t (list :var (fn-rnd 4))))
      (let ((op (nth (fn-rnd 16) '(:add :sub :mul :and :or :xor :shl :shr :sar :neg :not :andn :wrap :sext
                                  :add :xor))))
        (case op
          ((:neg :not) (list op (fn-expr (- depth 1))))
          ((:wrap :sext) (list op (nth (fn-rnd 4) '(8 16 32 64)) (fn-expr (- depth 1))))
          ((:shl :shr :sar) (list op (fn-expr (- depth 1)) (if (= (fn-rnd 3) 0) (fn-expr 1) (fn-rnd 40))))
          (t (list op (fn-expr (- depth 1)) (fn-expr (- depth 1))))))))

(defun fn-rules ()
  "the core rules, or a random part of them"
  (if (= (fn-rnd 3) 0)
      *feg-core-rules*
      (remove-if (lambda (r) (declare (ignore r)) (= (fn-rnd 2) 0)) *feg-core-rules*)))

(defun fn-all ()
  (setq *fn-seed* 7)
  (let ((out nil))
    (dotimes (i 40)
      (let ((e (fn-expr (+ 3 (fn-rnd 4)))) (rules (fn-rules)) (w (nth (fn-rnd 4) '(8 16 32 64))))
        (push (feg-saturate e :rules rules :width w :rounds (+ 2 (fn-rnd 5))
                              :max-nodes (+ 50 (fn-rnd 3000)) :max-alts (+ 1 (fn-rnd 8)))
              out)))
    ;; chains of commutative and associative operations, which fill their max-nodes
    (dotimes (i 8)
      (let ((e (list :var 0)) (op (nth (fn-rnd 5) '(:add :mul :xor :and :or))))
        (dotimes (k (+ 4 (fn-rnd 4)))
          (setq e (list op e (list :var (+ k 1)))))
        (push (feg-saturate e :rounds 6 :max-nodes (+ 500 (fn-rnd 3000)) :max-alts 8) out)))
    (dotimes (i 40)
      (let* ((a (fn-expr (+ 1 (fn-rnd 3)))) (b (if (= (fn-rnd 2) 0) (fn-expr 2) (list :add a 0))))
        (push (feg-equiv a b :rules (fn-rules) :width (nth (fn-rnd 4) '(8 16 32 64)) :rounds (+ 1 (fn-rnd 3))
                             :max-nodes (+ 50 (fn-rnd 1500)))
              out)))
    (nreverse out)))

(let* ((c (progn (%natives t) (fn-all)))
       (l (progn (%natives nil) (prog1 (fn-all) (%natives t))))
       (sats (subseq c 0 48)) (eqs (subseq c 48)))
  (format t "fegnative: 48 saturations (the largest ~D nodes, ~D nodes in all, ~D alternatives), 40 equivalences (~D true); ~
             the C and the Lisp ~:[differ~;agree~]~%"
          (reduce #'max (mapcar #'fourth sats)) (reduce #'+ (mapcar #'fourth sats)) (reduce #'+ (mapcar (lambda (r) (length (sixth r))) sats))
          (count t eqs) (equal c l))
  (unless (equal c l)
    (loop for x in c for y in l for i from 0
          unless (equal x y) do (format t "call ~D: C ~S~%  Lisp ~S~%" i x y) (return))))
