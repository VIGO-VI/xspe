;; The term bank, snippet DBs and constant-hole solvers as ctil runs them, the C it lowered from
;; src/isel/holecore.lisp (docs/ctil.md, "Engines"), against the same engine evaluated as Lisp
;; (%NATIVES off): the same random questions both ways, and every answer compared. Then the checks
;; that tests/ctil/rules_test.c and holes_test.c made of tools/ctil/src/rules.c and holes.c.
(in-package :isel)
#-ctil (defun %natives (on) (declare (ignore on)) t)
(setq *print-pretty* nil)

(defvar *hn-seed* 1)
(defun hn-rnd (n)
  (setq *hn-seed* (mod (+ (* *hn-seed* 6364136223846793005) 1442695040888963407) (ash 1 64)))
  (mod (ash *hn-seed* -17) n))
(defun hn-r64 () (logior (ash (hn-rnd (ash 1 32)) 32) (hn-rnd (ash 1 32))))
(defun hn-mask (w) (1- (ash 1 w)))
(defun hn-pext (x k w)
  (let ((r 0) (j 0))
    (dotimes (p w r) (when (logbitp p k) (when (logbitp p x) (setq r (logior r (ash 1 j)))) (incf j)))))
(defun hn-pdep (x k w)
  (let ((r 0) (j 0))
    (dotimes (p w r) (when (logbitp p k) (when (logbitp j x) (setq r (logior r (ash 1 p)))) (incf j)))))
