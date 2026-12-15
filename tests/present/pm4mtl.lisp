;;;; pm4mtl.lisp - the PM4 -> Metal pair's draw: a GCN program, one point, one pixel (pm4_mtl_draw).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The first vertex program writes (0,0,0,1) from inline constants, so the
;;;; draw needs no vertex input, no constant buffer and no user SGPR; its
;;;; fragment program writes red to MRT0. One point at the centre of a blue
;;;; 64x64 target is one red pixel, and that pixel is the evidence that a PS4
;;;; draw reaches the Metal device through the pair, not merely that a module
;;;; was built.
;;;;
;;;; A second vertex program fetches its position from the V# its user SGPRs
;;;; hold, indexed by VertexIndex, and the draw is indexed: the 32-bit indices
;;;; 1, 2, 3 select three vertices, and the centre stays blue where vertex 0
;;;; would have been. The V# is imported in place and, with the guest-import
;;;; fact off, copied into the upload buffer, in two runs. The shared index
;;;; reader is then checked at both element widths.
;;;;
;;;; The encoders are the PS4 tests' own (tests/sys/ps4/asm.lisp: VOP1, EXP,
;;;; S_ENDPGM and MUBUF from AMD's Sea Islands guide, chapter 13), repeated
;;;; here because that file is the PS4 machine's package and this is a
;;;; presenter test.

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

