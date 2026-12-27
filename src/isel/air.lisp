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

;; A value computed when the build runs, emitted as a literal: an emitted kit carries a defun's body,
;; not the EVAL-WHEN or the top-level SETF that computed a table (guest-gcn.lisp, guest-usse.lisp).
(defmacro define-build-constant (name form)
  "NAME's value, computed now, as a literal the emitted code carries"
  `(defparameter ,name ,(eval form)))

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
         (raw (if fenv (apply-air-float-rules raw) raw)))
    ;; take the lane lambda before CANON expands AIR-VMAP (a bool vector's lane map is one)
    (multiple-value-bind (params body) (air-lambda-body raw lanes)
      (let* ((body (canon body))
             (body (if fenv (float-literals body) body))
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

(defun air-wrap-product-alternatives (expr kind)
  "a product operand of a wrapped sum or difference as its own 32-bit wrap"
  (when (and (eq kind :u32) (consp expr) (eq (car expr) 'wrap) (eql (second expr) 32)
             (consp (third expr)) (member (car (third expr)) '(+ -)) (= (length (third expr)) 3))
    (let ((a (second (third expr))) (b (third (third expr))) (out nil))
      (when (and (consp a) (eq (car a) '*) (= (length a) 3))
        (push `(wrap 32 (,(car (third expr)) (wrap 32 ,a) ,b)) out))
      (when (and (consp b) (eq (car b) '*) (= (length b) 3))
        (push `(wrap 32 (,(car (third expr)) ,a (wrap 32 ,b))) out))
      out)))

(defun air-narrow-sext-alternatives (expr kind)
  "a 32-bit narrow sign extension as its low-bit mask and half-range shift"
  (when (eq kind :u32)
    (let ((se (cond ((and (consp expr) (eq (car expr) 'sext) (= (length expr) 3)) expr)
                    ((and (consp expr) (eq (car expr) 'wrap) (eql (second expr) 32)
                          (consp (third expr)) (eq (car (third expr)) 'sext)
                          (= (length (third expr)) 3))
                     (third expr))
                    (t nil))))
      (when (and se (integerp (second se)) (< 0 (second se)) (< (second se) 32))
        (let* ((k (second se)) (x (third se))
               (mask (1- (ash 1 k))) (half (ash 1 (1- k))))
          (list `(wrap 32 (- (logxor (logand ,x ,mask) ,half) ,half))))))))

(defun air-scalar-alternatives (expr kind)
  "the scalar identities the AIR host covers: the GPU scalar forms, a choice's boolean spellings,
   a narrow sign extension as the 32-bit mask and subtraction that make it, and for a float lane the
   scalar exact-FP alternatives of the guest's float mode (fexact.lisp)"
  (append (gpu-scalar-alternatives expr kind)
          (choice-alternatives expr)
          (air-narrow-sext-alternatives expr kind)
          (when (eq kind :f32) (fp-scalar-alternatives expr))))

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

(defparameter *air-verified-emit-ops*
  '("add" "sub" "mul" "and" "or" "xor" "sdiv" "srem" "shl" "lshr" "ashr"
    "icmp.eq" "icmp.ne" "icmp.slt" "icmp.sle" "icmp.sgt" "icmp.sge"
    "icmp.ult" "icmp.ule" "icmp.ugt" "icmp.uge" "select"
    "fadd" "fsub" "fmul" "fdiv" "fneg"
    "fcmp.oeq" "fcmp.one" "fcmp.une" "fcmp.olt" "fcmp.ogt" "fcmp.ole" "fcmp.oge"
    "sitofp" "uitofp" "fptosi" "fptoui" "trunc" "zext" "sext" "bitcast")
  "the schema ops this emitter has proven: the rest are named gaps, not rows")

