;;;; sxspv.lisp - the SX guest onto SPIR-V: the plans, then the generated emitter.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The guest is guest-sx.lisp. At build time each neutral operator's body is
;;;; covered with the SPIR-V host tiles (spv.lisp), and the plan becomes a case
;;;; of SXSPV-EMIT, the function the presenter calls at run time. No operation
;;;; is written by hand: the cover chooses the SPIR-V operation.
;;;;
;;;; The presenter loads before src/isel (src/files.cmake), so it calls
;;;; SXSPV-EMIT by name; the function is defined here, after it.

(in-package :isel)

(defparameter *sx-spv-fenv* '(:denorm :preserve :nan :preserve))

(defun sx-spv-tiles (op kind)
  "the SPIR-V host tiles of SX kind KIND, or nil for a kind they do not describe.
   A tile is kept only when every operand is of that kind: an integer form must
   not reach a logical tile, nor a bool form an integer one. A shift's tile has
   its undefined guard removed, because the guest masks the count."
  (let ((want (case kind (0 :u32) (2 :bool) (3 :f32))))
    (and want
         (let ((tiles (append
                       (remove-if-not
                        (lambda (tile)
                          (let ((ok (getf tile :okinds)))
                            (and ok (every (lambda (k) (eq k want)) ok))))
                        (case kind
                          ((0 2) (spv-scalar-int-tiles))
                          (3 (spv-scalar-float-tiles *sx-spv-fenv*))))
                       ;; a logical eq is OpLogicalEqual's body; the scalar set leaves it out because
                       ;; the AIR-to-SPIR-V proof reads a bool as a u32, and this cover reads it as a u1
                       (when (= kind 2)
                         (list (spv-tile "OpLogicalEqual" :bool '(:bool :bool) :ops nil :lanes 1))))))
           (if (member op '(:shl :shr :lsr :sdiv :srem))
               (mapcar #'sx-tile-unguarded tiles)
               tiles)))))

(defun sx-spv-params (op)
  "the leaves of the body of OP"
  (if (member op '(:not :neg :fneg :fabs :floor)) '(a) '(a b)))

(defun sx-spv-plan (op kind)
  "the covered plan of neutral OP at SX kind KIND, or nil"
  (let ((body (if (and (= kind 2) (eq op :xor))
                  ;; a logical xor is an inequality of two bools, which is OpLogicalNotEqual's body:
                  ;; SPIR-V has no OpLogicalXor
                  (list 'b2i (list '/= 'a 'b))
                  (sx-guest-body op kind)))
        (tiles (sx-spv-tiles op kind)))
    (and body tiles
         (with-isel-host ((list :tiles (lambda () tiles) :leaf-p #'sx-leaf-p
                                :cost #'spv-tile-cost :emitter #'spv-emit-step))
           (multiple-value-bind (cost plan)
               (cover (explicit-conditions (canon body)) (sx-result-rkind op kind)
                      (sx-spv-params op) (make-hash-table :test 'equal))
             (and cost plan))))))

(defun sx-spv-step-form (step type-var module-var)
  "the form of one SSA step, its result type from the step's kind"
  (destructuring-bind (var op rkind okinds &rest args) step
    (declare (ignore okinds))
    (list var `(isa.spirv:spv-op ,module-var
                 ,(intern (string-upcase op) :isa.spirv)
                 ,(if (eq rkind :bool) 'bool-type type-var)
                 :new ,@args))))

(defun sx-spv-plan-form (plan)
  "the body of the generated emitter for PLAN"
  (let ((steps (sx-plan-ssa plan)))
    `(let* (,@(mapcar (lambda (s) (sx-spv-step-form s 'type 'module)) steps))
       ,(first (car (last steps))))))

;; The shift and comparison facts are [SPVSEM]'s.
(defparameter *sx-spv-ops*
  '(:add :sub :mul :and :or :xor :sdiv :srem :shl :shr :lsr :not :neg
    :lt :le :gt :ge :eq :ne :fadd :fsub :fmul :fdiv :flt :fle :fgt :fge :feq))

(defparameter *sx-spv-kinds* '(0 2 3))

(defun sx-spv-plans ()
  "((op kind plan) ...) for every operator and kind the cover reaches"
  (let ((out nil))
    (dolist (op *sx-spv-ops* (nreverse out))
      (dolist (kind *sx-spv-kinds*)
        (let ((plan (sx-spv-plan op kind)))
          (when plan (push (list op kind plan) out)))))))

(defun print-sxspv-plans ()
  "the covered operations, one a line, then the count"
  (let ((ps (sx-spv-plans)) (*print-pretty* nil))
    (dolist (p ps)
      (format t "~(~A~) [~D] => ~S~%" (first p) (second p) (third p)))
    (format t "sxspv: ~D of ~D operations covered~%"
            (length ps) (* (length *sx-spv-ops*) (length *sx-spv-kinds*)))))
