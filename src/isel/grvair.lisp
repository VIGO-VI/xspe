;;;; grvair.lisp - grv's Metal back end: a graph as an AIR library, straight from the graph.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The build's plans (DEFINE-GRVAIR-PLANS, in the file cmake/grvair.lisp writes) give each kind an AIR form that
;;;; grvrules.lisp proved under Metal's strict mode: f32 subnormals flush, NaNs, infinities and signed zeros stay
;;;; ([AIRSPEC]). A kind with no equal form expands (grvexp.lisp). FEX2, FLG2, FSIN, FCOS and FPOW are bounded
;;;; functions with no exact form on any GPU: AIR's own, each counted in *GA-APPROX*. SSA values, gamma and theta are
;;;; core's (src/core/grvssa.lisp); this file is what they write with, and AIR's inputs, outputs, memory and textures.
;;;;
;;;; Three ways in, each -> the library's bytes in (ISA.AIR:AIR-SHADER-MTLB-BYTES *GA-SH*), or 0 (*GRVAIR-WHY*):
;;;;   GRVAIR-COMPILE-IFACE    a stage by its SHADE-IFACE. Banks at buffers 16 and 17, the guest's data (storage binding
;;;;                           0 or 2, one of them) at buffer 30, texture and sampler U at U (a vertex's 16-19 at 0-3).
;;;;                           A compute stage as GRVAIR-COMPILE, with textures, storage image I at texture 20 + I and
;;;;                           :LDS-DWORDS of threadgroup memory; the dispatch gives the group's size
;;;;   GRVAIR-COMPILE-HARNESS  the same graph as a kernel over a buffer of 64 vec4s an invocation: inputs 0-31, outputs
;;;;                           32-62, 63 the kill; the interface's banks as the stage has them (tests/isel/airgpurun.m)
;;;;   GRVAIR-COMPILE          a compute graph: storage binding B at buffer B, the parameters at buffer 16

(in-package :isel)

;;; ---- the host table and the plans' forms ----------------------------------------------------------

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defvar *grvair-tiles* nil)

  (defun grvair-tiles ()
    "AIR's scalar operations under its strict float environment, as tiles"
    (or *grvair-tiles*
        (setq *grvair-tiles*
              (loop for (rk oks . ops) in *air-tile-specs*
                    append (remove nil (mapcar (lambda (op) (air-tile op rk oks isa.air:*air-strict-fenv*))
                                               ops))))))

  (defun grvair-tile-cost (op kind)
    (or (isa.air:air-op-cost-units op (ecase kind (:u32 'isa.air::i32) (:f32 'isa.air::f32) (:bool 'isa.air::i1))) 1000000))

  (define-isel-host :air-grv
    :tiles grvair-tiles :leaf-p grv-bits-leaf-p :cost grvair-tile-cost
    :operand gpu-operand-value
    :bind-target gpu-scalar-bind-target :alternatives gpu-dxil-bit-alternatives
    :partial t :expand t :floats t :trees t :flush-meaning grv-flush-meaning)

  (defun grvair-ty (k) (ecase k (:u32 isa.air::+aty-i32+) (:f32 isa.air::+aty-f32+) (:bool isa.air::+aty-i1+)))

  (defun grvair-call (op rk args)
    "the form writing AIR's OP with result kind RK"
    (multiple-value-bind (code class) (isa.air::air-op-code op)
      (ecase class
        ((:binop :fop :unop :cast)
         `(,(ecase class (:binop 'isa.air:ais-binop) (:fop 'isa.air:ais-fop) (:unop 'isa.air:ais-unop) (:cast 'isa.air:ais-cast))
           *ga-sh* ,(grvair-ty rk) ,code ,@args))
        ((:icmp :fcmp) `(,(if (eq class :icmp) 'isa.air:ais-icmp 'isa.air:ais-fcmp) *ga-sh* ,(grvair-ty :bool) ,code ,@args))
        ((nil)
         (if (string= op "select")
             `(isa.air:ais-select *ga-sh* ,(grvair-ty rk) ,@args)
             (let* ((id (or (third (assoc op isa.air::*air-intr-emit-ops* :test #'string=))
                            (error "grvair: AIR's ~A has no extern" op)))
                    ;; clz and ctz read a second operand, whether 0 is undefined: it is not
                    (args (if (member op '("air.clz" "air.ctz") :test #'string=) (append args '((ga-i1 0))) args)))
               `(isa.air::ais-call *ga-sh* ,id ,(grvair-ty rk) ,(length args)
                                   ,@(append args (make-list (- 4 (length args)) :initial-element 0)))))))))

  (defparameter *grvair-gen*
    (make-grvgen :name "grvair" :rkind :air-rkind :okinds :air-okinds :call #'grvair-call
                 :const (lambda (want w)
                          (ecase want (:u32 `(ga-k32 ,(ldb (byte 32 0) w)))
                                 (:f32 `(isa.air::ais-const-f32 *ga-sh* ,(ldb (byte 32 0) w)))
                                 (:bool `(ga-i1 ,(if (= w 0) 0 1)))))
                 :tile-of (lambda (op n want subs lkinds) (grvgen-find-tile (grvair-tiles) op n want subs lkinds))
                 :bitcast (lambda (to form) (if (eq to :f32) `(ga-f32 ,form) `(ga-bits ,form)))
                 :val 'ga-val :ids '*ga-id* :float '*ga-float* :approx '*ga-approx* :canon 'ga-canon-nan)))

(define-grv-expand-table grvair :air)

(defmacro define-grvair-plans (host kinds fusions &optional expand)
  (declare (ignore host))
  `(define-grvgen-plans grvair :air *grvair-gen* ,kinds ,fusions ,expand))

;;; ---- the run time's state and writer ---------------------------------------------------------------

(defconstant +ga-unset+ #xFFFFFFFF)
(defconstant +ga-slots+ 4096)
(defconstant +ga-stage-graphics+ 0)
(defconstant +ga-stage-harness+ 1)
(defconstant +ga-stage-compute+ 2)

(declaim (type isa.air:air-shader *ga-sh*) (type shade-iface *ga-iface*)
         (type (simple-array u32 (65536)) *ga-id* *ga-slot-base*)
         (type (simple-array u32 (4096)) *ga-slots*)
         (type (simple-array u32 (128)) *ga-out*)
         (type (simple-array u32 (16)) *ga-buf*)
         (type u32 *grvair-why* *grvair-why-kind* *ga-mode* *ga-float* *ga-approx* *ga-slot-n* *ga-params* *ga-tid*
               *ga-buf-used* *ga-buf-stored* *ga-ids-used* *ga-params-used* *ga-lds-dwords* *ga-img-load* *ga-img-store*)
         (type (simple-array u32 (8)) *ga-img*))
(defvar *ga-sh* (isa.air:make-air-shader))
(defvar *ga-iface* (make-shade-iface) "a stage's: its caller's, copied")
(defvar *ga-id* (make-array 65536 :element-type 'u32 :initial-element +ga-unset+))
(defvar *ga-slot-base* (make-array 65536 :element-type 'u32 :initial-element +ga-unset+))
(defvar *ga-slots* (make-array 4096 :element-type 'u32 :initial-element 0))
(defvar *ga-out* (make-array 128 :element-type 'u32 :initial-element +ga-unset+) "a stage's output words: their slots")
(defvar *ga-buf* (make-array 16 :element-type 'u32 :initial-element 0) "a storage binding's parameter")
(defparameter *grvair-why* 0
  "0, or why not: 1 no plan, 2 no AIR form, 3 a binding or a unit past the range, 4 a table full, 5 no value")
(defparameter *grvair-why-kind* 0)
(defparameter *ga-mode* 0)
(defparameter *ga-float* 0) (defparameter *ga-approx* 0) (defparameter *ga-slot-n* 0)
(defparameter *ga-params* 0) (defparameter *ga-tid* 0 "the harness's invocation, or a kernel's group id (its local id next)")
(defparameter *ga-buf-used* 0) (defparameter *ga-buf-stored* 0) (defparameter *ga-ids-used* 0)
(defparameter *ga-params-used* 0)
(defparameter *ga-lds-dwords* 0 "a kernel's threadgroup memory in dwords")
(defparameter *ga-img-load* 0 "the storage images a kernel reads, a bit each")
(defparameter *ga-img-store* 0 "... and those it writes")
(defvar *ga-img* (make-array 8 :element-type 'u32 :initial-element 0) "a storage image's parameter")

(defun ga-refuse (why kind)
  (declare (type u32 why kind))
  (when (= *grvair-why* 0) (setq *grvair-why* why *grvair-why-kind* kind))
  nil)

(defun ga-bits (v) (declare (type u32 v))
  (isa.air:ais-cast *ga-sh* isa.air::+aty-i32+ isa.air::+cast-bitcast+ v))
(defun ga-f32 (v) (declare (type u32 v))
  (isa.air:ais-cast *ga-sh* isa.air::+aty-f32+ isa.air::+cast-bitcast+ v))

(defmacro ga-ty (kind)
  (ecase kind (:u32 'isa.air::+aty-i32+) (:bool 'isa.air::+aty-i1+) (:u64 'isa.air::+aty-i64+)))
(defmacro ga-i1 (n) `(isa.air::ais-const-i1 *ga-sh* ,n))
(defmacro ga-k32 (n) `(isa.air::ais-const-i32 *ga-sh* ,n))
(defmacro ga-k64 (n)
  `(let ((n64 ,n))
     (declare (type u64 n64))
     (isa.air::ais-const-add *ga-sh* isa.air::+ac-i64+ isa.air::+aty-i64+ (ldb (byte 32 0) n64) (ldb (byte 32 32) n64) 0 0)))
(defmacro ga-bin (op kind a b) `(isa.air:ais-binop *ga-sh* (ga-ty ,kind) ,(isa.air::air-op-code op) ,a ,b))
(defmacro ga-cast (op kind a) `(isa.air:ais-cast *ga-sh* (ga-ty ,kind) ,(isa.air::air-op-code op) ,a))
(defmacro ga-cmp (op a b) `(isa.air:ais-icmp *ga-sh* (ga-ty :bool) ,(isa.air::air-op-code op) ,a ,b))
(defmacro ga-sel (kind c a b) `(isa.air:ais-select *ga-sh* (ga-ty ,kind) ,c ,a ,b))
(defmacro ga-slot-new () `(isa.air::ais-alloca *ga-sh* isa.air::+aty-i32+ isa.air::+aty-ptr-i32-priv+ 4))
(defmacro ga-slot-get (s) `(isa.air::ais-load *ga-sh* isa.air::+aty-i32+ ,s 4))
(defmacro ga-slot-set (s v) `(isa.air::ais-store *ga-sh* ,s ,v 4))
(defmacro ga-ins-n () `(isa.air::ash-inst-n *ga-sh*))
(defmacro ga-br () `(isa.air::ais-br *ga-sh* 0))
(defmacro ga-br-cond (p a b) `(isa.air::ais-condbr *ga-sh* ,p ,a ,b))
(defmacro ga-block () `(isa.air::ais-begin-block *ga-sh*))
(defmacro ga-patch (ins k block) `(isa.air::ais-set-target *ga-sh* ,ins ,k ,block))
(defmacro ga-uses-i64 () nil)
(defmacro ga-why () '*grvair-why*)

(define-grv-ssa-flow ga)

;;; ---- memory ------------------------------------------------------------------------------------------

(defun ga-word-ptr (buf word)
  "the pointer to i32 WORD (an i32 value) of buffer parameter BUF"
  (declare (type u32 buf word))
  (isa.air::ais-gep *ga-sh* isa.air::+aty-ptr-i32-dev+ isa.air::+aty-i32+ buf (ga-cast "zext" :u64 word)))

(defun ga-mem-ptr (x a)
  "the pointer to byte address A of node X's storage binding"
  (declare (type u32 x a))
  (ga-word-ptr (aref *ga-buf* (logand (grv-imm-of x) 15)) (ga-bin "lshr" :u32 a (ga-k32 2))))

(defmacro ga-harness-ptr (word)
  "the pointer to WORD of this invocation's 256"
  `(ga-word-ptr (aref *ga-buf* 0) (ga-bin "add" :u32 (ga-bin "shl" :u32 *ga-tid* (ga-k32 8)) (ga-k32 ,word))))

(defun ga-cbank (x)
  "a dword of constant bank IMM, its index a value"
  (declare (type u32 x))
  (let ((b (grv-imm-of x)) (idx (ga-val (grv-arg-of x 0))))
    (declare (type u32 b idx))
    (if (or (>= b 2) (= (aref (isa.air::ash-bank-handle *ga-sh*) (logand b 1)) 0))
        (ga-refuse 3 b)
        (let ((v (isa.air::ais-buffer-load *ga-sh* (aref (isa.air::ash-bank-handle *ga-sh*) b) isa.air::+aty-v4f32+
                                           isa.air::+aty-ptr-v4f32-const+ (ga-bin "lshr" :u32 idx (ga-k32 2)) 16)))
          (declare (type u32 v))
          (setf (aref *ga-id* x)
                (ga-bits (isa.air::ais-extractelt *ga-sh* isa.air::+aty-f32+ v (ga-bin "and" :u32 idx (ga-k32 3))))))))
  nil)

(defun ga-thread-id (x local)
  "component IMM of the work group's id, or of the invocation's in it (LOCAL 1)"
  (declare (type u32 x local))
  (setf (aref *ga-id* x)
        (isa.air::ais-extractelt *ga-sh* isa.air::+aty-i32+ (+ *ga-tid* local) (ga-k32 (min 2 (grv-imm-of x)))))
  nil)

(defun ga-lds-ptr (a)
  "the pointer to the threadgroup memory's dword at byte address A, the last one for an address past it"
  (declare (type u32 a))
  (let ((dw (ga-bin "lshr" :u32 a (ga-k32 2))) (last (ga-k32 (- *ga-lds-dwords* 1))))
    (declare (type u32 dw last))
    (isa.air::ais-lds-ptr *ga-sh* (ga-sel :u32 (ga-cmp "icmp.ult" dw last) dw last))))

(defun ga-image (x)
  "image-load4 X, its texel, or image-store4 X: storage image IMM & 255 at the texel of operands 1 and 2"
  (declare (type u32 x))
  (let* ((sh *ga-sh*) (slot (logand (grv-imm-of x) 7)) (img (aref *ga-img* slot))
         (rw (if (logbitp slot (logand *ga-img-load* *ga-img-store*)) 1 0))
         (at (isa.air::ais-insertelt sh isa.air::+aty-v2i32+ (isa.air::ais-undef sh isa.air::+aty-v2i32+)
                                     (ga-val (grv-arg-of x 1)) (ga-k32 0)))
         (at (isa.air::ais-insertelt sh isa.air::+aty-v2i32+ at (ga-val (grv-arg-of x 2)) (ga-k32 1))))
    (declare (type u32 slot img rw at))
    (setq *ga-float* 1)
    (if (= (aref *grv-kind* x) (grv-kind "image-load4"))
        (setf (aref *ga-id* x) (isa.air::ais-image-load sh img at (if (= rw 1) 3 1)))
        (let ((v (isa.air::ais-undef sh isa.air::+aty-v4f32+)))
          (declare (type u32 v))
          (dotimes (c 4)
            (setq v (isa.air::ais-insertelt sh isa.air::+aty-v4f32+ v (ga-f32 (ga-val (grv-arg-of x (+ 3 c)))) (ga-k32 c))))
          (isa.air::ais-image-store sh img at v (if (= rw 1) 3 2)))))
  nil)

;;; ---- a stage's inputs, outputs, kill and textures ----------------------------------------------------

(defun ga-input (x)
  (declare (type u32 x))
  (let* ((imm (grv-imm-of x)) (slot (ash imm -2)))
    (declare (type u32 imm slot))
    (if (= *ga-mode* +ga-stage-harness+)
        (setf (aref *ga-id* x) (isa.air::ais-load *ga-sh* isa.air::+aty-i32+ (ga-harness-ptr imm) 4))
        (let ((v (if (= (aref (sif-in-kind *ga-iface*) slot) (gfx-code shade-slot color))
                     (isa.air::ash-color-in-handle *ga-sh*)
                     (isa.air:ais-in *ga-sh* slot))))
          (declare (type u32 v))
          (setf (aref *ga-id* x)
                (cond ((= v 0) (ga-refuse 2 (aref *grv-kind* x)) 0)
                      ;; 1.0 or -1.0 in every component
                      ((= (aref (sif-in-kind *ga-iface*) slot) (gfx-code shade-slot front-facing))
                       (ga-sel :u32 v (ga-k32 (fconst :f32 1.0)) (ga-k32 (fconst :f32 -1.0))))
                      ((= (aref (sif-in-kind *ga-iface*) slot) (gfx-code shade-slot vertex-id)) v)
                      ;; x, y, 0, 1
                      ((and (= (aref (sif-in-kind *ga-iface*) slot) (gfx-code shade-slot point-coord)) (>= (logand imm 3) 2))
                       (ga-k32 (if (logtest imm 1) (fconst :f32 1.0) 0)))
                      (t (ga-bits (isa.air::ais-extractelt *ga-sh* isa.air::+aty-f32+ v (ga-k32 (logand imm 3))))))))))
  nil)

(defun ga-output (x)
  (declare (type u32 x))
  (let ((imm (grv-imm-of x)) (v (ga-val (grv-arg-of x 1))))
    (declare (type u32 imm v))
    (cond ((= (aref *grv-type* (grv-arg-of x 1)) +grv-bool+)
           (ga-refuse 2 (aref *grv-kind* x)))   ; an output is a dword: a predicate goes through a select
          ((= *ga-mode* +ga-stage-harness+)
           (isa.air::ais-store *ga-sh* (ga-harness-ptr (+ 128 imm)) v 4))
          (t (ga-slot-set (aref *ga-slots* (aref *ga-out* imm)) v))))
  nil)

(defun ga-kill (x)
  "the invocation ends where the predicate is true: a fragment is discarded, the harness marks slot 63 and returns"
  (declare (type u32 x))
  (let ((p (ga-val (grv-arg-of x 1))) (at (ga-ins-n)))
    (declare (type u32 p at))
    (ga-br-cond p 0 0)
    (ga-patch at 0 (ga-block))
    (if (= *ga-mode* +ga-stage-harness+)
        (progn (dotimes (c 4) (isa.air::ais-store *ga-sh* (ga-harness-ptr (+ 252 c)) (ga-k32 (fconst :f32 1.0)) 4))
               (isa.air::ais-ret *ga-sh* 0)
               (ga-patch at 1 (ga-block)))
        (let ((from 0) (to 0))
          (declare (type u32 from to))
          (isa.air:ais-kill *ga-sh*)
          (setq from (ga-ins-n))
          (ga-br)
          (setq to (ga-block))
          (ga-patch from 0 to)
          (ga-patch at 1 to))))
  nil)

(defun ga-arg-f32 (x i)
  "operand I of sample X as f32, 0.0 where there is none"
  (declare (type u32 x i))
  (if (< i (aref *grv-nargs* x)) (ga-f32 (ga-val (grv-arg-of x i))) (isa.air::ais-const-f32 *ga-sh* 0)))

(defun ga-sample (x)
  "sample X -> its texel's v4f32: a 2D, 3D or cube texture, plain or compared, by any level of detail; the rest refused"
  (declare (type u32 x))
  (let* ((sh *ga-sh*) (imm (grv-imm-of x)) (unit (logand imm #xFF)) (dim (logand (ash imm -8) 15))
         (lod (logand (ash imm -12) 15)) (flags (logand (ash imm -16) #xFF))
         (cube (if (= dim (gfx-code shade-dim dim-cube)) 1 0))
         (three (if (= dim (gfx-code shade-dim dim-2d)) 0 1))
         (shadow (if (logtest flags +shade-sample-shadow+) 1 0))
         (tex (isa.air::ais-tex sh unit)) (smp (isa.air::ais-samp sh unit)))
    (declare (type u32 imm unit dim lod flags cube three shadow tex smp))
    (when (= tex 0) (ga-refuse 2 (aref *grv-kind* x)) (return-from ga-sample nil))
    (let ((s (ga-arg-f32 x 0)) (tt (ga-arg-f32 x 1)) (r (ga-arg-f32 x 2)) (q (ga-arg-f32 x 3)))
      (declare (type u32 s tt r q))
      (when (logtest flags +shade-sample-texels+)
        (setq s (isa.air::ais-over-size sh s tex 0 dim shadow) tt (isa.air::ais-over-size sh tt tex 1 dim shadow))
        (when (= three 1) (setq r (isa.air::ais-over-size sh r tex 2 dim shadow))))
      (when (and (logtest flags +shade-sample-project+) (= cube 0))
        (macrolet ((over-q (v) `(isa.air:ais-fop sh isa.air::+aty-f32+ ,(isa.air::air-op-code "fdiv") ,v q)))
          (setq s (over-q s) tt (over-q tt) r (over-q r))))
      ;; a vertex and a kernel have no derivatives: the level is the operand, or 0
      (when (/= (isa.air::ash-stage sh) isa.air:+mtlb-func-fragment+)
        (when (<= lod (gfx-code shade-lod bias)) (setq lod (gfx-code shade-lod explicit))))
      (macrolet ((coords (i)
                   `(if (= lod (gfx-code shade-lod gradient))
                        (isa.air::ais-coords sh three (ga-arg-f32 x ,i) (ga-arg-f32 x (+ ,i 1))
                                             (ga-arg-f32 x (+ ,i 2)))
                        0)))
        (setf (aref *ga-id* x)
              (isa.air::ais-sample-by sh tex smp dim shadow lod (isa.air::ais-coords sh three s tt r)
                                      (if (= cube 1) q r) (ga-arg-f32 x 4) (coords 4) (coords 7))))
      (setq *ga-float* 1)))
  nil)

;;; ---- the walk ----------------------------------------------------------------------------------------

(defun ga-bounded (x ext n)
  "node X by AIR's bounded function EXT of N operands: near, not equal, and counted"
  (declare (type u32 x ext n))
  (setq *ga-float* 1 *ga-approx* (+ *ga-approx* 1))
  (let ((a (ga-f32 (ga-val (grv-arg-of x 0)))) (b (if (= n 2) (ga-f32 (ga-val (grv-arg-of x 1))) 0)))
    (declare (type u32 a b))
    (setf (aref *ga-id* x)
          (ga-canon-nan (ga-bits (isa.air::ais-call *ga-sh* ext isa.air::+aty-f32+ n a b 0 0))
                        #x7FFFFFFF #x7F800000 #x7FC00000)))
  nil)

(defun ga-node (x)
  (declare (type u32 x))
  (let ((k (aref *grv-kind* x)))
    (declare (type u32 k))
    (macrolet ((kinds (&rest rows)
                 `(cond ,@(loop for (names . body) in rows
                                collect (if (eq names t)
                                            `(t ,@body)
                                            `((or ,@(mapcar (lambda (n) `(= k (grv-kind ,n))) names)) ,@body))))))
      (kinds (("state0" "join" "arg") nil)
             (("out")
              (let* ((g (grv-arg-of x 0)) (gk (aref *grv-kind* g)))
                (declare (type u32 g gk))
                ;; atomics are refused in ga-scan-node, so only texels' tuples produce OUT values here
                (when (or (= gk (grv-kind "sample")) (= gk (grv-kind "image-load4")))
                  (setf (aref *ga-id* x)
                        (ga-bits (isa.air::ais-extractelt *ga-sh* isa.air::+aty-f32+ (ga-val g)
                                                          (ga-k32 (logand (grv-imm-of x) 3))))))))
             (("gamma") (ga-gamma x))
             (("theta") (ga-theta x))
             (("const") (when (= (ga-u64-emit x) 0)
                          (setf (aref *ga-id* x)
                                (if (= (aref *grv-type* x) +grv-bool+)
                                    (ga-i1 (if (= (grv-imm-of x) 0) 0 1))
                                    (ga-k32 (grv-imm-of x))))))
             (("param") (setf (aref *ga-id* x)
                              (isa.air::ais-load *ga-sh* isa.air::+aty-i32+
                                                 (ga-word-ptr *ga-params* (ga-k32 (grv-imm-of x))) 4)))
             (("group-id" "local-id") (ga-thread-id x (if (= k (grv-kind "local-id")) 1 0)))
             (("load") (setf (aref *ga-id* x)
                             (isa.air::ais-load *ga-sh* isa.air::+aty-i32+ (ga-mem-ptr x (ga-val (grv-arg-of x 1))) 4)))
             (("store") (isa.air::ais-store *ga-sh* (ga-mem-ptr x (ga-val (grv-arg-of x 1))) (ga-val (grv-arg-of x 2)) 4))
             ;; the group's: device memory, the group's own (2) and the storage images' (4) where it has them
             (("barrier") (isa.air:ais-barrier *ga-sh* 0 (logior 1 (if (> *ga-lds-dwords* 0) 2 0)
                                                                 (if (/= 0 (logior *ga-img-load* *ga-img-store*)) 4 0))
                                               5))
             (("lds-load") (setf (aref *ga-id* x) (isa.air::ais-load *ga-sh* isa.air::+aty-i32+
                                                                     (ga-lds-ptr (ga-val (grv-arg-of x 1))) 4)))
             (("lds-store") (isa.air::ais-store *ga-sh* (ga-lds-ptr (ga-val (grv-arg-of x 1))) (ga-val (grv-arg-of x 2)) 4))
             (("image-load4" "image-store4") (ga-image x))
             (("input") (ga-input x))
             (("output") (ga-output x))
             (("cbank") (ga-cbank x))
             (("kill") (ga-kill x))
             (("sample") (ga-sample x))
             (("ddx" "ddy")
              (setq *ga-float* 1)
              (setf (aref *ga-id* x)
                    (ga-bits (isa.air::ais-call *ga-sh* (if (= k (grv-kind "ddx")) isa.air::+ax-dfdx-f32+ isa.air::+ax-dfdy-f32+)
                                                isa.air::+aty-f32+ 1 (ga-f32 (ga-val (grv-arg-of x 0))) 0 0 0))))
             (("fex2") (ga-bounded x isa.air::+ax-exp2-f32+ 1))
             (("flg2") (ga-bounded x isa.air::+ax-log2-f32+ 1))
             (("fsin") (ga-bounded x isa.air::+ax-sin-f32+ 1))
             (("fcos") (ga-bounded x isa.air::+ax-cos-f32+ 1))
             (("fpow") (ga-bounded x isa.air::+ax-pow-f32+ 2))
             (t (cond (;; AIR has no atomic instruction: refused, not written
                       (= (grv-p-atomic-kind-p k) 1) (ga-refuse 2 k))
                      ((or (= (aref *grv-type* x) +grv-u64+) (= (aref *grv-kind-wide* k) 1))
                       (when (= (ga-u64-emit x) 0) (ga-refuse 2 k)))
                      ((/= (aref *grv-p-fuse* x) 0) (grvair-fuse-emit x (aref *grv-p-fuse* x)))
                      ((= (grvair-emit-kind x) 0) (ga-refuse 1 k)))))))
  nil)

;;; ---- a graph's resources, then its library -----------------------------------------------------------

(defun ga-scan-node (x)
  "what live node X asks of the stage, marked in the interface and the masks; what this stage has not, refused"
  (declare (type u32 x))
  (let* ((k (aref *grv-kind* x)) (imm (grv-imm-of x)) (f *ga-iface*) (mode *ga-mode*)
         (frag (if (and (= mode +ga-stage-graphics+) (= (sif-stage f) (gfx-code shade-stage fragment))) 1 0)))
    (declare (type u32 k imm mode frag))
    (cond ((or (= k (grv-kind "input")) (= k (grv-kind "output")))
           (let ((slot (ash imm -2)) (in (= k (grv-kind "input"))))
             (declare (type u32 slot))
             (cond ((= mode +ga-stage-compute+) (ga-refuse 2 k))
                   ((or (>= slot 32) (and (= mode +ga-stage-harness+) (not in) (>= slot 31)))
                    (ga-refuse 3 slot))
                   ((not in) (setf (sif-out-used f) (logior (sif-out-used f) (ash 1 slot))))
                   (t (when (and (= frag 1) (= (aref (sif-in-kind f) slot) (gfx-code shade-slot color)))
                        (setf (sif-reads-color f) 1))
                      (setf (sif-in-used f) (logior (sif-in-used f) (ash 1 slot)))))))
          ((or (= k (grv-kind "ddx")) (= k (grv-kind "ddy")))
           (if (= frag 0) (ga-refuse 2 k) (setf (sif-derivatives f) 1)))
          ((= k (grv-kind "kill"))
           (if (and (= frag 0) (/= mode +ga-stage-harness+)) (ga-refuse 2 k) (setf (sif-kills f) 1)))
          ((= k (grv-kind "param")) (if (= mode +ga-stage-compute+) (setq *ga-params-used* 1) (ga-refuse 2 k)))
          ((or (= k (grv-kind "group-id")) (= k (grv-kind "local-id")))
           (if (= mode +ga-stage-compute+) (setq *ga-ids-used* 1) (ga-refuse 2 k)))
          ((= k (grv-kind "barrier")) (when (/= mode +ga-stage-compute+) (ga-refuse 2 k)))
          ((or (= k (grv-kind "lds-load")) (= k (grv-kind "lds-store")))
           (cond ((/= mode +ga-stage-compute+) (ga-refuse 2 k)) ((= *ga-lds-dwords* 0) (ga-refuse 3 0))))
          ((or (= k (grv-kind "image-load4")) (= k (grv-kind "image-store4")))
           (let ((slot (logand imm #xFF)))
             (declare (type u32 slot))
             (cond ((/= mode +ga-stage-compute+) (ga-refuse 2 k))
                   ((>= slot 8) (ga-refuse 3 slot))
                   (t (if (= k (grv-kind "image-load4"))
                          (setq *ga-img-load* (logior *ga-img-load* (ash 1 slot)))
                          (setq *ga-img-store* (logior *ga-img-store* (ash 1 slot))))
                      ;; RGBA8Snorm is in neither of Metal's tiers of textures a kernel both reads and writes
                      (when (and (= (ash imm -8) 5) (logbitp slot (logand *ga-img-load* *ga-img-store*)))
                        (ga-refuse 2 k))))))
          ((or (= k (grv-kind "load")) (= k (grv-kind "store")) (= (grv-p-atomic-kind-p k) 1))
           ;; a graphics stage has one data buffer, the harness its own at 0
           (if (or (>= imm 16) (and (/= mode +ga-stage-compute+) (/= imm 2)
                                    (or (/= imm 0) (= mode +ga-stage-harness+) (logbitp 2 *ga-buf-used*)))
                   (and (= mode +ga-stage-graphics+) (= imm 2) (logbitp 0 *ga-buf-used*)))
               (ga-refuse 3 imm)
               (progn (setq *ga-buf-used* (logior *ga-buf-used* (ash 1 imm)))
                      (when (/= k (grv-kind "load"))
                        (setq *ga-buf-stored* (logior *ga-buf-stored* (ash 1 imm)))))))
          ((= k (grv-kind "sample"))
           (let ((unit (logand imm #xFF)) (dim (logand (ash imm -8) 15)) (lod (logand (ash imm -12) 15))
                 (flags (logand (ash imm -16) #xFF)) (what (logand (ash imm -24) 7)))
             (declare (type u32 unit dim lod flags what))
             (cond ((>= unit (if (= (sif-stage f) (gfx-code shade-stage vertex)) 20 isa.air::+air-param-bank-base+)) (ga-refuse 3 unit))
                   ;; the harness has no textures; a 1D texture, an array, a volume compared, a fetch, a gather and a query
                   ;; have no form here, nor has a cube addressed in texels
                   ((or (= mode +ga-stage-harness+) (/= what 0) (> lod (gfx-code shade-lod gradient))
                        (= dim (gfx-code shade-dim dim-1d))
                        (and (= dim (gfx-code shade-dim dim-3d)) (logtest flags +shade-sample-shadow+))
                        (and (= dim (gfx-code shade-dim dim-cube)) (logtest flags +shade-sample-texels+))
                        (/= 0 (logandc2 flags (logior +shade-sample-project+ +shade-sample-shadow+ +shade-sample-texels+))))
                    (ga-refuse 2 k))
                   ((= (shade-iface-claim-unit f unit dim flags) 0) (ga-refuse 2 k))
                   ((and (= frag 1) (<= lod (gfx-code shade-lod bias))) (setf (sif-derivatives f) 1))))))
    nil))

(defmacro ga-do-live ((x) &body body)
  `(dotimes (,x *grv-n*)
     (when (and (grv-live-p ,x) (= (aref *grv-p-absorbed* ,x) 0)) ,@body)))

(defun ga-begin ()
  "the function's parameters by what the graph asks, then the slots in the entry block"
  (let ((sh *ga-sh*) (f *ga-iface*))
    (shade-iface-clear-use f)
    (setq *ga-float* 0 *ga-approx* 0 *ga-slot-n* 0 *ga-buf-used* 0 *ga-buf-stored* 0 *ga-ids-used* 0 *ga-params-used* 0
          *ga-img-load* 0 *ga-img-store* 0)
    (dotimes (x *grv-n*) (setf (aref *ga-id* x) +ga-unset+ (aref *ga-slot-base* x) +ga-unset+))
    (ga-do-live (x) (ga-scan-node x))
    (when (/= *grvair-why* 0) (return-from ga-begin nil))
    (cond ((/= *ga-mode* +ga-stage-graphics+)
           (isa.air:ais-begin-compute sh)
           (when (= *ga-mode* +ga-stage-harness+) (isa.air::ais-declare-banks sh f)))
          ((= (sif-stage f) (gfx-code shade-stage fragment)) (isa.air:ais-begin-fragment sh f))
          (t (isa.air:ais-begin-vertex sh f)))
    (dotimes (b 16) (setf (aref *ga-buf* b) 0))
    (macrolet ((buffer (kind slot)
                 `(isa.air::ais-add-param sh ,kind isa.air::+aty-ptr-i32-dev+ ,slot 0)))
      (when (= *ga-mode* +ga-stage-harness+)
        (setf (aref *ga-buf* 0) (buffer isa.air::+ap-buf-dev-rw+ 0)
              *ga-tid* (isa.air::ais-add-param sh isa.air::+ap-tid+ isa.air::+aty-i32+ 0 0)))
      (dotimes (b 16)
        (when (logbitp b *ga-buf-used*)
          (setf (aref *ga-buf* b)
                (buffer (if (logbitp b *ga-buf-stored*) isa.air::+ap-buf-dev-rw+ isa.air::+ap-buf-dev-ro+)
                        (if (= *ga-mode* +ga-stage-compute+) b isa.air:+air-data-buffer-slot+)))))
      (when (= *ga-params-used* 1)
        (setq *ga-params* (buffer isa.air::+ap-buf-dev-ro+ isa.air::+air-param-bank-base+))))
    (when (= *ga-mode* +ga-stage-compute+)
      (setf (isa.air::ash-lds-n sh) *ga-lds-dwords*)
      (when (> *ga-lds-dwords* 0) (isa.air::ais-use-type sh isa.air::+aty-ptr-i32-tg+))
      (dotimes (u isa.air::+air-param-bank-base+)
        (when (logbitp u (sif-sampler-used f)) (isa.air::ais-add-texture sh f u u)))
      (dotimes (i 8)
        (when (logbitp i (logior *ga-img-load* *ga-img-store*))
          (setf (aref *ga-img* i)
                (isa.air::ais-add-param sh (cond ((not (logbitp i *ga-img-store*)) isa.air::+ap-image-ro+)
                                                 ((logbitp i *ga-img-load*) isa.air::+ap-image-rw+)
                                                 (t isa.air::+ap-image-wo+))
                                        isa.air::+aty-ptr-i32-dev+ (+ isa.air::+air-storage-image-slot+ i) 0))))
      (when (= *ga-ids-used* 1)
        (let ((v3 (isa.air::ais-use-type sh isa.air::+aty-v3i32+)))
          (declare (type u32 v3))
          (setq *ga-tid* (isa.air::ais-add-param sh isa.air::+ap-group-id+ v3 0 0))
          (isa.air::ais-add-param sh isa.air::+ap-local-id+ v3 0 0))))
    (dotimes (i 128)
      (setf (aref *ga-out* i) +ga-unset+)
      ;; a word no path writes is 0
      (when (and (= *ga-mode* +ga-stage-graphics+) (logbitp (ash i -2) (sif-out-used f)))
        (let ((s (ga-alloc-slot)))
          (declare (type u32 s))
          (when (/= s +ga-unset+)
            (setf (aref *ga-out* i) s)
            (ga-slot-set (aref *ga-slots* s) (ga-k32 0))))))
    (ga-do-live (x) (ga-node-slots x)))
  nil)

(defun ga-finish ()
  "the stage's outputs from their slots, then the library's bytes"
  (let ((sh *ga-sh*) (f *ga-iface*))
    (when (= *ga-mode* +ga-stage-graphics+)
      (dotimes (slot 32)
        (when (logbitp slot (sif-out-used f))
          (macrolet ((word (c)
                       `(ga-f32 (ga-slot-get (aref *ga-slots* (aref *ga-out* (+ (* 4 slot) ,c)))))))
            (if (= (isa.air::ais-scalar-slot-p (aref (sif-out-kind f) slot)) 1)
                (isa.air::ais-out-slot sh f slot (word 0))
                (let ((v (isa.air::ais-undef sh isa.air::+aty-v4f32+)))
                  (declare (type u32 v))
                  (dotimes (c 4) (setq v (isa.air::ais-insertelt sh isa.air::+aty-v4f32+ v (word c) (ga-k32 c))))
                  (isa.air::ais-out-slot sh f slot v)))))))
    (isa.air:ais-finish sh)))

(defun grvair-compile-mode (mode)
  (declare (type u32 mode))
  (setq *grvair-why* 0 *grvair-why-kind* 0 *ga-mode* mode)
  (grv-expand-graph *grvair-expanded* +grvair-expand-slot+)
  (when (/= *grv-full* 0) (ga-refuse 4 0) (return-from grvair-compile-mode 0))
  (grv-dead)
  (when (= (grv-p-outs 1 1 1) 1) (ga-refuse 4 0) (return-from grvair-compile-mode 0))
  (grv-p-fuse grvair-fuse-match grvair-fuse-inner)
  (ga-begin)
  (when (= *grvair-why* 0) (ga-region 0))
  (when (/= *grvair-why* 0) (return-from grvair-compile-mode 0))
  (let ((n (ga-finish)))
    (declare (type u32 n))
    (when (= n 0) (ga-refuse 4 0))
    n))

(defun grvair-compile-iface (f &key (lds-dwords 0))
  "the active graph as the stage of SHADE-IFACE F, what it uses marked in F -> bytes, or 0"
  (declare (type shade-iface f) (type u32 lds-dwords))
  (shade-iface-copy *ga-iface* f)
  (setq *ga-lds-dwords* lds-dwords)
  (let ((n (grvair-compile-mode (if (= (sif-stage f) (gfx-code shade-stage compute)) +ga-stage-compute+
                                    +ga-stage-graphics+))))
    (declare (type u32 n))
    (shade-iface-copy f *ga-iface*)
    n))

(defun grvair-compile-harness (f)
  "the active graph, a stage of SHADE-IFACE F, as the differential tests' kernel -> bytes, or 0"
  (declare (type shade-iface f))
  (shade-iface-copy *ga-iface* f)
  (grvair-compile-mode +ga-stage-harness+))

(defun grvair-compile () "the active compute graph -> bytes, or 0"
  (shade-iface-reset *ga-iface* (gfx-code shade-stage compute))
  (setq *ga-lds-dwords* 0)
  (grvair-compile-mode +ga-stage-compute+))

(eval-when (:compile-toplevel :load-toplevel :execute)
  (export '(grvair-compile-iface grvair-compile-harness grvair-compile *ga-sh* *ga-approx* *ga-float*
            *grvair-why* *grvair-why-kind*)))
