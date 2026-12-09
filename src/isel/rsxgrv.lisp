;;;; rsxgrv.lisp - RSX fragment and vertex programs -> grv graphs: the operations covered by grv's node kinds at build time, the structure (γ, θ) at run time.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The RSX's programs (src/isa/rsx/fp.lisp, vp.lisp) as grv graphs (grv.lisp), for the back ends that
;;;; run a graph (the CPU's eight lanes, grvx64.lisp; later the raw GPUs). The structure mirrors the
;;;; SPIR-V pair (rsxspv.lisp, rsxspvt.lisp), with grv's node kinds as the host:
;;;;
;;;; Build time (docs/meta.md, "Build time pays, run time does not"):
;;;;   - the tiles are grv's kinds of the base set that have a meaning (DEFGRV-KIND's body: core's
;;;;     vocabulary on 32-bit lanes; a float is its bits), each priced 1;
;;;;   - each FP operation's written value (its FP-WRITE form) is taken apart into its four components
;;;;     (RSXGRV-COMPONENTS: FMAP, swizzles, VEC4-BITS, VEC4-DOT and the shading vocabulary's helpers
;;;;     written out), and each component is covered by the tiles (tile.lisp's COVER), its leaves the
;;;;     sources' components: RSXGRV-FP-PLAN, a generated CASE that builds the nodes;
;;;;   - the lane functions around an operation (fp.lisp's DEFLANEs: a source's modifiers, a result's
;;;;     scale and precision; shade.lisp's SHADE-COND-LANE) are covered the same way, their choices
;;;;     static: RSXGRV-LANE-<NAME>;
;;;;   - the cover reads a few identities of core's vocabulary that the kinds do not spell
;;;;     (*RSXGRV-REWRITES*: an unsigned >= as a <= with its operands swapped, a narrow WRAP as a LOGAND,
;;;;     a float's "not equal" as FNE's meaning); each is proved by SAT in the test (isel_rsxgrv).
;;;; Every FP operation that writes a value is covered: LIT, LIF, PKG and UPG by the kind FPOW (the host's
;;;; power, as shade.lisp's FPOW), PK4 and PK16 by FROUND and F2I (*RSXGRV-REWRITES*' RSXGRV-RNE-INT), UP4
;;;; by shifts (*RSXGRV-SPELLINGS*). An operation with no cover would be refused when a program has it:
;;;; the presenter keeps the interpreter for that program.
;;;;
;;;; Run time (RSXGRV-FP-GRAPH): one pass over the program's slots. The registers are node ids: R0..R63
;;;; as 32-bit words (H registers are their halves, packed exactly as FP-WRITE-H packs them: F2H, a
;;;; shift, an OR; an H read where its half's value is known is FQUANT16 of it, so no unpacking is
;;;; made), the two condition registers, and the lane's flags (killed, done, each loop's break).
;;;;   - IFE is a γ on the lane's condition (FP-COND-ANY); its arms' results are the values the
;;;;     slots in it may change (a scan of its destinations);
;;;;   - LOOP and REP are θs: the values the body may change are carried, with the turn's count and
;;;;     the loop index aL; a lane goes on while turns remain and it has not left (BRK, RET). Loops
;;;;     are not unrolled: a graph grows with the program, not with its counts, and aL is a value;
;;;;   - KIL, RET and BRK set the lane's flags; a register write is a SELECT on the write's lanes,
;;;;     where the lane has not left (done or broken out), so a lane that is done does not change;
;;;;   - the end: one KILL of the killed flag, then the outputs as PRESENT-SW-FRAGMENT reads them.
;;;; The taint bookkeeping of FP-WRITE-RESULT changes no output and is left out.
;;;;
;;;; Refused (*RSXGRV-WHY*, *RSXGRV-REASONS*): CAL, the bump-mapped samples, operations with no cover,
;;;; structures that are not nested, more than 8 nested IFEs, a structure that changes more values than
;;;; a region's results hold, and a graph past grv's capacity.

(in-package :isel)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (export '(rsxgrv-fp-graph rsxgrv-fp-hash rsxgrv-fp-constants rsxgrv-vp-graph *rsxgrv-why* rsxgrv-why-say
            *rsxgrv-reasons* rsxgrv-tiles rsxgrv-cover rsxgrv-components *rsxgrv-rewrites*
            *rsxgrv-spellings*)))

;;; ---- build time: grv's kinds as tiles

