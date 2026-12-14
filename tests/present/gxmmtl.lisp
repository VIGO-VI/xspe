;;;; gxmmtl.lisp - a GXM draw through Metal: one point, one pixel (gxm_mtl_draw).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The two programs are tests/sys/vita/gxm.s's: its four-word vertex program, which writes
;;;; (0,0,0,1) to the OUT bank from the fetched attributes (zero here), and its flat fragment, whose
;;;; four literals put (1.0, 0.502, 0.251, 1.0) in PA0..PA3, which the export reads. One point at
;;;; the centre of a blue target is one pixel of that colour, and that pixel is the evidence that a
;;;; Vita draw reaches the Metal device through the pair.

(in-package :present)

(defun gxm-put32 (at v)
  (declare (type u32 at v))
  (mem-write 32 at v :le)
  nil)

(defun gxm-put64 (at v)
  (declare (type u32 at) (type (unsigned-byte 64) v))
  (mem-write 64 at v :le)
  nil)

(defvar *gxm-gfx* (make-gfx) "the draw's state, made when the file loads: a struct is not made at run time")

(defun gxm-header (at fragment)
  "a GXP header at AT: four instructions at AT+152 (the +64 field is 88), the parameter and
   varyings blocks at AT+80, the fragment flag as FRAGMENT says"
  (declare (type u32 at fragment))
  (dotimes (i 20) (gxm-put32 (+ at (* 4 i)) 0))
  (gxm-put32 at #x00505847)
  (gxm-put32 (+ at 20) fragment)
  (gxm-put32 (+ at 40) 40)
  (gxm-put32 (+ at 44) 36)
  (gxm-put32 (+ at 60) 4)
  (gxm-put32 (+ at 64) 88))

(define-entry main "main" ()
  (let ((rc (present-open 64 64 2)))
    (declare (type s32 rc))
    (when (< rc 0)
      (host-write-string "FAIL: present-open") (host-newline)
      (return-from main 1))
    (let* ((p *present*)
           (g *gxm-gfx*)
           (fmt (mtl-value MTLPixelFormatRGBA8Unorm))
           (v #x1000) (f #x1200))
      (declare (type gfx g) (type u32 v f))
      (gxm-header v 0)
      (gxm-header f 1)
      ;; the vertex program: vmov o0.xy, pa0.xy; o2.x, #0; o3.x, #1; o4.xy, pa4.xy
      (gxm-put64 (+ v 152) #x3800052183000000)
      (gxm-put64 (+ v 160) #x3802052181040000)
      (gxm-put64 (+ v 168) #x3802052182040040)
      (gxm-put64 (+ v 176) #x3800052183080080)
      ;; the fragment program: limm pa0..pa3, the flat colour
      (gxm-put64 (+ f 152) #xFC20F1C200000000)
      (gxm-put64 (+ f 160) #xFC20F18200208081)
      (gxm-put64 (+ f 168) #xFC20F14200408081)
      (gxm-put64 (+ f 176) #xFC20F1C200600000)
      (let ((gfx g))
        (declare (type gfx gfx))
        (setf (gfx-ref gfx pass width) 64 (gfx-ref gfx pass height) 64
              (gfx-ref gfx color-target count) 1
              (gfx-ref gfx color-target 0 format) fmt
              (gfx-ref gfx attachment 0 address) #x20000000
              (gfx-ref gfx draw count) 1
              (gfx-ref gfx primitive topology) (gfx-code topology point-list)
              (gfx-ref gfx blend 0 write-enable) 1
              (gfx-ref gfx blend 0 write-mask) #xF
              (gfx-ref gfx viewport count) 1
              (gfx-ref gfx viewport 0 x) 0.0 (gfx-ref gfx viewport 0 y) 0.0
              (gfx-ref gfx viewport 0 width) 64.0 (gfx-ref gfx viewport 0 height) 64.0
              (gfx-ref gfx viewport 0 min-depth) 0.0 (gfx-ref gfx viewport 0 max-depth) 1.0
              (gfx-ref gfx scissor count) 1
              (gfx-ref gfx scissor 0 x) 0 (gfx-ref gfx scissor 0 y) 0
              (gfx-ref gfx scissor 0 width) 64 (gfx-ref gfx scissor 0 height) 64
              (gfx-ref gfx raster cull-mode) (gfx-code cull-mode none)
              (gfx-ref gfx raster front-face) (gfx-code front-face counter-clockwise)
              (gfx-ref gfx raster polygon-mode-front) (gfx-code polygon-mode fill)
              (gfx-ref gfx raster depth-clip) 1
              (gfx-ref gfx clear aspects) 1
              (gfx-ref gfx clear attachment) 0
              (gfx-ref gfx clear write-mask) #xF
              (gfx-ref gfx clear r) 0.0 (gfx-ref gfx clear g) 0.0
              (gfx-ref gfx clear b) 1.0 (gfx-ref gfx clear a) 1.0
              (gfx-ref gfx clear x) 0 (gfx-ref gfx clear y) 0
              (gfx-ref gfx clear width) 64 (gfx-ref gfx clear height) 64)
        (present-frame p)
        (present-clear p gfx)
        (gxmmtl:gxmmtl-draw p gfx v f 1)
        (let ((img (present-target p #x20000000 64 64 fmt)))
          (present-frame-end p img)))
      (let ((n 0) (px 0) (py 0) (bg 0) (found 0))
        (declare (type u32 n px py bg found))
        (dotimes (y 64)
          (dotimes (x 64)
            (let ((c (host-mtlp-pixel x y)))
              (declare (type u32 c))
              (when (/= c #x0000FFFF)
                (when (= found 0) (setq px x py y found c))
                (setq n (+ n 1))))))
        (setq bg (host-mtlp-pixel 0 0))
        (host-write-string "gxm drawn=") (host-write-udec gxmpair:*vita-draws*)
        (host-write-string " skips=") (host-write-udec gxmpair:*vita-skips*)
        (host-write-string " made=") (host-write-udec gxmpair:*vita-made*)
        (host-write-string " odd=") (host-write-udec n)
        (host-write-string " at=") (host-write-udec px) (host-write-string ",") (host-write-udec py)
        (host-write-string " px=#x") (host-write-hex found 8)
        (host-write-string " bg=#x") (host-write-hex bg 8)
        (host-newline)
        (present-close)
        (unless (and (= gxmpair:*vita-draws* 1) (= gxmpair:*vita-skips* 0)
                     (= gxmpair:*vita-made* 2) (= n 1) (= found #xFF8040FF)
                     (= bg #x0000FFFF))
          (host-write-string "FAIL: the draw did not reach one pixel") (host-newline)
          (return-from main 1))))
  0))
