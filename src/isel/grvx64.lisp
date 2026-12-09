;;;; grvx64.lisp - the x86-64 back end of grv: a graph of grv.lisp lowered to AVX2 code, eight lanes a ymm register, by the build's proved tables.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The CPU's back end of the run-time RVSDG (docs/meta.md, "Build time pays, run time does not"), made as
;;;; grvi915.lisp is for gen 9's EU. A lane is a fragment or a vertex; a ymm register holds eight
;;;; (grvrun.lisp: the frame, the quads, the reference the code is checked against).
;;;;
;;;; Build time. The host table :x86-lanes (below) is the dword lanes of the VEX.256 forms the build CPU
;;;; runs: each tile the lane body x86vec.lisp reads off the form's VEX.128 twin (the same SDM operation on
;;;; each 128-bit half: the ymm form's body is X86-VMAP256 of the twin's lane function, checked), priced
;;;; by the ymm form's cost (docs/cost.md). A bool is a mask on these lanes (:bool-mask: a compare gives 0
;;;; or ~0, a blend reads the top bit). grvrules.lisp matches each integer kind on it and proves the plan
;;;; by SAT, as it does for gen 9 (cmake/grvx64.lisp writes the file; DEFINE-GRVX64-PLANS turns it into the
;;;; emitter's switch).
;;;;
;;;; The f32 kinds: x86vec.lisp's lane bodies of the float forms are their finite values (a NaN's rule is
;;;; not read off the SDM's text), so a float kind's plan is a sequence of forms declared here with x86's
;;;; exact value of each form ([INTELSDM], docs/refs.md: the SDM's NaN rules, the QNaN indefinite, MIN's and
;;;; MAX's second operand), checked node by node against GRV-FOLD on random and IEEE-special lanes
;;;; (tests/isel/grvx64.lisp). Each kind is exact: x86 gives the first NaN operand quieted, or the
;;;; indefinite 0xFFC00000, where core gives its default NaN 0x7FC00000, so a result that may be a NaN is
;;;; made the default one (a compare unordered and a blend); MINPS and MAXPS give the second operand for a
;;;; NaN or two zeros, so minNum, maxNum and the RSX's MIN and MAX are written with them and blends; no
;;;; RCPPS or RSQRTPS (approximations: [INTELSDM] RCPPS, "relative error ... 1.5 * 2^-12"), and no x87.
;;;;
;;;; Not yet: SSE2 hosts (a decision for the build model, branch dynbuild), integer division, popcnt and
;;;; clz (no AVX2 form: the graph is refused, the interpreter runs).

(in-package :isel)

;;; ---- build time: the lanes of the VEX.256 forms as tiles

(eval-when (:compile-toplevel :load-toplevel :execute)
  (export '(grvx64-tiles grvx64-ymm-name))

  (defun grvx64-ymm-name (op)
    "the VEX.256 twin of the VEX.128 form OP (a symbol): its name with XMM YMM and M128 M256, or nil"
    (let ((s (symbol-name op)))
      (when (and (> (length s) 1) (char= (char s 0) #\V) (not (search "~" s)))
        (let ((y s))
          (dolist (x '(("XMM" . "YMM") ("M128" . "M256")) )
            (loop for at = (search (car x) y)
                  while at
                  do (setq y (concatenate 'string (subseq y 0 at) (cdr x) (subseq y (+ at (length (car x))))))))
          (let ((sym (find-symbol y :isa.x86)))
            (and sym (isa.x86::x86-form-named sym) sym))))))

  (defun grvx64-twin-p (x128 y256)
    "is the ymm form Y256's body its VEX.128 twin X128's with each lane map (vmap w fn ...) the same map on
     both halves (x86-vmap256 w fn ...), and its widths 256 where the twin's are 128"
    (labels ((norm (x) (cond ((eq x 'isa.x86::x86-vmap256) 'vmap)
                             ((eql x 256) 128)
                             ((consp x) (cons (norm (car x)) (norm (cdr x))))
                             (t x))))
      (equal (norm (isa.x86:x86f-body (isa.x86::x86-form-named y256))) (isa.x86:x86f-body (isa.x86::x86-form-named x128)))))

  (defun grvx64-vmap256-expanded (x)
    "the forms X with each (x86-vmap256 ...) its two halves' VMAPs (flags.lisp's macro), which the lane reader
     takes"
    (cond ((and (consp x) (eq (car x) 'isa.x86::x86-vmap256)) (grvx64-vmap256-expanded (macroexpand-1 x)))
          ((consp x) (cons (grvx64-vmap256-expanded (car x)) (grvx64-vmap256-expanded (cdr x))))
          (t x)))

  (defun grvx64-same-page-p (fx fy)
    "do the VEX.128 form FX and the VEX.256 form FY have one SDM page, and FY's assembly FX's with ymm for
     xmm and m256 for m128"
    (and (equal (isa.x86::x86f-page fx) (isa.x86::x86f-page fy))
         (let ((ax (isa.x86::x86f-asm fx)) (ay (isa.x86::x86f-asm fy)))
           (and (stringp ax) (stringp ay)
                (string= ay (let ((y ax))
                              (dolist (x '(("xmm" . "ymm") ("m128" . "m256")) y)
                                (loop for at = (search (car x) y)
                                      while at
                                      do (setq y (concatenate 'string (subseq y 0 at) (cdr x)
                                                              (subseq y (+ at (length (car x))))))))))))))

  (defun grvx64-float-body-p (body)
    (mentions-p body '(fadd fsub fmul ffma fdiv fsqrt funord flt fle feq int-to-f fcvt-to-int fround-int fcvt)))

  (defvar *grvx64-tiles* nil)

  (defun grvx64-tiles ()
    "the dword-lane tiles of the VEX.256 integer forms the build CPU runs (:op the ymm form): a VEX.128 lane
     tile whose ymm twin has the same lane map; a tile's lanes :u32, an immediate as it is"
    (or *grvx64-tiles*
        (setq *grvx64-tiles*
              (let ((out nil) (seen nil))
                (dolist (f (isa.x86:x86-form-list) (nreverse out))
                  (let* ((op (isa.x86:x86f-name f)) (y (and (eql (isa.x86:x86f-vlen f) 128) (null (isa.x86:x86f-unread f))
                                                            (isa.x86:x86f-body f) (grvx64-ymm-name op))))
                    (when (and y (isa.x86:x86-form-host-p y) (isa.x86::x86-form-cost-units y))
                      (multiple-value-bind (params body) (x86-lane-body f 32)
                        (when (and params (not (grvx64-float-body-p body))
                                   (or (grvx64-twin-p op y)
                                       ;; written lane by lane: the ymm form's own lanes
                                       (let ((*x86-vec-bits* 256) (fy (isa.x86::x86-form-named y)))
                                         (equal (nth-value 1 (x86-lane-body fy 32 (grvx64-vmap256-expanded (isa.x86:x86f-body fy))))
                                                body))
                                       ;; the SDM's page of both, which says the VEX.256 form does on each
                                       ;; half what the VEX.128 form does (the lane reader does not take
                                       ;; the ymm body as written: VPSLLVD's eight counts): checked on the
                                       ;; CPU (tests/isel/grvx64.lisp), not read
                                       (grvx64-same-page-p f (isa.x86::x86-form-named y)))
                                   (not (member (list y body) seen :test #'equal)))
                          (push (list y body) seen)
                          (let ((ops (isa.x86:x86f-operands f)))
                            (push (list :op y :rkind :u32 :params params
                                        :okinds (mapcar (lambda (p) (if (x86-imm-operand-p (find p ops :key #'first))
                                                                        (list :imm 8 :zext) :u32))
                                                        params)
                                        :body (canon (let-inline (explicit-conditions body))) :lanes 8)
                                  out)))))))))))

  ;; Other spellings of a kind on masks (what :bool-mask makes of it, GRV-MASK-LAMBDA), each proved equal to
  ;; it (GRV-HOST-KIND-PLANS): the cover takes a spelling whose shape its tiles have. They are identities of
  ;; the core vocabulary on 32-bit lanes: ~a is a ^ ~0, a /= b is not a = b, a < b unsigned is the signed
  ;; compare of both with the top bit flipped, a <= b is not b < a, select is a blend on the mask's top bit
  (defun grvx64-spellings (name)
    "the other spellings of kind NAME on masks: lambda bodies over its operands"
    (let ((ones #xFFFFFFFF))
      (cond ((string= name "not") `((logxor a ,ones)))
            ((string= name "ne") `((logxor (if (= a b) ,ones 0) ,ones)))
            ((string= name "ult") `((if (> (sext 32 (logxor b #x80000000)) (sext 32 (logxor a #x80000000))) ,ones 0)))
            ((string= name "ule") `((logxor (if (> (sext 32 (logxor a #x80000000)) (sext 32 (logxor b #x80000000))) ,ones 0) ,ones)))
            ((string= name "sle") `((logxor (if (> (sext 32 a) (sext 32 b)) ,ones 0) ,ones)))
            ((string= name "select") `((if (= (bit-field c 31 1) 0) b a)))
            ((string= name "bnot") `((logxor a ,ones)))
            (t nil))))

  (defun grvx64-tile-cost (op kind)
    "the ymm form's price in the build's cost model (docs/cost.md)"
    (declare (ignore kind))
    (or (isa.x86::x86-form-cost-units op) 1000))

  (defun grvx64-leaf-p (expr kind leaves)
    "a lane of an operand, or a constant (broadcast into a register)"
    (and (member kind '(:u32 :bool)) (or (member expr leaves) (integerp expr))))

  (defun grvx64-operand-value (kind x)
    (if (eq kind :u32) `(wrap 32 ,x) x))

  (define-isel-host :x86-lanes
    :tiles grvx64-tiles :leaf-p grvx64-leaf-p :cost grvx64-tile-cost :operand grvx64-operand-value
    :bool-mask t :partial t :spellings grvx64-spellings))
