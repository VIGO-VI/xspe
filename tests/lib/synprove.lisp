;;;; synprove.lisp - the synth chip's pitch and level tables proved against its law by SAT (src/isel/prove.lisp).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Run once a chip (the build model of tests/lib/aud<chip>.lisp). Each table becomes an expression of its
;;;; index (a tree of IFs on the index's bits, its entries the leaves), and the chip's law the description's
;;;; own (SYN-DESC: KEY, an integer expression of a code, in proportion to the frequency or its inverse; LEVEL-Q,
;;;; a code's attenuation in quarter dB). PROVE-SAME then proves, for every index (and every code), that a
;;;; property is 1:
;;;;
;;;;   pitch rising   two playable pitches next to each other: the second's frequency not below the first's
;;;;   pitch bound    a playable pitch's code within 50 cents of the pitch: its key between the bounds of the
;;;;                  pitch's frequency x 2^(+-1/24), in keys (the bounds from KEY-HZ, rounded inward)
;;;;   pitch complete an unplayable pitch (#xFFFF): no code of the chip's segments has a key within its bounds
;;;;   level rising   the level codes rising with the attenuation
;;;;   level nearest  each attenuation's code nearest it: no level code's attenuation nearer
;;;;
;;;; The nearest pitch code is not proved (the distance in cents is a logarithm): tests/lib/synth.lisp checks
;;;; it within 50 cents, and the bound above proves it.

(in-package :lib)

(defun sp-tree (vals var bits)
  "the expression of VALS (a vector of 2^BITS integers) at index VAR: IFs on VAR's bits, the top bit first"
  (labels ((at (lo k)
             (if (< k 0)
                 (aref vals lo)
                 (let ((a (at lo (- k 1))) (b (at (+ lo (ash 1 k)) (- k 1))))
                   (if (equal a b) a `(if (= (logand (ash ,var ,(- k)) 1) 1) ,b ,a))))))
    (at 0 (- bits 1))))

(defun sp-key (code-expr)
  "the chip's KEY with CODE as CODE-EXPR"
  `(let ((code ,code-expr)) ,(getf (syn-desc) :key)))

(defun sp-prove (what prop fields)
  (let ((r (isel:prove-same `(if ,prop 1 0) 1 :fields fields)))
    (format t "~a: ~(~a~)~%" what (car r))
    (unless (eq (car r) :proved) (format t "  ~s~%" r))))

(let* ((d (syn-desc)) (hz (eval `(function ,(getf d :key-hz))))
       (pt (make-array 2048)) (lo (make-array 2048)) (hi (make-array 2048))
       (up (< (funcall hz 100) (funcall hz 101)))
       (segs (getf d :segments)))
  (dotimes (p 2048)
    (setf (aref pt p) (aref *syn-pitch* p))
    ;; the keys whose frequency is within 2^(+-1/24) of the pitch's: by bisection on the key's law
    (let ((f (* 440d0 (expt 2d0 (/ (- (/ p 16d0) 69) 12d0)))))
      (flet ((key-at (target)
               (let ((a 1) (b (ash 1 24)))
                 (loop while (> (- b a) 1) do
                   (let ((m (floor (+ a b) 2))) (if (eq up (< (funcall hz m) target)) (setq a m) (setq b m))))
                 a)))
        ;; rising: keys in [key-at(f-)+1, key-at(f+)]; falling: [key-at(f+)+1, key-at(f-)] (a the last on the near side)
        (let ((k- (key-at (* f (expt 2d0 (/ -1d0 24))))) (k+ (key-at (* f (expt 2d0 (/ 1d0 24))))))
          (if up
              (setf (aref lo p) (+ k- 1) (aref hi p) k+)
              (setf (aref lo p) (+ k+ 1) (aref hi p) k-))))))
  (let ((tp (sp-tree pt 'p 11)) (tq (sp-tree pt '(+ p 1) 11))
        (tlo (sp-tree lo 'p 11)) (thi (sp-tree hi 'p 11))
        (valid `(or ,@(mapcar (lambda (s) `(and (<= ,(first s) c) (<= c ,(second s)))) segs))))
    (format t "chip ~d: ~d pitch codes, keys ~a with the frequency~%" (aout-synth-chip)
            (count-if (lambda (c) (/= c #xFFFF)) pt) (if up "rising" "falling"))
    (sp-prove "pitch rising"
              `(or (>= p 2047) (= ,tp #xFFFF) (= ,tq #xFFFF)
                   (,(if up '<= '>=) ,(sp-key tp) ,(sp-key tq)))
              '((p . 11)))
    (sp-prove "pitch bound"
              `(or (= ,tp #xFFFF) (and (<= ,tlo ,(sp-key tp)) (<= ,(sp-key tp) ,thi)))
              '((p . 11)))
    (sp-prove "pitch complete"
              `(or (/= ,tp #xFFFF) (not ,valid) (< ,(sp-key 'c) ,tlo) (> ,(sp-key 'c) ,thi))
              '((p . 11) (c . 16)))))

(let* ((d (syn-desc)) (codes (getf d :levels)) (lt (make-array 256)))
  (dotimes (q 256) (setf (aref lt q) (aref *syn-level* q)))
  (let ((tq (sp-tree lt 'q 8)) (tq1 (sp-tree lt '(+ q 1) 8))
        (lq (lambda (c) `(let ((code ,c)) ,(getf d :level-q)))))
    (sp-prove "level rising" `(or (>= q 255) (<= ,tq ,tq1)) '((q . 8)))
    (sp-prove "level nearest"
              `(or (not (or ,@(mapcar (lambda (c) `(= c ,c)) codes)))
                   (>= (abs (- ,(funcall lq 'c) q)) (abs (- ,(funcall lq tq) q))))
              '((q . 8) (c . 8)))))
