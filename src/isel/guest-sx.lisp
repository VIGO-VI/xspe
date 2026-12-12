;;;; guest-sx.lisp - SX's neutral forms as a guest: one core body for each.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; SX (src/present/sx.lisp) writes a shader as neutral forms (:add, :shl,
;;;; :lt, ...). Each form means one body in the core vocabulary, the same
;;;; vocabulary the host tiles are written in. The pair fronts (sxspv.lisp and
;;;; sxair.lisp) cover these bodies at build time and generate the emitter the
;;;; presenter calls at run time.
;;;;
;;;; The kinds are SX's: 0 i32, 1 i64, 2 bool, 3 f32, 4 f64 (sx.lisp:73-77).

(in-package :isel)

(defun sx-kind-width (kind)
  "the bit width of SX kind KIND, or nil for a kind this file does not describe"
  (case kind (0 32) (1 64) (2 32) (3 32) (4 64) (t nil)))

(defun sx-guest-result-kind (op kind)
  "the SX kind of the result of neutral OP at operand kind KIND"
  (case op
    ((:lt :le :gt :ge :eq :ne :flt :fle :fgt :fge :feq) 2)
    ((:not) (if (= kind 2) 2 kind))
    (t kind)))

(defun sx-guest-operand-kinds (op kind)
  "the SX kinds of the operands of neutral OP at kind KIND"
  (case op
    ((:shl :shr :lsr) (list kind kind))
    ((:not :neg :fneg :fabs :floor) (list kind))
    (t (list kind kind))))

(defun sx-guest-body (op kind)
  "the core body of neutral OP at SX kind KIND over the leaves A, B and N, or nil.
   The body is the meaning of the form, not a host's encoding of it."
  (let ((w (sx-kind-width kind)))
    (and w
         (case op
           (:add (list 'wrap w (list '+ 'a 'b)))
           (:sub (list 'wrap w (list '- 'a 'b)))
           (:mul (list 'wrap w (list '* 'a 'b)))
           (:and (list 'logand 'a 'b))
           (:or (list 'logior 'a 'b))
           (:xor (list 'logxor 'a 'b))
           (:not (if (= kind 2) (list 'logxor 'a 1)
                     (list 'wrap w (list 'lognot 'a))))
           (:neg (list 'wrap w (list '- (list 'sext w 'a))))
           (:shl (list 'wrap w (list 'ash 'a 'b)))
           (:shr (list 'wrap w (list 'ash (list 'sext w 'a) (list '- 'b))))
           (:lsr (list 'ash 'a (list '- 'b)))
           (:sdiv (list 'wrap w (list 'truncate (list 'sext w 'a) (list 'sext w 'b))))
           (:srem (list 'wrap w (list 'rem (list 'sext w 'a) (list 'sext w 'b))))
           (:lt (list 'b2i (list '< (list 'sext w 'a) (list 'sext w 'b))))
           (:le (list 'b2i (list '<= (list 'sext w 'a) (list 'sext w 'b))))
           (:gt (list 'b2i (list '> (list 'sext w 'a) (list 'sext w 'b))))
           (:ge (list 'b2i (list '>= (list 'sext w 'a) (list 'sext w 'b))))
           (:eq (list 'b2i (list '= 'a 'b)))
           (:ne (list 'b2i (list '/= 'a 'b)))
           (:fadd (list 'fadd :f32 :rne 'a 'b))
           (:fsub (list 'fsub :f32 :rne 'a 'b))
           (:fmul (list 'fmul :f32 :rne 'a 'b))
           (:fdiv (list 'fdiv :f32 :rne 'a 'b))
           (:flt (list 'flt :f32 'a 'b)) (:fle (list 'fle :f32 'a 'b))
           (:fgt (list 'flt :f32 'b 'a)) (:fge (list 'fle :f32 'b 'a))
           (:feq (list 'feq :f32 'a 'b))
           (:fneg (list 'fneg :f32 'a))
           (:fabs (list 'fabs :f32 'a))
           (:floor (list 'floor :f32 'a))
           (t nil)))))

(defun sx-tile-unguarded (tile)
  "TILE with its undefined guard removed, for a shift whose count the presenter masks, as the hand-written sink did"
  (let ((body (getf tile :body)))
    (if (and (consp body) (eq (car body) 'if) (= (length body) 4)
             (consp (third body))
             (member (car (third body)) '(undefined undefined-behavior)))
        (let ((copy (copy-list tile)))
          (setf (getf copy :body) (fourth body))
          copy)
        tile)))

(defun sx-leaf-p (expr kind leaves)
  "a free operand of an SX lane: one of the body's leaves, or a constant"
  (declare (ignore kind))
  (or (member expr leaves)
      (integerp expr)
      (member expr '(t nil))))

(defun sx-result-rkind (op kind)
  "the cover's kind of the result of neutral OP at SX kind KIND"
  (case op
    ((:lt :le :gt :ge :eq :ne :flt :fle :fgt :fge :feq) :bool)
    ((:not) (if (= kind 2) :bool :u32))
    (t (case kind (0 :u32) (1 :u64) (2 :bool) (3 :f32) (4 :f64)))))

(defun sx-plan-ssa (plan)
  "PLAN as steps (var op rkind okinds args...), a step repeated once"
  (let ((out nil) (n 0) (seen nil))
    (labels ((emit (p)
               (cond ((eq (car p) :leaf) (second p))
                     ((cdr (assoc p seen :test #'equal)))
                     (t (destructuring-bind (op rkind okinds &rest kids) (cdr p)
                          (let ((args (mapcar #'emit kids))
                                (v (intern (format nil "%~D" (incf n)) :isel)))
                            (push (list* v op rkind okinds args) out)
                            (push (cons p v) seen)
                            v))))))
      (emit plan)
      (nreverse out))))