(defun hn-rmask (w)
  (case (hn-rnd 4)
    (0 (logand (hn-r64) (hn-mask w)))
    (1 (hn-mask (1+ (hn-rnd w))))
    (2 (logand #x5555555555555555 (hn-mask w)))
    (t (logand (ash (hn-mask (1+ (hn-rnd 8))) (hn-rnd w)) (hn-mask w)))))
(defun hn-relation (w)
  "a function of a value: a constant hole around it, a bank term of it, or no relation"
  (let ((m (hn-mask w)) (k (hn-rmask w)) (kind (hn-rnd 11)) (b (hn-rnd 30))
        (a (if (= (hn-rnd 2) 0) (logand (hn-r64) (hn-mask w)) (nth (hn-rnd 3) '(1 3 37)))))
    (lambda (x)
      (case kind
        (0 (logxor x k)) (1 (logand x k)) (2 (logior x k)) (3 (logand (+ (* a x) b) m))
        (4 (hn-pext x k w)) (5 (hn-pdep x k w)) (6 x) (7 (logand (- x) m))
        (8 (logand x (logand (1- x) m))) (9 (logand (hn-r64) m)) (t (logand (* x x) m))))))

(defun hn-solve-questions (n)
  (loop repeat n
        collect (let* ((w (if (= (hn-rnd 2) 0) (nth (hn-rnd 4) '(8 16 32 64)) (1+ (hn-rnd 64))))
                       (c (loop repeat (1+ (hn-rnd 40)) collect (logand (hn-r64) (hn-mask w))))
                       (y (mapcar (hn-relation w) c)))
                  (holes-solve-const (if (= (hn-rnd 2) 0) c (coerce c 'vector)) y w))))

(defun hn-lookups (nin w mc bmi1 n)
  "a DB, and N lookups of columns made from its points"
  (let ((h (snipdb-build nin w :max-cost mc :bmi1 bmi1)) (pts (snipdb-points nin w)))
    (cons h
          (loop repeat n
                collect (let* ((j (hn-rnd nin)) (j2 (hn-rnd nin)) (op (hn-rnd 4)) (col (make-array 32)) (m (hn-mask w))
                               (f (hn-relation w)))
                          (dotimes (i 32)
                            (let ((x (svref (svref pts j) i)) (y (svref (svref pts j2) i)))
                              (setf (svref col i)
                                    (funcall f (case op (0 x) (1 (logand (+ x y) m)) (2 (logand x y)) (t (logxor x y)))))))
                          (list (snipdb-lookup h col)
                                (snipdb-lookup-holes h col :max-hits (nth (hn-rnd 5) '(1 4 6 8 32)))))))))

(defun hn-all ()
  (setq *hn-seed* 1)
  (list (loop for (nin w) in '((1 8) (2 16) (3 32) (3 64) (1 13)) collect (snipdb-points nin w))
        (hn-solve-questions 300)
        (rules-infer-candidates 2 16 2 :max-cands 256 :bmi1 t)
        (rules-infer-candidates 3 8 1 :max-cands 0 :bmi1 nil)
        (loop for (nin w mc b) in '((1 16 2 t) (2 16 2 t) (2 32 1 nil) (3 8 1 t) (1 64 2 t))
              collect (hn-lookups nin w mc b 40))))

(let* ((c (progn (%natives t) (hn-all)))
       (l (progn (%natives nil) (prog1 (hn-all) (%natives t))))
       (fits (reduce #'+ (mapcar #'length (second c))))
       (lookups (loop for db in (fifth c) append (rest db))))
  (format t "holenative: 300 hole questions (~D fits), ~D and ~D candidate rules, ~D DBs, ~D lookups (~D exact, ~D hits); ~
             the C and the Lisp ~:[differ~;agree~]~%"
          fits (length (third c)) (length (fourth c)) (length (fifth c)) (length lookups)
          (count-if #'first lookups) (reduce #'+ (mapcar (lambda (x) (length (second x))) lookups))
          (equalp c l))
  (loop for x in c for y in l for part from 1
        do (unless (equalp x y) (format t "holenative: part ~D differs: ~S~%" part (list x y)))))

;;; ---- the checks of tests/ctil/rules_test.c and holes_test.c --------------------------------

(defun hn-eval (e w vars)
  "FEG expression or pattern E at W bits, its inputs VARS"
  (let ((m (hn-mask w)))
    (flet ((ev (x) (hn-eval x w vars)))
      (cond ((integerp e) (logand e m))
            ((member (first e) '(:var :pvar)) (nth (second e) vars))
            (t (let ((a (ev (second e))) (b (if (third e) (ev (third e)) 0)))
                 (logand m (ecase (first e)
                             (:add (+ a b)) (:sub (- a b)) (:mul (* a b)) (:and (logand a b))
                             (:or (logior a b)) (:xor (logxor a b)) (:neg (- a)) (:not (lognot a))
                             (:andn (logand (lognot a) b))
                             (:shl (if (< b w) (ash a b) 0)) (:shr (if (< b w) (ash a (- b)) 0))))))))))

;; rules_test.c: the points, the bank, its candidates
(let* ((p1 (snipdb-points 2 32)) (p2 (snipdb-points 2 32))
       (cands (rules-infer-candidates 2 16 2 :max-cands 256 :bmi1 t))
       (pts (snipdb-points 2 16))
       (on-points 0) (on-random 0))
  (setq *hn-seed* 99)
  (dolist (c cands)
    (when (loop for k below 32
                always (let ((vs (list (svref (svref pts 0) k) (svref (svref pts 1) k))))
                         (= (hn-eval (first c) 16 vs) (hn-eval (second c) 16 vs))))
      (incf on-points)
      (when (loop repeat 256
                  always (let ((vs (list (hn-rnd 65536) (hn-rnd 65536))))
                           (= (hn-eval (first c) 16 vs) (hn-eval (second c) 16 vs))))
        (incf on-random))))
  (format t "rules points: the same each time ~A, edges 0 and 1 ~A~%"
          (equalp p1 p2) (and (= (svref (svref p1 0) 0) 0) (= (svref (svref p1 0) 1) 1)))
  (format t "rules bank (2 inputs, 16 bits, cost 2): terms > 20 ~A, candidates > 10 ~A, all agree on the 32 points ~A, ~
             more than 10 agree on 256 random points ~A~%"
          (> (hlc-db-terms (snipdb-build 2 16 :max-cost 2 :bmi1 t)) 20) (> (length cands) 10)
          (= on-points (length cands)) (> on-random 10)))

;; rules_test.c: the derivability filter, now FEG-EQUIV's (rules.lisp)
(let ((base '(((:add (:pvar 0) (:pvar 1)) (:add (:pvar 1) (:pvar 0)) nil)
              ((:add (:pvar 0) 0) (:pvar 0) nil))))
  (format t "rules derived: (0 + a) -> a in 2 rounds ~A, (~~a & b) -> andn(a, b) not ~A~%"
          (feg-equiv '(:add 0 (:var 0)) '(:var 0) :rules base :width 32 :rounds 2 :max-nodes 4096)
          (not (feg-equiv '(:and (:not (:var 0)) (:var 1)) '(:andn (:var 0) (:var 1))
                          :rules base :width 32 :rounds 2 :max-nodes 4096))))

;; holes_test.c: the constant holes at each width
(let ((ok t))
  (dolist (w '(8 16 32 64))
    (let* ((m (hn-mask w)) (pts (svref (snipdb-points 1 w) 0))
           (kx (logand #x5a5a5a5a12345678 m)) (ka (logand #x0f0f0f0f00ff00ff m)) (ko (logand #x8000000000000001 m)))
      (when (or (= ka 0) (= ka m)) (setq ka (logand #x0f m)))
      (when (or (= ko 0) (= ko m)) (setq ko (logand #x81 m)))
      (flet ((fits (fn) (holes-solve-const pts (map 'vector fn pts) w)))
        (unless (and (equal (assoc :affine (fits (lambda (x) (logand (+ (* 37 x) 19) m)))) '(:affine 37 19))
                     (equal (assoc :affine (fits (lambda (x) (logand (- 100 x) m)))) (list :affine m 100))
                     (null (assoc :affine (fits (lambda (x) (logand (* x x) m)))))
                     (equal (assoc :xor (fits (lambda (x) (logxor x kx)))) (list :xor kx))
                     (equal (assoc :and (fits (lambda (x) (logand x ka)))) (list :and ka))
                     (equal (assoc :or (fits (lambda (x) (logior x ko)))) (list :or ko)))
          (setq ok nil)))))
  (format t "holes affine 37x+19 and 100-x, x*x not affine, xor, and, or, at 8 to 64 bits: ~A~%" ok))

;; holes_test.c: pext and pdep of 32 bits
(let ((pts (svref (snipdb-points 1 32) 0)) (ok t))
  (dolist (k '(#x55555555 #xaaaaaaaa #x0f00f00f #x81818181 #x00ff00ff))
    (unless (and (equal (assoc :pext (holes-solve-const pts (map 'vector (lambda (x) (hn-pext x k 32)) pts) 32))
                        (list :pext k))
                 (equal (assoc :pdep (holes-solve-const pts (map 'vector (lambda (x) (hn-pdep x k 32)) pts) 32))
                        (list :pdep k)))
      (setq ok nil)))
  (format t "holes pext and pdep of 5 masks: ~A~%" ok))

;; holes_test.c: a 32-bit GF(2) affine map (bswap), from its images of 0 and of each bit
(flet ((bswap (u) (logior (ash (logand u #xff) 24) (ash (logand u #xff00) 8)
                          (ash (logand u #xff0000) -8) (logand (ash u -24) #xff))))
  (let* ((f0 (bswap 0))
         (rows (loop for i below 32
                     collect (let ((row 0))
                               (dotimes (j 32 row)
                                 (when (logbitp i (logxor (bswap (ash 1 j)) f0)) (setq row (logior row (ash 1 j))))))))
         (ok t))
    (setq *hn-seed* 5)
    (dotimes (q 32)
      (let* ((u (hn-rnd (ash 1 32)))
             (got (logxor f0 (let ((o 0)) (loop for r in rows for i from 0
                                               do (when (oddp (logcount (logand r u))) (setq o (logior o (ash 1 i)))))
                                   o))))
        (unless (= got (bswap u)) (setq ok nil))))
    (format t "holes GF(2) map of 32 bits, bswap: ~A~%" ok)))

;; holes_test.c: the snippet DB
(let* ((db1 (snipdb-build 1 16 :max-cost 2 :bmi1 t))
       (pts (svref (snipdb-points 1 16) 0))
       (blsr (snipdb-lookup db1 (map 'vector (lambda (x) (logand x (logand (1- x) #xffff))) pts)))
       (aff (snipdb-lookup-holes db1 (map 'vector (lambda (x) (logand (+ (* 37 x) 19) #xffff)) pts) :max-hits 8))
       (pext (find :pext (snipdb-lookup-holes db1 (map 'vector (lambda (x) (hn-pext x #x5555 16)) pts) :max-hits 8)
                   :key #'third))
       (db2 (snipdb-build 2 16 :max-cost 1 :bmi1 t))
       (pts2 (snipdb-points 2 16))
       (andn (snipdb-lookup db2 (let ((v (make-array 32)))
                                  (dotimes (i 32 v)
                                    (setf (svref v i) (logand (lognot (svref (svref pts2 0) i)) (svref (svref pts2 1) i) #xffff)))))))
  (setq *hn-seed* 7)
  (format t "snipdb: blsr at cost 1 ~A; 37x+19 a hit ~A, right on 64 points ~A; pext(x, #x5555) a hit ~A, right on 64 points ~A; ~
             andn of 2 inputs at cost 1 ~A~%"
          (and blsr (= (cdr blsr) 1)) (not (null aff))
          (and aff (loop repeat 64 always (let ((x (hn-rnd 65536)))
                                            (= (hn-eval (first (first aff)) 16 (list x)) (logand (+ (* 37 x) 19) #xffff)))))
          (not (null pext))
          (and pext (loop repeat 64 always (let ((x (hn-rnd 65536)))
                                             (= (hn-eval (first pext) 16 (list x)) (hn-pext x #x5555 16)))))
          (and andn (= (cdr andn) 1))))
