;;;; pm4mtl.lisp - the PM4 -> Metal pair's draw: a GCN program, one point, one pixel (pm4_mtl_draw).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The guest's vertex program writes (0,0,0,1) from inline constants, so the
;;;; draw needs no vertex input, no constant buffer and no user SGPR; its
;;;; fragment program writes red to MRT0. One point at the centre of a blue
;;;; 64x64 target is one red pixel, and that pixel is the evidence that a PS4
;;;; draw reaches the Metal device through the pair, not merely that a module
;;;; was built.
;;;;
;;;; The encoders are the PS4 tests' own (tests/sys/ps4/asm.lisp: VOP1, EXP,
;;;; S_ENDPGM from AMD's Sea Islands guide, chapter 13), repeated here because
;;;; that file is the PS4 machine's package and this is a presenter test.

(in-package :present)

(defvar *pm4-at* 0 "the cursor the encoders write through")

(defun pm4-put (w)
  (declare (type u32 w))
  (mem-write 32 *pm4-at* w :le)
  (setq *pm4-at* (+ *pm4-at* 4))
  nil)

(defun pm4-vop1 (op vdst src0)
  "VOP1: OP, destination VDST, 9-bit source SRC0 (128 zero, 242 one, 255 a literal)"
  (declare (type u32 op vdst src0))
  (pm4-put (logior (ash #x3F 25) (ash vdst 17) (ash op 9) src0)))

(defun pm4-vop2 (op vdst src0 vsrc1)
  "VOP2: OP, destination VDST, sources SRC0 and VSRC1"
  (declare (type u32 op vdst src0 vsrc1))
  (pm4-put (logior (ash op 25) (ash vdst 17) (ash vsrc1 9) src0)))

(defun pm4-exp4 (tgt v0 v1 v2 v3 done)
  "EXP: four VGPRs to export target TGT (12 pos0, 0 mrt0), DONE 1 ends the shader"
  (declare (type u32 tgt v0 v1 v2 v3 done))
  (pm4-put (logior (ash #x3E 26) (ash 1 12) (ash done 11) (ash tgt 4) #xF))
  (pm4-put (logior v0 (ash v1 8) (ash v2 16) (ash v3 24))))

(defun pm4-endpgm ()
  (pm4-put #xBF810000))

(defun pm4-write-vs (at)
  "v0..v3 = (0,0,0,1): the zero bits of a vector AND, and 1.0's bits (242) of a vector OR; exp
   pos0; endpgm. Integer vector ops, because the cover this slice has is integer"
  (declare (type u32 at))
  (setq *pm4-at* at)
  (pm4-vop2 27 0 128 128) (pm4-vop2 27 1 128 128) (pm4-vop2 27 2 128 128)
  (pm4-vop2 28 3 242 128)
  (pm4-exp4 12 0 1 2 3 1)
  (pm4-endpgm))

(defun pm4-write-ps (at)
  "v0..v3 = (1,0,0,1) by the same two ops; exp mrt0; endpgm"
  (declare (type u32 at))
  (setq *pm4-at* at)
  (pm4-vop2 28 0 242 128) (pm4-vop2 27 1 128 128) (pm4-vop2 27 2 128 128)
  (pm4-vop2 28 3 242 128)
  (pm4-exp4 0 0 1 2 3 1)
  (pm4-endpgm))

(defvar *pm4-gfx* (make-gfx))

(define-entry main "main" ()
  (let ((rc (present-open 64 64 2)))
    (declare (type s32 rc))
    (when (< rc 0)
      (host-write-string "FAIL: present-open") (host-newline)
      (return-from main 1))
    (let* ((p *present*) (g *pm4-gfx*)
           (fmt (mtl-value MTLPixelFormatRGBA8Unorm)))
      (declare (type gfx g))
      (present-frame p)
      (setf (gfx-ref g pass width) 64 (gfx-ref g pass height) 64
            (gfx-ref g color-target count) 1
            (gfx-ref g color-target 0 format) fmt
            (gfx-ref g attachment 0 address) #x20000000
            (gfx-ref g primitive topology) (gfx-code topology point-list)
            (gfx-ref g blend 0 write-enable) 1
            (gfx-ref g blend 0 write-mask) #xF
            (gfx-ref g viewport count) 1
            (gfx-ref g viewport 0 x) 0.0 (gfx-ref g viewport 0 y) 0.0
            (gfx-ref g viewport 0 width) 64.0 (gfx-ref g viewport 0 height) 64.0
            (gfx-ref g viewport 0 min-depth) 0.0 (gfx-ref g viewport 0 max-depth) 1.0
            (gfx-ref g scissor count) 1
            (gfx-ref g scissor 0 x) 0 (gfx-ref g scissor 0 y) 0
            (gfx-ref g scissor 0 width) 64 (gfx-ref g scissor 0 height) 64
            (gfx-ref g raster cull-mode) (gfx-code cull-mode none)
            (gfx-ref g raster front-face) (gfx-code front-face counter-clockwise)
            (gfx-ref g raster polygon-mode-front) (gfx-code polygon-mode fill)
            (gfx-ref g raster depth-clip) 1
            (gfx-ref g clear aspects) 1
            (gfx-ref g clear attachment) 0
            (gfx-ref g clear write-mask) #xF
            (gfx-ref g clear r) 0.0 (gfx-ref g clear g) 0.0
            (gfx-ref g clear b) 1.0 (gfx-ref g clear a) 1.0
            (gfx-ref g clear x) 0 (gfx-ref g clear y) 0
            (gfx-ref g clear width) 64 (gfx-ref g clear height) 64)
      (present-clear p g)
      (pm4-write-vs #x1000)
      (pm4-write-ps #x1100)
      ;; the hand-written words, and what the ISA's decoder makes of them: the evidence that the
      ;; program the pair reads is the one this test meant
      (dotimes (i 7)
        (let ((w (mem-read 32 (wrap 32 (+ #x1000 (* 4 i))) :le)))
          (declare (type u32 w))
          (host-write-string "vs[") (host-write-udec i)
          (host-write-string "]=") (host-write-hex w 8)
          (host-write-string " op=") (host-write-udec (isa.gcn:gcn-decode w 0))
          (host-newline)))
      (pm4mtl:pm4mtl-draw p g 1 0 #x1000 #x1100)
      (let ((img (present-target p #x20000000 64 64 fmt)))
        (present-frame-end p img))
      ;; the whole target: one red pixel is the draw, and any other red pixel would be a smear
      (let ((n 0) (px 0) (py 0) (bg 0))
        (declare (type u32 n px py bg))
        (dotimes (y 64)
          (dotimes (x 64)
            (let ((c (host-mtlp-pixel x y)))
              (declare (type u32 c))
              (when (= c #xFF0000FF)
                (when (= n 0) (setq px x py y))
                (setq n (+ n 1))))))
        (setq bg (host-mtlp-pixel 0 0))
        (host-write-string "pm4 red=") (host-write-udec n)
        (host-write-string " at=") (host-write-udec px) (host-write-string ",") (host-write-udec py)
        (host-write-string " bg=#x") (host-write-hex bg 8)
        (host-write-string " draws=") (host-write-udec pm4pair:*ps4-draws*)
        (host-write-string " skips=") (host-write-udec pm4pair:*ps4-skips*)
        (host-write-string " modules=") (host-write-udec pm4pair:*ps4-made*)
        (host-write-string " stage=") (host-write-udec pm4mtl:*pm4mtl-stage*)
        (host-write-string " reason=") (host-write-udec pm4mtl:*pm4mtl-reason*)
        (host-write-string " refused=") (host-write-udec pm4mtl:*pm4mtl-refused*)
        (host-write-string " words=") (host-write-udec pm4mtl:*pm4mtl-read-n*)
        (host-newline)
        (present-close)
        (unless (and (= n 1) (= bg #x0000FFFF)
                     (= pm4pair:*ps4-draws* 1) (= pm4pair:*ps4-made* 2))
          (host-write-string "FAIL: the draw did not reach one pixel") (host-newline)
          (return-from main 1))))
  0))