(defun air-schema-emit-ops ()
  "the emitter's value dispatch, generated from the AIR schema, filtered to the proven set"
  (let ((out nil))
    (dolist (o (isa.air::air-op-list) (nreverse out))
      (let ((kind (isa.air::airo-kind o)))
        (when (and (member kind '(:binop :unop :cast :icmp :fcmp :select))
                   (member (isa.air::airo-name o) *air-verified-emit-ops* :test #'equal))
          (push (list (isa.air::airo-name o) kind (isa.air::airo-code o)) out))))))

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defparameter *air-emit-ops*
    (append
     (air-schema-emit-ops)
     isa.air::*air-intr-emit-ops*
     '(("neg" :neg nil) ("not" :not nil)))
    "the AIR operations the builder can write: (name class opcode)"))

(defun air-emit-step (step state type)
  "the AIR builder's form for one SSA STEP, on STATE, its result type TYPE.
   An integer argument is a constant leaf: it is materialised as the operand
   kind's constant, never passed as an id."
  (destructuring-bind (var op rkind okinds &rest args) step
    (declare (ignore var))
    (let ((e (assoc op *air-emit-ops* :test #'equal)))
      (unless e (error "no AIR emitter for ~S" op))
      (destructuring-bind (class opc) (cdr e)
        (let ((args (mapcar (lambda (a k)
                              (if (integerp a)
                                  (let ((vec `(or (= ,type isa.air::+aty-v4f32+)
                                                  (= ,type isa.air::+aty-v4i32+)
                                                  (= ,type isa.air::+aty-v4i1+))))
                                    (case k
                                      (:bool
                                       `(if ,vec
                                            ,(if (= a 0)
                                                 `(isa.air::ais-icmp ,state isa.air::+aty-v4i1+ isa.air::+icmp-eq+
                                                                     (isa.air::ais-const-v4i32 ,state 1 1 1 1)
                                                                     (isa.air::ais-const-v4i32 ,state 0 0 0 0))
                                                 `(isa.air::ais-icmp ,state isa.air::+aty-v4i1+ isa.air::+icmp-eq+
                                                                     (isa.air::ais-const-v4i32 ,state 0 0 0 0)
                                                                     (isa.air::ais-const-v4i32 ,state 0 0 0 0)))
                                            ,(list 'isa.air::ais-const-i1 state a)))
                                      (:f32
                                       `(if ,vec
                                            (isa.air::ais-const-v4f32 ,state ,a ,a ,a ,a)
                                            ,(list 'isa.air::ais-const-f32 state a)))
                                      (t
                                       `(if ,vec
                                            (isa.air::ais-const-v4i32 ,state ,a ,a ,a ,a)
                                            ,(list 'isa.air::ais-const-i32 state a)))))
                                  a))
                            args okinds)))
          (case class
            (:binop (if (eq rkind :f32)
                        `(isa.air::ais-fop ,state ,type ,opc ,@args)
                        `(isa.air::ais-binop ,state ,type ,opc ,@args)))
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
            (:unop (if (= opc isa.air::+unop-fneg+)
                       `(isa.air::ais-fop ,state ,type isa.air::+binop-sub+
                                          (if (= ,type isa.air::+aty-v4f32+)
                                              (isa.air::ais-const-v4f32 ,state 0 0 0 0)
                                              (isa.air::ais-const-f32 ,state 0))
                                          ,(first args))
                       `(isa.air::ais-unop ,state ,type ,opc ,(first args))))
            (:fop `(isa.air::ais-fop ,state ,type ,opc ,@args))
            (:fcmp `(isa.air::ais-fcmp ,state ,type ,opc ,@args))
            (:call (let* ((extra (if (member op '("air.clz" "air.ctz") :test #'string=) 1 0))
                          (n (+ (length args) extra)))
                     `(isa.air::ais-call ,state ,opc ,type ,n ,@args
                                         ,@(if (= extra 1)
                                               (list `(isa.air::ais-const-i1 ,state 0))
                                               nil)
                                         ,@(make-list (max 0 (- 9 n)) :initial-element 0))))
            (:barrier `(isa.air::ais-barrier ,state ,(if (= opc isa.air::+ax-sg-barrier+) 1 0)
                                             ,(first args) ,(second args)))
            (:max `(isa.air::ais-select ,state ,type
                                        (isa.air::ais-icmp ,state isa.air::+aty-v4i1+ ,opc ,(first args) ,(second args))
                                        ,(second args) ,(first args)))
            (:min `(isa.air::ais-select ,state ,type
                                        (isa.air::ais-icmp ,state isa.air::+aty-v4i1+ ,opc ,(second args) ,(first args))
                                        ,(first args) ,(second args)))
            (:abs-s `(isa.air::ais-select ,state ,type
                                          (isa.air::ais-icmp ,state isa.air::+aty-v4i1+ isa.air::+icmp-slt+ ,(first args)
                                                             (isa.air::ais-const-v4i32 ,state 0 0 0 0))
                                          (isa.air::ais-binop ,state ,type isa.air::+binop-sub+
                                                              (isa.air::ais-const-v4i32 ,state 0 0 0 0) ,(first args))
                                          ,(first args)))
            (:isnan `(isa.air::ais-fcmp ,state ,type isa.air::+fcmp-uno+ ,(first args) ,(first args)))
            (:isinf `(isa.air::ais-binop ,state ,type isa.air::+binop-or+
                                         (isa.air::ais-fcmp ,state ,type isa.air::+fcmp-oeq+ ,(first args)
                                                            (isa.air::ais-const-v4f32 ,state #x7f800000 #x7f800000 #x7f800000 #x7f800000))
                                         (isa.air::ais-fcmp ,state ,type isa.air::+fcmp-oeq+ ,(first args)
                                                            (isa.air::ais-const-v4f32 ,state #xff800000 #xff800000 #xff800000 #xff800000))))
            (:fract `(isa.air::ais-fop ,state ,type isa.air::+binop-sub+ ,(first args)
                                       (isa.air::ais-call ,state isa.air::+ax-floor-f32+ ,type 1 ,(first args))))
            (:saturate `(isa.air::ais-call ,state isa.air::+ax-fmin-f32+ ,type 2
                                           (isa.air::ais-call ,state isa.air::+ax-fmax-f32+ ,type 2 ,(first args)
                                                              (isa.air::ais-const-v4f32 ,state 0 0 0 0))
                                           (isa.air::ais-const-v4f32 ,state #x3f800000 #x3f800000 #x3f800000 #x3f800000)))
            (:fclamp `(isa.air::ais-call ,state isa.air::+ax-fmin-f32+ ,type 2
                                         (isa.air::ais-call ,state isa.air::+ax-fmax-f32+ ,type 2 ,(first args) ,(second args))
                                         ,(third args)))
            (:mulhi-s `(isa.air::ais-cast ,state ,type isa.air::+cast-trunc+
                                          (isa.air::ais-binop ,state isa.air::+aty-i64+ isa.air::+binop-lshr+
                                                              (isa.air::ais-binop ,state isa.air::+aty-i64+ isa.air::+binop-mul+
                                                                                  (isa.air::ais-cast ,state isa.air::+aty-i64+ isa.air::+cast-sext+ ,(first args))
                                                                                  (isa.air::ais-cast ,state isa.air::+aty-i64+ isa.air::+cast-sext+ ,(second args)))
                                                              (isa.air::ais-const-i64 ,state 32))))
            (:mulhi-u `(isa.air::ais-cast ,state ,type isa.air::+cast-trunc+
                                          (isa.air::ais-binop ,state isa.air::+aty-i64+ isa.air::+binop-lshr+
                                                              (isa.air::ais-binop ,state isa.air::+aty-i64+ isa.air::+binop-mul+
                                                                                  (isa.air::ais-cast ,state isa.air::+aty-i64+ isa.air::+cast-zext+ ,(first args))
                                                                                  (isa.air::ais-cast ,state isa.air::+aty-i64+ isa.air::+cast-zext+ ,(second args)))
                                                              (isa.air::ais-const-i64 ,state 32))))
            (:cast `(isa.air::ais-cast ,state ,type ,opc ,(first args)))
            (t (error "no AIR encoder class ~S" class))))))))

(defun air-emit-plan-form (ssa &optional source (lanes 4) coerce result-coerce)
  "the form that writes SSA's steps into the module of SH, a leaf through LEAF
   or, when SOURCE is given, a source id through SOURCES. A step is
   (var op rkind okinds args...). A plan that is one leaf is that leaf's AIR
   id. A static choice is (var :static test then else), TEST a form over the
   word, each branch its own SSA or nil; the branch is chosen when the word is
   translated, not by the GPU. COERCE, when given, is called at build time as
   (kind lanes form) on a source id whose expected kind is :f32 (a bitcast from
   the source's integer bits); RESULT-COERCE does the same for the plan's f32
   result, back to its bits for a guest register."
  (cond
    ((and (consp ssa) (null (cdr ssa)) (eq (car (first ssa)) :leaf))
     (if source (funcall source (second (first ssa))) `(funcall leaf ',(second (first ssa)))))
    (t
     (let* ((root (first (car (last ssa))))
            (form
             `(let* (,@(mapcar (lambda (step)
                                 (destructuring-bind (var op &rest rest) step
                                   (if (eq op :static)
                                       (destructuring-bind (test then else) rest
                                         (list var `(if ,test
                                                        ,(if then (air-emit-plan-form then source lanes coerce result-coerce) 0)
                                                        ,(if else (air-emit-plan-form else source lanes coerce result-coerce) 0))))
                                       (let* ((rkind (first rest))
                                              (okinds (second rest))
                                              (args (cddr rest))
                                              (arg-forms
                                               (mapcar (lambda (a k)
                                                         (cond
                                                           ((integerp a) a)
                                                           ((and (symbolp a)
                                                                 (char= (char (symbol-name a) 0) #\%))
                                                            a)
                                                           (t (let ((f (if source
                                                                           (funcall source a)
                                                                           `(funcall leaf ',a))))
                                                                (if (and coerce (eq k :f32))
                                                                    (funcall coerce k lanes f)
                                                                    f)))))
                                                       args okinds))
                                              (f (air-emit-step
                                                  (list* var op rkind okinds arg-forms)
                                                  'sh `(air-lane-code ,rkind ,lanes))))
                                         (list var f)))))
                               ssa))
                ,root)))
       (if (and result-coerce (eq (third (car (last ssa))) :f32))
           (funcall result-coerce (third (car (last ssa))) lanes form)
           form)))))

(defun air-emit-cases (entries name-index ssa-index &optional source (lanes 4) coerce result-coerce)
  "the CASE clauses of ENTRIES: (op form) for each entry with an SSA at SSA-INDEX"
  (let ((cases nil))
    (dolist (e entries)
      (let ((name (nth name-index e)) (ssa (nth ssa-index e)))
        (when ssa
          (push `(,name ,(air-emit-plan-form ssa source lanes coerce result-coerce)) cases))))
    (nreverse cases)))

(defmacro define-air-emitter (function tilings pattern &key (params '(sh op leaf)) kind source (lanes 4)
                                                      coerce result-coerce)
  "Define FUNCTION (SH OP LEAF ...): write OP's covered plan into SH's module
   and return the AIR id of the result, or 0 for an op with no plan. TILINGS
   names the pair's plan function and PATTERN its entry's fields, where NAME
   marks the opcode and SSA the plan's SSA. The plans are the pair's, so the
   emitter and the cover cannot disagree about what is covered. KIND, when
   given, is an integer plan index the case dispatches on, for a translator
   whose ops are kinds from a generated table, not symbols. SOURCE, when
   given, names a function that turns a source form into a form over SOURCES,
   a typed array of source ids, instead of the LEAF closure. COERCE and
   RESULT-COERCE name the build-time bitcast functions of a source id and a
   result of kind :f32 (AIR-EMIT-PLAN-FORM)."
  (let* ((tilings-list (funcall tilings))
         (source-fn (and source (symbol-function source)))
         (coerce-fn (and coerce (symbol-function coerce)))
         (result-fn (and result-coerce (symbol-function result-coerce)))
         (cases (air-emit-cases tilings-list
                                (position 'name pattern)
                                (position 'ssa pattern)
                                source-fn lanes coerce-fn result-fn)))
    (if kind
        (let ((i 0))
          `(defun ,function ,params
             (declare (ignorable ,@params))
             (case ,kind
               ,@(mapcar (lambda (c) (prog1 (cons i (cdr c)) (incf i))) cases)
               (otherwise 0))))
        `(defun ,function ,params
           (declare (ignorable ,@params))
           (case op ,@cases (otherwise 0))))))

;;; ---- forms the AIR emitters build -----------------------------------------------------------
;;; Guest emitters build AIR calls as code forms; the type names and builder calls live here so
;;; guest layers do not name the AIR package.

(defun air-bitcast-form (kind lanes form)
  "FORM, a builder expression of lane bits or floats, bitcast to KIND at LANES"
  (let ((ty (ecase kind
              (:u32 (if (= lanes 4) 'isa.air::+aty-v4i32+ 'isa.air::+aty-i32+))
              (:f32 (if (= lanes 4) 'isa.air::+aty-v4f32+ 'isa.air::+aty-f32+)))))
    `(isa.air::ais-cast sh ,ty isa.air::+cast-bitcast+ ,form)))

(defun air-v4-splat-form (kind x)
  "AIR builder form of the four-lane constant whose lanes are X at KIND"
  (case kind
    (:f32 `(isa.air::ais-const-v4f32 sh ,x ,x ,x ,x))
    (:u32 `(isa.air::ais-const-v4i32 sh ,x ,x ,x ,x))
    (:bool (if (zerop x)
               `(isa.air::ais-icmp sh isa.air::+aty-v4i1+ isa.air::+icmp-eq+
                                   (isa.air::ais-const-v4i32 sh 1 1 1 1)
                                   (isa.air::ais-const-v4i32 sh 0 0 0 0))
               `(isa.air::ais-icmp sh isa.air::+aty-v4i1+ isa.air::+icmp-eq+
                                   (isa.air::ais-const-v4i32 sh 0 0 0 0)
                                   (isa.air::ais-const-v4i32 sh 0 0 0 0))))
    (otherwise (error "air: no four-lane constant of kind ~S" kind))))

(defun air-v4-swizzle-form (value mask)
  "AIR builder form of the four-lane swizzle of VALUE by MASK"
  `(isa.air::ais-swizzle sh ,value ,mask))

(defun air-v4-merge-form (old new mask)
  "AIR builder form of the four-lane merge of OLD and NEW by MASK"
  `(isa.air::ais-merge sh ,old ,new ,mask))

(defun air-v4-select-form (test new old)
  "AIR builder form of the four-lane float select of NEW or OLD by TEST"
  `(isa.air::ais-select sh isa.air::+aty-v4f32+ ,test ,new ,old))

(defun air-sem-type (kind)
  "the AIR semantic type of lane KIND"
  (ecase kind (:f32 'isa.air::f32) (:u32 'isa.air::i32) (:bool 'isa.air::i1)))

(defun air-plan-value (plan bindings)
  "PLAN's value on BINDINGS ((variable value) ...): each step its operation's AIR semantics under
   *AIR-FENV*, each static choice evaluated, or :none where a choice has no plan"
  (labels ((static (form)
             (eval `(let ,bindings (declare (ignorable ,@(mapcar #'first bindings))) ,form)))
           (value (p)
             (cond ((null p) (throw 'none :none))
                   ((eq (car p) :leaf)
                    (let ((x (second p)))
                      (cond ((integerp x) x)
                            ((assoc x bindings) (second (assoc x bindings)))
                            (t (ldb (byte 32 0) (static x))))))
                   ((eq (car p) :static) (value (if (static (second p)) (third p) (fourth p))))
                   (t (destructuring-bind (op rkind okinds &rest subs) (cdr p)
                        (let ((fn (eval `(function
                                          ,(isa.air:air-sem-lambda
                                            op (air-sem-type rkind)
                                            :ops (mapcar #'air-sem-type okinds)
                                            :fenv *air-fenv*)))))
                          (apply fn (mapcar #'value subs))))))))
    (catch 'none (value plan))))
