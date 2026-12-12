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

(defun air-lane-code (kind &optional (lanes 4))
  "the AIR builder's type code of lane KIND at LANES (the builder's currency, not the type object)"
  (if (= lanes 1)
      (ecase kind (:u32 isa.air::+aty-i32+) (:f32 isa.air::+aty-f32+) (:bool isa.air::+aty-i1+))
      (ecase kind (:u32 isa.air::+aty-v4i32+) (:f32 isa.air::+aty-v4f32+) (:bool isa.air::+aty-v4i1+))))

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

;;; ---- the encoder: a plan operation as the AIR builder's call --------------------------------
;;; The shift and negation facts are [LLVMIR]'s and [AIRSPEC]'s; the presenter
;;; masks the count as the hand-written sink did.

(defparameter *air-emit-ops*
  '(("add" :binop isa.air::+binop-add+) ("sub" :binop isa.air::+binop-sub+)
    ("mul" :binop isa.air::+binop-mul+) ("and" :binop isa.air::+binop-and+)
    ("or" :binop isa.air::+binop-or+) ("xor" :binop isa.air::+binop-xor+)
    ("sdiv" :binop isa.air::+binop-sdiv+) ("srem" :binop isa.air::+binop-srem+)
    ("shl" :binop isa.air::+binop-shl+) ("lshr" :binop isa.air::+binop-lshr+)
    ("ashr" :binop isa.air::+binop-ashr+)
    ("icmp.eq" :icmp isa.air::+icmp-eq+) ("icmp.ne" :icmp isa.air::+icmp-ne+)
    ("icmp.slt" :icmp isa.air::+icmp-slt+) ("icmp.sle" :icmp isa.air::+icmp-sle+)
    ("icmp.sgt" :icmp isa.air::+icmp-sgt+) ("icmp.sge" :icmp isa.air::+icmp-sge+)
    ("icmp.ult" :icmp isa.air::+icmp-ult+) ("icmp.ule" :icmp isa.air::+icmp-ule+)
    ("icmp.ugt" :icmp isa.air::+icmp-ugt+) ("icmp.uge" :icmp isa.air::+icmp-uge+)
    ("select" :select nil)
    ("neg" :neg nil)
    ("not" :not nil)
    ("fadd" :fop isa.air::+binop-add+) ("fsub" :fop isa.air::+binop-sub+)
    ("fmul" :fop isa.air::+binop-mul+) ("fdiv" :fop isa.air::+binop-sdiv+)
    ("fcmp.oeq" :fcmp isa.air::+fcmp-oeq+) ("fcmp.one" :fcmp isa.air::+fcmp-one+)
    ("fcmp.une" :fcmp isa.air::+fcmp-une+) ("fcmp.olt" :fcmp isa.air::+fcmp-olt+)
    ("fcmp.ogt" :fcmp isa.air::+fcmp-ogt+) ("fcmp.ole" :fcmp isa.air::+fcmp-ole+)
    ("fcmp.oge" :fcmp isa.air::+fcmp-oge+)
    ("air.fabs" :call isa.air::+ax-fabs-f32+)
    ("air.sqrt" :call isa.air::+ax-sqrt-f32+)
    ("air.rsqrt" :call isa.air::+ax-rsqrt-f32+)
    ("air.exp2" :call isa.air::+ax-exp2-f32+)
    ("air.log2" :call isa.air::+ax-log2-f32+)
    ("air.sin" :call isa.air::+ax-sin-f32+)
    ("air.cos" :call isa.air::+ax-cos-f32+)
    ("air.pow" :call isa.air::+ax-pow-f32+)
    ("air.fma" :call isa.air::+ax-fma-f32+)
    ("air.fmin" :call isa.air::+ax-fmin-f32+)
    ("air.fmax" :call isa.air::+ax-fmax-f32+)
    ("sitofp" :cast isa.air::+cast-sitofp+)
    ("uitofp" :cast isa.air::+cast-uitofp+)
    ("fptosi" :cast isa.air::+cast-fptosi+)
    ("fptoui" :cast isa.air::+cast-fptoui+)
    ("trunc" :cast isa.air::+cast-trunc+)
    ("zext" :cast isa.air::+cast-zext+)
    ("sext" :cast isa.air::+cast-sext+)
    ("bitcast" :cast isa.air::+cast-bitcast+))
  "the AIR operations the builder can write: (name class opcode)")

