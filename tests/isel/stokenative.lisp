;; STOKE's chains as ctil runs them, the C it lowered from src/isel/stokecore.lisp (docs/ctil.md,
;; "Engines"), against the same engine evaluated as Lisp (%NATIVES off): the same random searches
;; both ways, and every answer compared. Then the checks that tests/ctil/stoke_test.c made of
;; tools/ctil/src/stoke.c.
(in-package :isel)
#-ctil (defun %natives (on) (declare (ignore on)) t)
(setq *print-pretty* nil)

(defvar *sn-seed* 1)
(defun sn-rnd (n)
  (setq *sn-seed* (mod (+ (* *sn-seed* 6364136223846793005) 1442695040888963407) (ash 1 64)))
  (mod (ash *sn-seed* -17) n))
(defun sn-r64 () (logior (ash (sn-rnd (ash 1 32)) 32) (sn-rnd (ash 1 32))))
(defun sn-mask (w) (1- (ash 1 w)))

(defun sn-eval (e w vars)
  "STOKE hit E (a tree or a :SEQ) at W bits, its inputs VARS"
  (let ((m (sn-mask w)) (tmps (make-hash-table)))
    (labels ((sx (x) (let ((v (logand x m))) (if (logbitp (1- w) v) (- v (ash 1 w)) v)))
             (ev (x)
               (cond ((integerp x) (logand x m))
                     ((eq (first x) :var) (nth (second x) vars))
                     ((eq (first x) :tmp) (gethash (second x) tmps))
                     ((eq (first x) :seq)
                      (dolist (b (second x)) (setf (gethash (first b) tmps) (ev (second b))))
                      (ev (third x)))
                     (t (let ((a (ev (second x))) (b (if (third x) (ev (third x)) 0))
                              (c (if (fourth x) (ev (fourth x)) 0)))
                          (logand m (ecase (first x)
                                      (:add (+ a b)) (:sub (- a b)) (:mul (* a b)) (:and (logand a b))
                                      (:or (logior a b)) (:xor (logxor a b)) (:not (lognot a)) (:neg (- a))
                                      (:shl (ash a b)) (:shr (ash a (- b))) (:sar (ash (sx a) (- b)))
                                      (:andn (logand (lognot a) b)) (:blsr (logand a (1- a)))
                                      (:blsi (logand a (- a))) (:blsmsk (logxor a (1- a)))
                                      (:ltu (if (< a b) 1 0)) (:lts (if (< (sx a) (sx b)) 1 0))
                                      (:eq (if (= a b) 1 0)) (:sel (if (/= a 0) b c)))))))))
      (ev e))))

(defun sn-target (w np)
  "a random function of NP inputs of W bits that a short program computes"
  (let ((m (sn-mask w)) (k (sn-r64)) (kind (sn-rnd 13)))
    (lambda (xs)
      (let ((a (first xs)) (b (if (> np 1) (second xs) 7)) (c (if (> np 2) (third xs) 3)))
        (logand m (case kind
                    (0 (logand a (1- a))) (1 (logand (lognot a) b)) (2 (+ (* 4 a) 1))
                    (3 (logxor a k)) (4 (- a b)) (5 (logior (logand a b) c)) (6 (ash a 3))
                    (7 (if (< a b) a b)) (8 a) (9 (+ a b)) (10 (logxor a b)) (11 (- a))
                    (t (* a b))))))))

