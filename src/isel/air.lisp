;;;; air.lisp - the AIR host layer: Metal's AIR operations as tiles.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; As src/isel/dxil.lisp does for DXIL: a tile is DEFAIR's semantics (ISA.AIR:AIR-SEM-LAMBDA) on scalar lanes (:u32,
;;;; :f32 as its bits, :bool), priced by AIR-OP-COST-UNITS on core's GPU cost model. There are no pairs: every guest
;;;; reaches AIR through grv (grvair.lisp), whose host table has these tiles.

(in-package :isel)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (export '(air-lane-type air-tile air-scalar-tiles air-scalar-tile-cost))

  (defun air-lane-type (kind) (ecase kind (:u32 'isa.air::i32) (:f32 'isa.air::f32) (:bool 'isa.air::i1)))

  (defparameter *air-float-rules*
    '((air-precision (w n x) (isa.air::air-ulp w n x) x)
      (air-inherited (w x) (isa.air::air-inexact w x) x)
      (air-same-format (f m x) (fcvt f f m x) x))
    "a bounded result's exact value (the tile is then :approx) and a conversion to its own format")

  (defun air-op-lambda (op rkind okinds fenv)
    (isa.air:air-sem-lambda op (air-lane-type rkind) :ops (mapcar #'air-lane-type okinds) :fenv fenv))

  (defun air-one-guard (body ub)
    "BODY with every undefined branch peeled into its one outer guard: (if G UB (if T V UB)) is
     (if (not (and (not G) T)) UB V), which the cover reads as the tile's guard (tile-defined-body)"
    (loop while (and (consp body) (eq (car body) 'if) (= (length body) 4)
                     (consp (third body)) (member (car (third body)) ub)
                     (consp (fourth body)) (eq (car (fourth body)) 'if) (= (length (fourth body)) 4)
                     (consp (fourth (fourth body))) (member (car (fourth (fourth body))) ub)
                     (not (mentions-p (second body) ub)) (not (mentions-p (second (fourth body)) ub)))
          do (setq body `(if (not (and (not ,(second body)) ,(second (fourth body))))
                             (undefined-behavior) ,(third (fourth body)))))
    body)

  (defun air-tile (op rkind okinds fenv)
    "the tile of AIR's OP under the float environment FENV, or nil: its lane body is not one form, or is undefined
     other than by its outer guard"
    (let* ((flt (member :f32 (cons rkind okinds))) (raw (air-op-lambda op rkind okinds fenv))
           (l (canon (if flt (apply-gpu-float-rules (let-inline raw) *air-float-rules*) (let-inline raw))))
           (body (if flt (float-literals (car (last l))) (car (last l))))
           (ub '(undefined undefined-behavior))
           (body (air-one-guard body ub)))
      (when (or (not flt) (not (mentions-p body ub))
                (and (consp body) (eq (car body) 'if) (= (length body) 4) (consp (third body))
                     (member (car (third body)) ub)
                     (not (mentions-p (second body) ub)) (not (mentions-p (fourth body) ub))))
        ;; grv holds a float as its bits: :rkind and :okinds are its view, :air-rkind and :air-okinds AIR's
        ;; grv holds a float as its bits: :rkind and :okinds are its view, :air-rkind and :air-okinds AIR's
        (append (list :op op :rkind (if (eq rkind :f32) :u32 rkind)
                      :okinds (mapcar (lambda (k) (if (eq k :f32) :u32 k)) okinds)
                      :air-rkind rkind :air-okinds okinds :params (second l) :body body :lanes 1)
                (and flt (mentions-p raw '(isa.air::air-ulp isa.air::air-inexact)) (list :approx t))))))

  (defparameter *air-tile-specs*
    '((:u32 (:u32 :u32) "add" "sub" "mul" "udiv" "sdiv" "urem" "srem" "and" "or" "xor" "shl" "lshr" "ashr")
      (:u32 (:u32) "air.clz" "air.ctz" "air.popcount" "air.reverse_bits")
      (:bool (:u32 :u32) "icmp.eq" "icmp.ne" "icmp.ugt" "icmp.uge" "icmp.ult" "icmp.ule" "icmp.sgt" "icmp.sge"
       "icmp.slt" "icmp.sle")
      (:bool (:bool :bool) "and" "or" "xor")
      (:u32 (:bool :u32 :u32) "select")
      ;; not air.fmin / air.fmax: the device does not keep core minNum's sign of a zero, so fmin and fmax
      ;; expand through grvx-minmax instead
      (:f32 (:f32 :f32) "fadd" "fsub" "fmul" "fdiv" "air.pow")
      (:f32 (:f32 :f32 :f32) "air.fma")
      (:f32 (:f32) "fneg" "air.fabs" "air.floor" "air.ceil" "air.trunc" "air.rint" "air.sqrt" "air.rsqrt" "air.exp2"
       "air.log2" "air.sin" "air.cos")
      (:bool (:f32 :f32) "fcmp.oeq" "fcmp.une" "fcmp.olt" "fcmp.ole" "fcmp.ogt" "fcmp.oge" "fcmp.ult" "fcmp.ule"
       "fcmp.ugt" "fcmp.uge" "fcmp.ueq" "fcmp.one" "fcmp.ord" "fcmp.uno")
      (:u32 (:f32) "fptoui" "fptosi")
      (:f32 (:u32) "uitofp" "sitofp"))
    "(result-kind (operand-kind ...) operation ...): the operations with an instruction or an extern of the module
     writer (src/isa/air/shade.lisp)")

  (defun air-scalar-tiles (fenv)
    (loop for (rk oks . ops) in *air-tile-specs*
          append (remove nil (mapcar (lambda (op) (air-tile op rk oks fenv)) ops))))

  (defun air-scalar-tile-cost (op kind)
    (or (isa.air:air-op-cost-units op (air-lane-type kind)) 1000000)))
