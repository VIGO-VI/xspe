;;;; sxair.lisp - the SX guest onto AIR: the plans.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The guest is guest-sx.lisp. At build time each neutral operator's body is
;;;; covered with the AIR host tiles (air.lisp), and the plan becomes a case of
;;;; PRESENT::SXAIR-EMIT (sxairemit.lisp), the function the presenter calls at
;;;; run time. The tile is kept only when its operands have the form's kind and
;;;; the AIR builder can write it, so the cover cannot choose an unemittable op.

(in-package :isel)

(defun sx-air-tiles (op kind)
  "the AIR host tiles of SX kind KIND that the builder can write, or nil.
   A shift's tile has its undefined guard removed, because the guest masks the
   count."
  (let ((want (case kind (0 :u32) (2 :bool) (3 :f32))))
    (and want
         (let ((tiles (append
                       (when (= kind 0)
                         (list (list :op "neg" :rkind :u32 :params '(a) :okinds '(:u32)
                                     :body (list 'wrap 32 (list '- (list 'sext 32 'a))))))
                       (remove-if-not
                        (lambda (tile)
                          (and (every (lambda (k) (eq k want)) (getf tile :okinds))
                               (assoc (getf tile :op) *air-emit-ops* :test #'equal)))
                        (case kind
                          ((0 2) (air-int-tiles 1))
                          (3 (air-float-tiles *air-fenv* 1)))))))
           (if (member op '(:shl :shr :lsr :sdiv :srem))
               (mapcar #'sx-tile-unguarded tiles)
               tiles)))))

(defun sx-air-params (op)
  "the leaves of the body of OP"
  (if (member op '(:not :neg :fneg :fabs :floor)) '(a) '(a b)))

(defun sx-air-cost (op kind)
  "the AIR cost of OP; the composed negation is priced as a subtraction"
  (if (equal op "neg") 4000 (air-tile-cost op kind)))

(defun sx-air-plan (op kind)
  "the covered plan of neutral OP at SX kind KIND, or nil"
  (let ((body (sx-guest-body op kind))
        (tiles (sx-air-tiles op kind)))
    (and body tiles
         (with-isel-host ((list :tiles (lambda () tiles) :leaf-p #'sx-leaf-p
                                :cost #'sx-air-cost :emitter #'air-emit-step))
           (multiple-value-bind (cost plan)
               (cover (explicit-conditions (canon body)) (sx-result-rkind op kind)
                      (sx-air-params op) (make-hash-table :test 'equal))
             (and cost plan))))))

(defun sx-air-step-form (step state-var type-var)
  "the form of one SSA step, written by the AIR encoder"
  (list (first step) (air-emit-step step state-var type-var)))

(defun sx-air-plan-form (plan)
  "the body of the generated emitter for PLAN"
  (let ((steps (sx-plan-ssa plan)))
    `(let* (,@(mapcar (lambda (s) (sx-air-step-form s 'state 'type)) steps))
       ,(first (car (last steps))))))

(defparameter *sx-air-ops*
  '(:add :sub :mul :and :or :xor :sdiv :srem :shl :shr :lsr :not :neg
    :lt :le :gt :ge :eq :ne :fadd :fsub :fmul :fdiv :flt :fle :fgt :fge :feq))

(defparameter *sx-air-kinds* '(0 2 3))

(defun sx-air-plans ()
  "((op kind plan) ...) for every operator and kind the cover reaches"
  (let ((out nil))
    (dolist (op *sx-air-ops* (nreverse out))
      (dolist (kind *sx-air-kinds*)
        (let ((plan (sx-air-plan op kind)))
          (when plan (push (list op kind plan) out)))))))

(defun print-sxair-plans ()
  "the covered operations, one a line, then the count"
  (let ((ps (sx-air-plans)) (*print-pretty* nil))
    (dolist (p ps)
      (format t "~(~A~) [~D] => ~S~%" (first p) (second p) (third p)))
    (format t "sxair: ~D of ~D operations covered~%"
            (length ps) (* (length *sx-air-ops*) (length *sx-air-kinds*)))))