(defun pm4-exp4 (tgt v0 v1 v2 v3 done)
  "EXP: four VGPRs to export target TGT (12 pos0, 0 mrt0), DONE 1 ends the shader"
  (declare (type u32 tgt v0 v1 v2 v3 done))
  (pm4-put (logior (ash #x3E 26) (ash 1 12) (ash done 11) (ash tgt 4) #xF))
  (pm4-put (logior v0 (ash v1 8) (ash v2 16) (ash v3 24))))

(defun pm4-endpgm ()
  (pm4-put #xBF810000))

(defun pm4-write-vs (at)
  "v0..v3 = (0,0,0,1) by four copies from inline constants (128 zero, 242 one); exp pos0; endpgm"
  (declare (type u32 at))
  (setq *pm4-at* at)
  (pm4-vop1 1 0 128) (pm4-vop1 1 1 128) (pm4-vop1 1 2 128) (pm4-vop1 1 3 242)
  (pm4-exp4 12 0 1 2 3 1)
  (pm4-endpgm))

(defun pm4-write-ps (at)
  "v0..v3 = (1,0,0,1) by the same copies; exp mrt0; endpgm"
  (declare (type u32 at))
  (setq *pm4-at* at)
  (pm4-vop1 1 0 242) (pm4-vop1 1 1 128) (pm4-vop1 1 2 128) (pm4-vop1 1 3 242)
  (pm4-exp4 0 0 1 2 3 1)
  (pm4-endpgm))

(defun pm4-mubuf-load (vdata vaddr soffset offset)
  "BUFFER_LOAD_DWORD v[VDATA], v[VADDR], s[0:3], s[SOFFSET] with IDXEN (stride times VADDR) and
   OFFSET; the MUBUF format marker #x38 and opcode 12 from AMD's Sea Islands guide chapter 13"
  (declare (type u32 vdata vaddr soffset offset))
  (pm4-put (logior (ash #x38 26) (ash 12 18) (ash 1 13) offset))
  (pm4-put (logior vaddr (ash vdata 8) (ash soffset 24))))

(defun pm4-write-vsf (at)
  "v0 is VertexIndex; v1..v4 = the V# in s[0:3]'s record v0 (s4 zero); exp pos0; endpgm"
  (declare (type u32 at))
  (setq *pm4-at* at)
  (pm4-mubuf-load 1 0 4 0)
  (pm4-mubuf-load 2 0 4 4)
  (pm4-mubuf-load 3 0 4 8)
  (pm4-mubuf-load 4 0 4 12)
  (pm4-exp4 12 1 2 3 4 1)
  (pm4-endpgm))

(defun pm4-vertex (at x y)
  "one (x, y, 0, 1) float4 vertex at guest byte address AT"
  (declare (type u32 at) (type single-float x y))
  (mem-write 32 at (f32-bits x) :le)
  (mem-write 32 (+ at 4) (f32-bits y) :le)
  (mem-write 32 (+ at 8) (f32-bits 0.0) :le)
  (mem-write 32 (+ at 12) (f32-bits 1.0) :le)
  nil)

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
        (unless (and (= n 1) (= bg #x0000FFFF)
                     (= pm4pair:*ps4-draws* 1) (= pm4pair:*ps4-made* 2))
          (present-close)
          (host-write-string "FAIL: the draw did not reach one pixel") (host-newline)
          (return-from main 1)))
      ;; the indexed draw: four vertices in the V# at #x30000000 (stride 32) and the 32-bit indices
      ;; 1, 2, 3 at #x30001000; v1, v2, v3 are (-0.5,-0.5), (0.5,0.5), (0.5,-0.5), and v0 is the
      ;; centre. A 16-bit reading of the same bytes would give 1, 0, 2 and light the centre.
      (present-clear p g)
      (pm4-vertex #x30000000 0.0 0.0)
      (pm4-vertex #x30000020 -0.5 -0.5)
      (pm4-vertex #x30000040 0.5 0.5)
      (pm4-vertex #x30000060 0.5 -0.5)
      (mem-write 32 #x30001000 1 :le)
      (mem-write 32 #x30001004 2 :le)
      (mem-write 32 #x30001008 3 :le)
      (dotimes (i 16) (setf (aref isel:*gcnair-user* i) 0))
      (setf (aref isel:*gcnair-user* 0) #x30000000
            (aref isel:*gcnair-user* 1) (ash 32 16)
            (aref isel:*gcnair-user* 2) 4
            (aref isel:*gcnair-user* 3) (logior (ash 14 15) (ash 7 12))
            (aref isel:*gcnair-user* 4) 0)
      (pm4-write-vsf #x1200)
      (pm4mtl:pm4mtl-draw p g 3 1 #x1200 #x1100 #x30001000 1 0)
      (let ((img (present-target p #x20000000 64 64 fmt)))
        (present-frame-end p img))
      (let ((n 0) (center 0) (skips 0) (made 0) (refused 0) (stage 0) (imported 0))
        (declare (type u32 n center skips made refused stage imported))
        (dotimes (y 64)
          (dotimes (x 64)
            (when (= (host-mtlp-pixel x y) #xFF0000FF)
              (setq n (+ n 1)))))
        (setq center (host-mtlp-pixel 31 31)
              skips pm4pair:*ps4-skips* made pm4pair:*ps4-made*
              refused pm4mtl:*pm4mtl-refused* stage pm4mtl:*pm4mtl-stage*
              imported pm4mtl:*pm4mtl-vb-imported*)
        (host-write-string "pm4 index red=") (host-write-udec n)
        (host-write-string " center=#x") (host-write-hex center 8)
        (host-write-string " draws=") (host-write-udec pm4pair:*ps4-draws*)
        (host-write-string " skips=") (host-write-udec skips)
        (host-write-string " modules=") (host-write-udec made)
        (host-write-string " stage=") (host-write-udec stage)
        (host-write-string " refused=") (host-write-udec refused)
        (host-write-string " imported=") (host-write-udec imported)
        (host-newline)
        (unless (and (= n 3) (= center #x0000FFFF) (= pm4pair:*ps4-draws* 2)
                     (= skips 0) (= made 4) (= refused 0) (= stage 2) (= imported 1))
          (present-close)
          (host-write-string "FAIL: the indexed draw did not fetch its three vertices") (host-newline)
          (return-from main 1)))
      ;; the same indexed draw with the guest-import fact off: the V# is copied into the upload
      ;; buffer, and the vertices still come from that copy
      (bufplan-set-class :mtl :guest-import 0)
      (present-clear p g)
      (pm4mtl:pm4mtl-draw p g 3 1 #x1200 #x1100 #x30001000 1 0)
      (let ((img (present-target p #x20000000 64 64 fmt)))
        (present-frame-end p img))
      (let ((n 0) (center 0) (imported 1))
        (declare (type u32 n center imported))
        (dotimes (y 64)
          (dotimes (x 64)
            (when (= (host-mtlp-pixel x y) #xFF0000FF)
              (setq n (+ n 1)))))
        (setq center (host-mtlp-pixel 31 31) imported pm4mtl:*pm4mtl-vb-imported*)
        (host-write-string "pm4 index copy red=") (host-write-udec n)
        (host-write-string " center=#x") (host-write-hex center 8)
        (host-write-string " draws=") (host-write-udec pm4pair:*ps4-draws*)
        (host-write-string " skips=") (host-write-udec pm4pair:*ps4-skips*)
        (host-write-string " modules=") (host-write-udec pm4pair:*ps4-made*)
        (host-write-string " imported=") (host-write-udec imported)
        (host-newline)
        (unless (and (= n 3) (= center #x0000FFFF) (= pm4pair:*ps4-draws* 3)
                     (= pm4pair:*ps4-skips* 0) (= pm4pair:*ps4-made* 6) (= imported 0))
          (present-close)
          (host-write-string "FAIL: the copied V# did not fetch its three vertices") (host-newline)
          (return-from main 1)))
      ;; the shared index reader: 16-bit elements after a skipped first, and a 32-bit element of the
      ;; list the draws above used
      (mem-write 16 #x30002000 #xFFFF :le)
      (mem-write 16 #x30002002 1 :le)
      (mem-write 16 #x30002004 2 :le)
      (mem-write 16 #x30002006 3 :le)
      (let ((a 0) (b 0) (c 0) (d 0))
        (declare (type u32 a b c d))
        (setq a (isel:ps4-index-at #x30002000 0 1 0)
              b (isel:ps4-index-at #x30002000 0 1 1)
              c (isel:ps4-index-at #x30002000 0 1 2)
              d (isel:ps4-index-at #x30001000 1 0 1))
        (host-write-string "pm4 index read u16=") (host-write-udec a)
        (host-write-string ",") (host-write-udec b)
        (host-write-string ",") (host-write-udec c)
        (host-write-string " u32=") (host-write-udec d)
        (host-newline)
        (present-close)
        (unless (and (= a 1) (= b 2) (= c 3) (= d 2))
          (host-write-string "FAIL: the index reader did not read both widths") (host-newline)
          (return-from main 1))))
  0))
