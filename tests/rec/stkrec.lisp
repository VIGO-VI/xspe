;;;; stkrec.lisp - tests for src/rec/stkrec.lisp (guest-neutral stack/bytecode IR, folding, guards, cache).
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :rec)

(defparameter *t-fail* 0)

(defun check (name ok)
  (unless ok
    (incf *t-fail*)
    (format t "FAIL: ~A~%" name)))

;; 1. Constant folding: (push 10; push 32; add_i) -> 1 push_const 42
(let ((tags (make-array 16 :element-type 'u8  :initial-element 0))
      (vals (make-array 16 :element-type 'u64 :initial-element 0))
      (lt   (make-array 8  :element-type 'u8  :initial-element 0))
      (lv   (make-array 8  :element-type 'u64 :initial-element 0)))
  (stk-stats-reset)
  (stk-ir-reset)
  (stk-ir-emit +stk-op-push-const+ 8 10 0 2 8)
  (stk-ir-emit +stk-op-push-const+ 8 32 2 2 8)
  (stk-ir-emit +stk-op-add-i32+    0  0 4 1 8)
  (check "fold-add-len" (= *stk-ir-len* 1))
  (check "fold-add-sp"  (= *stk-sp-delta* 1))
  (let ((sp (stk-ir-exec-i32 tags vals 0 8 2 lt lv)))
    (check "fold-add-exec-sp"  (= sp 1))
    (check "fold-add-exec-tag" (= (aref tags 0) 8))
    (check "fold-add-exec-val" (= (aref vals 0) 42)))

  ;; 2. push + dup + mul_i -> 1 push_const 49
  (stk-ir-reset)
  (stk-ir-emit +stk-op-push-const+ 8 7 0 2 8)
  (stk-ir-emit +stk-op-dup+        0 0 2 1 8)
  (stk-ir-emit +stk-op-mul-i32+    0 0 3 1 8)
  (check "fold-sq-len" (= *stk-ir-len* 1))
  (check "fold-sq-val" (= (aref *stk-ir-imm* 0) 49))

  ;; 3. push + pop cancels to 0 instructions
  (stk-ir-reset)
  (stk-ir-emit +stk-op-push-const+ 8 99 0 2 8)
  (stk-ir-emit +stk-op-pop+        0  0 2 1 8)
  (check "fold-pop-len" (= *stk-ir-len* 0))
  (check "fold-pop-sp"  (= *stk-sp-delta* 0))

  ;; 4. Guarded runtime fast path: two ints on stack succeed, object tag bails (-1)
  (stk-ir-reset)
  (stk-ir-emit +stk-op-add-i32+ 0 0 0 1 8)
  (setf (aref tags 0) 8 (aref vals 0) 100
        (aref tags 1) 8 (aref vals 1) 23)
  (check "guard-int-ok" (= (stk-ir-exec-i32 tags vals 2 8 2 lt lv) 1))
  (check "guard-int-val" (= (aref vals 0) 123))
  (setf (aref tags 0) 5 (aref vals 0) #xDEAD
        (aref tags 1) 8 (aref vals 1) 1)
  (check "guard-obj-bail" (= (stk-ir-exec-i32 tags vals 2 8 2 lt lv) -1))
  (check "guard-bail-counted" (= *stk-stat-bails* 1))

  ;; 5. Static block cache hit/miss/reset
  (stk-cache-reset)
  (check "cache-miss" (= (stk-cache-lookup #x1000 4) +code-full+))
  (stk-cache-put #x1000 4 #x40 5)
  (check "cache-hit"  (= (stk-cache-lookup #x1000 4) #x40))
  (check "cache-other-miss" (= (stk-cache-lookup #x1000 8) +code-full+))
  (stk-cache-reset)
  (check "cache-reset-miss" (= (stk-cache-lookup #x1000 4) +code-full+))

  ;; 6. Declarative guest registration without naming any ISA in stkrec.lisp
  (define-stack-guest test-guest :tag-int 8 :tag-num 3 :tag-bool 2 :max-block 64)
  (check "guest-reg" (eql (getf (find-stack-guest 'test-guest) :tag-int) 8))

  ;; 7. Locals round-trip
  (stk-ir-reset)
  (stk-ir-emit +stk-op-push-const+ 8 77 0 2 8)
  (stk-ir-emit +stk-op-local-set+  0  3 2 1 8)
  (stk-ir-emit +stk-op-local-get+  0  3 3 1 8)
  (stk-ir-emit +stk-op-inc-i32+    0  0 4 1 8)
  (let ((sp (stk-ir-exec-i32 tags vals 0 8 2 lt lv)))
    (check "locals-sp"  (= sp 1))
    (check "locals-val" (= (aref vals 0) 78))
    (check "locals-kept" (= (aref lv 3) 77))))

(if (= *t-fail* 0)
    (format t "stkrec: PASS (folded ~D, bails ~D, hits ~D, misses ~D)~%"
            *stk-stat-folded* *stk-stat-bails* *stk-stat-hits* *stk-stat-misses*)
    (progn
      (format t "stkrec: FAIL (~D)~%" *t-fail*)
      (error "stkrec failed")))
