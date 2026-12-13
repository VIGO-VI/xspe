;;;; mtlprog.lisp - live Apple GPU test: a translated fragment draws the triangle (Metal program path).
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :present)

(defun mtlprog-put-vertex (off x y z w r g b a)
  (declare (type u32 off x y z w r g b a))
  (host-mtlp-put32 off x)
  (host-mtlp-put32 (wrap 32 (+ off 4)) y)
  (host-mtlp-put32 (wrap 32 (+ off 8)) z)
  (host-mtlp-put32 (wrap 32 (+ off 12)) w)
  (host-mtlp-put32 (wrap 32 (+ off 16)) r)
  (host-mtlp-put32 (wrap 32 (+ off 20)) g)
  (host-mtlp-put32 (wrap 32 (+ off 24)) b)
  (host-mtlp-put32 (wrap 32 (+ off 28)) a)
  0)

(defun mtlprog-vs (sh)
  "a vertex that writes the clip position to the varying, loaded through the program path"
  (declare (type isa.air:air-shader sh))
  (let ((iface *mtl-air-iface*))
    (shade-iface-reset iface (gfx-code shade-stage vertex))
    (shade-iface-input iface 0 (gfx-code shade-slot attribute) 0 (gfx-code shade-interp smooth))
    (shade-iface-input iface 1 (gfx-code shade-slot attribute) 1 (gfx-code shade-interp smooth))
    (setf (sif-in-used iface) #b11)
    (shade-iface-output iface 0 (gfx-code shade-slot position) 0)
    (shade-iface-output iface 1 (gfx-code shade-slot varying) 0)
    (setf (sif-out-used iface) #b11)
    (ais-begin-vertex sh iface)
    (ais-out sh 0 (ais-in sh 0))
    (ais-out sh 1 (isa.air::ais-const-v4f32 sh 0 #x3F800000 0 #x3F800000))))

(declaim (type core:gfx *mtlprog-gfx*))
(defvar *mtlprog-gfx* (make-gfx))

(define-entry main "main" ()
  (let ((rc (present-open 64 64 2)))
    (declare (type s32 rc))
    (when (< rc 0)
      (host-write-string "FAIL: present-open") (host-newline)
      (return-from main 1))
    (let* ((p *present*)
           (g *mtlprog-gfx*)
           (fmt (mtl-value MTLPixelFormatRGBA8Unorm)))
      (present-frame p)
      (let ((vb-off (present-align p)))
        (declare (type u32 vb-off))
        (mtlprog-put-vertex vb-off #xBF000000 #xBF000000 #x00000000 #x3F800000 #x3F800000 #x00000000 #x00000000 #x3F800000)
        (mtlprog-put-vertex (wrap 32 (+ vb-off 32)) #x3F000000 #xBF000000 #x00000000 #x3F800000 #x3F800000 #x00000000 #x00000000 #x3F800000)
        (mtlprog-put-vertex (wrap 32 (+ vb-off 64)) #x00000000 #x3F000000 #x00000000 #x3F800000 #x3F800000 #x00000000 #x00000000 #x3F800000)
        (setf (pr-upload p) (wrap 32 (+ vb-off 96)))
        (setf (gfx-ref g color-target count) 1
              (gfx-ref g pass width) 64
              (gfx-ref g pass height) 64
              (gfx-ref g attachment 0 address) #x10000000
              (gfx-ref g color-target 0 format) fmt
              (gfx-ref g blend 0 write-enable) 1
              (gfx-ref g blend 0 write-mask) #xF
              (gfx-ref g viewport count) 1
              (gfx-ref g viewport 0 x) 0.0
              (gfx-ref g viewport 0 y) 0.0
              (gfx-ref g viewport 0 width) 64.0
              (gfx-ref g viewport 0 height) 64.0
              (gfx-ref g viewport 0 min-depth) 0.0
              (gfx-ref g viewport 0 max-depth) 1.0
              (gfx-ref g scissor count) 1
              (gfx-ref g scissor 0 x) 0
              (gfx-ref g scissor 0 y) 0
              (gfx-ref g scissor 0 width) 64
              (gfx-ref g scissor 0 height) 64
              (gfx-ref g primitive topology) (gfx-code topology triangle-list)
              (gfx-ref g raster cull-mode) (gfx-code cull-mode none)
              (gfx-ref g raster front-face) (gfx-code front-face counter-clockwise)
              (gfx-ref g raster polygon-mode-front) (gfx-code polygon-mode fill)
              (gfx-ref g raster depth-clip) 1
              (gfx-ref g vertex-binding count) 1
              (gfx-ref g vertex-binding 0 stride) 32
              (gfx-ref g vertex-binding 0 input-rate) (gfx-code input-rate vertex)
              (gfx-ref g vertex-binding 0 divisor) 1
              (gfx-ref g vertex-buffer 0 buffer) (+ (pr-upload-buffer p) vb-off)
              (gfx-ref g vertex-attribute 0 enable) 1
              (gfx-ref g vertex-attribute 0 binding) 0
              (gfx-ref g vertex-attribute 0 format) (texfmt-code core::test-vtx-f32x4-le)
              (gfx-ref g vertex-attribute 0 offset) 0
              (gfx-ref g vertex-attribute 1 enable) 1
              (gfx-ref g vertex-attribute 1 binding) 0
              (gfx-ref g vertex-attribute 1 format) (texfmt-code core::test-vtx-f32x4-le)
              (gfx-ref g vertex-attribute 1 offset) 16
              (gfx-ref g clear aspects) 1
              (gfx-ref g clear attachment) 0
              (gfx-ref g clear write-mask) #xF
              (gfx-ref g clear r) 0.0
              (gfx-ref g clear g) 0.0
              (gfx-ref g clear b) 0.5
              (gfx-ref g clear a) 1.0
              (gfx-ref g clear x) 0
              (gfx-ref g clear y) 0
              (gfx-ref g clear width) 64
              (gfx-ref g clear height) 64)
        (present-clear p g)
        (let* ((sh *mtl-air-shader*)
               (fn 0))
          (declare (type u64 fn))
          (mtlprog-vs sh)
          (setq fn (present-mtl-program *present-arena* (pr-device p) (gfx-code shade-stage vertex) sh))
          (when (= fn 0)
            (host-write-string "FAIL: present-mtl-program") (host-newline)
            (present-close)
            (return-from main 1))
          (setf (gfx-ref g program (gfx-code shade-stage vertex) identity) fn)
          (present-draw p g 3 1 0 0 0 0 0 0 0 0)
          (let ((img (present-target p #x10000000 64 64 fmt)))
            (present-frame-end p img))
          (let ((bg (host-mtlp-pixel 2 2))
                (tri (host-mtlp-pixel 32 32)))
            (declare (type u32 bg tri))
            (if (= (present-picture 16 16) 1)
                (progn
                  (dotimes (i 256) (present-picture-put i #xFF00FF00))
                  (present-show))
                (progn
                  (host-write-string "FAIL: present-picture") (host-newline)
                  (present-close)
                  (return-from main 1)))
            (let ((pic (host-mtlp-pixel 4 4)))
              (declare (type u32 pic))
              (host-write-string "bg=#x") (host-write-hex bg 8)
              (host-write-string " tri=#x") (host-write-hex tri 8)
              (host-write-string " pic=#x") (host-write-hex pic 8)
              (host-newline)
              (present-close)
              (when (or (/= bg #x000080FF) (/= tri #x00FF00FF) (/= pic #x00FF00FF))
                (host-write-string "FAIL: pixel mismatch") (host-newline)
                (return-from main 1))))))))
  0)
