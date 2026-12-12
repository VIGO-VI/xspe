;;;; air.lisp - the AIR host layer: its tiles, from the AIR semantics.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The host side of a pair onto AIR, the Metal shader ISA. A tile is one AIR
;;;; instruction's semantics, instantiated at a width and a lane count, as
;;;; spv.lisp does for SPIR-V. The tile body is the instruction's own semantics
;;;; from src/isa/air; nothing here is written by hand.
;;;;
;;;; The AIR host is the Metal build's (XSPE_GPU=mtl). src/isel/files.cmake
;;;; finds this file as the host layer of the ISA whose pair name is AIR.

(in-package :isel)

(defparameter *air-fenv*
  '(:denorm :preserve :denorm-f16 :preserve :nan :preserve :contract :off)
  "the AIR float environment: denormals preserved, NaN preserved, contraction off")

;;; ---- the lane type of a kind ----------------------------------------------------------------

(defun air-lane-type (kind &optional (lanes 4))
  "the AIR type of lane KIND: a vector of LANES, or with LANES 1 the scalar"
  (if (= lanes 1)
      (ecase kind (:u32 'isa.air::i32) (:f32 'isa.air::f32) (:bool 'isa.air::i1))
      (ecase kind (:u32 'isa.air::v4i32) (:f32 'isa.air::v4f32) (:bool 'isa.air::v4bool))))

;;; ---- the float rules the test and the host share --------------------------------------------

(defparameter *air-float-rules*
  `((precision (w n x) (isa.air::air-ulp w n x) x)
    (inherited (w x) (isa.air::air-inexact w x) x)
    (same-fcvt (f m x) (fcvt f f m x) x)
    (same-result (c x) (if c x x) x)))

(defun apply-air-float-rules (x)
  (let ((x (if (and (consp x) (not (eq (car x) 'quote))) (mapcar #'apply-air-float-rules x) x)))
    (dolist (r *air-float-rules* x)
      (destructuring-bind (name vars pattern replacement) r
        (declare (ignore name))
        (let ((b (unify pattern x vars nil)))
          (unless (eq b :fail)
            (return (apply-air-float-rules (sublis b replacement)))))))))

(defun air-lambda-body (l lanes)
  "-> the params and the body of one lane of L, an instantiated AIR semantics"
  (let ((form (car (last (cddr l)))))
    (cond ((= lanes 1) (values (second l) form))
          ((and (consp form) (symbolp (car form))
                (string= (symbol-name (car form)) "AIR-VMAP"))
           (let ((lam (fifth form)))
             (values (second lam) (third lam))))
          (t (lane-lambda form)))))

(defun air-undef-guarded-p (body)
  (and (consp body) (eq (car body) 'if) (= (length body) 4)
       (consp (third body))
       (member (car (third body)) '(undefined undefined-behavior))))

(defun air-tile (op rkind okinds &key fenv (lanes 4) (ops (mapcar (lambda (k) (air-lane-type k lanes)) okinds)))
  "the tile of AIR operation OP with result lane RKIND and operand lanes OKINDS, or nil
   when its lane body is not one form or, for a float operation, is undefined"
  (let* ((raw (isa.air:air-sem-lambda op (air-lane-type rkind lanes) :ops ops :fenv (or fenv *air-fenv*)))
         (l (canon (if fenv (apply-air-float-rules raw) raw))))
    (multiple-value-bind (params body) (air-lambda-body l lanes)
      (let* ((body (if fenv (float-literals body) body))
             (body (if (air-undef-guarded-p body) body (explicit-conditions body))))
        (and params (not (and fenv (mentions-p body '(undefined undefined-behavior))))
             (append (list :op op :rkind rkind :params params
                           :okinds (or okinds (mapcar (constantly rkind) params)) :body body)
                     (and (= lanes 1) (list :lanes 1))))))))

;;; ---- the tiles of the AIR host --------------------------------------------------------------

(defun air-int-tiles (&optional (lanes 4))
  "the integer and boolean tiles of the AIR host at LANES"
  (remove nil
          (append
           (mapcar (lambda (op) (air-tile op :u32 '(:u32 :u32) :lanes lanes))
                   '("add" "sub" "mul" "udiv" "urem" "sdiv" "srem"
                     "and" "or" "xor" "shl" "lshr" "ashr"
                     "air.mulhi.u" "air.mulhi.s" "air.min.u" "air.max.u" "air.min.s" "air.max.s"))
           (mapcar (lambda (op) (air-tile op :u32 '(:u32) :lanes lanes))
                   '("not" "air.clz" "air.ctz" "air.popcount" "air.reverse_bits" "air.abs.s"))
           (mapcar (lambda (op) (air-tile op :bool '(:u32 :u32) :lanes lanes))
                   '("icmp.eq" "icmp.ne" "icmp.ugt" "icmp.uge" "icmp.ult" "icmp.ule"
                     "icmp.sgt" "icmp.sge" "icmp.slt" "icmp.sle"))
           (list (air-tile "select" :u32 '(:bool :u32 :u32) :lanes lanes)
                 (air-tile "not" :bool '(:bool) :ops nil :lanes lanes)
                 (air-tile "and" :bool '(:bool :bool) :ops nil :lanes lanes)
                 (air-tile "or" :bool '(:bool :bool) :ops nil :lanes lanes)
                 (air-tile "xor" :bool '(:bool :bool) :ops nil :lanes lanes)
                 (air-tile "icmp.eq" :bool '(:bool :bool) :ops nil :lanes lanes)
                 (air-tile "icmp.ne" :bool '(:bool :bool) :ops nil :lanes lanes)))))

(defun air-float-tiles (fenv &optional (lanes 4))
  "the float tiles of the AIR host under FENV at LANES"
  (remove nil
          (append
           (mapcar (lambda (op) (air-tile op :f32 '(:u32) :fenv fenv :lanes lanes))
                   '("sitofp" "uitofp"))
           (mapcar (lambda (op) (air-tile op :f32 '(:f32 :f32) :fenv fenv :lanes lanes))
                   '("fadd" "fsub" "fmul" "fdiv" "air.pow" "air.fmin" "air.fmax"))
           (mapcar (lambda (op) (air-tile op :f32 '(:f32) :fenv fenv :lanes lanes))
                   '("fneg" "air.fabs" "air.floor" "air.ceil" "air.trunc" "air.rint" "air.fract"
                     "air.sqrt" "air.rsqrt" "air.exp2" "air.log2" "air.sin" "air.cos"))
           (mapcar (lambda (op) (air-tile op :bool '(:f32 :f32) :fenv fenv :lanes lanes))
                   '("fcmp.oeq" "fcmp.one" "fcmp.une" "fcmp.olt" "fcmp.ogt" "fcmp.ole" "fcmp.oge"))
           (list (air-tile "select" :f32 '(:bool :f32 :f32) :fenv fenv :lanes lanes)))))

(defun air-tile-cost (op kind)
  "the build-time GPU cost model of AIR operation OP at lane KIND, or a price out"
  (or (isa.air:air-op-cost-units op (air-lane-type kind) :model 'isa.air:air-generic-gpu) 1000000))

(defun air-leaf-p (expr kind leaves)
  "an AIR leaf: a leaf name, or a 32-bit constant of the kind"
  (or (member expr leaves)
      (and (member kind '(:u32 :f32)) (integerp expr))
      (and (eq kind :bool) (member expr '(0 1)))))
