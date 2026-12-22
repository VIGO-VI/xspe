;;;; grvssa.lisp - what the back ends of grv that write SSA bitcode or words share: a plan's emitter, gamma and theta by slots.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; A back end of grv.lisp has a table of proved plans (src/isel/grvrules.lisp) and an instruction writer. Between them:
;;;;
;;;;   GRV-FLUSH-MEANING       a float kind's meaning on a host that flushes f32 subnormals (a host table's
;;;;                           :flush-meaning): its plans are proved against what the hardware computes
;;;;   GRVGEN                  how a back end writes: its tiles, its call, its bitcast, its constants, its variables.
;;;;                           GRVGEN-KIND-FORM and GRVGEN-FUSE-FORM are the forms its plans' switches hold
;;;;   DEFINE-GRV-PLAN-SWITCHES <prefix>-emit-kind and the fusions' switches from the plans file
;;;;   DEFINE-GRV-SSA-FLOW     the run time of a back end with typed SSA values and basic blocks but no patched phi:
;;;;                           gamma and theta through i32 slots in the entry block, and the 64-bit integer kinds
;;;;
;;;; The last one is a template: a % in a symbol's name stands for the back end's prefix (%-VAL is GD-VAL for GD). The
;;;; back end gives the writer: (%-ty KIND), (%-bin NAME KIND a b), (%-cast NAME KIND a), (%-cmp NAME a b),
;;;; (%-sel KIND c a b), (%-k32 n), (%-k64 n), (%-slot-new), (%-slot-get s), (%-slot-set s v), (%-ins-n), (%-br),
;;;; (%-br-cond p a b), (%-block), (%-patch ins k block), (%-uses-i64), (%-refuse why kind) and (%-node x).

(in-package :core)

;;; ---- a float kind's meaning where f32 subnormals flush ------------------------------------------

