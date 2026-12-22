;;;; grvairgfx.lisp - grv graphs as AIR stages, evaluated (isel_grvairgfx) and validated (isel_grvairval).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; A vertex stage with attributes, a constant bank and Position + varying outputs; a fragment stage
;;;; that samples a 2D texture, keeps a colour in place and kills; a compute kernel over a storage
;;;; binding and the parameter bank; and one refusal. Each line: the stage, its bytes, an FNV-1a hash,
;;;; why it failed (0: it did not), its bounded functions, and what its interface uses.
;;;; tests/isa/air/val.cmake validates the modules when FILE-OUT-BYTES is loaded (isel_grvairval).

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
    (format t "~A: ~D bytes, hash ~8,'0X, why ~D (~D), bounded ~D, in ~X, out ~X, samplers ~X, kills ~D~%"
            name n (if (> n 0) (gavg-hash bytes n) 0) *grvair-why* *grvair-why-kind* *ga-approx*
            (sif-in-used f) (sif-out-used f) (sif-sampler-used f) (sif-kills f))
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
  (setq s (gag "output" s (gag "flt" a b) :imm 4))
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

;;; ---- a refusal: an input in a compute stage ------------------------------------------------------------

(grv-reset)
(let* ((s (gag "state0" :imm 0)) (x (gag "input" :imm 0)))
  (grv-root (gag "output" s x :imm 0)))
(shade-iface-reset *gavg-iface* (gfx-code shade-stage compute))
(gavg-report "refused" (grvair-compile))
