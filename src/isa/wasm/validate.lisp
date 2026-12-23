;;;; validate.lisp - the validator of the module format [WASM3] 3.3.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; WASM-VALIDATE walks each function's body with binary.lisp's WASM-READ
;;;; and checks it with the specification's algorithm: an operand stack of
;;;; types and a stack of control frames (vstack, vkind, vheight, vbt,
;;;; vunreach in state.lisp). A block type is an s33: a type index, #x40
;;;; for none, or a value type.
;;;;
;;;; Typed so far: the structural, variable, call and constant
;;;; instructions and a first set of numeric ones. Any other instruction
;;;; is refused (:instance) rather than accepted, so an untyped instruction
;;;; never validates.

(in-package :isa.wasm)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defstruct (wasm-valid (:constructor make-wasm-valid))
    (err 0) (vsp 0) (vcp 0)
    (vheight (make-array 256 :element-type 'u32 :initial-element 0))
    (vbt (make-array 256 :element-type 'u32 :initial-element 0))
    (vkind (make-array 256 :element-type 'u32 :initial-element 0))
    (vstack (make-array 1024 :element-type 'u32 :initial-element 0))
    (vunreach (make-array 256 :element-type 'u32 :initial-element 0)))

  (defvar *vs* (make-wasm-valid) "the validator's own state, not the machine's")
  (defvar *vmod* 0 "the module's bytes' guest base, for the validator")
  (defvar *vtypes* 0 "the type section's entries' base in the index space")
  (defvar *vfunc* nil "a function index of the instance -> its type index")
  (defvar *vcode* nil "a function index of the instance -> its body's start (0: imported)")
  (defvar *vend* nil "a function index of the instance -> its body's end")
  (defvar *vmem* 0 "the instance's memories")

  (defun vfail (cpu) (setf (wasm-valid-err *vs*) 1) nil)

  (defun vpush (cpu ty)
    (with-isa (wasm)
      (if (>= (wasm-valid-vsp *vs*) 1024)
          (raise :stack)
          (progn (setf (aref (wasm-valid-vstack *vs*) (wrap 10 (wasm-valid-vsp *vs*))) ty)
                 (setf (wasm-valid-vsp *vs*) (+ (wasm-valid-vsp *vs*) 1))))))

  (defun vpop (cpu ty)
    "check the top operand is TY (an exact match so far) and pop it: the type"
    (with-isa (wasm)
      (let* ((f (wrap 8 (- (wasm-valid-vcp *vs*) 1)))
             (h (aref (wasm-valid-vheight *vs*) f))
             (sp (wasm-valid-vsp *vs*)))
        (cond ((= sp h)
               ;; an empty stack: a mismatch when reachable, any type when not
               (if (= (aref (wasm-valid-vunreach *vs*) f) 0) (vfail cpu))
               0)
              (t (let ((v (aref (wasm-valid-vstack *vs*) (wrap 10 (- sp 1)))))
                   (setf (wasm-valid-vsp *vs*) (- sp 1))
                   (unless (or (= ty 0) (= v 0) (= v ty))
                     (vfail cpu))
                   v))))))

  (defun vbt-entry (bt)
    "the type entry of block type BT in the index space"
    (+ *vtypes* (* wmod-type-size (wrap 8 bt))))

  (defun vcount (n)
    "N, a count from the module, or 0 with the validator failed when it is absurd
     (a malformed type may declare more than the module holds)"
    (if (> n #x10000) (progn (setf (wasm-valid-err *vs*) 1) 0) n))

  (defun vbt-params (cpu bt)
    (declare (ignore cpu))
    (if (>= bt 0) (vcount (mem-read 32 (vbt-entry bt))) 0))

  (defun vbt-results (cpu bt)
    (declare (ignore cpu))
    (if (>= bt 0) (vcount (mem-read 32 (+ (vbt-entry bt) 8))) (if (= bt -64) 0 1)))

  (defun vbt-param (cpu bt k)
    (declare (ignore cpu))
    (mem-read 8 (+ *vmod* (mem-read 32 (+ (vbt-entry bt) 4)) k)))

  (defun vbt-result (cpu bt k)
    (declare (ignore cpu))
    (if (>= bt 0)
        (mem-read 8 (+ *vmod* (mem-read 32 (+ (vbt-entry bt) 12)) k))
        (logand bt #x7F)))

  (defun vctrl-push (cpu kind bt)
    (with-isa (wasm)
      (let ((f (wasm-valid-vcp *vs*)))
        (if (>= f 256)
            (raise :instance)
            (progn
              (setf (aref (wasm-valid-vkind *vs*) f) kind
                    (aref (wasm-valid-vheight *vs*) f) (wasm-valid-vsp *vs*)
                    (aref (wasm-valid-vbt *vs*) f) (wrap 32 bt)
                    (aref (wasm-valid-vunreach *vs*) f) 0)
              (setf (wasm-valid-vcp *vs*) (+ f 1)))))))

  (defun vctrl-pop (cpu)
    (let* ((f (wrap 8 (- (wasm-valid-vcp *vs*) 1)))
           (bt (sext 32 (aref (wasm-valid-vbt *vs*) f)))
           (nr (vbt-results cpu bt))
           (h (aref (wasm-valid-vheight *vs*) f)))
      (dotimes (k nr)
        (vpop cpu (vbt-result cpu bt (- nr 1 k))))
      (unless (= (wasm-valid-vsp *vs*) h) (vfail cpu))
      (setf (wasm-valid-vcp *vs*) f)))

  (defun vunreachable (cpu)
    (let ((f (wrap 8 (- (wasm-valid-vcp *vs*) 1))))
      (setf (wasm-valid-vsp *vs*) (aref (wasm-valid-vheight *vs*) f))
      (setf (aref (wasm-valid-vunreach *vs*) f) 1)))

  (defun vblock (cpu bt)
    (dotimes (k (vbt-params cpu bt))
      (vpop cpu (vbt-param cpu bt (- (vbt-params cpu bt) 1 k))))
    (vctrl-push cpu 0 bt))

  (defun vloop (cpu bt)
    (dotimes (k (vbt-params cpu bt))
      (vpop cpu (vbt-param cpu bt (- (vbt-params cpu bt) 1 k))))
    (vctrl-push cpu 1 bt))

  (defun vif (cpu bt)
    (vpop cpu #x7F)
    (dotimes (k (vbt-params cpu bt))
      (vpop cpu (vbt-param cpu bt (- (vbt-params cpu bt) 1 k))))
    (vctrl-push cpu 2 bt))

  (defun velse (cpu)
    (let* ((f (wrap 8 (- (wasm-valid-vcp *vs*) 1)))
           (bt (sext 32 (aref (wasm-valid-vbt *vs*) f))))
      (if (/= (aref (wasm-valid-vkind *vs*) f) 2)
          (vfail cpu)
          (progn (vctrl-pop cpu) (vctrl-push cpu 3 bt)))))

  (defun vend (cpu)
    (let* ((f (wrap 8 (- (wasm-valid-vcp *vs*) 1)))
           (bt (sext 32 (aref (wasm-valid-vbt *vs*) f))))
      ;; an if with no else: its parameters must equal its results
      (when (= (aref (wasm-valid-vkind *vs*) f) 2)
        (when (/= (vbt-params cpu bt) (vbt-results cpu bt)) (vfail cpu))
        (dotimes (k (vbt-params cpu bt))
          (when (/= (vbt-param cpu bt k) (vbt-result cpu bt k)) (vfail cpu))))
      (vctrl-pop cpu)
      (dotimes (k (vbt-results cpu bt))
        (vpush cpu (vbt-result cpu bt k)))))

  (defun vlabel (cpu d)
    "the types label D carries: a loop's parameters, else the results"
    (let ((fr (wrap 8 (- (wasm-valid-vcp *vs*) 1 (wrap 32 d)))))
      (if (>= (wrap 32 d) (wasm-valid-vcp *vs*))
          (progn (vfail cpu) 0)
          (let* ((bt (sext 32 (aref (wasm-valid-vbt *vs*) fr)))
                 (loop-p (= (aref (wasm-valid-vkind *vs*) fr) 1))
                 (n (if loop-p (vbt-params cpu bt) (vbt-results cpu bt))))
            (dotimes (k n)
              (vpop cpu (if loop-p (vbt-param cpu bt (- n 1 k)) (vbt-result cpu bt (- n 1 k)))))
            n)))))

  (defun vlabel-arity (cpu d)
    "the number of types label D carries"
    (if (>= (wrap 32 d) (wasm-valid-vcp *vs*))
        (progn (vfail cpu) 0)
        (let* ((fr (wrap 8 (- (wasm-valid-vcp *vs*) 1 (wrap 32 d))))
               (bt (sext 32 (aref (wasm-valid-vbt *vs*) fr))))
          (if (= (aref (wasm-valid-vkind *vs*) fr) 1)
              (vbt-params cpu bt)
              (vbt-results cpu bt)))))

  (defun vlabel-type (cpu d k)
    "k-th type of label D, in the order it is popped"
    (if (>= (wrap 32 d) (wasm-valid-vcp *vs*))
        (progn (vfail cpu) #x7F)
        (let* ((fr (wrap 8 (- (wasm-valid-vcp *vs*) 1 (wrap 32 d))))
               (bt (sext 32 (aref (wasm-valid-vbt *vs*) fr))))
          (if (= (aref (wasm-valid-vkind *vs*) fr) 1)
              (vbt-param cpu bt k)
              (vbt-result cpu bt k)))))

  (defun vfunc-declared (cpu f)
    "1 when function F is declared: exported (no element segment is loaded)"
    (let ((r 0) (i 0))
      (loop while (and (= r 0) (< i (wasm-ecount cpu)))
            do (if (and (= (aref (wasm-ekind cpu) i) 0) (= (aref (wasm-eidx cpu) i) f))
                   (setq r 1)
                   (setq i (+ i 1))))
      (if (and (< f (length *vfunc*)) (= r 1)) 1 0)))

  (defun vlocal-type (cpu f i)
    (let* ((ti (aref *vfunc* (wrap 10 f)))
           (np (aref (wasm-tparam cpu) (wrap 8 ti))))
      (if (< i np)
          (aref (wasm-tv cpu) (+ (aref (wasm-tbase cpu) (wrap 8 ti)) i))
          (aref (wasm-flocals cpu) (+ (aref (wasm-flbase cpu) (wrap 10 f)) (- i np))))))

  (defun vlocal (cpu f i get set)
    "validate local I of function F: a GET pushes it, a SET pops it; an index
     past the parameters and declared locals is a validation error"
    (let* ((ti (aref *vfunc* (wrap 10 f)))
           (np (aref (wasm-tparam cpu) (wrap 8 ti)))
           (i (wrap 32 i)))
      (if (or (< i np) (< (- i np) (aref (wasm-flocal cpu) (wrap 10 f))))
          (let ((ty (vlocal-type cpu f i)))
            (when (/= set 0) (vpop cpu ty))
            (when (/= get 0) (vpush cpu ty)))
          (vfail cpu))))

  (defun vmemarg (cpu a ty key)
    "check the memarg A (flags, offset, memory) of a TY access named by KEY"
    (let* ((flags (first a))
           (align (logand flags #x3F))
           (w (third key))
           (bits (case w
                   ((8 :8) 8) ((16 :16) 16) ((32 :32) 32) ((64 :64) 64)
                   (t (case ty ((:i64 :f64) 64) ((:v128) 128) (t 32)))))
           (max (case (floor bits 8) ((1) 0) ((2) 1) ((4) 2) ((8) 3) ((16) 4) (t 0))))
      ;; only the alignment (bits 0-5) and the memory index bit (6) are defined
      (when (/= 0 (logand flags #xFFFFFF80)) (vfail cpu))
      ;; the alignment is at most the access's natural one
      (when (> align max) (vfail cpu))
      ;; a 32-bit memory takes a 32-bit offset, and there is only memory 0
      (when (/= 0 (logand (second a) (lognot (ones 32)))) (vfail cpu))
      (when (>= (third a) *vmem*) (vfail cpu))))

  (defun wasm-validate-insn (cpu bytes p)
    "validate one instruction of BYTES at P; the next position"
    (multiple-value-bind (name args next word) (wasm-read bytes p)
      (declare (ignore name))
      (let* ((row (gethash word *by-code*)) (key (fifth row)) (op (car key))
             (ty (second key)) (a (first args)) (b (second args)))
        (let ((v (case op
          (:unreachable (vunreachable cpu))
          (:nop nil)
          ;; a reference block type ((#x63 ht) or (#x64 ht)) is not typed yet
          (:block (if (consp a) (vfail cpu) (vblock cpu (sext 32 (wrap 32 a)))))
          (:loop (if (consp a) (vfail cpu) (vloop cpu (sext 32 (wrap 32 a)))))
          (:if (if (consp a) (vfail cpu) (vif cpu (sext 32 (wrap 32 a)))))
          (:else (velse cpu))
          (:end (vend cpu))
          (:br (progn (vlabel cpu a) (vunreachable cpu)))
          (:br_if (progn
                     (vpop cpu #x7F)
                     ;; the values are the fallthrough's too: pop and push back
                     (let ((n (vlabel-arity cpu a)))
                       (dotimes (q n)
                         (vpop cpu (vlabel-type cpu a (- n 1 q))))
                       (dotimes (q n)
                         (vpush cpu (vlabel-type cpu a q))))))
          (:br_table (progn
                       (vpop cpu #x7F)
                       (let ((n (vlabel-arity cpu b)))
                         ;; every entry carries the default's types
                         (dolist (l a)
                           (when (/= (vlabel-arity cpu l) n) (vfail cpu))
                           (dotimes (q n)
                             (vpush cpu (vpop cpu (vlabel-type cpu l (- n 1 q))))))
                         (dotimes (q n)
                           (vpop cpu (vlabel-type cpu b (- n 1 q)))))
                       (vunreachable cpu)))
          (:return (progn (dotimes (k (vbt-results cpu (aref (wasm-valid-vbt *vs*) 0)))
                            (vpop cpu (vbt-result cpu (aref (wasm-valid-vbt *vs*) 0) (- (vbt-results cpu (aref (wasm-valid-vbt *vs*) 0)) 1 k))))
                          (vunreachable cpu)))
          (:drop (vpop cpu 0))
          (:select (progn
                           ;; a typed select's result type must exist
                           (when (consp a)
                             (let ((t0 (first a)))
                               (when (consp t0)
                                 (let ((x (second t0)))
                                   (when (and (>= x 0) (>= x (wasm-tcount cpu))) (vfail cpu))))))
                           (vpop cpu #x7F)
                          (let ((t1 (vpop cpu 0)))
                            (vpop cpu t1)
                            ;; the untyped select takes a number or a vector, not a reference
                            (when (and (/= t1 0) (or (< t1 #x7B) (> t1 #xFF))) (vfail cpu))
                            (vpush cpu t1))))
          (:local.get (vlocal cpu (wasm-index cpu) a 1 0))
          (:local.set (vlocal cpu (wasm-index cpu) a 0 1))
          (:local.tee (vlocal cpu (wasm-index cpu) a 1 1))
          (:global.get (progn (when (>= a (wasm-gcount cpu)) (vfail cpu))
                              (vpush cpu (aref (wasm-gtype cpu) (wrap 8 a)))))
          (:global.set (progn (when (or (>= a (wasm-gcount cpu))
                                       (= (aref (wasm-gmut cpu) (wrap 8 a)) 0))
                                (vfail cpu))
                              (vpop cpu (aref (wasm-gtype cpu) (wrap 8 a)))))
          (:call (vcall cpu a))
          (:call_indirect (progn (vpop cpu #x7F)
                                 ;; the kit loads no table, so the table is unknown
                                 (vfail cpu)
                                 (vcall cpu a)))
          (:const (vpush cpu (vtype-byte cpu ty)))
          (:load (progn (vmemarg cpu a ty key) (vpop cpu #x7F) (vpush cpu (vtype-byte cpu ty))))
          (:store (progn (vmemarg cpu a ty key) (vpop cpu (vtype-byte cpu ty)) (vpop cpu #x7F)))
          (:cvtop (progn (vpop cpu (vtype-byte cpu (third key)))
                         (vpush cpu (vtype-byte cpu ty))))
          (:memory.size (progn (when (= *vmem* 0) (vfail cpu)) (vpush cpu #x7F)))
          (:memory.grow (progn (when (= *vmem* 0) (vfail cpu))
                               (vpop cpu #x7F) (vpush cpu #x7F)))
          (:binop (vbin cpu (vtype-byte cpu ty)))
          (:relop (vrel cpu (vtype-byte cpu ty)))
          (:testop (progn (vpop cpu (vtype-byte cpu ty)) (vpush cpu #x7F)))
          (:unop (progn (vpop cpu (vtype-byte cpu ty)) (vpush cpu (vtype-byte cpu ty))))
          (:ref.null (vpush cpu (if (= a -16) #x70 (if (= a -17) #x6F #x6E))))
          (:table.get (progn (vpop cpu #x7F) (vpush cpu #x70)))
          (:table.set (progn (vpop cpu #x70) (vpop cpu #x7F)))
          (:table.size (vpush cpu #x7F))
          (:table.grow (progn (vpop cpu #x7F) (vpop cpu #x70) (vpush cpu #x7F)))
          (:table.fill (progn (vpop cpu #x7F) (vpop cpu #x70) (vpop cpu #x7F)))
          (:table.copy (progn (vpop cpu #x7F) (vpop cpu #x7F) (vpop cpu #x7F)))
          (:table.init (progn (vpop cpu #x7F) (vpop cpu #x7F) (vpop cpu #x7F)))
          (:elem.drop nil)
          (:data.drop nil)
          (:memory.copy (progn (vpop cpu #x7F) (vpop cpu #x7F) (vpop cpu #x7F)))
          (:memory.fill (progn (vpop cpu #x7F) (vpop cpu #x7F) (vpop cpu #x7F)))
          (:memory.init (progn (vpop cpu #x7F) (vpop cpu #x7F) (vpop cpu #x7F)))
          (:ref.is_null (progn (vpop cpu 0) (vpush cpu #x7F)))
          (:ref.func (if (= (vfunc-declared cpu a) 1) (vpush cpu #x70) (vfail cpu)))
          (otherwise
           ;; not typed yet: refused, never accepted
           (setf (wasm-valid-err *vs*) 1))))) (if (integerp v) v next)))
      next))

  (defun vtype-byte (cpu ty)
    "the value type byte of the grammar's type symbol"
    (case ty ((:i32) #x7F) ((:i64) #x7E) ((:f32) #x7D) ((:f64) #x7C) ((:v128) #x7B)
      ((:funcref) #x70) ((:externref) #x6F) ((:exnref) #x69)
      (t (vfail cpu) #x7F)))

  (defun vbin (cpu ty)
    (vpop cpu ty) (vpop cpu ty) (vpush cpu ty))

  (defun vun (cpu ty)
    (vpop cpu ty) (vpush cpu #x7F))

  (defun vrel (cpu ty)
    (vpop cpu ty) (vpop cpu ty) (vpush cpu #x7F))

  (defun vcall (cpu f)
    (let ((i (wrap 32 f)))
      (if (>= i (length *vfunc*))
          (vfail cpu)
          (let ((ti (aref *vfunc* (wrap 10 i))))
            (dotimes (k (aref (wasm-tparam cpu) (wrap 8 ti)))
              (vpop cpu (aref (wasm-tv cpu) (+ (aref (wasm-tbase cpu) (wrap 8 ti))
                                              (- (aref (wasm-tparam cpu) (wrap 8 ti)) 1 k)))))
            (dotimes (k (aref (wasm-tresult cpu) (wrap 8 ti)))
              (vpush cpu (aref (wasm-tv cpu) (+ (aref (wasm-tbase cpu) (wrap 8 ti))
                                               (aref (wasm-tparam cpu) (wrap 8 ti)) k))))))))

  (defun wasm-validate-body (cpu bytes f)
    "validate function F's body in BYTES: 0 or a trap code"
    (declare (type wasm cpu) (type (unsigned-byte 32) f))
    (let ((p (aref *vcode* (wrap 10 f)))
          (end (aref *vend* (wrap 10 f))))
      (setf (wasm-valid-vsp *vs*) 0 (wasm-valid-vcp *vs*) 0 (wasm-valid-err *vs*) 0)
      (vctrl-push cpu 4 (aref *vfunc* (wrap 10 f))) ; the function frame
      (loop while (and (< p end) (= (wasm-valid-err *vs*) 0))
            do (let ((next (wasm-validate-insn cpu bytes p)))
                 (if (<= next p)
                     (setf (wasm-valid-err *vs*) 1)
                     (setq p next))))
      (when (and (= (wasm-valid-err *vs*) 0) (/= (wasm-valid-vcp *vs*) 0)) (vfail cpu))
      (if (= (wasm-valid-err *vs*) 0) 0 (with-isa (wasm) (raise :instance) (wasm-exc cpu)))))

  (defun wasm-validate (cpu bytes)
    "validate every function of the module in BYTES: 0 or a trap code"
    (let ((r 0))
      ;; the imported functions have no body: the defined ones follow them
      (dotimes (i (length *vfunc*) r)
        (when (and (= r 0) (/= (aref *vcode* i) 0))
          (setq r (wasm-validate-body cpu bytes i))))
      r))
