;; SUBLEQ as a guest: programs assembled at transpile time, run by each model's interpreter
;; (M-run). The same file is evaluated (subleq_prog: ctil --eval, run.lisp calling main) and
;; lowered to C (lower_subleq): both must print the same.
;;
;;   hello  [ESO-SUBLEQ]'s "Hello, world!" (CC0), as the page's numbers: it writes through
;;          B = -1 and ends with a jump to -1
;;   mul    ours: 6 * 7 by adding 7 six times, the product written as a byte ('*', 42)
;;          and a countdown, one byte a turn, "321": the loop of an add, a decrement and
;;          a branch on the counter that every SUBLEQ compiler makes ([MK2011] section 4)
;;   rule   ours: 0 - 0 to L, which SUBLEQ takes and SUBNEG does not ('L' or 'F' out),
;;          then 0 - 1 to (-1), which both take: the halt
;; hello and mul run on the models whose rule is SUBLEQ's (<= 0); rule on every model.
(in-package :isa.subleq)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun cells (l)
    "the cells of L as a vector of 64-bit integers"
    (make-array (length l) :element-type '(signed-byte 64) :initial-contents l)))

(defconstant +hello-n+ 54)
(defparameter *hello*
  (cells (subleq-read-numbers "12 12 3 36 37 6 37 12 9 37 37 12 0 -1 15 38 36 18 12 12 21 53 37 24
37 12 27 37 37 30 36 12 -1 37 37 0 39 0 -1 72 101 108 108 111 44 32 87 111 114 108 100 33 10 53")))
(declaim (type (simple-array (signed-byte 64) (54)) *hello*))

(defparameter *mul*
  (cells (subleq-assemble
           '(;; p += 7, six times: n counts down from 6
             loop
             (subleq seven z) (subleq z p) (subleq z)        ; p -= -7 by way of z = -7
             (subleq one n done)                             ; n -= 1; n <= 0: done
             (subleq z z loop)                               ; a jump
             done
             (subleq p (- 1))                                ; out: p, 42 '*'
             ;; the countdown: out '0' + k for k = 3, 2, 1
             cd
             (subleq z z) (subleq k z) (subleq c48 z) (subleq z t) (subleq z)     ; t = k + '0'
             (subleq t (- 1)) (subleq t)                     ; out t, t = 0
             (subleq one k end) (subleq z z cd)
             end (subleq z z (- 1))
             (def seven 7) (def z 0) (def p 0) (def one 1) (def n 6) (def k 3) (def t 0)
             (def c48 48)))))
(defconstant +mul-n+ 56)
(declaim (type (simple-array (signed-byte 64) (56)) *mul*))

(defparameter *rule*
  (cells (subleq-assemble
           '((subleq z z l)
             (subleq cf (- 1)) (subleq one z2 (- 1))
             l (subleq cl (- 1)) (subleq one z2 (- 1))
             (def z 0) (def z2 0) (def one 1) (def cl 76) (def cf 70)))))
(defconstant +rule-n+ 20)
(declaim (type (simple-array (signed-byte 64) (20)) *rule*))

(defvar *cpu* (make-subleq))
(declaim (type subleq *cpu*))

(defmacro load-cells (w prog n)
  `(dotimes (i ,n)
     (subleq-set-word ,w i (wrap ,w (aref ,prog i)))))

;; PROG (N cells) on each model of the build (whose branch rule is RULE, or any with nil): its
;; output, then the instructions it ran and how it ended
(defmacro run-on-models (prog n &optional rule)
  `(progn
     ,@(mapcar (lambda (m)
                 (let ((w (subleq-model-value m :word)))
                   `(let ((cpu *cpu*))
                      (load-cells ,w ,prog ,n)
                      (setf (subleq-pc cpu) 0 (subleq-exc cpu) +exc-none+)
                      (host-write-string ,(format nil "~(~A~): " m))
                      (let ((k (,(subleq-sym m 'run) cpu 100000)))
                        (host-newline)
                        (host-write-string "  ran ")
                        (host-write-dec k)
                        (host-write-string (if (subleq-halted-p cpu) " halted" " did not halt"))
                        (host-newline)))))
               (remove-if-not (lambda (m) (or (null rule) (eq (subleq-model-value m :branch) rule)))
                              (subleq-models)))))

(define-entry main "main" ()
  (host-write-string "hello") (host-newline)
  (run-on-models *hello* +hello-n+ :leq)
  (host-write-string "mul") (host-newline)
  (run-on-models *mul* +mul-n+ :leq)
  (host-write-string "rule") (host-newline)
  (run-on-models *rule* +rule-n+)
  0)