(defun air-emit-step (step state type)
  "the AIR builder's form for one SSA STEP, on STATE, its result type TYPE.
   An integer argument is a constant leaf: it is materialised as the operand
   kind's constant, never passed as an id."
  (destructuring-bind (var op rkind okinds &rest args) step
    (declare (ignore var rkind))
    (let ((e (assoc op *air-emit-ops* :test #'equal)))
      (unless e (error "no AIR emitter for ~S" op))
      (destructuring-bind (class opc) (cdr e)
        (let ((args (mapcar (lambda (a k)
                              (if (integerp a)
                                  (case k
                                    (:bool `(isa.air::ais-const-i1 ,state ,a))
                                    (:f32 `(isa.air::ais-const-f32 ,state ,a))
                                    (t `(isa.air::ais-const-i32 ,state ,a)))
                                  a))
                            args okinds)))
          (case class
            (:binop `(isa.air::ais-binop ,state ,type ,opc ,@args))
            (:icmp `(isa.air::ais-icmp ,state ,type ,opc ,@args))
            (:select `(isa.air::ais-select ,state ,type ,@args))
            (:neg `(isa.air::ais-binop ,state ,type isa.air::+binop-sub+
                                       (if (= ,type isa.air::+aty-v4i32+)
                                           (isa.air::ais-const-v4i32 ,state 0 0 0 0)
                                           (isa.air::ais-const-i32 ,state 0))
                                       ,@args))
            ;; a not is an xor with all ones (int) or with 1 (bool): the host's own xor binop
            (:not `(isa.air::ais-binop ,state ,type isa.air::+binop-xor+ ,@args
                                       ,(if (eq (first okinds) :bool)
                                            `(if (= ,type isa.air::+aty-v4i1+)
                                                 (isa.air::ais-const-v4i32 ,state 1 1 1 1)
                                                 (isa.air::ais-const-i1 ,state 1))
                                            `(if (= ,type isa.air::+aty-v4i32+)
                                                 (isa.air::ais-const-v4i32 ,state #xFFFFFFFF #xFFFFFFFF #xFFFFFFFF #xFFFFFFFF)
                                                 (isa.air::ais-const-i32 ,state -1)))))
            (:fop `(isa.air::ais-fop ,state ,type ,opc ,@args))
            (:fcmp `(isa.air::ais-fcmp ,state ,type ,opc ,@args))
            (:call `(isa.air::ais-call ,state ,opc ,type ,(length args) ,@args))
            (:cast `(isa.air::ais-cast ,state ,type ,opc ,(first args)))
            (t (error "no AIR encoder class ~S" class))))))))

(defun air-emit-plan-form (ssa)
  "the form that writes SSA's steps into the module of SH, a leaf through LEAF.
   A step is (var op rkind okinds args...). A plan that is one leaf is that
   leaf's AIR id. A static choice is (var :static test then else), TEST a form
   over the word, each branch its own SSA or nil; the branch is chosen when the
   word is translated, not by the GPU."
  (cond
    ((and (consp ssa) (null (cdr ssa)) (eq (car (first ssa)) :leaf))
     `(funcall leaf ',(second (first ssa))))
    (t
     `(let* (,@(mapcar (lambda (step)
                         (destructuring-bind (var op &rest rest) step
                           (if (eq op :static)
                               (destructuring-bind (test then else) rest
                                 (list var `(if ,test
                                                ,(if then (air-emit-plan-form then) 0)
                                                ,(if else (air-emit-plan-form else) 0))))
                               (let* ((rkind (first rest))
                                      (okinds (second rest))
                                      (args (cddr rest))
                                      (form (air-emit-step
                                             (list* var op rkind okinds
                                                    (mapcar (lambda (a)
                                                              (if (and (symbolp a)
                                                                       (char= (char (symbol-name a) 0) #\%))
                                                                  a
                                                                  `(funcall leaf ',a)))
                                                            args))
                                             'sh `(air-lane-code ,rkind 4))))
                                 (list var form)))))
                       ssa))
        ,(first (car (last ssa)))))))

(defun air-emit-cases (entries name-index ssa-index)
  "the CASE clauses of ENTRIES: (op form) for each entry with an SSA at SSA-INDEX"
  (let ((cases nil))
    (dolist (e entries)
      (let ((name (nth name-index e)) (ssa (nth ssa-index e)))
        (when ssa
          (push `(,name ,(air-emit-plan-form ssa)) cases))))
    (nreverse cases)))

(defmacro define-air-emitter (function tilings pattern &key (params '(sh op leaf)))
  "Define FUNCTION (SH OP LEAF ...): write OP's covered plan into SH's module
   and return the AIR id of the result, or 0 for an op with no plan. TILINGS
   names the pair's plan function and PATTERN its entry's fields, where NAME
   marks the opcode and SSA the plan's SSA. The plans are the pair's, so the
   emitter and the cover cannot disagree about what is covered."
  (let ((cases (air-emit-cases (funcall tilings)
                               (position 'name pattern)
                               (position 'ssa pattern))))
    `(defun ,function ,params
       (declare (ignorable ,@params))
       (case op ,@cases (otherwise 0)))))
