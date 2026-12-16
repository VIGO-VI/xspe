;;;; gxmmtl.lisp - a GXM draw through Metal: one point, one pixel (gxm_mtl_draw).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The programs are tests/sys/vita/gxm.s's: its four-word vertex program, which writes
;;;; (0,0,0,1) to the OUT bank from the fetched attributes (zero here); its flat fragment, whose
;;;; four literals put (1.0, 0.502, 0.251, 1.0) in PA0..PA3, which the export reads; and its
;;;; colour-reading fragment (gxp_fc, flags 0x81), which starts with the pixel's colour in the OUT
;;;; bank and writes it to PA0..PA3 with red and blue swapped. A point at the centre of a blue
;;;; target is drawn twice: the first draw is one pixel of the flat colour, the second fetches
;;;; that pixel's colour and swaps it, so the pixel is the evidence that a Vita draw with
;;;; programmable blending reaches the Metal device through the pair.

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

(defun gxm-header (at flags)
  "a GXP header at AT: four instructions at AT+152 (the +64 field is 88), the parameter and
   varyings blocks at AT+80, and the flags word as FLAGS says (bit 0 fragment, bit 7 colour read)"
  (declare (type u32 at flags))
  (dotimes (i 20) (gxm-put32 (+ at (* 4 i)) 0))
  (gxm-put32 at #x00505847)
  (gxm-put32 (+ at 20) flags)
  (gxm-put32 (+ at 40) 40)
  (gxm-put32 (+ at 44) 36)
  (gxm-put32 (+ at 60) 4)
  (gxm-put32 (+ at 64) 88))

(defun gxm-tex-header (at)
  "a fragment GXP at AT of three instructions: two literals in PA0 and PA1 and a 2D texture
   sample of unit 0 through its dependent sampler in SA2, its sampler table and container 19"
  (declare (type u32 at))
  (dotimes (i 72) (gxm-put32 (+ at (* 4 i)) 0))
  (gxm-put32 at #x00505847)
  (gxm-put32 (+ at 20) 1)                  ; fragment
  (gxm-put32 (+ at 36) 1)                  ; one parameter
  (gxm-put32 (+ at 40) 112)                ; its offset: AT + 152
  (gxm-put32 (+ at 44) 124)                ; varyings at AT + 168
  (gxm-put32 (+ at 60) 3)                  ; three instructions
  (gxm-put32 (+ at 64) 136)                ; code at AT + 200
  (gxm-put32 (+ at 128) 1)                 ; one dependent sampler
  (gxm-put32 (+ at 132) 64)                ; at AT + 196
  (gxm-put32 (+ at 144) 1)                 ; one container
  (gxm-put32 (+ at 148) 40)                ; at AT + 188
  ;; the sampler parameter: category 2, four components, unit 0, name "tex" at AT + 224
  (gxm-put32 (+ at 152) 72)
  (gxm-put32 (+ at 156) #x0402)
  (gxm-put32 (+ at 160) 1)
  (gxm-put32 (+ at 164) 0)
  ;; container 19: base SA0; dependent sampler: texture 0 in SA2
  (gxm-put32 (+ at 188) #x00000013)
  (gxm-put32 (+ at 192) 0)
  (gxm-put32 (+ at 196) #x00020000)
  ;; limm pa0 = 0.3125, limm pa1 = 0.4375, smp.2d.f32 pa0, pa0.xy, sa2
  (gxm-put64 (+ at 200) #xFC20F15200000000)
  (gxm-put64 (+ at 208) #xFC20F17200200000)
  (gxm-put64 (+ at 216) #xE000C484C0000080)
  (gxm-put32 (+ at 224) #x00786574))

(define-entry main "main" ()
  (let ((rc (present-open 64 64 2)))
    (declare (type s32 rc))
    (when (< rc 0)
      (host-write-string "FAIL: present-open") (host-newline)
      (return-from main 1))
    (let* ((p *present*)
           (g *gxm-gfx*)
           (fmt (mtl-value MTLPixelFormatRGBA8Unorm))
           (v #x1000) (f #x1200) (fc #x1400) (fv #x1600) (ft #x1800))
      (declare (type gfx g) (type u32 v f fc fv ft))
      (gxm-header v 0)
      (gxm-header f 1)
      (gxm-tex-header ft)
      ;; the 8 x 8 U8U8U8U8 swizzled texture at #x6000: texel (2, 3) is (0x20, 0x40, 0x60, 0xFF),
      ;; every other texel (0x10, 0x20, 0x30, 0xFF)
      (dotimes (y 8)
        (dotimes (x 8)
          (gxm-put32 (+ #x6000 (* (isa.gxm:gxm-swizzle-index x y 8 8) 4))
                     (if (and (= x 2) (= y 3)) #xFF604020 #xFF302010))))
      ;; the VLDST fragment loads the four PA words from guest memory at #x4000 through the data buffer
      (gxm-header fv 1)
      (gxm-put32 (+ fv 60) 2)
      (gxm-put64 (+ fv 152) #xFC20000000004000)
      (gxm-put64 (+ fv 160) #xE8233080A0000000)
      (gxm-put32 #x4000 #x3F800000)
      (gxm-put32 #x4004 #x3F008081)
      (gxm-put32 #x4008 #x3E808081)
      (gxm-put32 #x400C #x3F800000)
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
      ;; the colour-reading fragment (gxp_fc, flags 0x81): vmov pa0.x, o2.x; pa0.y, o0.y;
      ;; pa2.x, o0.x; pa2.y, o2.y, so PA0..PA3 is the fetched colour with red and blue swapped
      (gxm-header fc #x81)
      (gxm-put64 (+ fc 152) #x3800052241000040)
      (gxm-put64 (+ fc 160) #x3800052242000000)
      (gxm-put64 (+ fc 168) #x3800052241040000)
      (gxm-put64 (+ fc 176) #x3800052242040040)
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
        ;; unit 0: the 8 x 8 U8U8U8U8 swizzled texture, its channels as ABGR and nearest sampling
        (setf (gfx-ref gfx texture 0 enable) 1
              (gfx-ref gfx texture 0 kind) (gfx-code texture-kind d2)
              (gfx-ref gfx texture 0 format) #x1500C
              (gfx-ref gfx texture 0 address) #x6000
              (gfx-ref gfx texture 0 layout) (gfx-code texture-layout morton-yx)
              (gfx-ref gfx texture 0 pitch) 32
              (gfx-ref gfx texture 0 width) 8 (gfx-ref gfx texture 0 height) 8
              (gfx-ref gfx texture 0 depth) 1 (gfx-ref gfx texture 0 levels) 1
              (gfx-ref gfx texture 0 swizzle-r) (gfx-code component-swizzle r)
              (gfx-ref gfx texture 0 swizzle-g) (gfx-code component-swizzle g)
              (gfx-ref gfx texture 0 swizzle-b) (gfx-code component-swizzle b)
              (gfx-ref gfx texture 0 swizzle-a) (gfx-code component-swizzle a)
              (gfx-ref gfx texture 0 srgb) 0
              (gfx-ref gfx texture 0 unnormalized) 0
              (gfx-ref gfx texture 0 tile-mode) isa.gxm:+gxm-class-plain+
              (gfx-ref gfx sampler 0 address-u) (gfx-code address-mode repeat)
              (gfx-ref gfx sampler 0 address-v) (gfx-code address-mode repeat)
              (gfx-ref gfx sampler 0 address-w) (gfx-code address-mode clamp-to-edge)
              (gfx-ref gfx sampler 0 min-filter) (gfx-code filter nearest)
              (gfx-ref gfx sampler 0 mag-filter) (gfx-code filter nearest)
              (gfx-ref gfx sampler 0 mipmap-mode) (gfx-code mipmap-mode none)
              (gfx-ref gfx sampler 0 lod-bias) 0.0
              (gfx-ref gfx sampler 0 min-lod) 0.0 (gfx-ref gfx sampler 0 max-lod) 0.0
              (gfx-ref gfx sampler 0 anisotropy) 1.0
              (gfx-ref gfx sampler 0 compare-enable) 0
              (gfx-ref gfx sampler 0 border-r) 0.0 (gfx-ref gfx sampler 0 border-g) 0.0
              (gfx-ref gfx sampler 0 border-b) 0.0 (gfx-ref gfx sampler 0 border-a) 0.0)
        (present-frame p)
        (present-clear p gfx)
        (gxmmtl:gxmmtl-draw p gfx v f 1)
        (gxmmtl:gxmmtl-draw p gfx v fc 1)
        (gxmmtl:gxmmtl-draw p gfx v fv 1)
        (gxmmtl:gxmmtl-draw p gfx v ft 1)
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
        (unless (and (= gxmpair:*vita-draws* 4) (= gxmpair:*vita-skips* 0)
                     (= gxmpair:*vita-made* 8) (= n 1) (= found #x204060FF)
                     (= bg #x0000FFFF))
          (host-write-string "FAIL: the draw did not reach one pixel") (host-newline)
          (return-from main 1))))
  0))
