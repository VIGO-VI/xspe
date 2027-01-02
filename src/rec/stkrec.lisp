;;;; stkrec.lisp - guest-neutral stack/bytecode basic-block IR, relaxations, and block cache.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Shared front end for stack/bytecode guest ISAs (docs/rec.md, docs/relaxations.md).
;;;; Contains no ISA names and emits no host-specific encodings: host emission delegates
;;;; solely to the host-neutral rec-* protocol so any CPU host family (a64, x86, ppc)
;;;; lowers the same lowered block IR.
;;;;
;;;; Relaxations applied (docs/relaxations.md):
;;;;   1. Direct stack slot addressing: symbolic SP delta tracked across a basic block.
;;;;   2. Immutable bytecode/constants: push constants folded and propagated across
;;;;      dup, pop, swap, and pure integer ops within the block.
;;;;   3. Observable state at observable points: SP, PC, and NPC are committed once at
;;;;      block exit or before a fallback/guard bailout.
;;;;   4. Primitive-type specialization: typed fast paths emit tag guards and fall back
;;;;      to the guest interpreter step on unexpected tags without changing semantics.

(in-package :rec)

;;; ---- flat static IR opcodes ---------------------------------------------------------------------

(defconstant +stk-op-nop+        0)
(defconstant +stk-op-push-const+ 1 "push immediate (tag, imm64) at stack[sp + off]")
(defconstant +stk-op-dup+        2 "copy stack[sp + off - 1] to stack[sp + off]")
(defconstant +stk-op-pop+        3 "decrement symbolic SP")
(defconstant +stk-op-swap+       4 "swap stack[sp + off - 1] and stack[sp + off - 2]")
(defconstant +stk-op-add-i32+    5 "guarded i32 add of top two slots")
(defconstant +stk-op-sub-i32+    6 "guarded i32 sub of top two slots")
(defconstant +stk-op-mul-i32+    7 "guarded i32 mul of top two slots")
(defconstant +stk-op-and-i32+    8 "guarded i32 bitand of top two slots")
(defconstant +stk-op-or-i32+     9 "guarded i32 bitor of top two slots")
(defconstant +stk-op-xor-i32+   10 "guarded i32 bitxor of top two slots")
(defconstant +stk-op-shl-i32+   11 "guarded i32 lshift (mod 32) of top two slots")
(defconstant +stk-op-shr-i32+   12 "guarded i32 arithmetic rshift (mod 32) of top two slots")
(defconstant +stk-op-ushr-i32+  13 "guarded i32 logical rshift (mod 32) of top two slots")
(defconstant +stk-op-neg-i32+   14 "guarded i32 negate of top slot")
(defconstant +stk-op-not-i32+   15 "guarded i32 bitnot of top slot")
(defconstant +stk-op-inc-i32+   16 "guarded i32 increment of top slot")
(defconstant +stk-op-dec-i32+   17 "guarded i32 decrement of top slot")
(defconstant +stk-op-local-get+ 18 "push local[imm] onto stack")
(defconstant +stk-op-local-set+ 19 "pop top of stack into local[imm]")
(defconstant +stk-op-branch+    20 "unconditional branch to target PC (imm)")
(defconstant +stk-op-br-true+   21 "pop bool; branch to target PC (imm) if non-zero")
(defconstant +stk-op-br-false+  22 "pop bool; branch to target PC (imm) if zero")
(defconstant +stk-op-add-f64+   23 "guarded f64 add of top two slots")
(defconstant +stk-op-sub-f64+   24 "guarded f64 sub of top two slots")
(defconstant +stk-op-mul-f64+   25 "guarded f64 mul of top two slots")
(defconstant +stk-op-div-f64+   26 "guarded f64 div of top two slots")
(defconstant +stk-op-to-i32+    27 "guarded coerce top slot to i32")
(defconstant +stk-op-exit+      28 "flush SP/PC/NPC and exit to interpreter/caller")
(defconstant +stk-op-br-eq-i32+ 29 "pop two i32; branch to target PC (imm) if v1 == v2")
(defconstant +stk-op-br-ne-i32+ 30 "pop two i32; branch to target PC (imm) if v1 != v2")
(defconstant +stk-op-br-lt-i32+ 31 "pop two i32; branch to target PC (imm) if signed v1 < v2")
(defconstant +stk-op-br-le-i32+ 32 "pop two i32; branch to target PC (imm) if signed v1 <= v2")
(defconstant +stk-op-br-gt-i32+ 33 "pop two i32; branch to target PC (imm) if signed v1 > v2")
(defconstant +stk-op-br-ge-i32+ 34 "pop two i32; branch to target PC (imm) if signed v1 >= v2")

