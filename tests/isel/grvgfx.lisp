;;;; grvgfx.lisp - grv graphs as AIR stages, evaluated (isel_grvgfx) and validated (isel_grvval).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; A vertex stage with attributes, a constant bank and Position + varying outputs; a fragment stage
;;;; that samples a 2D texture, keeps a colour in place and kills; a compute kernel over a storage
;;;; binding and the parameter bank; and one refusal. Each line: the stage, its bytes, an FNV-1a hash,
;;;; why it failed (0: it did not), its bounded functions, and what its interface uses.
;;;; tests/isa/air/val.cmake validates the modules when FILE-OUT-BYTES is loaded (isel_grvval).

(in-package :isel)

(defmacro gag (name &rest ops) `(grv ,name ,@ops))
(defmacro gagk (n) `(grv "const" :imm ,n))

(defvar *gavg-iface* (make-shade-iface))
(declaim (type shade-iface *gavg-iface*))

(defun gavg-hash (bytes n)
  (declare (type (simple-array (unsigned-byte 8) (*)) bytes) (type u32 n))
  (let ((h #x811C9DC5))
    (declare (type u32 h))
    (dotimes (i n h)
      (setq h (wrap 32 (* (logxor h (aref bytes i)) #x01000193))))))

(defun gavg-report (name n)
  "NAME's compiled library: its line, and under val.cmake its module."
  (declare (type string name) (type u32 n))
  (let ((bytes (isa.air:air-shader-mtlb-bytes *ga-sh*)) (f *gavg-iface*))
    (declare (type (simple-array (unsigned-byte 8) (*)) bytes) (type shade-iface f))
    (format t "~A: ~D bytes, hash ~8,'0X, why ~D (~A), bounded ~D, in ~X, out ~X, samplers ~X, kills ~D~%"
            name n (if (> n 0) (gavg-hash bytes n) 0) *grvair-why*
            (if (and (> *grvair-why-kind* 0) (<= *grvair-why-kind* (length (grv-kind-list))))
                (first (nth (- *grvair-why-kind* 1) (grv-kind-list)))
                *grvair-why-kind*)
            *ga-approx* (sif-in-used f) (sif-out-used f) (sif-sampler-used f) (sif-kills f))
    (when (and (> n 0) (fboundp 'file-out-bytes))
      (file-out-bytes (format nil "~A.metallib" name) bytes n))
    n))

(defun gavg-iface (stage)
  "the stage's interface, reset and emptied"
  (shade-iface-reset *gavg-iface* stage)
  *gavg-iface*)

;;; ---- a vertex stage: two attributes, a constant, Position and a varying ---------------------------------

(let ((f (gavg-iface (gfx-code shade-stage vertex))))
  (shade-iface-input f 0 (gfx-code shade-slot attribute) 0 0)
  (shade-iface-input f 1 (gfx-code shade-slot attribute) 1 0)
  (shade-iface-output f 0 (gfx-code shade-slot position) 0)
  (shade-iface-output f 1 (gfx-code shade-slot varying) 0)
  (setf (aref (sif-bank-size f) 0) 16))
(grv-reset)
(let* ((s (gag "state0" :imm 0))
       (a (gag "input" :imm 0)) (b (gag "input" :imm 4))
       (cb (gag "cbank" (gagk 0) :imm 0))
       (x (gag "fadd" (gag "fmul" a cb) b)))
  (setq s (gag "output" s x :imm 0))
  (setq s (gag "output" s (gag "select" (gag "flt" a b) (gagk (fconst :f32 1.0)) (gagk 0)) :imm 4))
  (grv-root s))
(gavg-report "vertex" (grvair-compile-iface *gavg-iface*))

;;; ---- a fragment stage: a texture sample, a kill, the colour kept in place -------------------------------

(let ((f (gavg-iface (gfx-code shade-stage fragment))))
  (shade-iface-input f 0 (gfx-code shade-slot frag-coord) 0 0)
  (shade-iface-input f 1 (gfx-code shade-slot varying) 0 (gfx-code shade-interp smooth))
  (shade-iface-output f 0 (gfx-code shade-slot color) 0)
  (setf (aref (sif-bank-size f) 0) 16))
(grv-reset)
(let* ((s (gag "state0" :imm 0))
       (u (gag "input" :imm 4)) (v (gag "input" :imm 5)) (z (gagk 0)))
  (grv-stage 0 u) (grv-stage 1 v) (grv-stage 2 z) (grv-stage 3 z)
  (let ((si (grv-sample 0 (gfx-code shade-dim dim-2d) (gfx-code shade-lod implicit) 0 4)))
    (setq s (gag "kill" s (gag "flt" u (gagk #x3F000000))))
    (setq s (gag "output" s (grv-out si 0 +grv-u32+) :imm 0))
    (grv-root s)))
(gavg-report "fragment" (grvair-compile-iface *gavg-iface*))

;;; ---- a fragment stage: cube with gradients, a 2D shadow compare, a 2D bias ---------------------------------

(let ((f (gavg-iface (gfx-code shade-stage fragment))))
  (shade-iface-input f 0 (gfx-code shade-slot frag-coord) 0 0)
  (shade-iface-input f 1 (gfx-code shade-slot varying) 0 (gfx-code shade-interp smooth))
  (shade-iface-output f 0 (gfx-code shade-slot color) 0)
  (shade-iface-output f 1 (gfx-code shade-slot color) 1)
  (setf (aref (sif-bank-size f) 0) 16))
(grv-reset)
(let* ((s (gag "state0" :imm 0))
       (x (gag "input" :imm 4)) (y (gag "input" :imm 5)) (z (gag "input" :imm 6)) (w (gag "input" :imm 7)))
  (dotimes (i 4) (grv-stage i (aref (vector x y z w) i)))
  (dotimes (i 4) (grv-stage (+ i 4) (aref (vector w z y x) i)))
  (dotimes (i 4) (grv-stage (+ i 8) (aref (vector y x w z) i)))
  ;; one unit is one texture: of one shape
  (let* ((cube (grv-sample 0 (gfx-code shade-dim dim-cube) (gfx-code shade-lod gradient) 0 10))
         (cmp (grv-sample 1 (gfx-code shade-dim dim-2d) (gfx-code shade-lod implicit) +shade-sample-shadow+ 4))
         (bias (grv-sample 2 (gfx-code shade-dim dim-2d) (gfx-code shade-lod bias) 0 5))
         (r (gag "fadd" (grv-out cube 0 +grv-u32+) (grv-out cmp 1 +grv-u32+)))
         (g (gag "fadd" (grv-out cube 1 +grv-u32+) (grv-out bias 2 +grv-u32+))))
    (setq s (gag "output" s r :imm 0))
    (setq s (gag "output" s g :imm 4))
    (grv-root s)))
(gavg-report "fragment-samples" (grvair-compile-iface *gavg-iface*))

;;; ---- a compute kernel: the parameter bank, a storage binding, the group and local ids -------------------

(grv-reset)
(let* ((s (gag "state0" :imm 0))
       (lx (gag "local-id" :imm 0))
       (gx (gag "group-id" :imm 0))
       (p (gag "param" :imm 0))
       (addr (gag "shl" lx (gagk 2)))
       (v (gag "load" s addr :imm 0)))
  (setq s (gag "store" s addr (gag "add" (gag "add" v lx) (gag "add" gx p)) :imm 0))
  (grv-root s))
(shade-iface-reset *gavg-iface* (gfx-code shade-stage compute))
(gavg-report "compute" (grvair-compile))

;;; ---- a compute kernel by its interface: threadgroup memory, storage images and a texture ------------------

(defun gavg-kernel (fmt)
  "a kernel that writes and reads threadgroup memory, samples unit 1, reads image 0 and writes image 1, or image 0
   itself where FMT is not 0, that format's"
  (grv-reset)
  (let* ((s (gag "state0" :imm 0))
         (lx (gag "local-id" :imm 0)) (ly (gag "local-id" :imm 1)) (gz (gag "group-id" :imm 2))
         (at (gag "shl" (gag "add" lx (gag "shl" ly (gagk 2))) (gagk 2))))
    (setq s (gag "lds-store" s at gz))
    (grv-stage 0 s)
    (setq s (grv-out (grv-barrier 1) 0 +grv-state+))
    (let* ((v (gag "lds-load" s (gag "xor" at (gagk 4))))
           (u (gag "u2f" lx))
           (ld (grv-node (grv-kind "image-load4") +grv-tuple+ (logior 0 (ash (max fmt 1) 8)) s lx ly 3))
           (si (progn (grv-stage 0 u) (grv-stage 1 u) (grv-stage 2 u) (grv-stage 3 u)
                      (grv-sample 1 (gfx-code shade-dim dim-2d) (gfx-code shade-lod implicit) 0 4))))
      (grv-stage 0 s) (grv-stage 1 lx) (grv-stage 2 ly)
      (dotimes (c 4) (grv-stage (+ 3 c) (gag "fadd" (grv-out ld c +grv-u32+) (grv-out si c +grv-u32+))))
      (setq s (grv-make-n (grv-kind "image-store4") +grv-state+ (logior (if (= fmt 0) 1 0) (ash (max fmt 1) 8)) 7))
      (grv-root (gag "store" s at v :imm 0)))))

(gavg-iface (gfx-code shade-stage compute))
(gavg-kernel 0)
(gavg-report "compute-images" (grvair-compile-iface *gavg-iface* :lds-dwords 64))
(gavg-iface (gfx-code shade-stage compute))
(gavg-kernel 4)
(gavg-report "compute-image-rw" (grvair-compile-iface *gavg-iface* :lds-dwords 64))
;; Metal has no read_write texture of RGBA8Snorm, and a kernel without threadgroup memory cannot use it
(gavg-iface (gfx-code shade-stage compute))
(gavg-kernel 5)
(gavg-report "refused-snorm-rw" (grvair-compile-iface *gavg-iface* :lds-dwords 64))
(gavg-iface (gfx-code shade-stage compute))
(gavg-kernel 0)
(gavg-report "refused-lds" (grvair-compile-iface *gavg-iface*))

;;; ---- a vertex stage that fetches its own data: the vertex's id and the data buffer ------------------------

(let ((f (gavg-iface (gfx-code shade-stage vertex))))
  (shade-iface-input f 31 (gfx-code shade-slot vertex-id) 0 0)
  (shade-iface-output f 0 (gfx-code shade-slot position) 0))
(defun gavg-fetch (both)
  (grv-reset)
  (let* ((s (gag "state0" :imm 0)) (at (gag "shl" (gag "input" :imm 124) (gagk 2))) (v (gag "load" s at :imm 0)))
    (grv-root (gag "output" s (if both (gag "add" v (gag "load" s at :imm 2)) v) :imm 0))))
(gavg-fetch nil)
(gavg-report "vertex-fetch" (grvair-compile-iface *gavg-iface*))
(gavg-fetch t)
(gavg-report "refused-two-buffers" (grvair-compile-iface *gavg-iface*))

;;; ---- a refusal: an input in a compute stage ------------------------------------------------------------

(grv-reset)
(let* ((s (gag "state0" :imm 0)) (x (gag "input" :imm 0)))
  (grv-root (gag "output" s x :imm 0)))
(shade-iface-reset *gavg-iface* (gfx-code shade-stage compute))
(gavg-report "refused" (grvair-compile))

;;; ---- a refusal: a predicate as an output, which is a dword -----------------------------------------------

(shade-iface-input (gavg-iface (gfx-code shade-stage vertex)) 0 (gfx-code shade-slot attribute) 0 0)
(shade-iface-output *gavg-iface* 0 (gfx-code shade-slot position) 0)
(grv-reset)
(let* ((s (gag "state0" :imm 0)) (a (gag "input" :imm 0)))
  (grv-root (gag "output" s (gag "flt" a (gag "input" :imm 1)) :imm 0)))
(gavg-report "refused-predicate" (grvair-compile-iface *gavg-iface*))
