;;;; gcnlow.lisp - the GCN translator's opcode lowering and scalar walk as a kit has them, lowered to C (lower_gcngrv)
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; gcngrv.lisp holds the values, evaluated. Here each opcode of tests/isa/gcn/vectors.lisp runs in C on two of its
;;;; rows: the nodes GCNGRV-LANE makes fold to constants, GW-SALU runs the scalar ones, and an FNV-1a hash of every 16
;;;; opcodes' registers, SCC and EXEC is printed. Evaluated, (MAIN) prints the same.

(in-package :isel)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun gl-table ()
    "16 dwords a run: the opcode's index, its two words, S0 S1 S2 D EXEC (low, high), SCC, VCC, K"
    (loop for want in isa.gcn::*gcn-wants*
          for o = (find (first want) (isa.gcn::gcn-op-list) :key #'isa.gcn:gcno-name)
          append (loop for row in (rest (assoc (second want) isa.gcn::*gcn-rows*)) repeat 2
                       append (destructuring-bind (s0 &optional (s1 0) (s2 0) (d 0) (scc 0) (vcc 0) (exec 0) (k 0) lane) row
                                (declare (ignore lane))
                                (append (list (isa.gcn:gcno-index o))
                                        (multiple-value-list
                                         (gt-words (symbol-name (isa.gcn:gcno-format o)) (isa.gcn:gcno-opcode o) (ldb (byte 16 0) s1)))
                                        (loop for v in (list s0 s1 s2 d exec) append (list (ldb (byte 32 0) v) (ldb (byte 32 32) v)))
                                        (list scc vcc (ldb (byte 32 0) k))))))))

(defmacro define-gl-runs ()
  (let ((l (gl-table)))
    `(progn (defconstant +gl-runs+ ,(floor (length l) 16))
            (defparameter *gl-runs* (coerce ',l '(simple-array (unsigned-byte 32) (*))))
            (declaim (type (simple-array (unsigned-byte 32) (,(length l))) *gl-runs*)))))
(define-gl-runs)

(defparameter *gl-xl* (make-gcn-xl))
(defparameter *gl-walk* (make-gcn-walk))
(defparameter *gl-hash* 0)
(declaim (type u64 *gl-hash*))

(defun gl-mix (v)
  (declare (type u32 v))
  (setq *gl-hash* (wrap 64 (* (logxor *gl-hash* v) #x100000001B3)))
  nil)
(defun gl-node (x)
  "node X's value; a node that is no constant shows as 1 and its kind"
  (declare (type u32 x))
  (if (grv-const-p x) (gl-mix (grv-imm-of x)) (progn (gl-mix 1) (gl-mix (aref *grv-kind* x))))
  nil)

(defun gl-run (at)
  (declare (type u32 at))
  (macrolet ((r (i) `(aref *gl-runs* (+ at ,i))))
    (let ((x *gl-xl*) (w *gl-walk*) (op (sext 32 (r 0))) (lo (r 1)))
      (declare (type gcn-xl x) (type gcn-walk w) (type s32 op) (type u32 lo))
      (grv-reset)
      (setf (gx-lo x) lo (gx-hi x) (r 2) (gx-fmt x) (gcn-afmt lo) (gx-literal x) (r 15) (gx-isa x) +amd-gfx7+)
      (dotimes (i 2)
        (setf (aref *ag-sgpr* i) (ag-c (r (+ 3 i))) (aref *ag-vgpr* i) (ag-c (r (+ 3 i)))
              (aref *ag-sgpr* (+ 2 i)) (ag-c (r (+ 5 i))) (aref *ag-vgpr* (+ 2 i)) (ag-c (r (+ 5 i)))
              (aref *ag-vgpr* (+ 4 i)) (ag-c (r (+ 7 i)))
              (aref *ag-sgpr* (+ 4 i)) (ag-c (r (+ 9 i))) (aref *ag-vgpr* (+ 6 i)) (ag-c (r (+ 9 i)))
              (aref *ag-sgpr* (+ 20 i)) (ag-c 0)
              (aref *ag-sgpr* (+ 126 i)) (ag-c (- 1 i))))
      (setf (aref *ag-sgpr* 106) (ag-c (r 14)) (aref *ag-sgpr* 107) (ag-c 0))
      (setq *ag-scc* (ag-bconst (r 13)))
      (gl-mix (gcngrv-lane x op))
      (dotimes (i 2)
        (gl-node (aref *ag-sgpr* (+ 4 i))) (gl-node (aref *ag-vgpr* (+ 6 i))) (gl-node (aref *ag-sgpr* (+ 20 i)))
        (gl-node (aref *ag-sgpr* (+ 106 i))) (gl-node (aref *ag-sgpr* (+ 126 i))))
      (gl-node *ag-scc*)
      ;; the walk
      (setf (gw-scc w) (r 13) (aref (gw-sgpr w) 106) (r 14))
      (dotimes (i 2)
        (setf (aref (gw-sgpr w) i) (r (+ 3 i)) (aref (gw-sgpr w) (+ 2 i)) (r (+ 5 i))
              (aref (gw-sgpr w) (+ 4 i)) (r (+ 9 i)) (aref (gw-sgpr w) (+ 126 i)) (r (+ 11 i))))
      (gl-mix (gw-salu w op lo 0 2 0 4 (r 9) (r 10)))
      (dotimes (i 2) (gl-mix (aref (gw-sgpr w) (+ 4 i))) (gl-mix (aref (gw-sgpr w) (+ 126 i))))
      (gl-mix (gw-scc w))))
  nil)

(define-entry main "main" ()
  (setq *gl-hash* #xCBF29CE484222325)
  (dotimes (i +gl-runs+)
    (gl-run (* 16 i))
    (when (or (= (logand i 31) 31) (= i (- +gl-runs+ 1)))
      (host-write-dec i)
      (host-write-string " ")
      (host-write-hex *gl-hash* 16)
      (host-newline)))
  0)