(eval-when (:compile-toplevel :load-toplevel :execute)

  ;; a signed byte of a lane: shifted to the top, shifted down arithmetically (SHL, ASR); the cover
  ;; reads this spelling where it does not read (sext 8 (ldb ...)) under a conversion (the simplifier drops
  ;; the wraps a rewrite's result would keep). Proved in the test
  (defun rsxgrv-sext8 (a p)
    `(sext 32 (wrap 32 (ash (sext 32 ,(if (= p 24) a `(wrap 32 (ash ,a ,(- 24 p))))) -24))))

  (defparameter *rsxgrv-spellings*
    (loop for p in '(0 8 16 24)
          collect (list (intern (format nil "RSXGRV-SEXT8-~D" p) :isel) '(a) `(sext 8 (ldb (byte 8 ,p) a)) (rsxgrv-sext8 'a p)))
    "(name vars form spelling): the vocabulary's spellings of core's forms, each proved equal in the test")

  ;; the shading vocabulary's helpers (shade.lisp's DEFUNs, which a cover cannot read) written out as
  ;; their bodies are, on components: (name :sca params body) a scalar function; (name :vec-in (v) body)
  ;; a scalar of a vec4, (%c v k) its component k; (name :vec-out (u) (c0 c1 c2 c3)) a vec4 of a scalar.
  ;; The test checks every operation built from them against FP-RUN.
  (defparameter *rsxgrv-vocab*
    `((fsat :sca (x) (if (= (flt :f32 ,(f32-bits 1.0) x) 1) ,(f32-bits 1.0) (if (= (flt :f32 0 x) 1) x 0)))
      (fmax2 :sca (a b) (if (= (flt :f32 a b) 1) b a))
      (fmin2 :sca (a b) (if (= (flt :f32 b a) 1) b a))
      (fclamp :sca (x lo hi) (fmin2 (fmax2 x lo) hi))
      ;; read as a lane's 32 bits (each use packs it into a u32: the same bits)
      (f32-round-even :sca (x) (wrap 32 (fcvt-to-int :f32 :rne x -2147483648 2147483647)))
      (shade-unorm :sca (i d) (fdiv :f32 :rne (int-to-f :f32 :rne i) (fconst :f32 d)))
      (shade-pack-half :vec-in (v) (logior (fcvt :f16 :f32 :rne (%c v 0)) (wrap 32 (ash (fcvt :f16 :f32 :rne (%c v 1)) 16))))
      (shade-pack-unorm8 :vec-in (v)
       (logior (logior (logior (f32-round-even (fmul :f32 :rne (fsat (%c v 0)) ,(f32-bits 255.0)))
                               (wrap 32 (ash (f32-round-even (fmul :f32 :rne (fsat (%c v 1)) ,(f32-bits 255.0))) 8)))
                       (wrap 32 (ash (f32-round-even (fmul :f32 :rne (fsat (%c v 2)) ,(f32-bits 255.0))) 16)))
               (wrap 32 (ash (f32-round-even (fmul :f32 :rne (fsat (%c v 3)) ,(f32-bits 255.0))) 24))))
      ;; (fnan-p x) is (feq x x) false: a NaN is unordered with itself
      (shade-pack-snorm8 :vec-in (v)
       ,(let ((bytes (loop for k below 4
                           collect `(wrap 32 (ash (wrap 8 (f32-round-even
                                                           (fmul :f32 :rne (if (= (feq :f32 (%c v ,k) (%c v ,k)) 1)
                                                                                (fclamp (%c v ,k) ,(f32-bits -1.0) ,(f32-bits 1.0))
                                                                                0)
                                                                 ,(f32-bits 127.0))))
                                              ,(* 8 k))))))
          `(logior (logior (logior ,(first bytes) ,(second bytes)) ,(third bytes)) ,(fourth bytes))))
      (shade-srgb-encode :sca (x)
       (if (= (fle :f32 (fsat x) (fconst :f32 0.0031308)) 1)
           (fmul :f32 :rne (fsat x) (fconst :f32 12.92))
           (fsub :f32 :rne (fmul :f32 :rne (fconst :f32 1.055) (fpow :f32 (fsat x) (fdiv :f32 :rne (fconst :f32 1.0) (fconst :f32 2.4))))
                 (fconst :f32 0.055))))
      (shade-srgb-decode :sca (x)
       (if (= (fle :f32 x (fconst :f32 0.04045)) 1)
           (fdiv :f32 :rne x (fconst :f32 12.92))
           (fpow :f32 (fdiv :f32 :rne (fadd :f32 :rne x (fconst :f32 0.055)) (fconst :f32 1.055)) (fconst :f32 2.4))))
      (shade-pack-unorm16 :vec-in (v)
       (logior (f32-round-even (fmul :f32 :rne (fsat (%c v 0)) ,(f32-bits 65535.0)))
               (wrap 32 (ash (f32-round-even (fmul :f32 :rne (fsat (%c v 1)) ,(f32-bits 65535.0))) 16))))
      (shade-unpack-half :vec-out (u)
       ((fcvt :f32 :f16 :rne (ldb (byte 16 0) u)) (fcvt :f32 :f16 :rne (ldb (byte 16 16) u))
        (fcvt :f32 :f16 :rne (ldb (byte 16 0) u)) (fcvt :f32 :f16 :rne (ldb (byte 16 16) u))))
      (shade-unpack-unorm8 :vec-out (u)
       ((shade-unorm (ldb (byte 8 0) u) 255.0) (shade-unorm (ldb (byte 8 8) u) 255.0)
        (shade-unorm (ldb (byte 8 16) u) 255.0) (shade-unorm (ldb (byte 8 24) u) 255.0)))
      (shade-unpack-unorm16 :vec-out (u)
       ((shade-unorm (ldb (byte 16 0) u) 65535.0) (shade-unorm (ldb (byte 16 16) u) 65535.0)
        (shade-unorm (ldb (byte 16 0) u) 65535.0) (shade-unorm (ldb (byte 16 16) u) 65535.0)))
      ;; a signed byte as *RSXGRV-SPELLINGS*' RSXGRV-SEXT8-<p> spells it (proved in the test)
      (shade-unpack-snorm8 :vec-out (u)
       ,(loop for k below 4
              collect `(fmax2 (fdiv :f32 :rne (int-to-f :f32 :rne ,(rsxgrv-sext8 'u (* 8 k))) ,(f32-bits 127.0))
                              ,(f32-bits -1.0))))))

  (defvar *rsxgrv-bad* nil "set when a form is not taken apart (RSXGRV-NOT)")

  (defun rsxgrv-not (what x)
    "a form not taken apart: *RSXGRV-BAD* set, four zeros in its place"
    (setq *rsxgrv-bad* (list what x))
    (list 0 0 0 0))

  (defun rsxgrv-vocab (head)
    (find (symbol-name head) *rsxgrv-vocab* :key (lambda (e) (symbol-name (first e))) :test #'string=))

  (defun rsxgrv-head-p (x name) (and (consp x) (symbolp (car x)) (string= (symbol-name (car x)) name)))

  (defun rsxgrv-scalar (x env)
    "the scalar form X with ENV's variables put in ((var :sca form) or (var :vec comps)), the vocabulary's
     helpers written out, VEC4-REF and VEC4-DOT on components, float constants their bits"
    (cond ((symbolp x) (let ((b (assoc x env))) (cond ((null b) x)
                                                       ((eq (second b) :sca) (third b))
                                                       (t (first (rsxgrv-not "a vec4 read as a scalar" x))))))
          ((atom x) x)
          ((eq (car x) 'quote) x)
          ((eq (car x) 'fconst) (f32-bits (float (third x) 1.0)))
          ((rsxgrv-head-p x "VEC4-REF") (nth (third x) (rsxgrv-vector (second x) env)))
          ((rsxgrv-head-p x "VEC4-DOT")
           (destructuring-bind (n a b) (rest x)
             (let ((va (rsxgrv-vector a env)) (vb (rsxgrv-vector b env)))
               ;; core's VEC4-DOT: x first, each step rounded
               (let ((s `(fmul :f32 :rne ,(nth 0 va) ,(nth 0 vb))))
                 (loop for k from 1 below n do (setq s `(fadd :f32 :rne ,s (fmul :f32 :rne ,(nth k va) ,(nth k vb)))))
                 s))))
          ((member (car x) '(let let*))
           (rsxgrv-scalar (car (last x)) (rsxgrv-bind x env)))
          ((rsxgrv-vocab (car x))
           (destructuring-bind (name kind params body) (rsxgrv-vocab (car x))
             (declare (ignore name))
             (ecase kind
               (:sca (rsxgrv-scalar (sublis (mapcar #'cons params (mapcar (lambda (a) (rsxgrv-scalar a env)) (rest x)))
                                            body)
                                    nil))
               (:vec-in (let ((v (rsxgrv-vector (second x) env)))
                          (rsxgrv-scalar (rsxgrv-put-components body (first params) v) nil))))))
          (t (cons (car x) (mapcar (lambda (a) (if (keywordp a) a (rsxgrv-scalar a env))) (cdr x))))))

  (defun rsxgrv-put-components (body v comps)
    (cond ((atom body) body)
          ((and (eq (car body) '%c) (eq (second body) v)) (nth (third body) comps))
          (t (mapcar (lambda (b) (rsxgrv-put-components b v comps)) body))))

  (defun rsxgrv-bind (form env)
    "ENV with the bindings of the LET or LET* FORM"
    (let ((new env))
      (dolist (b (second form) new)
        (let* ((at (if (eq (car form) 'let*) new env))
               (v (rsxgrv-vector-p (second b) at)))
          (push (if v (list (first b) :vec (rsxgrv-vector (second b) at))
                    (list (first b) :sca (rsxgrv-scalar (second b) at)))
                new)))))

  (defun rsxgrv-vector-p (x env)
    "is X a vec4 form?"
    (cond ((symbolp x) (eq (second (assoc x env)) :vec))
          ((atom x) nil)
          ((member (car x) '(let let*)) (rsxgrv-vector-p (car (last x)) (rsxgrv-bind x env)))
          ((eq (car x) 'if) (rsxgrv-vector-p (third x) env))
          ((some (lambda (n) (rsxgrv-head-p x n))
                 '("FP-SRC" "FP-SRCX" "FMAP" "VMAP" "VEC4-SPLAT" "VSPLAT" "VEC4-BITS" "VEC4-SWIZZLE")))
          ((let ((e (rsxgrv-vocab (car x)))) (and e (eq (second e) :vec-out))))
          (t nil)))

  (defparameter *rsxgrv-src-leaves*
    '((s0x s0y s0z s0w) (s1x s1y s1z s1w) (s2x s2y s2z s2w))
    "the sources' components, the leaves of an operation's cover: (aref s (+ (* 4 k) c)) at run time")

  (defun rsxgrv-vector (x env)
    "-> the four scalar forms of the vec4 form X; RSXGRV-NOT's for a form it does not know"
    (cond ((symbolp x) (let ((b (assoc x env)))
                         (if (and b (eq (second b) :vec)) (third b) (rsxgrv-not "no vec4" x))))
          ((atom x) (rsxgrv-not "no vec4" x))
          ((rsxgrv-head-p x "FP-SRC") (nth (second x) *rsxgrv-src-leaves*))
          ((rsxgrv-head-p x "FP-SRCX") (let ((s (first (nth (second x) *rsxgrv-src-leaves*)))) (list s s s s)))
          ((member (car x) '(let let*)) (rsxgrv-vector (car (last x)) (rsxgrv-bind x env)))
          ((eq (car x) 'if)
           (let ((test (rsxgrv-scalar (second x) env)) (a (rsxgrv-vector (third x) env)) (b (rsxgrv-vector (fourth x) env)))
             (mapcar (lambda (p q) `(if ,test ,p ,q)) a b)))
          ((or (rsxgrv-head-p x "FMAP") (rsxgrv-head-p x "VMAP"))
           (destructuring-bind (params body vectors)
               (if (rsxgrv-head-p x "FMAP")
                   (list (second x) (third x) (cdddr x))
                   (progn (unless (eql (second x) 32) (rsxgrv-not "a VMAP not of 32-bit lanes" x))
                          (list (second (third x)) (third (third x)) (cdddr x))))
             (let ((vs (mapcar (lambda (v) (rsxgrv-vector v env)) vectors)))
               (loop for k below 4
                     collect (rsxgrv-scalar body (append (mapcar (lambda (p v) (list p :sca (nth k v))) params vs) env))))))
          ((rsxgrv-head-p x "VEC4-SPLAT") (let ((s (rsxgrv-scalar (second x) env))) (list s s s s)))
          ((rsxgrv-head-p x "VSPLAT") (let ((s (rsxgrv-scalar (third x) env))) (list s s s s)))
          ((rsxgrv-head-p x "VEC4-BITS") (mapcar (lambda (a) (rsxgrv-scalar a env)) (rest x)))
          ((rsxgrv-head-p x "VEC4-SWIZZLE")
           (let ((v (rsxgrv-vector (second x) env)) (sel (third x)))
             (if (integerp sel)
               (loop for k below 4 collect (nth (ldb (byte 2 (* 2 k)) sel) v))
               (rsxgrv-not "a swizzle not known when built" x))))
          ((and (rsxgrv-vocab (car x)) (eq (second (rsxgrv-vocab (car x))) :vec-out))
           (destructuring-bind (name kind params comps) (rsxgrv-vocab (car x))
             (declare (ignore name kind))
             (let ((u (rsxgrv-scalar (second x) env)))
               (mapcar (lambda (c) (rsxgrv-scalar (subst u (first params) c) nil)) comps))))
          (t (rsxgrv-not "no vec4 form" x))))

  (defun rsxgrv-find-write (body)
    "the value of BODY's FP-WRITE, its LETs around it kept, or nil"
    (cond ((atom body) nil)
          ((rsxgrv-head-p body "FP-WRITE") (second body))
          ((member (car body) '(let let*))
           (let ((v (rsxgrv-find-write (car (last body)))))
             (and v (list (car body) (second body) v))))
          (t nil)))

  (defun rsxgrv-components (insn)
    "-> the four scalar forms of what FP instruction INSN writes (sources' components as leaves), or nil:
     no FP-WRITE, or one of forms these do not take apart (a sample, a derivative)"
    (let* ((body (insn-body insn))
           (v (and (= (length body) 1) (rsxgrv-find-write (first body)))))
      (and v (let* ((*rsxgrv-bad* nil) (comps (rsxgrv-vector v nil))) (and (null *rsxgrv-bad*) comps)))))

  ;; ---- the tiles and the cover

  (defparameter *rsxgrv-rewrites*
    `((rsxgrv-uge (a b) (b2i (>= a b)) (b2i (<= b a)))
      (rsxgrv-ugt (a b) (b2i (> a b)) (b2i (< b a)))
      ,@(loop for n in '(8 16 31) collect `(,(intern (format nil "RSXGRV-WRAP~D" n)) (a) (wrap ,n a) (logand a ,(1- (ash 1 n)))))
      ;; a field of a lane: shifted down, masked (the packed bytes and halves)
      ,@(loop for (n p) in '((8 0) (8 8) (8 16) (8 24) (16 0) (16 16))
              collect `(,(intern (format nil "RSXGRV-LDB~D-~D" n p)) (a) (ldb (byte ,n ,p) a)
                        ,(if (= p 0) `(logand a ,(1- (ash 1 n))) `(logand (ash a (- ,p)) ,(1- (ash 1 n))))))
      ;; a half's field read by H2F, which masks its operand
      (rsxgrv-h2f-lo (a) (fcvt :f32 :f16 :rne (ldb (byte 16 0) a)) (fcvt :f32 :f16 :rne (logand a 65535)))
      (rsxgrv-h2f-hi (a) (fcvt :f32 :f16 :rne (ldb (byte 16 16) a)) (fcvt :f32 :f16 :rne (logand (ash a (- 16)) 65535)))
      ;; a rounding to the nearest integer: the nearest whole number (FROUND), then F2I's. Derived (the
      ;; bit-blaster has no FCVT-TO-INT): float.lisp's IEEE-TO-INT is the saturation of round_rm(value), and
      ;; IEEE-ROUND-INT gives round_rm(value) exactly (|value| < 2^23: a whole number below 2^24, exact;
      ;; else the value is whole already); toward zero a whole number is itself; an infinity stays itself
      ;; and saturates either way; a NaN gives a NaN, whose conversion is 0 in every mode. The test checks
      ;; it on IEEE's special values and random ones too
      (rsxgrv-rne-int (a) (wrap 32 (fcvt-to-int :f32 :rne a -2147483648 2147483647))
                      (wrap 32 (fcvt-to-int :f32 :rtz (fround-int :f32 :rne a) -2147483648 2147483647)))
      (rsxgrv-fne (a b) (- 1 (logior (funord :f32 a b) (feq :f32 a b)))
                  (if (or (= (funord :f32 a b) 1) (= (feq :f32 a b) 1)) 0 1)))
    "identities of core's vocabulary the cover reads (DEFREWRITE's form), proved in the test")

  (defun rsxgrv-normal (body)
    "a form as the cover reads it: the vocabulary's helpers written out, then canonical, conditions explicit"
    (explicit-conditions (canon (float-literals (rsxgrv-scalar body nil)))))

  (defvar *rsxgrv-tiles* nil)

  (defun rsxgrv-tiles ()
    "grv's kinds that have a meaning on their operands, as tiles: a :u32 or :bool result"
    (or *rsxgrv-tiles*
        (setq *rsxgrv-tiles*
              (loop for k in (grv-kind-list)
                    for p = (rest k)
                    when (and (getf p :fold) (getf p :params) (eq (getf p :set) :base))
                      collect (list :op (first k) :rkind (if (eq (getf p :type) :bool) :bool :u32)
                                    :params (getf p :params)
                                    :okinds (mapcar (lambda (o) (if (eq o :bool) :bool :u32)) (getf p :okinds))
                                    :body (rsxgrv-tile-body (getf p :body)))))))

  (defun rsxgrv-tile-body (body)
    "a kind's meaning as the cover reads it (RSXGRV-NORMAL); where it is undefined, (if GUARD
     (undefined-behavior) DEFINED), its guard as it is (tile.lisp's TILE-DEFINED-BODY reads it)"
    (if (and (consp body) (eq (car body) 'if) (equal (third body) '(undefined-behavior)))
        `(if ,(canon (second body)) (undefined-behavior) ,(rsxgrv-normal (fourth body)))
        (rsxgrv-normal body)))

  (defun rsxgrv-leaf-p (expr kind leaves)
    (case kind
      (:u32 (or (member expr leaves) (and (integerp expr) (<= 0 expr #xFFFFFFFF))))
      (:bool (and (integerp expr) (<= 0 expr 1)))))

  (defun rsxgrv-unify-hook (pattern subject vars bindings)
    "a kind's (- b) (SHR's count) reads a negative constant shift -n as b = n"
    (if (and (eq (car pattern) '-) (= (length pattern) 2) (member (second pattern) vars) (integerp subject) (< subject 0))
        (unify (second pattern) (- subject) vars bindings)
        :none))

  (defun rsxgrv-host ()
    (list :tiles #'rsxgrv-tiles :leaf-p #'rsxgrv-leaf-p :cost (lambda (op kind) (declare (ignore op kind)) 1)
          :unify-hook #'rsxgrv-unify-hook
          :operand (lambda (kind x) (if (eq kind :u32) `(wrap 32 ,x) x))))

  (defun rsxgrv-cover (body kind lanes)
    "-> cost and plan of BODY (core's vocabulary) as a lane of KIND on the lane variables LANES, every other
     variable a choice made when the program is translated"
    (with-isel-host ((rsxgrv-host))
      (let ((*rewrites* (append *rewrites* *rsxgrv-rewrites*)) (*uwidth-leaf* nil) (*cover-retry-cycles* t)
            (*static-p* (lambda (test) (not (mentions-p test lanes)))))
        (cover (rsxgrv-normal body) kind lanes (make-hash-table :test 'equal)))))

  (defun rsxgrv-uncovered (plan &optional path)
    "the static tests on the way to the first choice of PLAN with no cover, or nil"
    (cond ((null plan) (or (reverse path) '(t)))
          ((eq (car plan) :leaf) nil)
          ((eq (car plan) :static) (or (rsxgrv-uncovered (third plan) (cons (second plan) path))
                                       (rsxgrv-uncovered (fourth plan) (cons (list 'not (second plan)) path))))
          (t (some (lambda (p) (rsxgrv-uncovered p path)) (cddddr plan)))))

  (defun rsxgrv-plan-form (plan kind leafmap)
    "the form building PLAN's nodes (a result of KIND), each step once, a static choice an IF; LEAFMAP
     ((variable . form) ...) the leaves' node ids"
    (let ((done nil) (bindings nil) (n 0))
      (labels ((emit (p kind)
                 (or (cdr (assoc (cons p kind) done :test #'equal))
                     (let ((form
                             (case (car p)
                               (:leaf (let ((x (second p)))
                                        (cond ((integerp x) (if (eq kind :bool) `(rsxgrv-b ,x) `(rsxgrv-c ,x)))
                                              ((assoc x leafmap) (cdr (assoc x leafmap)))
                                              (t (error "rsxgrv: a leaf ~S of no lane" x)))))
                               (:static `(if ,(second p) ,(rsxgrv-plan-form (third p) kind leafmap)
                                             ,(rsxgrv-plan-form (fourth p) kind leafmap)))
                               (t `(grv ,(second p) ,@(mapcar #'emit (cddddr p) (fourth p)))))))
                       (if (atom form)
                           form
                           (let ((v (intern (format nil "%G~D" (incf n)) :isel)))
                             (push (list v form) bindings)
                             (push (cons (cons p kind) v) done)
                             v))))))
        (when (null plan) (error "rsxgrv: a choice with no cover"))
        (let ((result (emit plan kind)))
          (if bindings `(let* ,(reverse bindings) (declare (type u32 ,@(mapcar #'first bindings))) ,result) result)))))

  ;; the lane functions the translator builds: (name lanes kind body): fp.lisp's DEFLANEs (the first
  ;; parameter the lane, the others choices), SHADE-COND-LANE (a bool), and the input and sample forms of
  ;; fp.lisp's FP-INPUT and FP-SAMPLE (an FMAP's lambda)
  (defun rsxgrv-deflane (name kind)
    (let ((entry (or (assoc name *shade-lanes*) (error "rsxgrv: ~S is no lane function" name))))
      (labels ((walk (x)
                 (cond ((atom x) x)
                       ((eq (car x) 'quote) x)
                       ((eq (car x) 'fconst) (f32-bits (float (third x) 1.0)))
                       ((assoc (car x) *shade-lanes*)
                        (destructuring-bind (params body) (rest (assoc (car x) *shade-lanes*))
                          (walk (sublis (mapcar #'cons params (mapcar #'walk (rest x))) body))))
                       (t (mapcar #'walk x)))))
        (list name (second entry) 1 kind (walk (third entry))))))

  (defparameter *rsxgrv-lanes*
    (list (rsxgrv-deflane 'isa.rsx::fp-operand-lane :u32)
          (rsxgrv-deflane 'isa.rsx::fp-scale-lane :u32)
          (rsxgrv-deflane 'isa.rsx::fp-half-if :u32)
          (rsxgrv-deflane 'isa.rsx::fp-result-precision :u32)
          (rsxgrv-deflane 'shade-cond-lane :bool)
          ;; FP-INPUT: COL0 and COL1 clamped, (fmap (x) (fsat x) v); an input times WPOS.w
          '(rsxgrv-sat (x) 1 :u32 (fsat x))
          '(rsxgrv-persp (x w) 2 :u32 (fmul :f32 :rne x w))
          ;; FP-SAMPLE's bx2: x * 2 - 1
          `(rsxgrv-bx2 (x) 1 :u32 (fsub :f32 :rne (fmul :f32 :rne x ,(f32-bits 2.0)) ,(f32-bits 1.0))))
    "(name params lanes kind body): the first LANES parameters lanes, the others choices"))

(defun rsxgrv-c (x) "the u32 constant X" (declare (type u32 x)) (grv "const" :imm x))
(defun rsxgrv-b (x)
  "the bool constant X"
  (declare (type u32 x))
  (grv-node (grv-kind "const") +grv-bool+ x 0 0 0 0))

;; (define-rsxgrv-lanes): (RSXGRV-LANE-<NAME> lane... choice...) -> the node of the lane function on the
;; lanes' nodes, as covered
(defmacro define-rsxgrv-lanes ()
  `(progn
     ,@(mapcar (lambda (e)
                 (destructuring-bind (name params nlanes kind body) e
                   (let ((lanes (subseq params 0 nlanes)))
                     (multiple-value-bind (cost plan) (rsxgrv-cover body kind lanes)
                       (unless cost (error "rsxgrv: no cover of lane function ~S" name))
                       (let ((miss (rsxgrv-uncovered plan)))
                         (when miss (error "rsxgrv: lane function ~S has no cover where ~S" name miss)))
                       `(defun ,(intern (format nil "RSXGRV-LANE-~A" (symbol-name name)) :isel) ,params
                          ,(format nil "~(~A~) as grv nodes, as covered (~D nodes at most)" name cost)
                          (declare (type u32 ,@params) (ignorable ,@params))
                          ,(rsxgrv-plan-form plan kind (mapcar (lambda (l) (cons l l)) lanes)))))))
               *rsxgrv-lanes*)))

(define-rsxgrv-lanes)

;; (define-rsxgrv-fp-plans): (RSXGRV-FP-PLAN index k s) -> the node of component K of what FP instruction
;; INDEX (its decoder's number) writes, its sources' components in S (source j's component c at 4j + c),
;; or +GRV-NONE+ when it has no plan; (RSXGRV-FP-USES index) the sources it reads (bit j: source j)
(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun rsxgrv-fp-plans ()
    "((insn plans uses) ...): for each FP instruction whose written value is taken apart, its four
     components' plans (nil where no cover), the sources they read"
    (loop for insn in (isa-insn-list 'isa.rsx::rsx-fp)
          for comps = (rsxgrv-components insn)
          when comps
            collect (let* ((leaves (reduce #'append *rsxgrv-src-leaves*))
                           (plans (mapcar (lambda (c)
                                            (multiple-value-bind (cost plan) (rsxgrv-cover c :u32 leaves)
                                              (and cost (null (rsxgrv-uncovered plan)) plan)))
                                          comps))
                           (uses (loop for j below 3
                                       when (mentions-p comps (nth j *rsxgrv-src-leaves*)) sum (ash 1 j))))
                      (list insn plans uses)))))

(defmacro define-rsxgrv-fp-plans ()
  (let ((ps (rsxgrv-fp-plans))
        (leafmap (loop for l in (reduce #'append *rsxgrv-src-leaves*) for i from 0 collect (cons l `(aref s ,i)))))
    `(progn
       (defun rsxgrv-fp-plan (index k s)
         "the node of component K of what FP instruction INDEX writes, on its sources' components S"
         (declare (type s32 index) (type u32 k) (type (simple-array u32 (12)) s) (ignorable s))
         (case index
           ,@(loop for (insn plans) in ps
                   when (every #'identity plans)
                     collect `(,(insn-index insn)
                               (case k ,@(loop for p in plans for c from 0
                                               collect `(,c ,(rsxgrv-plan-form p :u32 leafmap)))
                                 (otherwise +grv-none+))))
           (otherwise +grv-none+)))
       (defun rsxgrv-fp-covered (index)
         "1 when FP instruction INDEX has a plan"
         (declare (type s32 index))
         (case index ,@(loop for (insn plans) in ps when (every #'identity plans) collect `(,(insn-index insn) 1))
           (otherwise 0)))
       (defun rsxgrv-fp-uses (index)
         "the sources FP instruction INDEX's plan reads (bit j: source j)"
         (declare (type s32 index))
         (case index ,@(loop for (insn plans uses) in ps when (every #'identity plans) collect `(,(insn-index insn) ,uses))
           (otherwise 0)))
       (defparameter *rsxgrv-fp-planned* ',(loop for (insn plans) in ps when (every #'identity plans)
                                                 collect (insn-name insn))
         "the FP instructions covered (for the docs and the test)"))))

(define-rsxgrv-fp-plans)

;;; ---- run time: the reasons a program is refused

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defparameter *rsxgrv-reasons*
    '((+rsxgrv-r-op+ "an operation the decoder does not know")
      (+rsxgrv-r-cover+ "an operation no grv kind covers")
      (+rsxgrv-r-cal+ "CAL: not done (the Cg compiler does not use it)")
      (+rsxgrv-r-bem+ "a bump-mapped sample (TEXBEM TXPBEM BEMLUM TIMESWTEX): not done")
      (+rsxgrv-r-end+ "no end bit within 4096 slots")
      (+rsxgrv-r-nest+ "a structure (IFE, LOOP, REP) that is not nested in the one around it, or a jump back")
      (+rsxgrv-r-ifs+ "more than 8 IFEs nested")
      (+rsxgrv-r-values+ "a structure that changes more values than a region's results hold (252)")
      (+rsxgrv-r-full+ "a graph past grv's capacity")
      (+rsxgrv-r-vp-flow+ "a vertex program that branches, calls or returns (BRA BRI BRB CAL CLI CLB RET)")
      (+rsxgrv-r-vp-op+ "a vertex operation no grv kind covers"))
    "(name text): why a program is not a graph; *RSXGRV-WHY* is a name's number + 1"))

(defmacro define-rsxgrv-reasons ()
  `(progn ,@(loop for (name) in *rsxgrv-reasons* for i from 1 collect `(defconstant ,name ,i))))
(define-rsxgrv-reasons)

(defmacro rsxgrv-why-text (i)
  `(case ,i ,@(loop for (nil text) in *rsxgrv-reasons* for k from 1 collect `(,k (host-write-string ,text)))
     (otherwise (host-write-string "none"))))

(defun rsxgrv-why-say (i)
  "reason I written"
  (declare (type u32 i))
  (rsxgrv-why-text i)
  nil)

(declaim (type u32 *rsxgrv-why*))
(defparameter *rsxgrv-why* 0 "0, or why the last program was not made a graph (a +RSXGRV-R-...+)")

(defun rsxgrv-refuse (i)
  "the program is refused for reason I (the first reason kept)"
  (declare (type u32 i))
  (when (= *rsxgrv-why* 0) (setq *rsxgrv-why* i))
  nil)

;;; ---- run time: the program's state as node ids
;;;
;;; A slot of the state: 0..255 R0..R63's words (component c of R n at 4n + c, the bits), 256..263 the
;;; condition registers, 264 the lane killed (a bool), 265 done (RET), 266..269 broken out of loop
;;; level l (BRK). A half's value (H): *RG-HX* 2w + h, the f32 node word w's half h was packed from
;;; (its bits F2H of it), or +GRV-NONE+ (the bits are the word's).

(defconstant +rg-cc+ 256)
(defconstant +rg-killed+ 264)
(defconstant +rg-done+ 265)
(defconstant +rg-broke+ 266)
(defconstant +rg-slots+ 270)
(defconstant +rg-levels+ 16 "IFEs (8) and loops (4) nested, and the top")

(declaim (type (simple-array u32 (270)) *rg-st*) (type (simple-array u32 (512)) *rg-hx*)
         (type (simple-array u32 (4320)) *rg-save* *rg-list*) (type (simple-array u32 (8192)) *rg-save-hx*)
         (type (simple-array u8 (270)) *rg-mark*) (type (simple-array u32 (4)) *rg-al*)
         (type (simple-array u32 (12)) *rg-s*) (type (simple-array u32 (16)) *rg-scan-end*)
         (type u32 *rg-address* *rg-ip* *rg-loops* *rg-ifs* *rg-level* *rg-off* *rg-on*))
(defvar *rg-st* (make-array 270 :element-type 'u32 :initial-element 0))
(defvar *rg-hx* (make-array 512 :element-type 'u32 :initial-element 0))
(defvar *rg-save* (make-array 4320 :element-type 'u32 :initial-element 0) "a level's state saved")
(defvar *rg-save-hx* (make-array 8192 :element-type 'u32 :initial-element 0))
(defvar *rg-list* (make-array 4320 :element-type 'u32 :initial-element 0)
  "a level's slots a structure may change, in order (RG-SCAN)")
(defvar *rg-mark* (make-array 270 :element-type 'u8 :initial-element 0))
(defvar *rg-al* (make-array 4 :element-type 'u32 :initial-element 0) "loop level l's index aL, a node")
(defvar *rg-s* (make-array 12 :element-type 'u32 :initial-element 0) "the sources' components of an operation")
(defvar *rg-scan-end* (make-array 16 :element-type 'u32 :initial-element 0))
(defparameter *rg-address* 0)
(defparameter *rg-ip* 0 "the slot being translated")
(defparameter *rg-loops* 0)
(defparameter *rg-ifs* 0)
(defparameter *rg-level* 0)
(defparameter *rg-off* 0 "the lanes that have left (done, or broken out of a loop): a bool node")
(defparameter *rg-on* 0 "its negation")

(defmacro rsxgrv-ix (name)
  "the FP decoder's number of instruction NAME"
  (insn-index (find-insn 'isa.rsx::rsx-fp (intern (symbol-name name) :isa.rsx))))

(defun rg-const-p (x v) (declare (type u32 x v)) (and (grv-const-p x) (= (grv-imm-of x) v)))

(defun rg-slot-type (slot) (declare (type u32 slot)) (if (>= slot +rg-killed+) +grv-bool+ +grv-u32+))

(defun rg-refresh ()
  "*RG-OFF* and *RG-ON* from the flags: done, or broken out of a loop around"
  (let ((off (aref *rg-st* +rg-done+)))
    (declare (type u32 off))
    (dotimes (l *rg-loops*) (setq off (grv "bor" off (aref *rg-st* (+ +rg-broke+ l)))))
    (setq *rg-off* off *rg-on* (grv "bnot" off)))
  nil)

(defun rg-set-word (w v)
  "word W := V, its halves' values no longer known"
  (declare (type u32 w v))
  (setf (aref *rg-st* w) v (aref *rg-hx* (* 2 w)) +grv-none+ (aref *rg-hx* (+ (* 2 w) 1)) +grv-none+)
  nil)

;;; ---- the halves (FP-READ-H, FP-WRITE-H)

(defun rg-half-bits (w h)
  "the f16 bits of word W's half H (0 low)"
  (declare (type u32 w h))
  (let ((x (aref *rg-hx* (+ (* 2 w) h))) (v (aref *rg-st* w)))
    (declare (type u32 x v))
    (cond ((/= x +grv-none+) (grv "f2h" x))
          ((= h 0) (grv "and" v (rsxgrv-c #xFFFF)))
          (t (grv "shr" v (rsxgrv-c 16))))))

(defun rg-read-h (hreg c)
  "component C of half register HREG as an f32: its value through f16 where known, else its bits"
  (declare (type u32 hreg c))
  (let* ((w (+ (* 4 (ash hreg -1)) (* 2 (logand hreg 1)) (ash c -1))) (h (logand c 1))
         (x (aref *rg-hx* (+ (* 2 w) h))))
    (declare (type u32 w h x))
    (cond ((/= x +grv-none+) (grv "fquant16" x))
          ((= h 0) (grv "h2f" (aref *rg-st* w)))
          (t (grv "h2f" (grv "shr" (aref *rg-st* w) (rsxgrv-c 16)))))))

(defun rg-write-h (hreg c v wc)
  "component C of half register HREG := the f32 V through f16, where the bool WC holds"
  (declare (type u32 hreg c v wc))
  (let* ((w (+ (* 4 (ash hreg -1)) (* 2 (logand hreg 1)) (ash c -1))) (h (logand c 1))
         (at (+ (* 2 w) h)) (old (aref *rg-hx* at)) (other (rg-half-bits w (- 1 h))) (bits 0))
    (declare (type u32 w h at old other bits))
    (cond ((rg-const-p wc 1) (setf (aref *rg-hx* at) v) (setq bits (grv "f2h" v)))
          ((/= old +grv-none+)
           (let ((x (grv "select" wc v old)))
             (declare (type u32 x))
             (setf (aref *rg-hx* at) x)
             (setq bits (grv "f2h" x))))
          (t (setq bits (grv "select" wc (grv "f2h" v) (rg-half-bits w h)))))
    (setf (aref *rg-st* w)
          (if (= h 0)
              (grv "or" bits (grv "shl" other (rsxgrv-c 16)))
              (grv "or" other (grv "shl" bits (rsxgrv-c 16))))))
  nil)

;;; ---- sources (FP-OPERAND, FP-INPUT) and conditions

(defun rg-input-raw (i c insn)
  "component C of input I as FP-INPUT gives it (I < 15)"
  (declare (type u32 i c) (type (unsigned-byte 128) insn))
  (let ((v (grv "input" :imm (+ (* 4 i) c))))
    (declare (type u32 v))
    (cond ((or (= i 1) (= i 2)) (rsxgrv-lane-rsxgrv-sat v))
          ((and (>= i 4) (<= i 13) (= (ldb (byte 1 31) insn) 1)) (rsxgrv-lane-rsxgrv-persp v (grv "input" :imm 3)))
          (t v))))

(defun rg-src (insn k)
  "source K of INSN, its components to *RG-S* 4K .. 4K + 3 (FP-OPERAND)"
  (declare (type (unsigned-byte 128) insn) (type u32 k))
  (let* ((at (case k (0 64) (1 32) (otherwise 0)))
         (operand (ldb (byte 18 at) insn))
         (type (ldb (byte 2 0) operand)) (index (ldb (byte 6 2) operand)) (fp16 (ldb (byte 1 8) operand))
         (sel (ldb (byte 8 9) operand)) (neg (ldb (byte 1 17) operand))
         (prec (ldb (byte 3 (case k (0 51) (1 54) (otherwise 57))) insn))
         (abs (ldb (byte 1 (case k (0 93) (1 50) (otherwise 18))) insn)))
    (declare (type u32 operand type index fp16 sel neg prec abs))
    (when (and (= type 0) (= fp16 1) (= prec 1)) (setq prec 0))
    (dotimes (c 4)
      (let ((j (ldb (byte 2 (* 2 c)) sel)) (v 0))
        (declare (type u32 j v))
        (cond ((= type 0)
               (setq v (rsxgrv-lane-fp-operand-lane (if (= fp16 1) (rg-read-h index j) (aref *rg-st* (+ (* 4 index) j)))
                                                    prec abs neg)))
              ((= type 1)
               (if (= (ldb (byte 1 30) insn) 0)
                   (let ((i (ldb (byte 4 109) insn)))
                     (declare (type u32 i))
                     (setq v (rsxgrv-lane-fp-operand-lane (if (< i 15) (rg-input-raw i j insn) (rsxgrv-c 0))
                                                          (if (or (< i 4) (> i 13)) 0 prec) abs neg)))
                   ;; TEX(areg + aL): the innermost loop's index (0 outside loops); 4 + areg + aL an input
                   ;; while it is below 15 (aL an unsigned word: no wrap), each input's value chosen
                   (let* ((areg (ldb (byte 11 19) insn))
                          (al (if (> *rg-loops* 0) (aref *rg-al* (- *rg-loops* 1)) (rsxgrv-c 0)))
                          (i (grv "add" al (rsxgrv-c (+ 4 areg)))))
                     (declare (type u32 areg al i))
                     (setq v (rsxgrv-lane-fp-operand-lane (rsxgrv-c 0) 0 abs neg))
                     (when (<= areg 10)
                       (let ((in (grv "ule" al (rsxgrv-c (- 10 areg)))))
                         (declare (type u32 in))
                         (dotimes (n 15)
                           (when (>= n (+ 4 areg))
                             (setq v (grv "select" (grv "band" in (grv "eq" i (rsxgrv-c n)))
                                          (rsxgrv-lane-fp-operand-lane (rg-input-raw n j insn)
                                                                       (if (or (< n 4) (> n 13)) 0 prec) abs neg)
                                          v)))))))))
              ((= type 2)
               (setq v (rsxgrv-lane-fp-operand-lane
                        (grv "cbank" (rsxgrv-c (+ (* 4 (logand (+ *rg-ip* 1) 511)) j)) :imm 1) prec abs neg)))
              (t (setq v (rsxgrv-lane-fp-operand-lane (rsxgrv-c 0) prec abs neg))))
        (setf (aref *rg-s* (+ (* 4 k) c)) v))))
  nil)

(defun rg-cond-lane (insn c)
  "component C of INSN's condition (FP-COND-LANES): a bool node"
  (declare (type (unsigned-byte 128) insn) (type u32 c))
  (let ((code (ldb (byte 3 82) insn)))
    (declare (type u32 code))
    (cond ((= code 7) (rsxgrv-b 1))
          ((= code 0) (rsxgrv-b 0))
          (t (rsxgrv-lane-shade-cond-lane
              (aref *rg-st* (+ +rg-cc+ (* 4 (ldb (byte 1 95) insn)) (ldb (byte 2 (+ 85 (* 2 c))) insn))) code)))))

(defun rg-cond-any (insn)
  "a flow operation's condition: any component (FP-COND-ANY)"
  (declare (type (unsigned-byte 128) insn))
  (grv "bor" (grv "bor" (rg-cond-lane insn 0) (rg-cond-lane insn 1))
       (grv "bor" (rg-cond-lane insn 2) (rg-cond-lane insn 3))))

;;; ---- the writeback (FP-WRITE-RESULT), V's components in *RG-S* 0..3

(defun rg-write (insn)
  (declare (type (unsigned-byte 128) insn))
  (when (= (ldb (byte 3 82) insn) 0) (return-from rg-write nil))
  (let ((scale (ldb (byte 3 60) insn)) (mask (ldb (byte 4 105) insn)) (ccm (ldb (byte 1 94) insn))
        (setcc (ldb (byte 1 104) insn)) (dh (ldb (byte 1 103) insn)) (prec (ldb (byte 2 118) insn))
        (sat (ldb (byte 1 127) insn)) (ex (if (isa.rsx::fp-exempt-p (isa.rsx:fp-opcode insn)) 1 0))
        (dreg (ldb (byte 6 97) insn)) (nodst (ldb (byte 1 126) insn)))
    (declare (type u32 scale mask ccm setcc dh prec sat ex dreg nodst))
    ;; the write's lanes, all read before the condition register is written
    (dotimes (c 4) (setf (aref *rg-s* (+ 4 c)) (grv "band" (rg-cond-lane insn c) *rg-on*)))
    (dotimes (c 4)
      (when (logbitp c mask)
        (let* ((v (aref *rg-s* c)) (wc (aref *rg-s* (+ 4 c)))
               (scaled (rsxgrv-lane-fp-scale-lane v scale)))
          (declare (type u32 v wc scaled))
          ;; the condition register gets the scaled value (no destination) or the register's result
          (when (= nodst 0)
            (let ((r (rsxgrv-lane-fp-result-precision (rsxgrv-lane-fp-half-if scaled dh) dh prec sat ex)))
              (declare (type u32 r))
              (if (= dh 1)
                  (rg-write-h dreg c r wc)
                  (let ((w (+ (* 4 dreg) c)))
                    (declare (type u32 w))
                    (rg-set-word w (grv "select" wc r (aref *rg-st* w)))))
              (setq scaled r)))
          (when (= setcc 1)
            (let ((w (+ +rg-cc+ (* 4 ccm) c)))
              (declare (type u32 w))
              (setf (aref *rg-st* w) (grv "select" wc scaled (aref *rg-st* w)))))))))
  nil)

;;; ---- one operation

(defun rg-sample (insn index)
  "TEX TXP TXD TXL TXB (FP-SAMPLE): the components to *RG-S* 0..3"
  (declare (type (unsigned-byte 128) insn) (type s32 index))
  (rg-src insn 0)
  (let ((lod (gfx-code shade-lod implicit)) (flags 0) (n 4))
    (declare (type u32 lod flags n))
    (cond ((= index (rsxgrv-ix txp)) (setq flags +shade-sample-project+))
          ((= index (rsxgrv-ix txd)) (rg-src insn 1) (rg-src insn 2) (setq lod (gfx-code shade-lod gradient) n 10))
          ((= index (rsxgrv-ix txl)) (rg-src insn 1) (setq lod (gfx-code shade-lod explicit) n 5))
          ((= index (rsxgrv-ix txb)) (rg-src insn 1) (setq lod (gfx-code shade-lod bias) n 5)))
    ;; s t r q, then the level or bias (source 1's x), or dx's s t r (source 1) and dy's (source 2)
    (dotimes (k 4) (grv-stage k (aref *rg-s* k)))
    (cond ((= n 5) (grv-stage 4 (aref *rg-s* 4)))
          ((= n 10) (dotimes (k 3) (grv-stage (+ 4 k) (aref *rg-s* (+ 4 k))) (grv-stage (+ 7 k) (aref *rg-s* (+ 8 k))))))
    (let ((smp (grv-sample (ldb (byte 4 113) insn) (gfx-code shade-dim dim-2d) lod flags n)))
      (declare (type u32 smp))
      (dotimes (c 4)
        (let ((x (grv-out smp c +grv-u32+)))
          (declare (type u32 x))
          (setf (aref *rg-s* c) (if (= (ldb (byte 1 117) insn) 1) (rsxgrv-lane-rsxgrv-bx2 x) x))))))
  nil)

(defun rg-op (insn)
  "an operation that is not flow"
  (declare (type (unsigned-byte 128) insn))
  (let ((index (isa.rsx:fp-decode insn)))
    (declare (type s32 index))
    (cond ((< index 0) (rsxgrv-refuse +rsxgrv-r-op+))
          ((or (= index (rsxgrv-ix nop)) (= index (rsxgrv-ix fenct)) (= index (rsxgrv-ix fencb))) nil)
          ((= (ldb (byte 3 82) insn) 0) nil)     ; never written
          ((or (= index (rsxgrv-ix texbem)) (= index (rsxgrv-ix txpbem)) (= index (rsxgrv-ix bemlum))
               (= index (rsxgrv-ix timeswtex)))
           (rsxgrv-refuse +rsxgrv-r-bem+))
          ((or (= index (rsxgrv-ix tex)) (= index (rsxgrv-ix txp)) (= index (rsxgrv-ix txd))
               (= index (rsxgrv-ix txl)) (= index (rsxgrv-ix txb)))
           (rg-sample insn index)
           (rg-write insn))
          ((or (= index (rsxgrv-ix ddx)) (= index (rsxgrv-ix ddy)))
           (rg-src insn 0)
           (dotimes (c 4)
             (setf (aref *rg-s* c) (if (= index (rsxgrv-ix ddx)) (grv "ddx" (aref *rg-s* c)) (grv "ddy" (aref *rg-s* c)))))
           (rg-write insn))
          (t (let ((uses (rsxgrv-fp-uses index)))
               (declare (type u32 uses))
               (if (= (rsxgrv-fp-covered index) 0)
                   (rsxgrv-refuse +rsxgrv-r-cover+)
                   (progn
                     (dotimes (k 3) (when (logbitp k uses) (rg-src insn k)))
                     (let ((v0 (rsxgrv-fp-plan index 0 *rg-s*)) (v1 (rsxgrv-fp-plan index 1 *rg-s*))
                           (v2 (rsxgrv-fp-plan index 2 *rg-s*)) (v3 (rsxgrv-fp-plan index 3 *rg-s*)))
                       (declare (type u32 v0 v1 v2 v3))
                       (setf (aref *rg-s* 0) v0 (aref *rg-s* 1) v1 (aref *rg-s* 2) v2 (aref *rg-s* 3) v3))
                     (rg-write insn)))))))
  nil)

;;; ---- the structures

(defun rg-mark-insn (insn depth)
  "mark the slots INSN may change (DEPTH: the loops around it inside the range scanned, 0 none)"
  (declare (type (unsigned-byte 128) insn) (type u32 depth))
  (let ((op (isa.rsx:fp-opcode insn)) (mask (ldb (byte 4 105) insn)))
    (declare (type u32 op mask))
    (cond ((= op #x12) (setf (aref *rg-mark* +rg-killed+) 1))
          ((= op #x45) (setf (aref *rg-mark* +rg-done+) 1))
          ((= op #x40) (when (and (= depth 0) (> *rg-loops* 0)) (setf (aref *rg-mark* (+ +rg-broke+ *rg-loops* -1)) 1)))
          ((isa.rsx:fp-flow-p op) nil)
          (t (dotimes (c 4)
               (when (logbitp c mask)
                 (when (= (ldb (byte 1 126) insn) 0)
                   (let ((d (ldb (byte 6 97) insn)))
                     (declare (type u32 d))
                     (setf (aref *rg-mark* (if (= (ldb (byte 1 103) insn) 1)
                                               (+ (* 4 (ash d -1)) (* 2 (logand d 1)) (ash c -1))
                                               (+ (* 4 d) c)))
                           1)))
                 (when (= (ldb (byte 1 104) insn) 1)
                   (setf (aref *rg-mark* (+ +rg-cc+ (* 4 (ldb (byte 1 94) insn)) c)) 1)))))))
  nil)

(defun rg-scan (from to level)
  "the slots the code of slots FROM .. TO - 1 may change, to *RG-LIST* of LEVEL -> their count"
  (declare (type u32 from to level))
  (dotimes (k +rg-slots+) (setf (aref *rg-mark* k) 0))
  (let ((s from) (depth 0) (n 0))
    (declare (type u32 s depth n))
    (loop
      (when (>= s to) (return))
      (loop (if (and (> depth 0) (>= s (aref *rg-scan-end* (- depth 1)))) (setq depth (- depth 1)) (return)))
      (let* ((insn (isa.rsx:fp-fetch *rg-address* s)) (op (isa.rsx:fp-opcode insn)))
        (declare (type u32 op))
        (rg-mark-insn insn depth)
        (when (and (or (= op #x43) (= op #x44)) (< depth 16))
          (setf (aref *rg-scan-end* depth) (ash (ldb (byte 32 0) insn) -2))
          (setq depth (+ depth 1)))
        (setq s (+ s 1 (isa.rsx:fp-has-constant insn)))))
    (dotimes (k +rg-slots+)
      (when (= (aref *rg-mark* k) 1)
        (setf (aref *rg-list* (+ (* level +rg-slots+) n)) k)
        (setq n (+ n 1))))
    n))

(defun rg-save (level)
  (declare (type u32 level))
  (dotimes (k +rg-slots+) (setf (aref *rg-save* (+ (* level +rg-slots+) k)) (aref *rg-st* k)))
  (dotimes (k 512) (setf (aref *rg-save-hx* (+ (* level 512) k)) (aref *rg-hx* k)))
  nil)

(defun rg-restore (level)
  (declare (type u32 level))
  (dotimes (k +rg-slots+) (setf (aref *rg-st* k) (aref *rg-save* (+ (* level +rg-slots+) k))))
  (dotimes (k 512) (setf (aref *rg-hx* k) (aref *rg-save-hx* (+ (* level 512) k))))
  (rg-refresh)
  nil)

(defun rg-stage-list (level n)
  "the current values of LEVEL's N slots staged"
  (declare (type u32 level n))
  (dotimes (k n) (grv-stage k (aref *rg-st* (aref *rg-list* (+ (* level +rg-slots+) k)))))
  nil)

(defun rg-take-outs (level n x)
  "LEVEL's N slots := the outputs of the γ or θ X; a word that changed has no half values known"
  (declare (type u32 level n x))
  (dotimes (k n)
    (let* ((slot (aref *rg-list* (+ (* level +rg-slots+) k))) (v (grv-out x k (rg-slot-type slot))))
      (declare (type u32 slot v))
      (unless (= v (aref *rg-st* slot))
        (if (< slot +rg-cc+) (rg-set-word slot v) (setf (aref *rg-st* slot) v)))))
  (rg-refresh)
  nil)

(defun rg-ife (insn next to)
  "IFE at the slot before NEXT, in a range ending at TO -> the slot after it"
  (declare (type (unsigned-byte 128) insn) (type u32 next to))
  (let* ((else (ash (ldb (byte 31 32) insn) -2)) (end (ash (ldb (byte 32 0) insn) -2)) (cont (max else end))
         (level *rg-level*))
    (declare (type u32 else end cont level))
    (when (or (< else next) (> cont to) (>= level (- +rg-levels+ 1)))
      (rsxgrv-refuse +rsxgrv-r-nest+)
      (return-from rg-ife to))
    (when (and (< else end) (>= *rg-ifs* 8))
      (rsxgrv-refuse +rsxgrv-r-ifs+)
      (return-from rg-ife to))
    (let ((n (rg-scan next cont level)) (p (grv "band" (rg-cond-any insn) *rg-on*)))
      (declare (type u32 n p))
      (when (> n 252) (rsxgrv-refuse +rsxgrv-r-values+) (return-from rg-ife to))
      (rg-save level)
      (setq *rg-level* (+ level 1) *rg-ifs* (+ *rg-ifs* (if (< else end) 1 0)))
      ;; FP-RUN: where the condition holds, NEXT .. ELSE (then END); else ELSE .. END
      (let ((then (grv-region-open)) (other 0))
        (declare (type u32 then other))
        (rg-range next else)
        (rg-stage-list level n)
        (grv-region-close then n)
        (rg-restore level)
        (setq other (grv-region-open))
        (rg-range else cont)
        (rg-stage-list level n)
        (grv-region-close other n)
        (rg-restore level)
        (setq *rg-level* level *rg-ifs* (- *rg-ifs* (if (< else end) 1 0)))
        (rg-take-outs level n (grv-gamma p then other))))
    cont))

(defun rg-loop (insn next to)
  "LOOP or REP at the slot before NEXT -> the slot after it"
  (declare (type (unsigned-byte 128) insn) (type u32 next to))
  (let* ((end (ash (ldb (byte 32 0) insn) -2)) (count (ldb (byte 8 34) insn)) (start (ldb (byte 8 42) insn))
         (step (wrap 32 (sext 8 (ldb (byte 8 51) insn)))) (level *rg-level*) (d *rg-loops*))
    (declare (type u32 end count start step level d))
    (when (or (< end next) (> end to) (>= level (- +rg-levels+ 1)))
      (rsxgrv-refuse +rsxgrv-r-nest+)
      (return-from rg-loop to))
    ;; FP-ENTER-LOOP: no turn for a count of 0 or a fifth loop; else a lane enters where the condition holds
    (when (or (= count 0) (>= d 4)) (return-from rg-loop end))
    (let ((entry (rg-cond-any insn)))
      (declare (type u32 entry))
      (when (rg-const-p entry 0) (return-from rg-loop end))
      ;; a BRK in the body (not in a loop inside it) is the loop's own: its flag is carried apart
      (setq *rg-loops* 0)
      (let* ((nl (rg-scan next end level)) (n (+ nl 3)) (own (+ +rg-broke+ d)))
        (declare (type u32 nl n own))
        (setq *rg-loops* d)
        (when (> (+ n 1) 252) (rsxgrv-refuse +rsxgrv-r-values+) (return-from rg-loop end))
        (rg-save level)
        (setq *rg-level* (+ level 1))
        ;; the body: the slots it changes, its own break flag, the turn's count, aL
        (let ((r (grv-theta-open n)))
          (declare (type u32 r))
          (dotimes (k nl)
            (let ((slot (aref *rg-list* (+ (* level +rg-slots+) k))))
              (declare (type u32 slot))
              (if (< slot +rg-cc+)
                  (rg-set-word slot (grv-arg r k +grv-u32+))
                  (setf (aref *rg-st* slot) (grv-arg r k (rg-slot-type slot))))))
          (setf (aref *rg-st* own) (grv-arg r nl +grv-bool+))
          (let ((turn (grv-arg r (+ nl 1) +grv-u32+)) (al (grv-arg r (+ nl 2) +grv-u32+)))
            (declare (type u32 turn al))
            (setf (aref *rg-al* d) al)
            (setq *rg-loops* (+ d 1))
            (rg-refresh)
            (rg-range next end)
            (let* ((turn1 (grv "add" turn (rsxgrv-c 1))) (al1 (grv "add" al (rsxgrv-c step)))
                   (go (grv "band" (grv "ult" turn1 (rsxgrv-c count)) *rg-on*)))
              (declare (type u32 turn1 al1 go))
              (rg-stage-list level nl)
              (grv-stage nl (aref *rg-st* own))
              (grv-stage (+ nl 1) turn1)
              (grv-stage (+ nl 2) al1)
              (grv-stage n go)
              (grv-region-close r (+ n 1))))
          ;; the initial values: the state before, the lane not entered (broken out), turn 0, aL = start
          (setq *rg-loops* d)
          (rg-restore level)
          (let ((notin (grv "bnot" entry)) (c0 (rsxgrv-c 0)) (cs (rsxgrv-c start)))
            (declare (type u32 notin c0 cs))
            (rg-stage-list level nl)
            (grv-stage nl notin)
            (grv-stage (+ nl 1) c0)
            (grv-stage (+ nl 2) cs))
          (setq *rg-level* level)
          (rg-take-outs level nl (grv-theta r n)))))
    end))

(defun rg-range (from to)
  "translate slots FROM .. TO - 1: IFE and LOOP recurse"
  (declare (type u32 from to))
  (let ((s from))
    (declare (type u32 s))
    (loop
      (when (or (>= s to) (/= *rsxgrv-why* 0)) (return))
      (let* ((insn (isa.rsx:fp-fetch *rg-address* s)) (op (isa.rsx:fp-opcode insn))
             (next (+ s 1 (isa.rsx:fp-has-constant insn))))
        (declare (type u32 op next))
        (setq *rg-ip* s)
        (cond ((= op #x42) (setq next (rg-ife insn next to)))
              ((or (= op #x43) (= op #x44)) (setq next (rg-loop insn next to)))
              ((= op #x41) (rsxgrv-refuse +rsxgrv-r-cal+))
              ((= op #x12)
               (setf (aref *rg-st* +rg-killed+)
                     (grv "bor" (aref *rg-st* +rg-killed+) (grv "band" (rg-cond-any insn) *rg-on*))))
              ((= op #x45)
               (setf (aref *rg-st* +rg-done+) (grv "bor" (aref *rg-st* +rg-done+) (grv "band" (rg-cond-any insn) *rg-on*)))
               (rg-refresh))
              ((= op #x40)
               (when (> *rg-loops* 0)
                 (let ((b (+ +rg-broke+ *rg-loops* -1)))
                   (declare (type u32 b))
                   (setf (aref *rg-st* b) (grv "bor" (aref *rg-st* b) (grv "band" (rg-cond-any insn) *rg-on*)))
                   (rg-refresh))))
              (t (rg-op insn)))
        (setq s next))))
  nil)

;;; ---- the program

(defun rsxgrv-fp-graph (address control)
  "the fragment program at ADDRESS (SET_SHADER_CONTROL CONTROL) as a grv graph (GRV-RESET first; its
   roots given) -> 1, or 0 with *RSXGRV-WHY* the reason"
  (declare (type u32 address control))
  (grv-reset)
  (setq *rsxgrv-why* 0 *rg-address* address *rg-loops* 0 *rg-ifs* 0 *rg-level* 0)
  (let ((z (rsxgrv-c 0)) (f (rsxgrv-b 0)))
    (declare (type u32 z f))
    (dotimes (k +rg-cc+) (setf (aref *rg-st* k) z))
    (dotimes (k 8) (setf (aref *rg-st* (+ +rg-cc+ k)) z))
    (dotimes (k 6) (setf (aref *rg-st* (+ +rg-killed+ k)) f))
    (dotimes (k 512) (setf (aref *rg-hx* k) +grv-none+)))
  (rg-refresh)
  (let ((n (isa.rsx:fp-length address 4096)))
    (declare (type u32 n))
    ;; FP-LENGTH gives its limit when no slot has the end bit
    (if (>= n 4096)
        (rsxgrv-refuse +rsxgrv-r-end+)
        (rg-range 0 n)))
  (when (/= *rsxgrv-why* 0) (return-from rsxgrv-fp-graph 0))
  ;; the effects: the kill, then the outputs as PRESENT-SW-FRAGMENT reads them
  (let ((s (grv "state0" :imm 0)) (killed (aref *rg-st* +rg-killed+)))
    (declare (type u32 s killed))
    (unless (rg-const-p killed 0) (setq s (grv "kill" s killed)))
    (dotimes (tg 4)
      (let ((r (if (= tg 0) 0 (+ tg 1))))
        (declare (type u32 r))
        (dotimes (c 4)
          (setq s (grv "output" s (if (logtest control #x40) (aref *rg-st* (+ (* 4 r) c)) (rg-read-h (* 2 r) c))
                       :imm (+ (* 4 tg) c))))))
    (when (logtest control #x0E) (setq s (grv "output" s (aref *rg-st* 6) :imm 16)))
    (grv-root s))
  (when (= *grv-full* 1) (rsxgrv-refuse +rsxgrv-r-full+) (return-from rsxgrv-fp-graph 0))
  1)

(defun rsxgrv-mix (h v)
  (declare (type u64 h) (type u32 v))
  (wrap 64 (* (logxor h v) #x100000001B3)))

(defun rsxgrv-fp-hash (address control)
  "a hash of the fragment program's instruction slots (not its constants) and CONTROL"
  (declare (type u32 address control))
  (let ((h #xCBF29CE484222325) (s 0) (n (isa.rsx:fp-length address 4096)))
    (declare (type u64 h) (type u32 s n))
    (loop
      (when (>= s n) (return))
      (dotimes (k 4) (setq h (rsxgrv-mix h (isa.rsx:fp-fetch-word (wrap 32 (+ address (* 16 s) (* 4 k)))))))
      (setq s (+ s 1 (isa.rsx:fp-has-constant (isa.rsx:fp-fetch address s)))))
    (rsxgrv-mix (rsxgrv-mix h n) control)))

(defun rsxgrv-fp-constants (address banks)
  "the fragment program's constants into bank 1 of BANKS: slot s's component c at dword 4s + c (s the
   constant's FP-RUN index, the slot after its instruction mod 512)"
  (declare (type u32 address) (type (simple-array u32 (4096)) banks))
  (let ((s 0) (n (isa.rsx:fp-length address 4096)))
    (declare (type u32 s n))
    (loop
      (when (>= s n) (return))
      (let ((c (isa.rsx:fp-has-constant (isa.rsx:fp-fetch address s))))
        (declare (type u32 c))
        (when (= c 1)
          (let ((slot (logand (+ s 1) 511)))
            (declare (type u32 slot))
            (dotimes (k 4)
              (setf (aref banks (+ 2048 (* 4 slot) k))
                    (isa.rsx:fp-fetch-word (wrap 32 (+ address (* 16 (+ s 1)) (* 4 k))))))))
        (setq s (+ s 1 c)))))
  nil)
