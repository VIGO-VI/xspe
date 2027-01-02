;;;; stkvm.lisp - Flash AVM2/AVM1 basic-block lifting onto the guest-neutral stack recompiler.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Loaded only when XSPE_MACHINE_STKREC is enabled and the active CPU host supplies
;;;; src/rec/emit<family>.lisp (src/rec/files.cmake). Contains no host-specific encodings
;;;; and no <guest><host> pair glue: all native emission flows through REC:STK-COMPILE-BLOCK
;;;; and REC:HOST-STK-RUN.

(in-package :sys.flash)

(rec:define-stack-guest avm2
  :tag-int isa.avm2:+t-int+
  :tag-bool isa.avm2:+t-bool+
  :sp-bits 16
  :pc-bits 32
  :locals-in-stack t)

(rec:define-stack-guest avm1
  :tag-int isa.avm1:+t-int+
  :tag-bool isa.avm1:+t-bool+
  :sp-bits 16
  :pc-bits 32
  :locals-in-stack nil)

(defconstant +avm2-blk-cap+ 32768)
(defconstant +avm2-blk-mask+ (- +avm2-blk-cap+ 1))
(defconstant +avm2-blk-empty+ #xFFFFFFFF)
(defconstant +avm2-blk-reject+ #xFFFFFFFE)

;; Block metadata keyed by (code-base, start-pc) matching rec:*stk-cache-* slot layout.
(declaim (type (simple-array u64 (#.+avm2-blk-cap+)) *avm2-blk-cb*)
         (type (simple-array u32 (#.+avm2-blk-cap+)) *avm2-blk-pc* *avm2-blk-endpc*
               *avm2-blk-target* *avm2-blk-insns* *avm2-blk-entry* *avm2-blk-maxloc*
               *avm2-blk-slot-hits* *avm2-blk-slot-bails*
               *avm2-blk-fall-slot* *avm2-blk-take-slot*)
         (type (simple-array s32 (#.+avm2-blk-cap+)) *avm2-blk-spmin* *avm2-blk-spmax*)
         (type (simple-array u8 (256)) *avm2-lift-lut*)
         (type u8 *avm2-lift-lut-ready*))

(defparameter *avm2-blk-cb*     (make-array +avm2-blk-cap+ :element-type 'u64 :initial-element 0))
(defparameter *avm2-blk-pc*     (make-array +avm2-blk-cap+ :element-type 'u32 :initial-element 0))
(defparameter *avm2-blk-endpc*  (make-array +avm2-blk-cap+ :element-type 'u32 :initial-element 0))
(defparameter *avm2-blk-target* (make-array +avm2-blk-cap+ :element-type 'u32 :initial-element 0))
(defparameter *avm2-blk-insns*  (make-array +avm2-blk-cap+ :element-type 'u32 :initial-element 0))
(defparameter *avm2-blk-entry*  (make-array +avm2-blk-cap+ :element-type 'u32 :initial-element +avm2-blk-empty+))
(defparameter *avm2-blk-maxloc* (make-array +avm2-blk-cap+ :element-type 'u32 :initial-element 0))
(defparameter *avm2-blk-spmin*  (make-array +avm2-blk-cap+ :element-type 's32 :initial-element 0))
(defparameter *avm2-blk-spmax*  (make-array +avm2-blk-cap+ :element-type 's32 :initial-element 0))
(defparameter *avm2-blk-slot-hits*  (make-array +avm2-blk-cap+ :element-type 'u32 :initial-element 0))
(defparameter *avm2-blk-slot-bails* (make-array +avm2-blk-cap+ :element-type 'u32 :initial-element 0))
(defparameter *avm2-blk-fall-slot*  (make-array +avm2-blk-cap+ :element-type 'u32 :initial-element +avm2-blk-empty+))
(defparameter *avm2-blk-take-slot*  (make-array +avm2-blk-cap+ :element-type 'u32 :initial-element +avm2-blk-empty+))
(defparameter *avm2-lift-lut*   (make-array 256 :element-type 'u8 :initial-element 0))
(defparameter *avm2-lift-lut-ready* 0)

(defparameter *avm2-blk-hits*   0)
(defparameter *avm2-blk-misses* 0)
(defparameter *avm2-blk-bails*  0)
(defparameter *avm2-blk-insns-run* 0)
(declaim (type u64 *avm2-blk-hits* *avm2-blk-misses* *avm2-blk-bails* *avm2-blk-insns-run*))

(defun avm2-lift-lut-init ()
  (dotimes (i 256)
    (setf (aref *avm2-lift-lut* i) (if (avm2-op-liftable-p (wrap 8 i)) 1 0)))
  (setq *avm2-lift-lut-ready* 1)
  nil)

(defun avm2-blk-reset ()
  (avm2-lift-lut-init)
  (dotimes (i +avm2-blk-cap+)
    (setf (aref *avm2-blk-cb* i) 0
          (aref *avm2-blk-pc* i) 0
          (aref *avm2-blk-endpc* i) 0
          (aref *avm2-blk-insns* i) 0
          (aref *avm2-blk-entry* i) +avm2-blk-empty+
          (aref *avm2-blk-maxloc* i) 0
          (aref *avm2-blk-spmin* i) 0
          (aref *avm2-blk-spmax* i) 0
          (aref *avm2-blk-slot-hits* i) 0
          (aref *avm2-blk-slot-bails* i) 0
          (aref *avm2-blk-fall-slot* i) +avm2-blk-empty+
          (aref *avm2-blk-take-slot* i) +avm2-blk-empty+))
  (setq *avm2-blk-hits* 0 *avm2-blk-misses* 0 *avm2-blk-bails* 0 *avm2-blk-insns-run* 0)
  nil)

(defun avm2-blk-hash (cb pc)
  (declare (type u64 cb) (type u32 pc))
  (logand (logxor (wrap 32 (ash cb -2)) (wrap 32 (* pc #x9E3779B1))) +avm2-blk-mask+))

(defun avm2-blk-slot (cb pc)
  (declare (type u64 cb) (type u32 pc))
  (let ((h (avm2-blk-hash cb pc))
        (probes 0))
    (declare (type u32 h probes))
    (loop while (< probes 8) do
      (let ((idx (logand (+ h probes) +avm2-blk-mask+)))
        (declare (type u32 idx))
        (when (and (= (aref *avm2-blk-cb* idx) cb)
                   (= (aref *avm2-blk-pc* idx) pc))
          (return-from avm2-blk-slot idx))
        (when (= (aref *avm2-blk-entry* idx) #xFFFFFFFF)
          (return-from avm2-blk-slot idx)))
      (incf probes))
    h))

(defun avm2-op-liftable-p (op)
  "Fast predicate: can an AVM2 opcode OP start or extend a native stkrec block?"
  (declare (type u8 op))
  (or (= op #x02) (= op #x09) (= op #x82) (= op #xEF) (= op #xF0) (= op #xF1)
      (= op #x10) (= op #x11) (= op #x12)
      (and (>= op #x13) (<= op #x18))
      (= op #x20) (= op #x21) (= op #x24) (= op #x25) (= op #x26) (= op #x27)
      (= op #x28) (= op #x29) (= op #x2A) (= op #x2B) (= op #x2D) (= op #x2E) (= op #x2F)
      (= op #x62) (= op #x63)
      (and (>= op #xD0) (<= op #xD7))
      (= op #x97) (and (>= op #xA0) (<= op #xA3)) (and (>= op #xA5) (<= op #xAA))
      (= op #xC0) (= op #xC1) (= op #xC2) (= op #xC3) (= op #xC4)
      (= op #xC5) (= op #xC6) (= op #xC7)))

(defun avm2-blk-lift (cpu start-pc)
  "Lift a straight-line pure stack/local/i32 AVM2 basic block starting at START-PC
   into REC:*STK-IR-* and compile it via REC:STK-COMPILE-BLOCK.
   Rollback-safety invariant: at most one guarded i32 op may appear after any
   non-trivial mutation, and no guarded op may run after a slot below entry SP
   or a local has been mutated."
  (declare (type isa.avm2:avm2 cpu) (type u32 start-pc))
  (let* ((cend (isa.avm2:avm2-cend cpu))
         (cb (wrap 64 (isa.avm2:avm2-abc cpu)))
         (pc start-pc)
         (ninsns 0)
         (maxloc 0)
         (mutated 0)
         (guarded 0)
         (swapped 0)
         (target-pc 0)
         (ok 1))
    (declare (type u32 cend pc ninsns maxloc target-pc) (type u64 cb) (type u8 mutated guarded swapped ok))
    (rec:stk-ir-reset)
    (with-isa (isa.avm2:avm2)
      (loop while (and (= ok 1) (< pc cend) (< ninsns 24)) do
        (let* ((op (mem 8 pc))
               (len (isa.avm2::avm2-insn-len-of pc op cend)))
          (declare (type u8 op) (type u32 len))
          (when (or (= len 0) (> (+ pc len) cend)) (return))
          (cond
            ((or (= op #x02) (= op #x09) (= op #x82) (= op #xEF) (= op #xF0) (= op #xF1)) ; nop/label/coerce_a/debug*
             (setq pc (+ pc len)) (incf ninsns))
            ((= op #x20) ; pushnull
             (if (= (rec:stk-ir-emit rec:+stk-op-push-const+ isa.avm2:+t-null+ 0 pc (wrap 8 len) isa.avm2:+t-int+) 0)
                 (return) (progn (setq pc (+ pc len)) (incf ninsns))))
            ((= op #x21) ; pushundefined
             (if (= (rec:stk-ir-emit rec:+stk-op-push-const+ isa.avm2:+t-undef+ 0 pc (wrap 8 len) isa.avm2:+t-int+) 0)
                 (return) (progn (setq pc (+ pc len)) (incf ninsns))))
            ((= op #x24) ; pushbyte (s8 -> wrapped u32 in u64 slot, matches avm2/stack.lisp)
             (let ((v (wrap 64 (wrap 32 (sext 8 (mem 8 (+ pc 1)))))))
               (if (= (rec:stk-ir-emit rec:+stk-op-push-const+ isa.avm2:+t-int+ v pc (wrap 8 len) isa.avm2:+t-int+) 0)
                   (return) (progn (setq pc (+ pc len)) (incf ninsns)))))
            ((= op #x25) ; pushshort (u30 sign-extended from 30 bits -> wrapped u32)
             (let ((v (wrap 64 (wrap 32 (sext 30 (lib:abc-u30-at (+ pc 1) cend))))))
               (if (= (rec:stk-ir-emit rec:+stk-op-push-const+ isa.avm2:+t-int+ v pc (wrap 8 len) isa.avm2:+t-int+) 0)
                   (return) (progn (setq pc (+ pc len)) (incf ninsns)))))
            ((= op #x2D) ; pushint (ABC int pool, immutable per constant pool)
             (let* ((idx (lib:abc-u30-at (+ pc 1) cend))
                    (abc (isa.avm2:avm2-abc cpu))
                    (v (if (and (/= abc 0) (< idx (mem-read 32 (+ abc lib:abc-ix-nint))))
                           (wrap 64 (mem-read 32 (+ (mem-read 32 (+ abc lib:abc-ix-ints)) (* 4 idx))))
                           0)))
               (if (= (rec:stk-ir-emit rec:+stk-op-push-const+ isa.avm2:+t-int+ v pc (wrap 8 len) isa.avm2:+t-int+) 0)
                   (return) (progn (setq pc (+ pc len)) (incf ninsns)))))
            ((= op #x2E) ; pushuint (ABC uint pool, immutable per constant pool)
             (let* ((idx (lib:abc-u30-at (+ pc 1) cend))
                    (abc (isa.avm2:avm2-abc cpu))
                    (v (if (and (/= abc 0) (< idx (mem-read 32 (+ abc lib:abc-ix-nuint))))
                           (wrap 64 (mem-read 32 (+ (mem-read 32 (+ abc lib:abc-ix-uints)) (* 4 idx))))
                           0)))
               (if (= (rec:stk-ir-emit rec:+stk-op-push-const+ isa.avm2:+t-uint+ v pc (wrap 8 len) isa.avm2:+t-int+) 0)
                   (return) (progn (setq pc (+ pc len)) (incf ninsns)))))
            ((= op #x2F) ; pushdouble (ABC double pool, immutable per constant pool)
             (let* ((idx (lib:abc-u30-at (+ pc 1) cend))
                    (abc (isa.avm2:avm2-abc cpu))
                    (v (if (and (/= abc 0) (< idx (mem-read 32 (+ abc lib:abc-ix-ndbl))))
                           (mem-read 64 (+ (mem-read 32 (+ abc lib:abc-ix-dbls)) (* 8 idx)))
                           #x7FF8000000000000)))
               (if (= (rec:stk-ir-emit rec:+stk-op-push-const+ isa.avm2:+t-num+ v pc (wrap 8 len) isa.avm2:+t-int+) 0)
                   (return) (progn (setq pc (+ pc len)) (incf ninsns)))))
            ((= op #x28) ; pushnan
             (if (= (rec:stk-ir-emit rec:+stk-op-push-const+ isa.avm2:+t-num+ #x7FF8000000000000 pc (wrap 8 len) isa.avm2:+t-int+) 0)
                 (return) (progn (setq pc (+ pc len)) (incf ninsns))))
            ((= op #x26) ; pushtrue
             (if (= (rec:stk-ir-emit rec:+stk-op-push-const+ isa.avm2:+t-bool+ 1 pc (wrap 8 len) isa.avm2:+t-int+) 0)
                 (return) (progn (setq pc (+ pc len)) (incf ninsns))))
            ((= op #x27) ; pushfalse
             (if (= (rec:stk-ir-emit rec:+stk-op-push-const+ isa.avm2:+t-bool+ 0 pc (wrap 8 len) isa.avm2:+t-int+) 0)
                 (return) (progn (setq pc (+ pc len)) (incf ninsns))))
            ((= op #x29) ; pop
             (if (= (rec:stk-ir-emit rec:+stk-op-pop+ 0 0 pc (wrap 8 len) isa.avm2:+t-int+) 0)
                 (return) (progn (setq pc (+ pc len)) (incf ninsns))))
            ((= op #x2A) ; dup
             (if (= (rec:stk-ir-emit rec:+stk-op-dup+ 0 0 pc (wrap 8 len) isa.avm2:+t-int+) 0)
                 (return) (progn (setq pc (+ pc len)) (incf ninsns))))
            ((= op #x2B) ; swap
             (if (or (/= guarded 0)
                     (= (rec:stk-ir-emit rec:+stk-op-swap+ 0 0 pc (wrap 8 len) isa.avm2:+t-int+) 0))
                 (return) (progn (setq swapped 1 mutated 1 pc (+ pc len)) (incf ninsns))))
            ((and (>= op #xD0) (<= op #xD3)) ; getlocal_0..3
             (let ((li (wrap 32 (- op #xD0))))
               (when (> (+ li 1) maxloc) (setq maxloc (+ li 1)))
               (if (= (rec:stk-ir-emit rec:+stk-op-local-get+ 0 (wrap 64 li) pc (wrap 8 len) isa.avm2:+t-int+) 0)
                   (return) (progn (setq pc (+ pc len)) (incf ninsns)))))
            ((= op #x62) ; getlocal u30
             (let ((li (lib:abc-u30-at (+ pc 1) cend)))
               (when (> (+ li 1) maxloc) (setq maxloc (+ li 1)))
               (if (= (rec:stk-ir-emit rec:+stk-op-local-get+ 0 (wrap 64 li) pc (wrap 8 len) isa.avm2:+t-int+) 0)
                   (return) (progn (setq pc (+ pc len)) (incf ninsns)))))
            ((and (>= op #xD4) (<= op #xD7)) ; setlocal_0..3
             (let ((li (wrap 32 (- op #xD4))))
               (when (> (+ li 1) maxloc) (setq maxloc (+ li 1)))
               (if (= (rec:stk-ir-emit rec:+stk-op-local-set+ 0 (wrap 64 li) pc (wrap 8 len) isa.avm2:+t-int+) 0)
                   (return) (progn (setq mutated 1 pc (+ pc len)) (incf ninsns)))))
            ((= op #x63) ; setlocal u30
             (let ((li (lib:abc-u30-at (+ pc 1) cend)))
               (when (> (+ li 1) maxloc) (setq maxloc (+ li 1)))
               (if (= (rec:stk-ir-emit rec:+stk-op-local-set+ 0 (wrap 64 li) pc (wrap 8 len) isa.avm2:+t-int+) 0)
                   (return) (progn (setq mutated 1 pc (+ pc len)) (incf ninsns)))))
            ((or (= op #xC2) (= op #xC3)) ; inclocal_i / declocal_i (safe with local rollback when sp-min >= 0)
             (when (or (/= swapped 0)
                       (< rec:*stk-sp-min* 0)
                       (> (+ rec:*stk-ir-len* 3) rec:+stk-block-max+))
               (return))
             (let ((li (lib:abc-u30-at (+ pc 1) cend))
                   (irop (if (= op #xC2) rec:+stk-op-inc-i32+ rec:+stk-op-dec-i32+)))
               (declare (type u32 li) (type u8 irop))
               (when (> (+ li 1) maxloc) (setq maxloc (+ li 1)))
               (rec:stk-ir-emit rec:+stk-op-local-get+ 0 (wrap 64 li) pc (wrap 8 len) isa.avm2:+t-int+)
               (rec:stk-ir-emit irop 0 0 pc 0 isa.avm2:+t-int+)
               (rec:stk-ir-emit rec:+stk-op-local-set+ 0 (wrap 64 li) pc 0 isa.avm2:+t-int+)
               (setq guarded 1 mutated 1 pc (+ pc len))
               (incf ninsns)))
            ;; Terminating branch ops (jump, iftrue, iffalse)
            ((= op #x10) ; jump s24
             (let ((tgt (wrap 32 (+ pc 4 (lib:abc-s24 (+ pc 1))))))
               (declare (type u32 tgt))
               (if (= (rec:stk-ir-emit rec:+stk-op-branch+ 0 (wrap 64 tgt) pc (wrap 8 len) isa.avm2:+t-int+) 0)
                   (return)
                   (progn (setq target-pc tgt pc (+ pc len)) (incf ninsns) (return)))))
            ((or (= op #x11) (= op #x12)) ; iftrue / iffalse s24 (guarded on tag-bool)
             (when (or (and (/= mutated 0) (or (/= swapped 0) (< rec:*stk-sp-min* 0)))
                       (and (/= guarded 0) (< rec:*stk-sp-min* 0))
                       (and (/= mutated 0) (< (- rec:*stk-sp-delta* 1) 0)))
               (return))
             (let ((tgt (wrap 32 (+ pc 4 (lib:abc-s24 (+ pc 1)))))
                   (irop (if (= op #x11) rec:+stk-op-br-true+ rec:+stk-op-br-false+)))
               (declare (type u32 tgt) (type u8 irop))
               (if (= (rec:stk-ir-emit irop 0 (wrap 64 tgt) pc (wrap 8 len) isa.avm2:+t-int+) 0)
                   (return)
                   (progn (setq target-pc tgt guarded 1 pc (+ pc len)) (incf ninsns) (return)))))
            ((and (>= op #x13) (<= op #x18)) ; ifeq/ifne/iflt/ifle/ifgt/ifge s24 (guarded i32)
             (when (or (and (/= mutated 0) (or (/= swapped 0) (< rec:*stk-sp-min* 0)))
                       (and (/= guarded 0) (< rec:*stk-sp-min* 0))
                       (and (/= mutated 0) (< (- rec:*stk-sp-delta* 2) 0)))
               (return))
             (let ((tgt (wrap 32 (+ pc 4 (lib:abc-s24 (+ pc 1)))))
                   (irop (cond ((= op #x13) rec:+stk-op-br-eq-i32+)
                               ((= op #x14) rec:+stk-op-br-ne-i32+)
                               ((= op #x15) rec:+stk-op-br-lt-i32+)
                               ((= op #x16) rec:+stk-op-br-le-i32+)
                               ((= op #x17) rec:+stk-op-br-gt-i32+)
                               (t           rec:+stk-op-br-ge-i32+))))
               (declare (type u32 tgt) (type u8 irop))
               (if (= (rec:stk-ir-emit irop 0 (wrap 64 tgt) pc (wrap 8 len) isa.avm2:+t-int+) 0)
                   (return)
                   (progn (setq target-pc tgt guarded 1 pc (+ pc len)) (incf ninsns) (return)))))
            ;; Guarded IEEE-754 f64 arithmetic: bails cleanly on any non-Number operand (e.g. String concat)
            ((and (>= op #xA0) (<= op #xA3))
             (when (or (/= swapped 0)
                       (and (or (/= mutated 0) (/= guarded 0))
                            (or (< rec:*stk-sp-min* 0) (< (- rec:*stk-sp-delta* 2) 0))))
               (return))
             (let ((irop (cond ((= op #xA0) rec:+stk-op-add-f64+)
                               ((= op #xA1) rec:+stk-op-sub-f64+)
                               ((= op #xA2) rec:+stk-op-mul-f64+)
                               (t           rec:+stk-op-div-f64+))))
               (declare (type u8 irop))
               (if (= (rec:stk-ir-emit irop 0 0 pc (wrap 8 len) isa.avm2:+t-int+) 0)
                   (return)
                   (progn (setq guarded 1 pc (+ pc len)) (incf ninsns)))))
            ;; Guarded i32 ops: safe after local-set/previous guard when no swap and sp-min >= 0
            ((or (= op #xC5) (= op #xC6) (= op #xC7)
                 (= op #xA8) (= op #xA9) (= op #xAA)
                 (= op #xA5) (= op #xA6) (= op #xA7)
                 (= op #xC4) (= op #x97) (= op #xC0) (= op #xC1))
             (let ((arity (if (or (= op #xC4) (= op #x97) (= op #xC0) (= op #xC1)) 1 2)))
               (declare (type (signed-byte 32) arity))
               (when (or (/= swapped 0)
                         (and (or (/= mutated 0) (/= guarded 0))
                              (or (< rec:*stk-sp-min* 0) (< (- rec:*stk-sp-delta* arity) 0))))
                 (return)))
             (let ((irop (cond ((= op #xC5) rec:+stk-op-add-i32+)
                               ((= op #xC6) rec:+stk-op-sub-i32+)
                               ((= op #xC7) rec:+stk-op-mul-i32+)
                               ((= op #xA8) rec:+stk-op-and-i32+)
                               ((= op #xA9) rec:+stk-op-or-i32+)
                               ((= op #xAA) rec:+stk-op-xor-i32+)
                               ((= op #xA5) rec:+stk-op-shl-i32+)
                               ((= op #xA6) rec:+stk-op-shr-i32+)
                               ((= op #xA7) rec:+stk-op-ushr-i32+)
                               ((= op #xC4) rec:+stk-op-neg-i32+)
                               ((= op #x97) rec:+stk-op-not-i32+)
                               ((= op #xC0) rec:+stk-op-inc-i32+)
                               (t           rec:+stk-op-dec-i32+))))
               (declare (type u8 irop))
               (if (= (rec:stk-ir-emit irop 0 0 pc (wrap 8 len) isa.avm2:+t-int+) 0)
                   (return)
                   (progn (setq guarded 1 pc (+ pc len)) (incf ninsns)))))
            (t (return))))))
    ;; Only compile multi-instruction blocks (single-op blocks have no dispatch win)
    (setq rec:*stk-tag-num* isa.avm2:+t-num+)
    (let ((slot (avm2-blk-slot cb start-pc))
          (entry (if (>= ninsns 2)
                     (rec:stk-compile-block cb start-pc isa.avm2:+t-int+ isa.avm2:+t-bool+)
                     #xFFFFFFFF)))
      (declare (type u32 slot entry))
      (setf (aref *avm2-blk-cb* slot) cb
            (aref *avm2-blk-pc* slot) start-pc
            (aref *avm2-blk-slot-hits* slot) 0
            (aref *avm2-blk-slot-bails* slot) 0
            (aref *avm2-blk-fall-slot* slot) +avm2-blk-empty+
            (aref *avm2-blk-take-slot* slot) +avm2-blk-empty+)
      (if (/= entry +avm2-blk-empty+)
          (progn
            (setf (aref *avm2-blk-endpc* slot) pc
                  (aref *avm2-blk-target* slot) target-pc
                  (aref *avm2-blk-insns* slot) ninsns
                  (aref *avm2-blk-maxloc* slot) maxloc
                  (aref *avm2-blk-spmin* slot) rec:*stk-sp-min*
                  (aref *avm2-blk-spmax* slot) rec:*stk-sp-max*
                  (aref *avm2-blk-entry* slot) entry)
            slot)
          (progn
            (setf (aref *avm2-blk-entry* slot) +avm2-blk-reject+)
            +avm2-blk-empty+)))))

(defun flash-avm2-run (cpu budget)
  "Run AVM2 CPU for up to BUDGET instructions, executing compiled native basic blocks
   from REC:HOST-STK-RUN where safe and falling back to ISA.AVM2:AVM2-STEP otherwise."
  (declare (type isa.avm2:avm2 cpu) (type u32 budget))
  (when (= *avm2-lift-lut-ready* 0) (avm2-lift-lut-init))
  (let ((done 0)
        (prev-slot +avm2-blk-empty+)
        (prev-taken 0)
        (prev-pc 0)
        (prev-cb 0)
        (tags (isa.avm2:avm2-tags cpu))
        (vals (isa.avm2:avm2-vals cpu)))
    (declare (type u32 done prev-slot prev-taken prev-pc) (type u64 prev-cb))
    (loop while (and (< done budget)
                     (= (isa.avm2:avm2-halt cpu) isa.avm2:+halt-run+)
                     (= (isa.avm2:avm2-exc cpu) 0)
                     (= *gch-want* 0))
          do
      (let* ((pc (isa.avm2:avm2-pc cpu))
             (cb (wrap 64 (isa.avm2:avm2-abc cpu)))
             (cend (isa.avm2:avm2-cend cpu))
             (ran 0))
        (declare (type u32 pc cend ran) (type u64 cb))
        (when (< pc cend)
          (let ((first-op (with-isa (isa.avm2:avm2) (mem 8 pc))))
            (declare (type u8 first-op))
            (when (/= (aref *avm2-lift-lut* first-op) 0)
              (let* ((h (avm2-blk-hash cb pc))
                     (slot h)
                     (matched (and (= (aref *avm2-blk-cb* h) cb)
                                   (= (aref *avm2-blk-pc* h) pc))))
                (declare (type u32 h slot))
                (unless matched
                  (setq slot (avm2-blk-slot cb pc)
                        matched (and (= (aref *avm2-blk-cb* slot) cb)
                                     (= (aref *avm2-blk-pc* slot) pc))))
                (let ((entry (if matched (aref *avm2-blk-entry* slot) +avm2-blk-empty+)))
                  (declare (type u32 entry))
                  (when (not matched)
                    (incf *avm2-blk-misses*)
                    (let ((first-len (isa.avm2::avm2-insn-len-of pc first-op cend)))
                      (declare (type u32 first-len))
                      (if (and (> first-len 0)
                               (< (+ pc first-len) cend)
                               (/= (aref *avm2-lift-lut* (with-isa (isa.avm2:avm2) (mem 8 (+ pc first-len)))) 0))
                          (let ((new-slot (avm2-blk-lift cpu pc)))
                            (declare (type u32 new-slot))
                            (when (/= new-slot +avm2-blk-empty+)
                              (setq slot new-slot
                                    entry (aref *avm2-blk-entry* new-slot))))
                          (setf (aref *avm2-blk-cb* slot) cb
                                (aref *avm2-blk-pc* slot) pc
                                (aref *avm2-blk-entry* slot) +avm2-blk-reject+
                                (aref *avm2-blk-fall-slot* slot) +avm2-blk-empty+
                                (aref *avm2-blk-take-slot* slot) +avm2-blk-empty+))))
                  (when (and (< entry +avm2-blk-reject+)
                             (/= prev-slot +avm2-blk-empty+)
                             (= prev-cb cb)
                             (= prev-pc pc))
                    (if (/= prev-taken 0)
                        (setf (aref *avm2-blk-take-slot* prev-slot) slot)
                        (setf (aref *avm2-blk-fall-slot* prev-slot) slot)))
                  (when (< entry +avm2-blk-reject+)
                    (let ((sp (wrap 32 (isa.avm2:avm2-sp cpu)))
                          (lp (wrap 32 (isa.avm2:avm2-lp cpu)))
                          (cur-slot slot)
                          (cur-entry entry)
                          (cur-pc pc)
                          (last-slot +avm2-blk-empty+)
                          (last-taken 0)
                          (chained 0))
                      (declare (type u32 sp lp cur-slot cur-entry cur-pc last-slot last-taken chained))
                      (loop
                        (let ((spmin (aref *avm2-blk-spmin* cur-slot))
                              (spmax (aref *avm2-blk-spmax* cur-slot))
                              (maxloc (aref *avm2-blk-maxloc* cur-slot)))
                          (declare (type s32 spmin spmax) (type u32 maxloc))
                          (unless (and (>= (+ (sext 32 sp) spmin) 0)
                                       (< (+ (sext 32 sp) spmax) 65536)
                                       (<= (+ lp maxloc) 65536))
                            (return)))
                        (let ((new-sp (rec:host-stk-run cur-entry tags vals sp tags vals lp)))
                          (declare (type u32 new-sp))
                          (if (/= new-sp #xFFFFFFFF)
                              (let* ((ni (aref *avm2-blk-insns* cur-slot))
                                     (taken (logand new-sp #x10000))
                                     (ret-sp (logand new-sp #xFFFF))
                                     (next-pc (if (/= taken 0)
                                                  (aref *avm2-blk-target* cur-slot)
                                                  (aref *avm2-blk-endpc* cur-slot)))
                                     (nslot (if (/= taken 0)
                                                (aref *avm2-blk-take-slot* cur-slot)
                                                (aref *avm2-blk-fall-slot* cur-slot))))
                                (declare (type u32 ni taken ret-sp next-pc nslot))
                                (setf (aref *avm2-blk-slot-hits* cur-slot)
                                      (wrap 32 (+ (aref *avm2-blk-slot-hits* cur-slot) 1)))
                                (incf *avm2-blk-hits*)
                                (setq *avm2-blk-insns-run* (+ *avm2-blk-insns-run* ni)
                                      done (+ done ni)
                                      sp ret-sp
                                      cur-pc next-pc
                                      last-slot cur-slot
                                      last-taken taken
                                      chained 1
                                      ran 1)
                                (if (and (< done budget)
                                         (< nslot +avm2-blk-cap+)
                                         (= (aref *avm2-blk-cb* nslot) cb)
                                         (= (aref *avm2-blk-pc* nslot) next-pc)
                                         (< (aref *avm2-blk-entry* nslot) +avm2-blk-reject+))
                                    (setq cur-slot nslot
                                          cur-entry (aref *avm2-blk-entry* nslot))
                                    (return)))
                              (let ((nb (wrap 32 (+ (aref *avm2-blk-slot-bails* cur-slot) 1)))
                                    (nh (aref *avm2-blk-slot-hits* cur-slot)))
                                (declare (type u32 nb nh))
                                (setf (aref *avm2-blk-slot-bails* cur-slot) nb)
                                (when (or (and (= nh 0) (>= nb 16))
                                          (and (>= nb 64) (> nb (* nh 4))))
                                  (setf (aref *avm2-blk-entry* cur-slot) +avm2-blk-reject+))
                                (incf *avm2-blk-bails*)
                                (setq last-slot +avm2-blk-empty+)
                                (return)))))
                      (when (/= chained 0)
                        (setq prev-slot last-slot
                              prev-taken last-taken
                              prev-pc cur-pc
                              prev-cb cb)
                        (setf (isa.avm2:avm2-sp cpu) (wrap 16 sp)
                              (isa.avm2:avm2-pc cpu) cur-pc
                              (isa.avm2:avm2-npc cpu) cur-pc)))))))))
        (when (= ran 0)
          (setq prev-slot +avm2-blk-empty+)
          (isa.avm2:avm2-step cpu)
          (incf done)
          (when (and (/= (isa.avm2:avm2-exc cpu) 0)
                     (= *gch-want* 0)
                     (not (and (> *mv-made* *mv-spare*) (= *gch-floor* 0))))
            (rt-handle-avm2 cpu)
            (when (/= *rt-stop* +rt-ok+)
              (return))))))
    done))

(defun avm1-op-liftable-p (op)
  "Fast predicate: can an AVM1 action code OP start or extend a native stkrec block?"
  (declare (type u8 op))
  (or (= op #x17) (= op #x4C) (= op #x4D)
      (and (>= op #x60) (<= op #x65))))

(defun avm1-blk-lift (cpu start-pc)
  "Lift a straight-line pure stack/bitwise AVM1 basic block starting at START-PC
   into REC:*STK-IR-* and compile it via REC:STK-COMPILE-BLOCK.
   Uses the same rollback-safety invariant as AVM2-BLK-LIFT."
  (declare (type isa.avm1:avm1 cpu) (type u32 start-pc))
  (let* ((cend (isa.avm1:avm1-cend cpu))
         (cb (logxor #xA100000000000000 (wrap 64 cend)))
         (pc start-pc)
         (ninsns 0)
         (mutated 0)
         (guarded 0))
    (declare (type u32 cend pc ninsns) (type u64 cb) (type u8 mutated guarded))
    (rec:stk-ir-reset)
    (with-isa (isa.avm1:avm1)
      (loop while (and (< pc cend) (< ninsns 24)) do
        (let ((op (mem 8 pc)))
          (declare (type u8 op))
          (cond
            ((= op #x17) ; action-pop
             (if (= (rec:stk-ir-emit rec:+stk-op-pop+ 0 0 pc 1 isa.avm1:+t-int+) 0)
                 (return) (progn (setq pc (+ pc 1)) (incf ninsns))))
            ((= op #x4C) ; action-push-duplicate
             (if (= (rec:stk-ir-emit rec:+stk-op-dup+ 0 0 pc 1 isa.avm1:+t-int+) 0)
                 (return) (progn (setq pc (+ pc 1)) (incf ninsns))))
            ((= op #x4D) ; action-stack-swap
             (if (or (/= guarded 0)
                     (= (rec:stk-ir-emit rec:+stk-op-swap+ 0 0 pc 1 isa.avm1:+t-int+) 0))
                 (return) (progn (setq mutated 1 pc (+ pc 1)) (incf ninsns))))
            ((and (>= op #x60) (<= op #x65)) ; bitwise i32 ops
             (when (or (/= mutated 0) (/= guarded 0)) (return))
             (let ((irop (cond ((= op #x60) rec:+stk-op-and-i32+)
                               ((= op #x61) rec:+stk-op-or-i32+)
                               ((= op #x62) rec:+stk-op-xor-i32+)
                               ((= op #x63) rec:+stk-op-shl-i32+)
                               ((= op #x64) rec:+stk-op-shr-i32+)
                               (t           rec:+stk-op-ushr-i32+))))
               (declare (type u8 irop))
               (if (= (rec:stk-ir-emit irop 0 0 pc 1 isa.avm1:+t-int+) 0)
                   (return)
                   (progn (setq guarded 1 pc (+ pc 1)) (incf ninsns)))))
            (t (return))))))
    (let ((slot (avm2-blk-slot cb start-pc))
          (entry (if (>= ninsns 2)
                     (rec:stk-compile-block cb start-pc isa.avm1:+t-int+ isa.avm1:+t-bool+)
                     #xFFFFFFFF)))
      (declare (type u32 slot entry))
      (when (/= entry #xFFFFFFFF)
        (setf (aref *avm2-blk-cb* slot) cb
              (aref *avm2-blk-pc* slot) start-pc
              (aref *avm2-blk-endpc* slot) pc
              (aref *avm2-blk-insns* slot) ninsns
              (aref *avm2-blk-maxloc* slot) 0
              (aref *avm2-blk-spmin* slot) rec:*stk-sp-min*
              (aref *avm2-blk-spmax* slot) rec:*stk-sp-max*
              (aref *avm2-blk-entry* slot) entry))
      (if (/= entry #xFFFFFFFF) slot #xFFFFFFFF))))

(defun rt-slice-stk (n)
  "Like RT-SLICE, dispatching AVM2 execution through FLASH-AVM2-RUN (native stkrec blocks)."
  (declare (type u32 n))
  (cond ((/= *rt-vm* +vm-avm2+) (rt-slice n))
        (t
         (let ((played 0)
               (spent 0)
               (going 1))
           (declare (type u32 played spent) (type u8 going))
           (when (or (/= (isa.avm2:avm2-halt *rt-avm2*) isa.avm2:+halt-run+) (= *rt-doc-done* 0))
             (setq played (movie-run))
             (let ((fps (ash (mem-read 32 (+ +rt-swfix+ swf-ix-fps)) -8)))
               (declare (type u32 fps))
               (setq *timer-clock* (wrap 32 (+ *timer-clock*
                                               (if (> fps 0) (floor 1000 fps) 33)))
                     *hle-ef-frame* 0)))
           (loop while (and (= going 1) (= *rt-stop* +rt-ok+) (< spent n)) do
             (setq going 0)
             (rt-gc-point *rt-avm2*)
             (let ((h (isa.avm2:avm2-halt *rt-avm2*)))
               (declare (type u8 h))
               (cond
                 ((= h isa.avm2:+halt-run+)
                  (let ((k (flash-avm2-run *rt-avm2* (- n spent))))
                    (declare (type u32 k))
                    (setq spent (+ spent k))
                    (when (/= (isa.avm2:avm2-exc *rt-avm2*) 0)
                      (rt-handle-avm2 *rt-avm2*))
                    (when (= *rt-stop* +rt-ok+)
                      (cond ((= (isa.avm2:avm2-halt *rt-avm2*) isa.avm2:+halt-run+)
                             (setq going 1))
                            ((= (isa.avm2:avm2-halt *rt-avm2*) isa.avm2:+halt-return+)
                             (when (= (rt-avm2-returned *rt-avm2*) 1)
                               (setq going 1)))
                            (t (vm2-report-uncaught *rt-avm2*)
                               (setq going 1))))))
                 ((= h isa.avm2:+halt-return+)
                  (when (= (rt-avm2-returned *rt-avm2*) 1)
                    (setq going 1)))
                 (t nil))))
           (if (and (= spent 0) (/= played 0)) 1 spent)))))

(eval-when (:compile-toplevel :load-toplevel :execute)
  (export '(rt-slice-stk flash-avm2-run avm2-blk-reset
            *avm2-blk-hits* *avm2-blk-misses* *avm2-blk-bails* *avm2-blk-insns-run*)))
