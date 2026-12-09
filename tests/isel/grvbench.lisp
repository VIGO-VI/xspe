;;;; grvbench.lisp - the run-time RVSDG's cost per node: a kernel's graph built, its dead nodes and uniform values found, many times.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; A detile-like block (an address from the global id and parameters, a load, shifts and masks, a store)
;;;; repeated 64 times a graph, with other constants each time so that most nodes are new; 2000 graphs.
;;;; Printed: the nodes made and found, the time per node made (construction, GRV-DEAD and GRV-UNIFORM),
;;;; against docs/meta.md's budget of 1 us a guest instruction for all the run-time passes.

(in-package :isel)

(defun grvbench-graph (seed)
  "one graph -> the nodes made"
  (declare (type u32 seed))
  (grv-reset)
  (let ((s (grv "state0" :imm 1)) (base (grv "param" :imm 0)) (pitch (grv "param" :imm 1))
        (gx (grv "add" (grv "mul" (grv "group-id" :imm 0) (grv "const" :imm 8)) (grv "local-id" :imm 0)))
        (gy (grv "add" (grv "mul" (grv "group-id" :imm 1) (grv "const" :imm 8)) (grv "local-id" :imm 1))))
    (declare (type u32 s base pitch gx gy))
    (dotimes (k 64)
      (let* ((c (wrap 32 (+ (* seed 977) (* k 131))))
             (x (grv "add" gx (grv "const" :imm (logand c 63))))
             (y (grv "add" gy (grv "const" :imm (logand (ash c -6) 63))))
             (tile (grv "add" (grv "shl" (grv "shr" x (grv "const" :imm 4)) (grv "const" :imm 8))
                        (grv "shl" (grv "and" y (grv "const" :imm 15)) (grv "const" :imm 4))))
             (src (grv "add" base (grv "shl" (grv "add" tile (grv "and" x (grv "const" :imm 15))) (grv "const" :imm 2))))
             (v (grv "load" s src :imm 1))
             (w (grv "or" (grv "and" v (grv "const" :imm c)) (grv "shr" v (grv "const" :imm 24))))
             (dst (grv "add" (grv "mul" y pitch) (grv "shl" x (grv "const" :imm 2)))))
        (declare (type u32 c x y tile src v w dst))
        (setq s (grv "store" s dst w :imm 2))))
    (grv-root s)
    (grv-dead)
    (grv-uniform)
    *grv-n*))

(define-entry main "main" ()
  (let ((t0 (host-dev-now-ns)) (made 0) (found 0))
    (declare (type u64 t0 made found))
    (dotimes (r 2000)
      (setq made (+ made (grvbench-graph r)) found (+ found *grv-cse*)))
    (let ((ns (- (host-dev-now-ns) t0)))
      (declare (type u64 ns))
      (host-write-string "grv: ")
      (host-write-udec made)
      (host-write-string " nodes made, ")
      (host-write-udec found)
      (host-write-string " found made, ")
      (host-write-udec (floor ns 1000000))
      (host-write-string " ms: ")
      (host-write-udec (floor ns made))
      (host-write-string " ns a node made (construction, dead nodes, uniformity)")
      (host-newline))))