(defconstant +stk-block-max+  64 "maximum IR instructions in one stack basic block")
(defconstant +stk-cache-cap+ 1024 "power-of-two slots in the static stack block cache")
(defconstant +stk-cache-mask+ (- +stk-cache-cap+ 1))

;;; ---- compile-time guest descriptor table --------------------------------------------------------

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defvar *stk-guests* nil "declared stack/bytecode guest plists (DEFINE-STACK-GUEST)")

  (defmacro define-stack-guest (name &rest plist)
    "Register a stack/bytecode guest VM descriptor by compile-time properties only."
    `(eval-when (:compile-toplevel :load-toplevel :execute)
       (setq *stk-guests*
             (cons (cons ',name ',plist)
                   (remove ',name *stk-guests* :key #'car)))))

  (defun find-stack-guest (name)
    (cdr (assoc name *stk-guests*))))

;;; ---- static IR block buffer (zero allocation at run time) --------------------------------------

(declaim (type u32 *stk-ir-len* *stk-stat-blocks* *stk-stat-ops* *stk-stat-folded*
               *stk-stat-hits* *stk-stat-misses* *stk-stat-bails*)
         (type s32 *stk-sp-delta* *stk-sp-min* *stk-sp-max*)
         (type (simple-array u8 (#.+stk-block-max+)) *stk-ir-op* *stk-ir-tag* *stk-ir-lenb*)
         (type (simple-array s16 (#.+stk-block-max+)) *stk-ir-spoff*)
         (type (simple-array u64 (#.+stk-block-max+)) *stk-ir-imm*)
         (type (simple-array u32 (#.+stk-block-max+)) *stk-ir-pc*))

(defparameter *stk-ir-len* 0)
(defparameter *stk-sp-delta* 0)
(defparameter *stk-sp-min* 0)
(defparameter *stk-sp-max* 0)

(defparameter *stk-ir-op*    (make-array +stk-block-max+ :element-type 'u8  :initial-element 0))
(defparameter *stk-ir-tag*   (make-array +stk-block-max+ :element-type 'u8  :initial-element 0))
(defparameter *stk-ir-lenb*  (make-array +stk-block-max+ :element-type 'u8  :initial-element 0))
(defparameter *stk-ir-spoff* (make-array +stk-block-max+ :element-type 's16 :initial-element 0))
(defparameter *stk-ir-imm*   (make-array +stk-block-max+ :element-type 'u64 :initial-element 0))
(defparameter *stk-ir-pc*    (make-array +stk-block-max+ :element-type 'u32 :initial-element 0))

;; counters for benchmarking against interpreter baseline
(defparameter *stk-stat-blocks* 0)
(defparameter *stk-stat-ops*    0)
(defparameter *stk-stat-folded* 0)
(defparameter *stk-stat-hits*   0)
(defparameter *stk-stat-misses* 0)
(defparameter *stk-stat-bails*  0)

;; flat static block cache: maps (code-base, start-pc) -> entry offset (+code-full+ = empty)
(declaim (type (simple-array u64 (#.+stk-cache-cap+)) *stk-cache-cb*)
         (type (simple-array u32 (#.+stk-cache-cap+)) *stk-cache-pc* *stk-cache-entry* *stk-cache-nops*))
(defparameter *stk-cache-cb*    (make-array +stk-cache-cap+ :element-type 'u64 :initial-element 0))
(defparameter *stk-cache-pc*    (make-array +stk-cache-cap+ :element-type 'u32 :initial-element 0))
(defparameter *stk-cache-entry* (make-array +stk-cache-cap+ :element-type 'u32 :initial-element +code-full+))
(defparameter *stk-cache-nops*  (make-array +stk-cache-cap+ :element-type 'u32 :initial-element 0))

(defun stk-stats-reset ()
  "Zero all stack recompiler counters."
  (setq *stk-stat-blocks* 0
        *stk-stat-ops*    0
        *stk-stat-folded* 0
        *stk-stat-hits*   0
        *stk-stat-misses* 0
        *stk-stat-bails*  0)
  nil)

(defun stk-cache-reset ()
  "Invalidate all cached stack blocks."
  (let ((i 0))
    (declare (type u32 i))
    (loop while (< i +stk-cache-cap+) do
      (setf (aref *stk-cache-cb* i) 0
            (aref *stk-cache-pc* i) 0
            (aref *stk-cache-entry* i) +code-full+
            (aref *stk-cache-nops* i) 0)
      (incf i)))
  nil)

(defun stk-cache-hash (cb pc)
  (declare (type u64 cb) (type u32 pc))
  (logand (logxor (wrap 32 (ash cb -2)) (wrap 32 (* pc #x9E3779B1))) +stk-cache-mask+))

(defun stk-cache-lookup (cb pc)
  "Return cached native entry offset for (CB, PC), or +CODE-FULL+ on miss."
  (declare (type u64 cb) (type u32 pc))
  (let ((h (stk-cache-hash cb pc))
        (probes 0))
    (declare (type u32 h probes))
    (loop while (< probes 8) do
      (let ((idx (logand (+ h probes) +stk-cache-mask+)))
        (declare (type u32 idx))
        (when (= (aref *stk-cache-entry* idx) +code-full+)
          (setq *stk-stat-misses* (wrap 32 (+ *stk-stat-misses* 1)))
          (return-from stk-cache-lookup +code-full+))
        (when (and (= (aref *stk-cache-cb* idx) cb)
                   (= (aref *stk-cache-pc* idx) pc))
          (setq *stk-stat-hits* (wrap 32 (+ *stk-stat-hits* 1)))
          (return-from stk-cache-lookup (aref *stk-cache-entry* idx))))
      (incf probes))
    (setq *stk-stat-misses* (wrap 32 (+ *stk-stat-misses* 1)))
    +code-full+))

(defun stk-cache-put (cb pc entry nops)
  "Insert (CB, PC) -> (ENTRY, NOPS) into the static block cache."
  (declare (type u64 cb) (type u32 pc entry nops))
  (let* ((h (stk-cache-hash cb pc))
         (idx h)
         (probes 0))
    (declare (type u32 h idx probes))
    (loop while (< probes 8) do
      (let ((slot (logand (+ h probes) +stk-cache-mask+)))
        (declare (type u32 slot))
        (when (or (= (aref *stk-cache-entry* slot) +code-full+)
                  (and (= (aref *stk-cache-cb* slot) cb)
                       (= (aref *stk-cache-pc* slot) pc)))
          (setq idx slot)
          (return)))
      (incf probes))
    (setf (aref *stk-cache-cb* idx) cb
          (aref *stk-cache-pc* idx) pc
          (aref *stk-cache-entry* idx) entry
          (aref *stk-cache-nops* idx) nops)
    nil))

;;; ---- IR builder with symbolic SP tracking and constant folding ---------------------------------

(defun stk-ir-reset ()
  "Begin recording a new stack basic block."
  (setq *stk-ir-len* 0
        *stk-sp-delta* 0
        *stk-sp-min* 0
        *stk-sp-max* 0)
  nil)

(defun stk-ir-note-sp (d)
  (declare (type s32 d))
  (setq *stk-sp-delta* d)
  (when (< d *stk-sp-min*) (setq *stk-sp-min* d))
  (when (> d *stk-sp-max*) (setq *stk-sp-max* d))
  nil)

(defun stk-ir-sp-effect (op)
  "Net stack-pointer change of IR opcode OP."
  (declare (type u8 op))
  (cond ((or (= op +stk-op-push-const+) (= op +stk-op-dup+) (= op +stk-op-local-get+)) 1)
        ((or (= op +stk-op-pop+) (= op +stk-op-local-set+)
             (= op +stk-op-add-i32+) (= op +stk-op-sub-i32+) (= op +stk-op-mul-i32+)
             (= op +stk-op-and-i32+) (= op +stk-op-or-i32+) (= op +stk-op-xor-i32+)
             (= op +stk-op-shl-i32+) (= op +stk-op-shr-i32+) (= op +stk-op-ushr-i32+)
             (= op +stk-op-add-f64+) (= op +stk-op-sub-f64+) (= op +stk-op-mul-f64+) (= op +stk-op-div-f64+)
             (= op +stk-op-br-true+) (= op +stk-op-br-false+))
         -1)
        ((and (>= op +stk-op-br-eq-i32+) (<= op +stk-op-br-ge-i32+)) -2)
        (t 0)))

(defun stk-ir-fold-i32 (op a b)
  "Fold pure 32-bit binary integer op OP on constants A and B -> wrapped u32."
  (declare (type u8 op) (type u32 a b))
  (cond ((= op +stk-op-add-i32+)  (wrap 32 (+ (sext 32 a) (sext 32 b))))
        ((= op +stk-op-sub-i32+)  (wrap 32 (- (sext 32 a) (sext 32 b))))
        ((= op +stk-op-mul-i32+)  (wrap 32 (* (sext 32 a) (sext 32 b))))
        ((= op +stk-op-and-i32+)  (logand a b))
        ((= op +stk-op-or-i32+)   (logior a b))
        ((= op +stk-op-xor-i32+)  (logxor a b))
        ((= op +stk-op-shl-i32+)  (wrap 32 (ash a (logand b 31))))
        ((= op +stk-op-shr-i32+)  (wrap 32 (ash (sext 32 a) (- (logand b 31)))))
        ((= op +stk-op-ushr-i32+) (wrap 32 (ash a (- (logand b 31)))))
        (t 0)))

(defun stk-ir-binary-i32-p (op)
  (declare (type u8 op))
  (and (>= op +stk-op-add-i32+) (<= op +stk-op-ushr-i32+)))

(defun stk-ir-unary-i32-p (op)
  (declare (type u8 op))
  (and (>= op +stk-op-neg-i32+) (<= op +stk-op-dec-i32+)))

(defun stk-ir-binary-f64-p (op)
  (declare (type u8 op))
  (and (>= op +stk-op-add-f64+) (<= op +stk-op-div-f64+)))

(defun stk-ir-br-cmp-i32-p (op)
  (declare (type u8 op))
  (and (>= op +stk-op-br-eq-i32+) (<= op +stk-op-br-ge-i32+)))

(defun stk-ir-needs-rollback-p ()
  "1 if the current *STK-IR-* block contains both a guarded op and a local-set or swap, 0 otherwise."
  (let ((n *stk-ir-len*)
        (has-guard 0)
        (has-mut 0))
    (declare (type u32 n) (type u8 has-guard has-mut))
    (dotimes (k n)
      (let ((op (aref *stk-ir-op* k)))
        (declare (type u8 op))
        (cond ((or (= (b2i (stk-ir-binary-i32-p op)) 1)
                   (= (b2i (stk-ir-unary-i32-p op)) 1)
                   (= (b2i (stk-ir-binary-f64-p op)) 1)
                   (= op +stk-op-br-true+)
                   (= op +stk-op-br-false+)
                   (= (b2i (stk-ir-br-cmp-i32-p op)) 1))
               (setq has-guard 1))
              ((or (= op +stk-op-local-set+) (= op +stk-op-swap+))
               (setq has-mut 1)))))
    (if (and (/= has-guard 0) (/= has-mut 0)) 1 0)))

(declaim (type u8 *stk-tag-num*))
(defparameter *stk-tag-num* 255 "optional guest IEEE-754 f64 tag (255 = disabled)")

(defun stk-ir-emit (op tag imm pc lenb tag-int)
  "Append IR instruction OP to the current block, folding adjacent i32 constants
   and push-const+dup/pop pairs (relaxations: immutable bytecode/constants).
   Returns 1 if appended/folded, 0 if block buffer is full."
  (declare (type u8 op tag lenb tag-int) (type u64 imm) (type u32 pc))
  ;; Peephole-free algebraic constant folding on the last 1-2 recorded pushes:
  (let ((n *stk-ir-len*))
    (declare (type u32 n))
    ;; push-const followed by pop cancels cleanly
    (when (and (= op +stk-op-pop+) (> n 0)
               (= (aref *stk-ir-op* (- n 1)) +stk-op-push-const+))
      (setq *stk-ir-len* (- n 1)
            *stk-stat-folded* (wrap 32 (+ *stk-stat-folded* 1)))
      (stk-ir-note-sp (- *stk-sp-delta* 1))
      (return-from stk-ir-emit 1))
    ;; push-const followed by dup becomes two push-consts (zero stack read)
    (when (and (= op +stk-op-dup+) (> n 0) (< n +stk-block-max+)
               (= (aref *stk-ir-op* (- n 1)) +stk-op-push-const+))
      (let ((ptag (aref *stk-ir-tag* (- n 1)))
            (pimm (aref *stk-ir-imm* (- n 1))))
        (declare (type u8 ptag) (type u64 pimm))
        (setq *stk-stat-folded* (wrap 32 (+ *stk-stat-folded* 1)))
        (return-from stk-ir-emit (stk-ir-emit +stk-op-push-const+ ptag pimm pc lenb tag-int))))
    ;; push-const i32 followed by unary i32 op folds to one push-const
    (when (and (= (b2i (stk-ir-unary-i32-p op)) 1) (> n 0)
               (= (aref *stk-ir-op* (- n 1)) +stk-op-push-const+)
               (= (aref *stk-ir-tag* (- n 1)) tag-int))
      (let* ((a (wrap 32 (aref *stk-ir-imm* (- n 1))))
             (r (cond ((= op +stk-op-neg-i32+) (wrap 32 (- (sext 32 a))))
                      ((= op +stk-op-not-i32+) (wrap 32 (lognot a)))
                      ((= op +stk-op-inc-i32+) (wrap 32 (+ (sext 32 a) 1)))
                      (t (wrap 32 (- (sext 32 a) 1))))))
        (declare (type u32 a r))
        (setf (aref *stk-ir-imm* (- n 1)) (wrap 64 r)
              (aref *stk-ir-lenb* (- n 1)) (wrap 8 (+ (aref *stk-ir-lenb* (- n 1)) lenb)))
        (setq *stk-stat-folded* (wrap 32 (+ *stk-stat-folded* 1)))
        (return-from stk-ir-emit 1)))
    ;; two push-const i32 ops followed by binary i32 op fold to one push-const
    (when (and (= (b2i (stk-ir-binary-i32-p op)) 1) (>= n 2)
               (= (aref *stk-ir-op* (- n 2)) +stk-op-push-const+)
               (= (aref *stk-ir-op* (- n 1)) +stk-op-push-const+)
               (= (aref *stk-ir-tag* (- n 2)) tag-int)
               (= (aref *stk-ir-tag* (- n 1)) tag-int))
      (let* ((a (wrap 32 (aref *stk-ir-imm* (- n 2))))
             (b (wrap 32 (aref *stk-ir-imm* (- n 1))))
             (r (stk-ir-fold-i32 op a b)))
        (declare (type u32 a b r))
        (setf (aref *stk-ir-imm* (- n 2)) (wrap 64 r)
              (aref *stk-ir-lenb* (- n 2)) (wrap 8 (+ (aref *stk-ir-lenb* (- n 2))
                                                      (aref *stk-ir-lenb* (- n 1)) lenb))
              *stk-ir-len* (- n 1)
              *stk-stat-folded* (wrap 32 (+ *stk-stat-folded* 1)))
        (stk-ir-note-sp (- *stk-sp-delta* 1))
        (return-from stk-ir-emit 1)))
    ;; Normal append
    (when (>= n +stk-block-max+) (return-from stk-ir-emit 0))
    (setf (aref *stk-ir-op* n) op
          (aref *stk-ir-tag* n) tag
          (aref *stk-ir-lenb* n) lenb
          (aref *stk-ir-spoff* n) (sext 16 *stk-sp-delta*)
          (aref *stk-ir-imm* n) imm
          (aref *stk-ir-pc* n) pc)
    (setq *stk-ir-len* (+ n 1))
    (stk-ir-note-sp (+ *stk-sp-delta* (stk-ir-sp-effect op)))
    1))

;;; ---- reference IR executor (used by tests to verify folded blocks match interpreter) -----------

(defun stk-ir-exec-i32 (tags vals sp-in tag-int tag-bool locals-t locals-v)
  "Execute the current IR block against caller-owned TAGS/VALS/LOCALS arrays.
   Returns final SP (or -1 on tag-guard bailout)."
  (declare (type s32 sp-in) (type u8 tag-int tag-bool))
  (let ((sp sp-in)
        (i 0)
        (n *stk-ir-len*))
    (declare (type s32 sp) (type u32 i n))
    (loop while (< i n) do
      (let ((op (aref *stk-ir-op* i))
            (tg (aref *stk-ir-tag* i))
            (im (aref *stk-ir-imm* i)))
        (declare (type u8 op tg) (type u64 im))
        (cond
          ((= op +stk-op-nop+) nil)
          ((= op +stk-op-push-const+)
           (setf (aref tags sp) tg (aref vals sp) im)
           (incf sp))
          ((= op +stk-op-dup+)
           (when (< sp 1) (incf *stk-stat-bails*) (return-from stk-ir-exec-i32 -1))
           (setf (aref tags sp) (aref tags (- sp 1))
                 (aref vals sp) (aref vals (- sp 1)))
           (incf sp))
          ((= op +stk-op-pop+)
           (when (< sp 1) (incf *stk-stat-bails*) (return-from stk-ir-exec-i32 -1))
           (decf sp))
          ((= op +stk-op-swap+)
           (when (< sp 2) (incf *stk-stat-bails*) (return-from stk-ir-exec-i32 -1))
           (let ((t0 (aref tags (- sp 1))) (v0 (aref vals (- sp 1))))
             (setf (aref tags (- sp 1)) (aref tags (- sp 2))
                   (aref vals (- sp 1)) (aref vals (- sp 2))
                   (aref tags (- sp 2)) t0
                   (aref vals (- sp 2)) v0)))
          ((= op +stk-op-local-get+)
           (let ((li (wrap 32 im)))
             (setf (aref tags sp) (aref locals-t li)
                   (aref vals sp) (aref locals-v li))
             (incf sp)))
          ((= op +stk-op-local-set+)
           (when (< sp 1) (incf *stk-stat-bails*) (return-from stk-ir-exec-i32 -1))
           (decf sp)
           (let ((li (wrap 32 im)))
             (setf (aref locals-t li) (aref tags sp)
                   (aref locals-v li) (aref vals sp))))
          ((= (b2i (stk-ir-binary-i32-p op)) 1)
           (when (or (< sp 2)
                     (/= (aref tags (- sp 1)) tag-int)
                     (/= (aref tags (- sp 2)) tag-int))
             (incf *stk-stat-bails*)
             (return-from stk-ir-exec-i32 -1))
           (let ((a (wrap 32 (aref vals (- sp 2))))
                 (b (wrap 32 (aref vals (- sp 1)))))
             (decf sp)
             (setf (aref tags (- sp 1)) tag-int
                   (aref vals (- sp 1)) (wrap 64 (stk-ir-fold-i32 op a b)))))
          ((= (b2i (stk-ir-unary-i32-p op)) 1)
           (when (or (< sp 1) (/= (aref tags (- sp 1)) tag-int))
             (incf *stk-stat-bails*)
             (return-from stk-ir-exec-i32 -1))
           (let* ((a (wrap 32 (aref vals (- sp 1))))
                  (r (cond ((= op +stk-op-neg-i32+) (wrap 32 (- (sext 32 a))))
                           ((= op +stk-op-not-i32+) (wrap 32 (lognot a)))
                           ((= op +stk-op-inc-i32+) (wrap 32 (+ (sext 32 a) 1)))
                           (t (wrap 32 (- (sext 32 a) 1))))))
             (setf (aref tags (- sp 1)) tag-int
                   (aref vals (- sp 1)) (wrap 64 r))))
          ((or (= op +stk-op-br-true+) (= op +stk-op-br-false+))
           (when (< sp 1) (incf *stk-stat-bails*) (return-from stk-ir-exec-i32 -1))
           (decf sp)
           (when (or (and (= op +stk-op-br-true+) (/= (aref tags sp) tag-bool))
                     (and (= op +stk-op-br-false+) (/= (aref tags sp) tag-bool)))
             (incf *stk-stat-bails*)
             (return-from stk-ir-exec-i32 -1))
           (return-from stk-ir-exec-i32 sp))
          ((= (b2i (stk-ir-br-cmp-i32-p op)) 1)
           (when (< sp 2) (incf *stk-stat-bails*) (return-from stk-ir-exec-i32 -1))
           (setq sp (- sp 2))
           (when (or (/= (aref tags sp) tag-int)
                     (/= (aref tags (+ sp 1)) tag-int))
             (incf *stk-stat-bails*)
             (return-from stk-ir-exec-i32 -1))
           (return-from stk-ir-exec-i32 sp))
          ((or (= op +stk-op-branch+) (= op +stk-op-exit+))
           (return-from stk-ir-exec-i32 sp))
          (t
           (incf *stk-stat-bails*)
           (return-from stk-ir-exec-i32 -1))))
      (incf i))
    sp))

(defun stk-compile-block (cb pc tag-int tag-bool)
  "Lower the current *STK-IR-* block via the active CPU host's REC-STK-EMIT-BLOCK,
   commit it into the dual-mapped W^X code cache via HOST-CODE-COMMIT, and insert
   it into *STK-CACHE-*. Returns the cache entry offset, or +CODE-FULL+ on failure."
  (declare (type u64 cb) (type u32 pc) (type u8 tag-int tag-bool))
  (when (= *stk-ir-len* 0) (return-from stk-compile-block +code-full+))
  (let ((cached (stk-cache-lookup cb pc)))
    (declare (type u32 cached))
    (when (/= cached +code-full+)
      (return-from stk-compile-block cached)))
  (when (= (rec-stk-emit-block tag-int tag-bool) 0)
    (return-from stk-compile-block +code-full+))
  (let ((entry (host-code-commit *rec-code* *rec-pos*)))
    (declare (type u32 entry))
    (when (= entry +code-full+)
      (return-from stk-compile-block +code-full+))
    (stk-cache-put cb pc entry *stk-ir-len*)
    (setq *stk-stat-blocks* (wrap 32 (+ *stk-stat-blocks* 1)))
    entry))

(eval-when (:compile-toplevel :load-toplevel :execute)
  (export '(+stk-op-nop+ +stk-op-push-const+ +stk-op-dup+ +stk-op-pop+ +stk-op-swap+
            +stk-op-add-i32+ +stk-op-sub-i32+ +stk-op-mul-i32+ +stk-op-and-i32+
            +stk-op-or-i32+ +stk-op-xor-i32+ +stk-op-shl-i32+ +stk-op-shr-i32+
            +stk-op-ushr-i32+ +stk-op-neg-i32+ +stk-op-not-i32+ +stk-op-inc-i32+
            +stk-op-dec-i32+ +stk-op-local-get+ +stk-op-local-set+ +stk-op-branch+
            +stk-op-br-true+ +stk-op-br-false+ +stk-op-add-f64+ +stk-op-sub-f64+
            +stk-op-mul-f64+ +stk-op-div-f64+ +stk-op-to-i32+ +stk-op-exit+
            +stk-op-br-eq-i32+ +stk-op-br-ne-i32+ +stk-op-br-lt-i32+
            +stk-op-br-le-i32+ +stk-op-br-gt-i32+ +stk-op-br-ge-i32+
            +stk-block-max+ +stk-cache-cap+
            define-stack-guest find-stack-guest
            *stk-ir-len* *stk-sp-delta* *stk-sp-min* *stk-sp-max*
            *stk-ir-op* *stk-ir-tag* *stk-ir-lenb* *stk-ir-spoff* *stk-ir-imm* *stk-ir-pc*
            *stk-stat-blocks* *stk-stat-ops* *stk-stat-folded*
            *stk-stat-hits* *stk-stat-misses* *stk-stat-bails* *stk-tag-num*
            stk-stats-reset stk-cache-reset stk-cache-lookup stk-cache-put
            stk-ir-reset stk-ir-emit stk-ir-sp-effect stk-ir-fold-i32 stk-ir-exec-i32
            stk-ir-binary-i32-p stk-ir-unary-i32-p stk-ir-binary-f64-p stk-ir-br-cmp-i32-p
            stk-ir-needs-rollback-p
            stk-compile-block host-stk-run)))
