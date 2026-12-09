;; SUBLEQ's idioms (src/isa/subleq/idiom.lisp), proved for every model of the build:
;;  1. the step rule: the definsn's writes (symexec, isel) are, by SAT, "Mem[B] := Mem[B] -
;;     Mem[A] mod 2^W; npc := C if s(result) <= 0 (leq) or < 0 (lt), else npc" for every A
;;     and B in the memory, the I/O address apart; and the other rule is refuted;
;;  2. each entry, derived from that rule by symbolic execution over linear forms mod 2^W:
;;     proved under the models its :branch names, refuted (with the reason) under the others;
;;  3. the loops' pass counts (LOOP-PASSES) at the bounds of the cases of the header's
;;     derivation: a check of the code against the derivation, not the proof;
;;  4. a run with the idioms against a plain run, on a program of every entry.
(in-package :isel)

(defvar *wrong* 0)
(defun note (ok fmt &rest args)
  (format t "~:[WRONG ~;~]~A~%" ok (apply #'format nil fmt args))
  (unless ok (incf *wrong*)))

(defun sq (name) (intern (string name) :isa.subleq))
(defun mv (m key) (isa.subleq:subleq-model-value m key))

;;; ---- 1. the step rule -----------------------------------------------------------------

(defun slots (x)
  (cond ((equal x '(isa.subleq:subleq-pc cpu)) '(:slot pc))
        ((equal x '(isa.subleq:subleq-npc cpu)) '(:slot npc))
        ((consp x) (cons (slots (car x)) (slots (cdr x))))
        (t x)))

(defun rule-writes (m kind assume)
  (let* ((w (mv m :word)) (r (sq 'r)) (a (sq 'a)) (b (sq 'b)) (cell (sq 'cell)))
    (let ((*isa-context* (isa.subleq:subleq-model-isa m)) (*assume* assume))
      (symexec (mapcar #'canon
                       `((let ((,r (wrap ,w (- (,cell ,b) (,cell ,a)))))
                           (,(sq 'set-cell) ,b ,r)
                           (when (,(if (eq kind :leq) '<= '<) (sext ,w ,r) 0)
                             (branch-to (,cell (+ (insn-pc) 2)))))))))))

(defun place (writes key) (cdr (assoc key writes :test #'equal)))

(defun prove-rule (m kind)
  "the definsn of M against the rule of branch KIND: (npc-result store-result)"
  (let* ((w (mv m :word)) (a (sq 'a)) (b (sq 'b)) (ones (1- (ash 1 w))) (mw (mv m :mem-words))
         (isa (isa.subleq:subleq-model-isa m)) (i (find-insn isa (sq 'subleq)))
         (fields `((,a . ,w) (,b . ,w)))
         (guard `(and (/= ,a ,ones) (/= ,b ,ones) (< ,a ,mw) (< ,b ,mw)))
         (npc '(:place (isa.subleq:subleq-npc cpu)))
         ;; the store is under the guard: the writes with the guard's tests folded true
         (in `((,a . 10) (,b . 11))))
    (list (prove-same (slots (place (guest-writes i nil) npc)) (slots (place (rule-writes m kind nil) npc))
                      :isa isa :fields fields :assume guard :slots '((pc . 64) (npc . 64)))
          (prove-store-same (place (guest-writes i in) '(:effect mem-write))
                            (place (rule-writes m kind in) '(:effect mem-write))
                            :isa isa :fields fields :slots '((pc . 64) (npc . 64))))))

(dolist (m (isa.subleq:subleq-models))
  (let ((kind (mv m :branch)))
    (destructuring-bind (npc store) (prove-rule m kind)
      (note (equal npc '(:proved)) "~(~6A~) rule ~(~A~): npc ~S" m kind npc)
      (note (equal store '(:proved)) "~(~6A~) rule ~(~A~): Mem[B] ~S" m kind store))
    (let ((other (first (prove-rule m (if (eq kind :leq) :lt :leq)))))
      (note (eq (first other) :refuted) "~(~6A~) the other rule: npc ~S" m (first other)))))

;;; ---- 2. the entries -------------------------------------------------------------------
;; A linear form: ((:k . constant) (name . coefficient) ...), coefficients mod 2^W, sorted.

(defun lin-norm (w terms)
  (let ((acc nil))
    (dolist (tm terms)
      (let ((e (assoc (car tm) acc)))
        (if e (setf (cdr e) (+ (cdr e) (cdr tm))) (push (cons (car tm) (cdr tm)) acc))))
    (sort (remove-if (lambda (tm) (zerop (cdr tm)))
                     (mapcar (lambda (tm) (cons (car tm) (mod (cdr tm) (ash 1 w)))) acc))
          #'string< :key (lambda (tm) (string (car tm))))))

(defun lin-sub (w x y) (lin-norm w (append x (mapcar (lambda (tm) (cons (car tm) (- (cdr tm)))) y))))
(defun lin-const-p (x) (every (lambda (tm) (eq (car tm) :k)) x))
(defun lin-value (x) (or (cdr (assoc :k x)) 0))
(defun lin-of (w e)
  "an entry's expression as a linear form"
  (cond ((integerp e) (lin-norm w (list (cons :k e))))
        ((symbolp e) (lin-norm w (list (cons e 1))))
        ((eq (first e) '+) (lin-norm w (loop for y in (rest e) append (lin-of w y))))
        ((eq (first e) '-) (lin-sub w (lin-of w (second e)) (lin-norm w (loop for y in (cddr e) append (lin-of w y)))))
        (t (error "idiom: ~S is not linear" e))))

(defun holds (w kind d)
  "the branch of KIND on result D: t, nil, or :unknown"
  (if (lin-const-p d)
      (let ((s (let ((v (lin-value d))) (if (logbitp (1- w) v) (- v (ash 1 w)) v))))
        (if (eq kind :leq) (<= s 0) (< s 0)))
      :unknown))

(defun sym-run (e w kind)
  "the paths of one pass of entry E: ((conditions env end) ...), END :start :end or a name"
  (let* ((code (isa.subleq::idiom-prop e :code)) (n (length code))
         (env0 (mapcar (lambda (x) (cons x (let ((p (assoc x (isa.subleq::idiom-prop e :pre))))
                                             (lin-of w (if p (second p) x)))))
                       (isa.subleq::idiom-operands e)))
         (done nil))
    (labels ((go-on (k env conds steps)
               (cond ((> steps 64) (error "idiom ~S: no end" (first e)))
                     ((= k n) (push (list (reverse conds) env :end) done))
                     ((and (= k 0) (> steps 0)) (push (list (reverse conds) env :start) done))
                     (t (destructuring-bind (a b &optional c) (nth k code)
                          (let* ((d (lin-sub w (cdr (assoc b env)) (cdr (assoc a env))))
                                 (env2 (cons (cons b d) (remove b env :key #'car)))
                                 (to (cond ((null c) (1+ k)) ((eq c :start) 0) ((eq c :end) n) (t c)))
                                 (h (holds w kind d)))
                            (cond ((eql to (1+ k)) (go-on (1+ k) env2 conds (1+ steps)))
                                  ((eq h t) (if (symbolp to) (push (list (reverse conds) env2 to) done)
                                                (go-on to env2 conds (1+ steps))))
                                  ((null h) (go-on (1+ k) env2 conds (1+ steps)))
                                  (t (go-on (1+ k) env2 (cons (list :not d) conds) (1+ steps))
                                     (if (symbolp to) (push (list (reverse (cons (list :is d) conds)) env2 to) done)
                                         (go-on to env2 (cons (list :is d) conds) (1+ steps)))))))))))
      (go-on 0 env0 nil 0))
    (nreverse done)))

(defun env-is (w env want)
  "does ENV hold the cells WANT ((name lin) ...), every other name its old value?"
  (every (lambda (x) (let ((p (assoc (car x) want))) (equal (cdr x) (if p (second p) (lin-of w (car x)))))) env))

(defun prove-entry (e w kind)
  "-> :proved or a reason"
  (let* ((paths (sym-run e w kind)) (pre (isa.subleq::idiom-prop e :pre))
         (lins (lambda (spec) (mapcar (lambda (p) (list (first p) (lin-of w (second p)))) spec))))
    (if (isa.subleq::idiom-prop e :loop)
        (destructuring-bind (cnt &key post) (isa.subleq::idiom-prop e :loop)
          (let* ((after (append (funcall lins `(,@post (,cnt (- ,cnt 1)))) (funcall lins pre)))
                 (exit (find :end paths :key #'third)) (back (find :start paths :key #'third))
                 (test (lin-of w `(- ,cnt 1))))
            (cond ((/= (length paths) 2) (format nil "~D paths, not an exit and a jump back" (length paths)))
                  ((not (and exit back)) (format nil "the paths end at ~S" (mapcar #'third paths)))
                  ((not (equal (first exit) `((:is ,test)))) (format nil "the exit's condition is ~S" (first exit)))
                  ((not (equal (first back) `((:not ,test)))) (format nil "the jump back's condition is ~S" (first back)))
                  ((not (and (env-is w (second exit) after) (env-is w (second back) after)))
                   "a pass does not give the body's values")
                  (t :proved))))
        (let ((want (funcall lins (isa.subleq::idiom-prop e :post)))
              (to (or (isa.subleq::idiom-prop e :pc) :end)))
          (cond ((/= (length paths) 1) (format nil "~D paths" (length paths)))
                ((not (eq (third (first paths)) to)) (format nil "it ends at ~S, not ~S" (third (first paths)) to))
                ((not (env-is w (second (first paths)) want)) (format nil "the cells are ~S" (second (first paths))))
                (t :proved))))))

(dolist (m (isa.subleq:subleq-models))
  (let ((w (mv m :word)) (kind (mv m :branch)))
    (dolist (e isa.subleq::*subleq-idioms*)
      (let ((r (prove-entry e w kind)) (claimed (isa.subleq::idiom-for-branch-p e kind)))
        (note (if claimed (eq r :proved) (not (eq r :proved)))
              "~(~6A~) ~(~6A~) ~:[not claimed~;claimed~]: ~A" m (first e) claimed r)))))

;; a wrong entry is refuted: an add that does not clear B first is no move
(let ((r (prove-entry '(move :code ((a z) (z b) (z z)) :pre ((z 0)) :post ((b a) (z 0))) 32 :leq)))
  (note (not (eq r :proved)) "a move with no clear: ~A" r))

;;; ---- 3. the pass counts at the bounds ----------------------------------------------------

(defmacro passes-at (w n) `(isa.subleq::loop-passes ,w ,n))
(dolist (c `((8 1 1) (8 127 127) (8 0 1) (8 ,(wrap 8 -1) 1) (8 ,(wrap 8 -127) 1) (8 ,(wrap 8 -128) 128)
             (32 ,(wrap 32 -2147483648) 2147483648) (64 ,(wrap 64 (- (ash 1 63))) ,(ash 1 63))))
  (destructuring-bind (w n want) c
    (let ((got (ecase w (8 (passes-at 8 n)) (32 (passes-at 32 n)) (64 (passes-at 64 n)))))
      (note (= got want) "passes w ~D n ~D: ~D" w n got))))

;;; ---- 4. runs with and without the idioms ------------------------------------------------
;; every entry once (the runs try them where a jump lands: the program starts with one): a move, a clear, the product loop, the count loop, a jump, the halt

(defparameter *prog*
  (isa.subleq:subleq-assemble
   '((subleq r r) (subleq p z) (subleq z r) (subleq z z)
     (subleq x x)
     loop (subleq p z) (subleq z b) (subleq z z) (subleq one n end) (subleq z z loop)
     end
     loop2 (subleq one m end2) (subleq z z loop2)
     end2 (subleq z z halt) (data 9 9 9)
     halt (subleq z z -1)
     (def p 7) (def r 3) (def x 5) (def b 2) (def n 1000) (def m 500) (def z 0) (def one 1))))

(defun cells-of (w)
  (loop for i below (length *prog*)
        collect (ecase w (8 (isa.subleq:subleq-word 8 i)) (16 (isa.subleq:subleq-word 16 i))
                  (32 (isa.subleq:subleq-word 32 i)) (64 (isa.subleq:subleq-word 64 i)))))

(defun load-prog (w)
  (loop for c in *prog* for i from 0
        do (ecase w (8 (isa.subleq:subleq-set-word 8 i (wrap 8 c))) (16 (isa.subleq:subleq-set-word 16 i (wrap 16 c)))
             (32 (isa.subleq:subleq-set-word 32 i (wrap 32 c))) (64 (isa.subleq:subleq-set-word 64 i (wrap 64 c))))))

(defmacro run-both (m max)
  (let ((w (mv m :word)))
    `(let (results)
       (dolist (fast '(nil t))
         (load-prog ,w)
         (let* ((cpu (isa.subleq:make-subleq))
                (k (if fast (,(isa.subleq:subleq-sym m 'run-idioms) cpu ,max)
                       (,(isa.subleq:subleq-sym m 'run) cpu ,max))))
           (push (list k (isa.subleq:subleq-pc cpu) (isa.subleq:subleq-exc cpu) (cells-of ,w)) results)))
       (note (equal (first results) (second results)) "~(~6A~) at most ~D, with the idioms: ~D instructions, pc ~D, exception ~D~:[, NOT AS PLAIN~;~]"
             ',m ,max (first (first results)) (second (first results)) (third (first results))
             (equal (first results) (second results))))))
;; 777 and 5800 stop in the product loop and in the count loop: the idioms do whole passes that fit
(defmacro run-all ()
  `(progn ,@(loop for m in (isa.subleq:subleq-models)
                  append (mapcar (lambda (max) `(run-both ,m ,max)) '(20000 777 5800)))))
(run-all)

(format t "~D wrong~%" *wrong*)
