;;;; stkrec_a64.lisp - differential A64 execution test for src/rec/stkrec.lisp + emita64.lisp.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Compiles representative *STK-IR-* basic blocks to native leaf AAPCS64 functions via
;;;; STK-COMPILE-BLOCK (dual-mapped W^X HOST-CODE-COMMIT + host_icache_flush), runs them
;;;; via HOST-STK-RUN, and asserts bit-exact parity against STK-IR-EXEC-I32.

(in-package :rec)

(defparameter *sa-fail* 0)
(defparameter *sa-tags-ref* (make-array 65536 :element-type 'u8 :initial-element 0))
(defparameter *sa-vals-ref* (make-array 65536 :element-type 'u64 :initial-element 0))
(defparameter *sa-lt-ref*   (make-array 65536 :element-type 'u8 :initial-element 0))
(defparameter *sa-lv-ref*   (make-array 65536 :element-type 'u64 :initial-element 0))
(defparameter *sa-tags-nat* (make-array 65536 :element-type 'u8 :initial-element 0))
(defparameter *sa-vals-nat* (make-array 65536 :element-type 'u64 :initial-element 0))
(defparameter *sa-lt-nat*   (make-array 65536 :element-type 'u8 :initial-element 0))
(defparameter *sa-lv-nat*   (make-array 65536 :element-type 'u64 :initial-element 0))

(defun sa-reset-state (sp-in)
  (declare (type u32 sp-in) (ignore sp-in))
  (dotimes (i 64)
    (setf (aref *sa-tags-ref* i) 0 (aref *sa-vals-ref* i) 0
          (aref *sa-tags-nat* i) 0 (aref *sa-vals-nat* i) 0))
  (dotimes (i 16)
    (setf (aref *sa-lt-ref* i) 0 (aref *sa-lv-ref* i) 0
          (aref *sa-lt-nat* i) 0 (aref *sa-lv-nat* i) 0))
  nil)

(defun sa-seed-slot (idx tag val)
  (declare (type u32 idx) (type u8 tag) (type u64 val))
  (setf (aref *sa-tags-ref* idx) tag (aref *sa-vals-ref* idx) val
        (aref *sa-tags-nat* idx) tag (aref *sa-vals-nat* idx) val)
  nil)

(defun sa-seed-local (idx tag val)
  (declare (type u32 idx) (type u8 tag) (type u64 val))
  (setf (aref *sa-lt-ref* idx) tag (aref *sa-lv-ref* idx) val
        (aref *sa-lt-nat* idx) tag (aref *sa-lv-nat* idx) val)
  nil)

(defun sa-check-case (cb pc sp-in tag-int tag-bool)
  "Compile current *STK-IR-* block, execute natively and via reference IR, verify parity."
  (declare (type u64 cb) (type u32 pc sp-in) (type u8 tag-int tag-bool))
  (let* ((entry (stk-compile-block cb pc tag-int tag-bool))
         (sp-ref (stk-ir-exec-i32 *sa-tags-ref* *sa-vals-ref* (sext 32 sp-in)
                                  tag-int tag-bool *sa-lt-ref* *sa-lv-ref*))
         (sp-nat (if (= entry +code-full+)
                     #xFFFFFFFF
                     (host-stk-run entry *sa-tags-nat* *sa-vals-nat* sp-in
                                   *sa-lt-nat* *sa-lv-nat* 0))))
    (declare (type u32 entry sp-nat) (type s32 sp-ref))
    (when (= entry +code-full+)
      (setq *sa-fail* (+ *sa-fail* 1))
      (return-from sa-check-case 0))
    (let ((expect-sp (if (< sp-ref 0) #xFFFFFFFF (wrap 32 sp-ref))))
      (declare (type u32 expect-sp))
      (when (/= sp-nat expect-sp)
        (setq *sa-fail* (+ *sa-fail* 1))
        (return-from sa-check-case 0))
      (when (>= sp-ref 0)
        (dotimes (i (wrap 32 sp-ref))
          (when (or (/= (aref *sa-tags-nat* i) (aref *sa-tags-ref* i))
                    (/= (aref *sa-vals-nat* i) (aref *sa-vals-ref* i)))
            (setq *sa-fail* (+ *sa-fail* 1))
            (return-from sa-check-case 0)))
        (dotimes (i 16)
          (when (or (/= (aref *sa-lt-nat* i) (aref *sa-lt-ref* i))
                    (/= (aref *sa-lv-nat* i) (aref *sa-lv-ref* i)))
            (setq *sa-fail* (+ *sa-fail* 1))
            (return-from sa-check-case 0)))))
    1))

(defun run-stkrec-a64-diff ()
  (declare (values u32))
  (setq *sa-fail* 0)
  (stk-cache-reset)
  (stk-stats-reset)
  ;; 1. Constant-folded push + dup + mul
  (sa-reset-state 0)
  (stk-ir-reset)
  (stk-ir-emit +stk-op-push-const+ 8 7 0 2 8)
  (stk-ir-emit +stk-op-dup+        0 0 2 1 8)
  (stk-ir-emit +stk-op-mul-i32+    0 0 3 1 8)
  (sa-check-case #x1000 0 0 8 2)
  ;; 2. Locals round-trip + inc + swap + pop
  (sa-reset-state 0)
  (sa-seed-local 3 8 77)
  (stk-ir-reset)
  (stk-ir-emit +stk-op-local-get+  0  3 0 2 8)
  (stk-ir-emit +stk-op-inc-i32+    0  0 2 1 8)
  (stk-ir-emit +stk-op-local-set+  0  5 3 2 8)
  (stk-ir-emit +stk-op-push-const+ 8 10 5 2 8)
  (stk-ir-emit +stk-op-local-get+  0  5 7 2 8)
  (stk-ir-emit +stk-op-swap+       0  0 9 1 8)
  (stk-ir-emit +stk-op-sub-i32+    0  0 10 1 8)
  (sa-check-case #x1000 10 0 8 2)
  ;; 3. Guarded binary ops: int/int succeeds
  (let ((ops (make-array 9 :element-type 'u8 :initial-element 0)))
    (setf (aref ops 0) +stk-op-add-i32+
          (aref ops 1) +stk-op-sub-i32+
          (aref ops 2) +stk-op-mul-i32+
          (aref ops 3) +stk-op-and-i32+
          (aref ops 4) +stk-op-or-i32+
          (aref ops 5) +stk-op-xor-i32+
          (aref ops 6) +stk-op-shl-i32+
          (aref ops 7) +stk-op-shr-i32+
          (aref ops 8) +stk-op-ushr-i32+)
    (dotimes (k 9)
      (sa-reset-state 2)
      (sa-seed-slot 0 8 #xFFFFFFF0)
      (sa-seed-slot 1 8 3)
      (stk-ir-reset)
      (stk-ir-emit (aref ops k) 0 0 0 1 8)
      (sa-check-case #x2000 (wrap 32 (* k 4)) 2 8 2)))
  ;; 4. Guarded unary ops: neg/not/inc/dec
  (let ((uops (make-array 4 :element-type 'u8 :initial-element 0)))
    (setf (aref uops 0) +stk-op-neg-i32+
          (aref uops 1) +stk-op-not-i32+
          (aref uops 2) +stk-op-inc-i32+
          (aref uops 3) +stk-op-dec-i32+)
    (dotimes (k 4)
      (sa-reset-state 1)
      (sa-seed-slot 0 8 #x12345678)
      (stk-ir-reset)
      (stk-ir-emit (aref uops k) 0 0 0 1 8)
      (sa-check-case #x3000 (wrap 32 (* k 4)) 1 8 2)))
  ;; 5. Tag-guard bailout on non-int operand
  (sa-reset-state 2)
  (sa-seed-slot 0 5 #xDEAD)
  (sa-seed-slot 1 8 1)
  (stk-ir-reset)
  (stk-ir-emit +stk-op-add-i32+ 0 0 0 1 8)
  (sa-check-case #x4000 0 2 8 2)
  *sa-fail*)