(eval-when (:compile-toplevel :load-toplevel :execute)
  ;; each float primitive: whether its result is a float (flushed), and which of its arguments after the format
  ;; are float values (flushed); a rounding mode, an integer or a bound is as it is
  (defparameter *grv-flush-prims*
    '((fadd t 1 2) (fsub t 1 2) (fmul t 1 2) (fdiv t 1 2) (ffma t 1 2 3) (fsqrt t 1) (fminnum t 0 1) (fmaxnum t 0 1)
      (fround-int t 1) (fexp2 t 0) (flog2 t 0) (fsin t 0) (fcos t 0) (fpow t 0 1) (int-to-f t)
      (flt nil 0 1) (fle nil 0 1) (feq nil 0 1) (funord nil 0 1) (fcvt-to-int nil 1)))

  (defun grv-flush-form (x)
    (let ((p (and (consp x) (assoc (car x) *grv-flush-prims*))))
      (cond ((atom x) x)
            (p (let* ((fmt (second x))
                      ;; an operand that is a flushed result is read as it is: FDAZ of FFTZ is FFTZ (no subnormal left
                      ;; to flush), so a multiply-add's product, flushed once, is fmad's
                      (args (loop for a in (cddr x) for i from 0
                                  collect (let ((f (grv-flush-form a)))
                                            (if (and (member i (cddr p)) (not (and (consp f) (eq (car f) 'fftz))))
                                                `(fdaz ,fmt ,f)
                                                f))))
                      (call `(,(car x) ,fmt ,@args)))
                 (if (second p) `(fftz ,fmt ,call) call)))
            (t (cons (grv-flush-form (car x)) (mapcar #'grv-flush-form (cdr x)))))))

  (defun grv-flush-meaning (lam)
    "the meaning LAM ((lambda params body)) of a float kind as a host that flushes f32 subnormals computes it:
     each float primitive's operands flushed (FDAZ) and its result flushed (FFTZ); a comparison and a conversion
     to an integer take the operands' flush alone"
    (list (first lam) (second lam) (grv-flush-form (third lam)))))

;;; ---- a plan's emitter ----------------------------------------------------------------------------

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defstruct (grvgen (:conc-name gvg-))
    name        ; the back end's name, for an error
    tile-of     ; (op n want subs leaf-kinds) -> the tile
    rkind       ; the tile's key of its result's own kind, and of its operands'
    okinds
    call        ; (op rkind args) -> the form writing the operation
    bitcast     ; (kind form) -> the form of the value's bits as KIND
    const       ; (kind word) -> the form of a constant
    val ids     ; the function of a node's value, the array of the values
    float approx canon ; variables: a float form was written, how many bounded ones; the NaN's function
    fixup)      ; (kind-name form node) -> a form in place of the NaN's canonicalization, or nil

  (defun grvgen-bits (k) "a kind as grv sees it: a float is its bits" (if (eq k :f32) :u32 k))

  (defun grv-bits-leaf-p (expr kind leaves)
    "a free operand of a kind's plan (a host table's :leaf-p), a float as its bits: an operand or a constant"
    (and (or (member expr leaves)
             (case kind (:u32 (typep expr '(unsigned-byte 32))) (:bool (typep expr 'bit))))
         t))

  (defun grvgen-arg-kind (tiles sub lkinds)
    "the kind plan SUB gives as grv sees it, or nil (a constant, a leaf of no known kind)"
    (cond ((integerp sub) (let ((k (nth sub lkinds))) (and k (grvgen-bits k))))
          ((or (atom sub) (eq (car sub) :const)) nil)
          (t (getf (grvgen-find-tile tiles (first sub) (length (rest sub)) nil (rest sub) lkinds) :rkind))))

  (defun grvgen-find-tile (tiles op n want subs lkinds)
    "the tile of plan form OP with N operands: the one whose kinds are WANT and SUBS' where a name has several"
    (or (find-if (lambda (tl)
                   (and (equal (getf tl :op) op)
                        (= (length (getf tl :okinds)) n)
                        (or (null want) (eq (getf tl :rkind) (grvgen-bits want)))
                        (loop for s in subs for ok in (getf tl :okinds)
                              for ak = (grvgen-arg-kind tiles s lkinds)
                              always (or (null ak) (eq ak ok)))))
                 tiles)
        (find-if (lambda (tl) (and (equal (getf tl :op) op) (= (length (getf tl :okinds)) n))) tiles)
        (error "grv: no tile ~S of ~D operands" op n)))

  (defun grvgen-plan-tile (g plan want lkinds)
    (funcall (gvg-tile-of g) (first plan) (length (rest plan)) want (rest plan) lkinds))

  (defun grvgen-convert (g form from to)
    (cond ((eq from to) form)
          ((or (and (eq from :f32) (eq to :u32)) (and (eq from :u32) (eq to :f32))) (funcall (gvg-bitcast g) to form))
          (t (error "~A: a ~S value where a ~S is read" (gvg-name g) from to))))

  (defun grvgen-form (g plan want bind lkinds)
    "the form of PLAN's value as kind WANT (:u32 :f32 :bool); BIND gives leaf N's form, LKINDS the leaves' kinds
     (nil: not checked)"
    (cond ((integerp plan)
           (let ((lk (nth plan lkinds)))
             (when (and lk (if (eq lk :bool) (not (eq want :bool)) (eq want :bool)))
               (error "~A: leaf ~D is a ~S, the form reads a ~S" (gvg-name g) plan lk want))
             (grvgen-convert g (funcall bind plan) (if (eq want :bool) :bool :u32) want)))
          ((eq (car plan) :const) (funcall (gvg-const g) want (second plan)))
          (t (let* ((tl (grvgen-plan-tile g plan want lkinds)) (rk (getf tl (gvg-rkind g)))
                    (args (loop for o in (rest plan) for k in (getf tl (gvg-okinds g))
                                collect (grvgen-form g o k bind lkinds))))
               (grvgen-convert g (funcall (gvg-call g) (first plan) rk args) rk want)))))

  (defun grvgen-plan-tiles (g plan want lkinds)
    "the tiles of PLAN, a list"
    (when (and (consp plan) (not (eq (car plan) :const)))
      (let ((tl (grvgen-plan-tile g plan want lkinds)))
        (cons tl (loop for sub in (rest plan) for k in (getf tl (gvg-okinds g))
                       append (grvgen-plan-tiles g sub k lkinds))))))

  (defun grvgen-nan-format (name)
    "the format whose quiet NaN kind NAME's meaning gives for every NaN result (its body's outer IEEE
     primitive: the result's format), or nil: a kind whose result is no new float"
    (let ((body (grv-kind-prop name :body)))
      (and (consp body)
           (member (car body) '(fadd fsub fmul ffma fdiv fsqrt fminnum fmaxnum fexp2 flog2 fsin fcos fround-int
                                fpow fcvt))
           (member (second body) '(:f32 :f16))
           (second body))))

  (defun grvgen-kind-form (g name plan)
    "the form writing kind NAME's node X by PLAN, its value set"
    (let* ((want (if (eq (grv-kind-prop name :type) :bool) :bool :u32))
           (lkinds (grv-kind-prop name :okinds))
           (tiles (grvgen-plan-tiles g plan want lkinds))
           (f (grvgen-form g plan want (lambda (n) `(,(gvg-val g) (grv-arg-of x ,n))) lkinds))
           ;; the unsafe float model keeps the device's NaN payload
           (fmt (and (not (eq *grv-float-model* :unsafe)) (grvgen-nan-format name)))
           (f (or (and (gvg-fixup g) (funcall (gvg-fixup g) name f 'x))
                  (case fmt (:f32 `(,(gvg-canon g) ,f #x7FFFFFFF #x7F800000 #x7FC00000))
                            (:f16 `(,(gvg-canon g) ,f #x7FFF #x7C00 #x7E00))
                            (t f)))))
      `(progn ,@(and (some (lambda (tl) (member :f32 (cons (getf tl (gvg-rkind g)) (getf tl (gvg-okinds g))))) tiles)
                     `((setq ,(gvg-float g) 1)))
              ,@(and (some (lambda (tl) (getf tl :approx)) tiles)
                     `((setq ,(gvg-approx g) (+ ,(gvg-approx g) 1))))
              (setf (aref ,(gvg-ids g) x) ,f))))

  (defun grvgen-fuse-form (g plan x bind)
    "a fusion's PLAN written at its root X (its leaves BIND's node forms), the root's value set"
    (let ((want (if (eq (getf (grvgen-plan-tile g plan nil nil) (gvg-rkind g)) :bool) :bool :u32)))
      `(setf (aref ,(gvg-ids g) ,x)
             ,(grvgen-form g plan want (lambda (n) `(,(gvg-val g) ,(funcall bind n))) nil)))))

(defmacro define-grv-plan-switches (prefix gen kinds fusions)
  "PREFIX-EMIT-KIND and the fusions' switches (DEFINE-GRV-FUSE-SWITCHES) from the proved plans KINDS ((name cost
   plan) ...) and FUSIONS, written as the GRVGEN that GEN names says"
  (let ((g (symbol-value gen)))
    `(progn
       (defun ,(intern (format nil "~A-EMIT-KIND" prefix) (symbol-package prefix)) (x)
         "node X by its kind's plan -> 1, or 0: no plan"
         (declare (type u32 x))
         (let ((k (aref *grv-kind* x)))
           (declare (type u32 k))
           (cond ,@(loop for (name cost plan) in kinds
                         when plan collect `((= k ,(grv-kind-number name)) ,(grvgen-kind-form g name plan) 1))
                 (t 0))))
       (define-grv-fuse-switches ,prefix ,fusions
         ,(lambda (plan x bind) (grvgen-fuse-form g plan x bind))))))

(defmacro define-grv-region (region node why)
  "REGION: region R's live nodes in order, each written by NODE, stopped when WHY is not 0"
  `(defun ,region (r)
     "region R's live nodes in order (an inner node a fusion absorbed not written)"
     (declare (type u32 r))
     (let ((x (aref *grv-rg-first* r)) (end (if (= r 0) *grv-n* (aref *grv-rg-end* r))))
       (declare (type u32 x end))
       (loop
         (when (or (>= x end) (/= ,why 0)) (return))
         (when (and (= (aref *grv-region* x) r) (grv-live-p x) (= (aref *grv-p-absorbed* x) 0))
           (,node x))
         (setq x (+ x 1))))
     nil))

;;; ---- the run time: values, slots, gamma and theta, the 64-bit kinds --------------------------------

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun grv-template (prefix x)
    "X with each symbol's % made PREFIX, in PREFIX's package"
    (cond ((consp x) (cons (grv-template prefix (car x)) (grv-template prefix (cdr x))))
          ((and (symbolp x) x (not (keywordp x)) (search "%-" (symbol-name x)))
           (let* ((n (symbol-name x)) (i (search "%-" n)))
             (intern (concatenate 'string (subseq n 0 i) (symbol-name prefix) (subseq n (+ i 1)))
                     (symbol-package prefix))))
          (t x))))

(defmacro define-grv-ssa-flow (prefix)
  "PREFIX's run time over its instruction writer (the file's head): -VAL, -TYPE-OF, -CANON-NAN, the slots, -GAMMA,
   -THETA, -REGION, -U64-EMIT. *PREFIX-ID* holds the nodes' values, *PREFIX-SLOT-BASE* a gamma's or theta's first slot"
  (grv-template
   prefix
   '(progn
     (defun %-val (x)
       "node X's value; refused (5) when none was written"
       (declare (type u32 x))
       (let ((id (aref *%-id* x)))
         (declare (type u32 id))
         (when (= id +%-unset+) (%-refuse 5 (aref *grv-kind* x)))
         id))

     (defun %-canon-nan (id mag inf qnan)
       "the u32 ID with a NaN (ID & MAG above INF) made QNAN: the kit's quiet NaN of its format"
       (declare (type u32 id mag inf qnan))
       (let ((nan (%-cmp "icmp.ugt" (%-bin "and" :u32 id (%-k32 mag)) (%-k32 inf))))
         (declare (type u32 nan))
         (%-sel :u32 nan (%-k32 qnan) id)))

     (defun %-type-of (x)
       "the type of node X's value, 0 a state (no value)"
       (declare (type u32 x))
       (let ((ty (aref *grv-type* x)))
         (declare (type u32 ty))
         (cond ((= ty +grv-u32+) (%-ty :u32))
               ((= ty +grv-bool+) (%-ty :bool))
               ((= ty +grv-u64+) (%-ty :u64))
               (t 0))))

     (defun %-own-out (g k)
       "output K of gamma or theta G's own OUT node, or +GRV-NONE+ (a value GRV-OUT gave instead: no node)"
       (declare (type u32 g k))
       (let ((o (grv-p-out g k)))
         (declare (type u32 o))
         (if (= (grv-p-own-out-p g o) 1) o +grv-none+)))

     (defun %-alloc-slot ()
       (when (>= *%-slot-n* +%-slots+)
         (%-refuse 4 0)
         (return-from %-alloc-slot +%-unset+))
       (let ((idx *%-slot-n*))
         (declare (type u32 idx))
         (setf (aref *%-slots* idx) (%-slot-new))
         (setq *%-slot-n* (+ idx 1))
         idx))

     (defun %-slot-stride (ty)
       (declare (type u32 ty))
       (if (= ty (%-ty :u64)) 2 1))

     (defun %-alloc-slots-for (ty)
       (declare (type u32 ty))
       (dotimes (i (%-slot-stride ty)) (%-alloc-slot))
       nil)

     (defun %-store-slot (si val ty)
       (declare (type u32 si val ty))
       (cond ((= ty (%-ty :u64))
              (let* ((lo (%-cast "trunc" :u32 val))
                     (hi64 (%-bin "lshr" :u64 val (%-k64 32)))
                     (hi (%-cast "trunc" :u32 hi64)))
                (declare (type u32 lo hi64 hi))
                (%-uses-i64)
                (%-slot-set (aref *%-slots* si) lo)
                (%-slot-set (aref *%-slots* (+ si 1)) hi)))
             ((= ty (%-ty :bool))
              (let* ((one (%-k32 1)) (zero (%-k32 0)))
                (declare (type u32 one zero))
                (%-slot-set (aref *%-slots* si) (%-sel :u32 val one zero))))
             (t (%-slot-set (aref *%-slots* si) val)))
       nil)

     (defun %-load-slot (si ty)
       (declare (type u32 si ty))
       (cond ((= ty (%-ty :u64))
              (let* ((lo (%-slot-get (aref *%-slots* si)))
                     (hi (%-slot-get (aref *%-slots* (+ si 1))))
                     (lo64 (%-cast "zext" :u64 lo))
                     (hi64 (%-cast "zext" :u64 hi))
                     (hi-shl (%-bin "shl" :u64 hi64 (%-k64 32))))
                (declare (type u32 lo hi lo64 hi64 hi-shl))
                (%-uses-i64)
                (%-bin "or" :u64 lo64 hi-shl)))
             ((= ty (%-ty :bool))
              (let ((v (%-slot-get (aref *%-slots* si))))
                (declare (type u32 v))
                (%-cmp "icmp.ne" v (%-k32 0))))
             (t (%-slot-get (aref *%-slots* si)))))

     (defun %-carry-type (args k)
       "the type of a theta's carried value K (its region's argument at ARGS + K), 0 a state or a dead one"
       (declare (type u32 args k))
       (if (= args +grv-none+)
           0
           (let ((a (aref *grv-args* (+ args k))))
             (declare (type u32 a))
             (if (and (/= a +grv-none+) (grv-live-p a)) (%-type-of a) 0))))

     (defun %-node-slots (x)
       "gamma's or theta's slots, made in the entry block before the walk (another node: nothing)"
       (declare (type u32 x))
       (let ((k (aref *grv-kind* x)))
         (declare (type u32 k))
         (cond ((= k (grv-kind "gamma"))
                (let ((rt (logand (aref *grv-imm* x) #xFFFF)) (re (logand (ash (aref *grv-imm* x) -16) #xFFFF)))
                  (declare (type u32 rt re))
                  (when (and (= (aref *grv-rg-owner* rt) x) (= (aref *grv-rg-owner* re) x))
                    (setf (aref *%-slot-base* x) *%-slot-n*)
                    (dotimes (i (aref *grv-rg-nres* rt))
                      (let ((o (%-own-out x i)))
                        (declare (type u32 o))
                        (when (and (/= o +grv-none+) (/= (%-type-of o) 0))
                          (%-alloc-slots-for (%-type-of o))))))))
               ((= k (grv-kind "theta"))
                (let ((args (aref *grv-rg-args* (wrap 32 (aref *grv-imm* x)))))
                  (declare (type u32 args))
                  (setf (aref *%-slot-base* x) *%-slot-n*)
                  (dotimes (i (aref *grv-nargs* x))
                    (let ((ty (%-carry-type args i)))
                      (declare (type u32 ty))
                      (when (/= ty 0) (%-alloc-slots-for ty)))))))
         nil))

     (defun %-arm (g r)
       "region R of gamma G, its results stored in G's slots"
       (declare (type u32 g r))
       (%-region r)
       (let ((si (aref *%-slot-base* g)))
         (declare (type u32 si))
         (dotimes (k (aref *grv-rg-nres* r))
           (let* ((o (%-own-out g k)) (ty (if (= o +grv-none+) 0 (%-type-of o))))
             (declare (type u32 o ty))
             (when (/= ty 0)
               (%-store-slot si (%-val (grv-result r k)) ty)
               (setq si (+ si (%-slot-stride ty)))))))
       nil)

     (defun %-gamma (g)
       "gamma G: a branch to each arm, the outputs through its slots"
       (declare (type u32 g))
       (let ((rt (logand (aref *grv-imm* g) #xFFFF)) (re (logand (ash (aref *grv-imm* g) -16) #xFFFF)))
         (declare (type u32 rt re))
         ;; an arm a rule took is the region around it already (GRV-GAMMA): nothing to choose
         (unless (and (= (aref *grv-rg-owner* rt) g) (= (aref *grv-rg-owner* re) g))
           (return-from %-gamma nil))
         (when (= (aref *%-slot-base* g) +%-unset+) (%-refuse 4 g) (return-from %-gamma nil))
         (let* ((p (%-val (grv-arg-of g 0))) (at (%-ins-n)) (bt 0) (be 0) (lm 0))
           (declare (type u32 p at bt be lm))
           (%-br-cond p 0 0)
           (%-patch at 0 (%-block))
           (%-arm g rt)
           (setq bt (%-ins-n))
           (%-br)
           (%-patch at 1 (%-block))
           (%-arm g re)
           (setq be (%-ins-n))
           (%-br)
           (setq lm (%-block))
           (%-patch bt 0 lm)
           (%-patch be 0 lm)
           (let ((si (aref *%-slot-base* g)))
             (declare (type u32 si))
             (dotimes (k (aref *grv-rg-nres* rt))
               (let* ((o (%-own-out g k)) (ty (if (= o +grv-none+) 0 (%-type-of o))))
                 (declare (type u32 o ty))
                 (when (/= ty 0)
                   (setf (aref *%-id* o) (%-load-slot si ty))
                   (setq si (+ si (%-slot-stride ty)))))))))
       nil)

     (defun %-carry (th r args init)
       "theta TH's carried values stored: the initial ones (INIT 1) or region R's results"
       (declare (type u32 th r args init))
       (let ((si (aref *%-slot-base* th)))
         (declare (type u32 si))
         (dotimes (k (aref *grv-nargs* th))
           (let ((ty (%-carry-type args k)))
             (declare (type u32 ty))
             (when (/= ty 0)
               (%-store-slot si (%-val (if (= init 1) (grv-arg-of th k) (grv-result r k))) ty)
               (setq si (+ si (%-slot-stride ty)))))))
       nil)

     (defun %-theta (th)
       "theta TH: a loop with its test at the end, each carried value in its slot"
       (declare (type u32 th))
       (let* ((r (wrap 32 (aref *grv-imm* th))) (n (aref *grv-nargs* th)) (args (aref *grv-rg-args* r))
              (base (aref *%-slot-base* th)) (at 0) (lh 0))
         (declare (type u32 r n args base at lh))
         (when (= base +%-unset+) (%-refuse 4 th) (return-from %-theta nil))
         (%-carry th r args 1)
         (setq at (%-ins-n))
         (%-br)
         (setq lh (%-block))
         (%-patch at 0 lh)
         (let ((si base))
           (declare (type u32 si))
           (dotimes (k n)
             (let ((ty (%-carry-type args k)))
               (declare (type u32 ty))
               (when (/= ty 0)
                 (setf (aref *%-id* (aref *grv-args* (+ args k))) (%-load-slot si ty))
                 (setq si (+ si (%-slot-stride ty)))))))
         (%-region r)
         (%-carry th r args 0)
         (setq at (%-ins-n))
         (%-br-cond (%-val (grv-result r n)) lh 0)
         (%-patch at 1 (%-block))
         (let ((si base))
           (declare (type u32 si))
           (dotimes (k n)
             (let ((o (%-own-out th k)) (ty (%-carry-type args k)))
               (declare (type u32 o ty))
               (when (/= ty 0)
                 (when (and (/= o +grv-none+) (/= (%-type-of o) 0))
                   (setf (aref *%-id* o) (%-load-slot si (%-type-of o))))
                 (setq si (+ si (%-slot-stride ty))))))))
       nil)

     (defun %-region (r)
       "region R's live nodes in order (an inner node a fusion absorbed not written)"
       (declare (type u32 r))
       (let ((x (aref *grv-rg-first* r)) (end (if (= r 0) *grv-n* (aref *grv-rg-end* r))))
         (declare (type u32 x end))
         (loop
           (when (or (>= x end) (/= (%-why) 0)) (return))
           (when (and (= (aref *grv-region* x) r) (grv-live-p x) (= (aref *grv-p-absorbed* x) 0))
             (%-node x))
           (setq x (+ x 1))))
       nil)

     (defun %-u64-emit (x)
       "node X of a 64-bit integer kind (or a u64 constant) written -> 1, or 0: another kind"
       (declare (type u32 x))
       (let ((k (aref *grv-kind* x)) (v +%-unset+))
         (declare (type u32 k v))
         (macrolet ((arg (i) (list '%-val (list 'grv-arg-of 'x i)))
                    (kinds (&rest rows)
                      (cons 'cond
                            (append
                             (mapcar (lambda (r)
                                       (list (list '= 'k (list 'grv-kind (first r))) (list 'setq 'v (second r))))
                                     rows)
                             '((t (return-from %-u64-emit 0))))))
                    (bin (op) (list '%-bin op ':u64 '(arg 0) '(arg 1)))
                    (cmp (op) (list '%-cmp op '(arg 0) '(arg 1)))
                    (shift (op) (list 'let '((n (%-cast "zext" :u64 (arg 1)))) '(declare (type u32 n))
                                      (list '%-bin op ':u64 '(arg 0) 'n))))
           (if (and (= k (grv-kind "const")) (= (aref *grv-type* x) +grv-u64+))
               (setq v (%-k64 (grv-imm64-of x)))
               (kinds ("sext64" (%-cast "sext" :u64 (arg 0)))
                      ("zext64" (%-cast "zext" :u64 (arg 0)))
                      ("trunc64" (%-cast "trunc" :u32 (arg 0)))
                      ("hi64" (%-cast "trunc" :u32 (%-bin "lshr" :u64 (arg 0) (%-k64 32))))
                      ("pack64" (let* ((lo (%-cast "zext" :u64 (arg 0))) (hi (%-cast "zext" :u64 (arg 1)))
                                       (up (%-bin "shl" :u64 hi (%-k64 32))))
                                  (declare (type u32 lo hi up))
                                  (%-bin "or" :u64 lo up)))
                      ("not64" (%-bin "xor" :u64 (arg 0) (%-k64 #xFFFFFFFFFFFFFFFF)))
                      ("add64" (bin "add")) ("sub64" (bin "sub")) ("mul64" (bin "mul"))
                      ("and64" (bin "and")) ("or64" (bin "or")) ("xor64" (bin "xor"))
                      ("shl64" (shift "shl")) ("shr64" (shift "lshr")) ("asr64" (shift "ashr"))
                      ("udiv64" (bin "udiv")) ("urem64" (bin "urem")) ("sdiv64" (bin "sdiv")) ("srem64" (bin "srem"))
                      ("eq64" (cmp "icmp.eq")) ("ne64" (cmp "icmp.ne")) ("ult64" (cmp "icmp.ult"))
                      ("ule64" (cmp "icmp.ule")) ("slt64" (cmp "icmp.slt")) ("sle64" (cmp "icmp.sle"))
                      ("select64" (%-sel :u64 (arg 0) (arg 1) (arg 2))))))
         (%-uses-i64)
         (setf (aref *%-id* x) v)
         1)))))

(eval-when (:compile-toplevel :load-toplevel :execute)
  (let ((syms '(*grv-flush-prims* grv-flush-form grv-flush-meaning grv-bits-leaf-p
                grvgen make-grvgen gvg-name gvg-tile-of gvg-rkind gvg-okinds gvg-call gvg-bitcast gvg-const gvg-val
                gvg-ids gvg-float gvg-approx gvg-canon gvg-fixup grvgen-bits grvgen-arg-kind grvgen-find-tile
                grvgen-plan-tile grvgen-form grvgen-plan-tiles grvgen-nan-format grvgen-kind-form grvgen-fuse-form
                define-grv-plan-switches grv-template define-grv-ssa-flow define-grv-region)))
    (export syms :core)
    (when (find-package :isel)
      (export syms :isel))))