(defun sn-search ()
  "a random search: its arguments and %STOKE-SEARCH's answer"
  (let* ((w (if (= (sn-rnd 2) 0) (nth (sn-rnd 4) '(8 16 32 64)) (1+ (sn-rnd 64))))
         (np (1+ (sn-rnd 3)))
         (f (sn-target w np))
         (tests (loop repeat (+ 3 (sn-rnd 10))
                      collect (let ((xs (loop repeat np collect (logand (sn-r64) (sn-mask w)))))
                                (cons xs (funcall f xs)))))
         (start (case (sn-rnd 4)
                  (0 '(:add (:var 0) (:xor (:var 0) 5)))
                  (1 '(:sel (:var 0) (:var 0) (:neg (:var 0))))
                  (2 (sn-rnd 300))
                  (t nil)))
         (args (list w np tests start (1+ (sn-rnd 8)) (+ 100 (sn-rnd 400)) (1+ (sn-rnd 5))
                     (nth (sn-rnd 4) '(nil 1 0.5 2.5d0)) (sn-r64) (sn-rnd 2) (sn-rnd 2)
                     (nth (sn-rnd 3) '(nil ((:shl . 8) (:shr . 8) (:sar . 8)) ((:mul . 1.5) (:add . 0))))
                     (nth (sn-rnd 3) '(:cpu :gpu :auto)))))
    (list args (apply #'%stoke-search args))))

(defun sn-all (n)
  (setq *sn-seed* 7)
  (loop repeat n collect (sn-search)))

(let* ((c (progn (%natives t) (sn-all 40)))
       (l (progn (%natives nil) (prog1 (sn-all 40) (%natives t)))))
  (format t "stokenative: 40 searches (~D hits, ~D proposals); the C and the Lisp ~:[differ~;agree~]~%"
          (reduce #'+ (mapcar (lambda (x) (length (first (second x)))) c))
          (reduce #'+ (mapcar (lambda (x) (second (second x))) c))
          (equalp c l))
  (loop for x in c for y in l for i from 0
        do (unless (equalp x y) (format t "stokenative: search ~D differs: ~S~%" i (list x y)))))

;;; ---- the checks of tests/ctil/stoke_test.c ------------------------------------------------

(defun sn-start (slots)
  "the start program: each slot (op (kind ix k) ...)"
  (loop for (op . opnds) in slots for i from 0
        do (stkc-start-op i op)
           (loop for (kind ix k) in opnds for q from 0 do (stkc-start-opnd i q kind ix k))))

;; exp(-d): bit-exact ends, monotone, within 0.005
(let ((prev #xFFFFFFFF) (ok t))
  (dolist (d '(0d0 0.25d0 0.5d0 0.693147d0 1d0 2d0 4d0 8d0 12d0))
    (let* ((got (stkc-exp-neg (floor (+ (* d 65536) 0.5d0)))))
      (unless (and (<= got prev) (<= (abs (- (/ got 4294967296d0) (exp (- d)))) 0.005d0)) (setq ok nil))
      (setq prev got)))
  (format t "stoke exp-neg: (0) all ones ~A, (22.0) 0 ~A, monotone and within 0.005 ~A~%"
          (= (stkc-exp-neg 0) #xFFFFFFFF) (= (stkc-exp-neg 1441792) 0) ok))

;; a program run: SAR's sign, a bad shift, BMI1, LTS and SEL
(flet ((run1 (w np len slots ins)
         (stkc-begin w np len 0 1 0 1 1)
         (sn-start slots)
         (loop for v in ins for p from 0 do (stkc-test-in 0 p v))
         (stkc-test-out 0 0)
         (stkc-prepare)
         (list (stkc-run-start 0) (stkc-cost-start 4))))
  (format t "stoke run: SAR 32 ~A, SHL by the width bad ~A, ANDN 16 ~A, BLSR ~A, BLSI ~A, BLSMSK ~A, LTS + SEL ~A~%"
          (equal (run1 32 1 1 `((,+stko-sar+ (0 0 0) (2 0 4))) '(#x80000000)) '(#xF8000000 0))
          (equal (run1 32 1 1 `((,+stko-shl+ (0 0 0) (2 0 32))) '(#x80000000)) '(0 1))
          (equal (run1 16 2 1 `((,+stko-andn+ (0 0 0) (0 1 0))) '(#xF0F0 #x0FF0)) '(#x0F00 0))
          (equal (run1 16 2 1 `((,+stko-blsr+ (0 0 0) (0 1 0))) '(#xA8 #x0FF0)) '(#xA0 0))
          (equal (run1 16 2 1 `((,+stko-blsi+ (0 0 0) (0 1 0))) '(#xA8 #x0FF0)) '(#x08 0))
          (equal (run1 16 2 1 `((,+stko-blsmsk+ (0 0 0) (0 1 0))) '(#xA8 #x0FF0)) '(#x0F 0))
          (equal (run1 32 2 2 `((,+stko-lts+ (0 0 0) (0 1 0)) (,+stko-sel+ (1 0 0) (2 0 42) (2 0 99)))
                       '(#xFFFFFFFF 1))
                 '(42 0)))
  ;; the bad shift's cost: 8 units, and the width's distance in units, and the price
  (stkc-begin 32 1 1 0 1 0 1 1)
  (sn-start `((,+stko-shl+ (0 0 0) (2 0 32))))
  (stkc-test-in 0 0 #x12345678)
  (stkc-test-out 0 0)
  (stkc-prepare)
  (let ((cost (stkc-cost-start 0)))
    (format t "stoke cost: a bad shift adds the width to the distance ~A~%"
            (and (= (stkc-cost-start 1) 32) (= cost (+ (* 8 64) (* 32 64) (stkc-cost-start 2)))))))

;; the live slots: a dead MUL, an UNUSED slot and a dead XOR out; slot 4's operand renumbered
(progn
  (stkc-begin 32 1 5 0 1 0 1 0)
  (sn-start `((,+stko-mul+ (0 0 0) (0 0 0)) (,+stko-add+ (0 0 0) (2 0 1)) (,+stko-unused+)
              (,+stko-xor+ (1 0 0) (2 0 7)) (,+stko-shl+ (1 1 0) (2 0 2))))
  (stkc-prepare)
  (let ((n (stkc-live-start)))
    (stkc-cost-start 0)
    (format t "stoke live: 5 slots to 2 ~A, in order ~A, temp 1 -> 0 ~A, the price of the live ones only ~A~%"
            (= n 2)
            (and (= (stkc-p-op +stkp-norm+ 0) +stko-add+) (= (stkc-p-op +stkp-norm+ 1) +stko-shl+))
            (and (= (stkc-p-kind +stkp-norm+ 1 0) 1) (= (stkc-p-ix +stkp-norm+ 1 0) 0))
            (and (= (stkc-cost-start 3) 2) (= (stkc-cost-start 2) 128)))))

;; Metropolis: a worse proposal is not always taken, distance 0 kept
(progn
  (stkc-begin 32 1 4 600 1 #x1122334455667788 1 0)
  (stkc-beta 4096)
  (sn-start `((,+stko-add+ (0 0 0) (0 0 0))))
  (dotimes (i 16)
    (let ((x (logand (+ (* i #x01020305) 3) #xFFFFFFFF)))
      (stkc-test-in i 0 x)
      (stkc-test-out i (logand (* 2 x) #xFFFFFFFF))))
  (stkc-prepare)
  (stkc-chain 0)
  (format t "stoke metropolis: 600 proposals ~A, fewer than 540 accepted ~A, distance 0 kept ~A~%"
          (= (stkc-out 0 2) 600) (< (stkc-out 0 3) 540)
          (and (= (stkc-out 0 0) 1) (<= (stkc-out 0 1) 64))))

;; synthesis and replay: BLSR, ANDN, and 4 * x from 5 slots
(let* ((m32 #xFFFFFFFF)
       (blsr (loop for i below 16
                   collect (let ((x (if (= i 0) 0 (logand (+ (* i #x12345679) (ash 1 (logand i 15))) m32))))
                             (cons (list x) (logand x (1- x))))))
       (r1 (%stoke-search 32 1 blsr nil 4 6000 8 nil #xCAFEBABE12345678 t nil nil :cpu))
       (r2 (%stoke-search 32 1 blsr nil 4 6000 8 nil #xCAFEBABE12345678 t nil nil :cpu))
       (h (first (first r1))))
  (format t "stoke synth blsr: cpu ~A, the same twice ~A, 1 slot ~A, on 16 more inputs ~A~%"
          (eq (fifth r1) :cpu) (equal r1 r2) (and h (= (third h) 1) (= (second h) 64))
          (and h (loop for i from 1 to 16
                       always (let ((x (logand (* #x98765431 i) m32)))
                                (= (sn-eval (first h) 32 (list x)) (logand x (1- x))))))))
(let* ((tests (loop for i below 16
                    collect (let ((a (logand (* i #x1020304050607081) (sn-mask 64)))
                                  (b (logand (* (+ i 3) #xFEDCBA9876543213) (sn-mask 64))))
                              (cons (list a b) (logand (lognot a) b (sn-mask 64))))))
       (h (first (first (%stoke-search 64 2 tests nil 4 6000 8 nil #xDEADBEEF87654321 t nil nil :cpu)))))
  (format t "stoke synth andn 64: 1 slot ~A~%" (and h (= (third h) 1) (= (second h) 64))))
(let* ((tests (loop for i below 16
                    collect (let ((x (logand (+ (* i #x0123456789ABCDEF) 5) (sn-mask 64))))
                              (cons (list x) (logand (* 4 x) (sn-mask 64))))))
       (start '(:add (:xor (:add (:add (:add (:var 0) (:var 0)) (:var 0)) (:var 0)) 0) 0))
       (h (first (first (%stoke-search 64 1 tests start 6 6000 8 nil #x4242424212345678 t nil nil :cpu)))))
  (format t "stoke compress 4 * x from 5 slots: 1 slot ~A~%" (and h (= (third h) 1) (<= (second h) 64))))

;; no GPU runs the chains until ctil's kernel dispatch: a GPU request runs them on the CPU
(let ((r (%stoke-search 16 1 '(((1) . 2) ((3) . 6)) nil 2 100 32 nil 5 t nil nil :gpu)))
  (format t "stoke gpu: none ~A, a GPU request runs on the CPU ~A~%"
          (null (car (%stoke-gpu-info))) (eq (fifth r) :cpu)))
