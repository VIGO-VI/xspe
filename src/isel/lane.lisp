;;;; lane.lisp - the lane cover's bit-range reading of a form, shared by the hosts.
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :isel)

  (defvar *lane-field-memo* nil
    "an EQ table: a subexpression -> ((p . s) . its bits) known; shared subexpressions in
     a body DAG are read once per (p . s)")

  (defun lane-scalar (x vecs imms)
    "X, a non-vector value in a form's body, with every bit range of a vector operand in it
     read by LANE-FIELD"
    (when (and (consp x) (eq (car x) 'ldb) (consp (second x)) (eq (car (second x)) 'byte)
               (not (free-symbols-p (second x))) (plain-calls-p (second x))
               (not (and (integerp (second (second x))) (integerp (third (second x))))))
      (setq x (list 'ldb (list 'byte (eval (second (second x))) (eval (third (second x)))) (third x))))
    (cond ((member x vecs) (throw 'not-lanes nil))
          ((atom x) x)
          ((eq (car x) 'quote) x)
          ((and (eq (car x) 'bit-field) (integerp (third x)) (integerp (fourth x)))
           (lane-field (second x) (third x) (fourth x) vecs imms))
          ((and (eq (car x) 'wrap) (integerp (second x)))
           (lane-field (third x) 0 (second x) vecs imms))
          ((and (eq (car x) 'bit-at) (integerp (third x)))
           (lane-field (second x) (third x) 1 vecs imms))
          ((and (eq (car x) 'ldb) (consp (second x)) (eq (car (second x)) 'byte)
                (integerp (second (second x))) (integerp (third (second x))))
           (lane-field (third x) (third (second x)) (second (second x)) vecs imms))
          (t (cons (car x) (mapcar (lambda (y) (lane-scalar y vecs imms)) (cdr x))))))

  (defun lane-field (x p s vecs imms)
    "the bits [P, P+S) of X over vector operands VECS and immediates IMMS ((name . width) ...),
     as an S-bit expression in which a vector operand appears only as (bit-field v q r); throws
     NOT-LANES when the bits cannot be read as a function of operand bit ranges"
    (let ((memo (and (consp x) *lane-field-memo* (assoc (cons p s) (gethash x *lane-field-memo*) :test #'equal))))
      (if memo
          (cdr memo)
          (let ((v (lane-field-1 x p s vecs imms)))
            (when (and (consp x) *lane-field-memo*)
              (push (cons (cons p s) v) (gethash x *lane-field-memo*)))
            v))))

  (defun lane-field-1 (x p s vecs imms)
    (flet ((fld (y q r) (lane-field y q r vecs imms))
           (within (q r k) (and (>= q 0) (<= (+ q r) k))))
      (cond
        ((integerp x) (ldb (byte s p) x))
        ((member x vecs) `(bit-field ,x ,p ,s))
        ((assoc x imms)
         (let ((w (cdr (assoc x imms))))
           (cond ((>= p w) 0)
                 ((and (= p 0) (>= s w)) x)
                 (t `(bit-field ,x ,p ,s)))))
        ((atom x) (throw 'not-lanes nil))
        (t
         (case (car x)
           (dpb
            (destructuring-bind (v bs y) (cdr x)
              (when (and (consp bs) (eq (car bs) 'byte) (not (free-symbols-p bs)) (plain-calls-p bs)
                         (not (and (integerp (second bs)) (integerp (third bs)))))
                (setq bs (list 'byte (eval (second bs)) (eval (third bs)))))
              (unless (and (consp bs) (eq (car bs) 'byte) (integerp (second bs)) (integerp (third bs)))
                (throw 'not-lanes nil))
              (let ((size (second bs)) (pos (third bs)))
                (cond ((within (- p pos) s size) (fld v (- p pos) s))
                      ((or (<= (+ p s) pos) (>= p (+ pos size))) (fld y p s))
                      (t (throw 'not-lanes nil))))))
           ((bit-field wrap ldb)
            (multiple-value-bind (y q r)
                (case (car x)
                  (bit-field (values (second x) (third x) (fourth x)))
                  (wrap (values (third x) 0 (second x)))
                  (t (values (third x) (third (second x)) (second (second x)))))
              (when (and (not (integerp q)) (consp q) (not (free-symbols-p q)) (plain-calls-p q))
                (setq q (eval q)))
              (unless (integerp r) (throw 'not-lanes nil))
              (unless (integerp q)
                (if (and (= p 0) (= s r) (member y vecs))
                    (return-from lane-field-1 `(bit-field ,y ,(lane-scalar q vecs imms) ,r))
                    (throw 'not-lanes nil)))
              (cond ((<= (+ p s) r) (fld y (+ q p) s))
                    ((>= p r) 0)
                    (t (throw 'not-lanes nil)))))
           (ash
            (let ((k (if (and (consp (third x)) (not (free-symbols-p (third x))) (plain-calls-p (third x)))
                         (eval (third x)) (third x))))
              (cond ((not (integerp k))
                     (if (= p 0)
                         `(wrap ,s ,(lane-scalar x vecs imms))
                         `(bit-field ,(lane-scalar x vecs imms) ,p ,s)))
                    ((<= k 0) (fld (second x) (- p k) s))
                    ((>= p k) (fld (second x) (- p k) s))
                    ((<= (+ p s) k) 0)
                    (t (throw 'not-lanes nil)))))
           ((logand logior logxor)
            (cons (car x) (mapcar (lambda (y) (fld y p s)) (cdr x))))
           (lognot `(wrap ,s (lognot ,(fld (second x) p s))))
           (rotl
            (destructuring-bind (w y n) (cdr x)
              (when (and (consp n) (not (free-symbols-p n)) (plain-calls-p n)) (setq n (eval n)))
              (unless (and (integerp w) (integerp n) (<= (+ p s) w)) (throw 'not-lanes nil))
              (let ((q (mod (- p n) w)))
                (if (<= (+ q s) w) (fld y q s) (throw 'not-lanes nil)))))
           (bswap
            (let ((n (second x)))
              (unless (and (integerp n) (= (mod p 8) 0) (= s 8)) (throw 'not-lanes nil))
              (if (>= p n) 0 (fld (third x) (- n 8 p) 8))))
           (if (let ((c (lane-scalar (second x) vecs imms)))
                 (if (or (member c '(t nil)) (and (consp c) (not (free-symbols-p c)) (plain-calls-p c)))
                     (fld (if (eval c) (third x) (fourth x)) p s)
                     (let ((a (fld (third x) p s)) (b (fld (fourth x) p s)))
                       (if (equal a b) a (list 'if c a b))))))
           (vmap
            (let ((parts (vmap-parts x)))
              (unless parts (throw 'not-lanes nil))
              (destructuring-bind (w params body args) parts
                (unless (and (= s w) (= (mod p w) 0)) (throw 'not-lanes nil))
                `(wrap ,w ,(lane-scalar
                            (dag-sublis (mapcar (lambda (pa a) (cons pa (fld a p w))) params args) body)
                            vecs imms)))))
           (t (let ((y (lane-scalar x vecs imms)))
                (if (= p 0) `(wrap ,s ,y) `(bit-field ,y ,p ,s)))))))))

  (defun lane-normal (x)
    "a lane body with its LETs put in and its CONDs as IFs: a DAG, each LET's value one form
     at each of its reads (DAG-REWRITE)"
    (dag-rewrite (lambda (x walk)
                   (cond ((and (member (car x) '(let let*)) (every #'consp (second x)))
                          (let ((body (car (last x))))
                            (dolist (b (reverse (second x))) (setq body (dag-subst (second b) (first b) body)))
                            (values (funcall walk body) t)))
                         ((eq (car x) 'cond)
                          (values (funcall walk (reduce (lambda (clause rest) (if (eq (car clause) t) (second clause)
                                                                                  `(if ,(car clause) ,(second clause) ,rest)))
                                                        (cdr x) :from-end t :initial-value 0))
                                  t))
                         (t (values nil nil))))
                 x))
