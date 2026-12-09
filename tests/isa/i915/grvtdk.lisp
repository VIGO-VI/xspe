;;;; grvtdk.lisp - texdecg.lisp's decoders through grv to the EU, run and checked texel by texel against core's codecs.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The cases of tests/present/texdecgpu.lisp (the Vulkan device's: tests/golden/present_texdecgpu.out),
;;;; the same blocks from the same generator, each line "NAME texels N differ D" as there. The float
;;;; outputs (BC4 and BC5 to R32 SFLOAT) are not built as grv yet: their lines say "not built".
;;;;
;;;; The data buffer (stateless): the parameter block at 100h (texdecg.lisp's words 0 to 11), the source
;;;; words at its word 16, the output at its word 64, the constant pool at 1000h, the scratch at 10000h
;;;; (TEXDECG-FRAME words x 64 bytes a thread).

(in-package :present)

(defconstant +gtd-block+ #x100)
(defconstant +gtd-pool+ #x1000)
(defconstant +gtd-scratch+ #x10000 "to the end of the data buffer (40000h): 12 threads of ASTC's frame")

(defvar *td-seed* 24680)
(defun td-rnd ()
  (declare (type (unsigned-byte 32) *td-seed*))
  (setq *td-seed* (wrap 32 (+ (* *td-seed* 1664525) 1013904223)))
  *td-seed*)

(declaim (type (simple-array u32 (16)) *td-blk*) (type (simple-array u32 (8)) *gtd-curbe*))
(defparameter *td-blk* (make-array 16 :element-type 'u32 :initial-element 0))
(defvar *gtd-curbe* (make-array 8 :element-type 'u32 :initial-element 0))

(defun td-line (name count differ)
  (declare (type string name) (type u32 count differ))
  (host-write-string name)
  (host-write-string " texels ") (host-write-udec count)
  (host-write-string " differ ") (host-write-udec differ)
  (host-newline))

(defun gtd-run (d name kind w h bw bh flags nblocks bwords out-bpp)
  "decoder KIND over W x H texels of NBLOCKS blocks of BWORDS words (*TD-BLK*) -> the output's byte offset,
   or 0 (said why)"
  (declare (type isa.i915::i915-drm d) (type string name) (type u32 kind w h bw bh flags nblocks bwords out-bpp))
  (let* ((m (aref (isa.i915:drm-map d) 2)) (texels (* w h))
         (invocs (if (and (or (= kind +texdec-bc4-unorm+) (= kind +texdec-bc4-snorm+)) (= (logand flags 2) 0))
                     (floor (+ texels 1) 2) texels))
         (groups (floor (+ (max 1 invocs) 15) 16))
         (ninstr (if (= (texdecg-body kind (if (= (logand flags 2) 0) 0 1)) 1) (isel::grvi915-compile) 0)))
    (declare (type u32 m texels invocs groups ninstr))
    (when (= ninstr 0)
      (host-write-string name)
      (host-write-string (if (/= *texdecg-why* 0) " not built (float output)" " not lowered, why "))
      (when (= *texdecg-why* 0)
        (host-write-udec isel::*grvi915-why*)
        (when (= isel::*grvi915-why* 1) (host-write-string " kind ") (isel::grv-write-kind isel::*grvi915-why-kind*)))
      (host-newline)
      (return-from gtd-run 0))
    (host-write-string name)
    (host-write-string ": kernel instructions ")
    (host-write-udec ninstr)
    (host-newline)
    (dotimes (i +sxg-cd-pool-words+) (host-dev-map-write32 m (+ +gtd-pool+ (* 4 i)) (aref *sxg-cd-pool-data* i)))
    (dotimes (i (* nblocks bwords)) (host-dev-map-write32 m (+ +gtd-block+ 64 (* 4 i)) (aref *td-blk* i)))
    (dotimes (i (* texels 2)) (host-dev-map-write32 m (+ +gtd-block+ 256 (* 4 i)) #xDEADBEEF))
    (let ((words (list texels 16 64 w (floor (+ w (- bw 1)) bw) (+ 16 (* nblocks bwords) -1) (* 16 groups) flags
                       bw bh +gtd-pool+ +gtd-scratch+)))
      (declare (ignorable words))
      nil)
    (gtd-put m 0 texels) (gtd-put m 1 16) (gtd-put m 2 64) (gtd-put m 3 w) (gtd-put m 4 (floor (+ w (- bw 1)) bw))
    (gtd-put m 5 (+ 16 (* nblocks bwords) -1)) (gtd-put m 6 (* 16 groups)) (gtd-put m 7 flags) (gtd-put m 8 bw)
    (gtd-put m 9 bh) (gtd-put m 10 +gtd-pool+) (gtd-put m 11 +gtd-scratch+)
    (setf (aref *gtd-curbe* 0) +gtd-block+)
    (dotimes (k 7) (setf (aref *gtd-curbe* (+ k 1)) (host-dev-map-read32 m (+ +gtd-block+ (* 4 k)))))
    (isa.i915::i915-cs-no-surfaces)
    (if (= (isa.i915::i915-cs-run d 0 1 2 ninstr groups *gtd-curbe* 1 #xFFFF) 0)
        0
        (+ +gtd-block+ 256))))

(defun gtd-put (m k v) (declare (type u32 m k v)) (host-dev-map-write32 m (+ +gtd-block+ (* 4 k)) v) nil)

(defun gtd-get (m off n)
  "N bytes (2 or 4) at OFF"
  (declare (type u32 m off n))
  (let ((v (host-dev-map-read32 m (logand off #xFFFFFFFC))))
    (declare (type u32 v))
    (if (= n 4) v (ldb (byte 16 (* 8 (logand off 2))) v))))

(defun gtd-check (d name kind w h bw bh flags nblocks bwords out-bpp mode)
  "decoder KIND run, every texel against core's (MODE 0: a u32, 1: R16, 2: two u32 of *BC6-PX*) -> 1 when
   none differs"
  (declare (type isa.i915::i915-drm d) (type string name) (type u32 kind w h bw bh flags nblocks bwords out-bpp mode))
  (let ((at (gtd-run d name kind w h bw bh flags nblocks bwords out-bpp)) (m (aref (isa.i915:drm-map d) 2))
        (differ 0) (blocks-x (floor (+ w (- bw 1)) bw)))
    (declare (type u32 at m differ blocks-x))
    (when (= at 0) (return-from gtd-check 0))
    (dotimes (y h)
      (dotimes (x w)
        (let* ((lx (mod x bw)) (ly (mod y bh)) (wb (* (+ (floor x bw) (* (floor y bh) blocks-x)) bwords))
               (w0 (aref *td-blk* wb)) (w1 (aref *td-blk* (+ wb 1)))
               (w2 (if (>= bwords 4) (aref *td-blk* (+ wb 2)) 0)) (w3 (if (>= bwords 4) (aref *td-blk* (+ wb 3)) 0))
               (off (+ at (* (+ x (* y w)) out-bpp))))
          (declare (type u32 lx ly wb w0 w1 w2 w3 off))
          (cond
            ((= mode 0)
             (let ((want (cond ((= kind +texdec-bc1+) (core::bc1-texel w0 w1 lx ly))
                               ((= kind +texdec-bc2+) (core::bc2-texel-words w0 w1 w2 w3 lx ly))
                               ((= kind +texdec-bc3+) (core::bc3-texel-words w0 w1 w2 w3 lx ly))
                               ((= kind +texdec-bc5-unorm+) (core::bc5-unorm-texel w0 w1 w2 w3 lx ly))
                               ((= kind +texdec-bc5-snorm+) (core::bc5-snorm-texel w0 w1 w2 w3 lx ly))
                               ((= kind +texdec-bc7+) (core::bc7-texel w0 w1 w2 w3 lx ly))
                               (t (core::astc-texel w0 w1 w2 w3 bw bh lx ly (logand flags 1))))))
               (declare (type u32 want))
               (unless (= (gtd-get m off 4) want)
                 (when (< differ 40) (host-write-string "  differs at ") (host-write-udec x) (host-write-string " ") (host-write-udec y) (host-write-string " got ") (host-write-hex (gtd-get m off 4) 8) (host-write-string " want ") (host-write-hex want 8) (host-newline))
                 (setq differ (+ differ 1)))))
            ((= mode 1)
             (unless (= (gtd-get m off 2) (if (= kind +texdec-bc4-snorm+)
                                             (core::bc4-snorm-texel w0 w1 lx ly)
                                             (core::bc4-unorm-texel w0 w1 lx ly)))
               (setq differ (+ differ 1))))
            (t
             (if (= kind +texdec-e5b9g9r9+)
                 (core::e5b9g9r9-texel-words w0)
                 (core::bc6h-texel-words w0 w1 w2 w3 lx ly (if (= kind +texdec-bc6h-sf16+) 1 0)))
             (unless (and (= (gtd-get m off 4) (logior (aref core::*bc6-px* 0) (ash (aref core::*bc6-px* 1) 16)))
                          (= (gtd-get m (+ off 4) 4) (logior (aref core::*bc6-px* 2) (ash (aref core::*bc6-px* 3) 16))))
               (setq differ (+ differ 1))))))))
    (td-line name (* w h) differ)
    (if (= differ 0) 1 0)))

(defun gtd-cases (d)
  "texdecgpu.lisp's cases, its generator's words in its order -> 1 when every one decoded built holds"
  (declare (type isa.i915::i915-drm d))
  (let ((ok 1))
    (declare (type u32 ok))
    (setq *td-seed* 24680)
    (setf (aref *td-blk* 0) (logior #xF800 (ash #x001F 16)) (aref *td-blk* 1) #xE4E4E4E4
          (aref *td-blk* 2) (logior #x001F (ash #xF800 16)) (aref *td-blk* 3) #x1B1B1B1B)
    (setq ok (logand ok (gtd-check d "BC1" +texdec-bc1+ 8 4 4 4 0 2 2 4 0)))
    (dotimes (i 8) (setf (aref *td-blk* i) (td-rnd)))
    (setq ok (logand ok (gtd-check d "BC2" +texdec-bc2+ 8 4 4 4 0 2 4 4 0)))
    (dotimes (i 8) (setf (aref *td-blk* i) (td-rnd)))
    (setq ok (logand ok (gtd-check d "BC3" +texdec-bc3+ 8 4 4 4 0 2 4 4 0)))
    (setf (aref *td-blk* 0) (logior 200 (ash 100 8) #xC6880000) (aref *td-blk* 1) #x76543210
          (aref *td-blk* 2) (td-rnd) (aref *td-blk* 3) (td-rnd))
    (setq ok (logand ok (gtd-check d "BC4-UNORM-R16" +texdec-bc4-unorm+ 5 3 4 4 0 2 2 2 1)))
    (setf (aref *td-blk* 0) (logior #x80 (ash #x7F 8) (ash #x000555 16)) (aref *td-blk* 1) #x11223344
          (aref *td-blk* 2) (td-rnd) (aref *td-blk* 3) (td-rnd))
    (setq ok (logand ok (gtd-check d "BC4-SNORM-R16" +texdec-bc4-snorm+ 5 3 4 4 0 2 2 2 1)))
    (gtd-run d "BC4-UNORM-F32" +texdec-bc4-unorm+ 4 4 4 4 2 1 2 4)
    (gtd-run d "BC4-SNORM-F32" +texdec-bc4-snorm+ 4 4 4 4 2 1 2 4)
    (dotimes (i 4) (setf (aref *td-blk* i) (td-rnd)))
    (setq ok (logand ok (gtd-check d "BC5-UNORM" +texdec-bc5-unorm+ 4 4 4 4 0 1 4 4 0)))
    (dotimes (i 4) (setf (aref *td-blk* i) (td-rnd)))
    (setq ok (logand ok (gtd-check d "BC5-SNORM" +texdec-bc5-snorm+ 4 4 4 4 0 1 4 4 0)))
    (gtd-run d "BC5-UNORM-F32" +texdec-bc5-unorm+ 4 4 4 4 2 1 4 8)
    (setf (aref *td-blk* 0) 3 (aref *td-blk* 1) (logior (ash #x3FF 3) (ash #x200 13))
          (aref *td-blk* 2) (ash 15 4) (aref *td-blk* 3) 0
          (aref *td-blk* 4) (logior (logand (td-rnd) #xFFFFFFE0) 6)
          (aref *td-blk* 5) (td-rnd) (aref *td-blk* 6) (td-rnd) (aref *td-blk* 7) (td-rnd))
    (setq ok (logand ok (gtd-check d "BC6H-UF16" +texdec-bc6h-uf16+ 8 4 4 4 0 2 4 8 2)))
    (setf (aref *td-blk* 0) (logior 3 (ash #x201 5)) (aref *td-blk* 1) 0 (aref *td-blk* 2) 0 (aref *td-blk* 3) 0
          (aref *td-blk* 4) (logior (logand (td-rnd) #xFFFFFFE0) 0)
          (aref *td-blk* 5) (td-rnd) (aref *td-blk* 6) (td-rnd) (aref *td-blk* 7) (td-rnd))
    (setq ok (logand ok (gtd-check d "BC6H-SF16" +texdec-bc6h-sf16+ 8 4 4 4 0 2 4 8 2)))
    (setf (aref *td-blk* 0) (logior #x40 (ash 127 7) #xF0000000)
          (aref *td-blk* 1) (logior (ash 127 -4) (ash 127 10) (ash 127 17) (ash 127 24) (ash 1 31))
          (aref *td-blk* 2) (ash 15 4) (aref *td-blk* 3) 0
          (aref *td-blk* 4) (logior (logand (td-rnd) #xFFFFFF00) #x10)
          (aref *td-blk* 5) (td-rnd) (aref *td-blk* 6) (td-rnd) (aref *td-blk* 7) (td-rnd)
          (aref *td-blk* 8) 0 (aref *td-blk* 9) #xFFFFFFFF (aref *td-blk* 10) 0 (aref *td-blk* 11) 0)
    (setq ok (logand ok (gtd-check d "BC7" +texdec-bc7+ 12 4 4 4 0 3 4 4 0)))
    (setf (aref *td-blk* 0) (logior 256 (ash 128 9) (ash 15 27)) (aref *td-blk* 1) (logior 1 (ash 24 27))
          (aref *td-blk* 2) 1 (aref *td-blk* 3) (td-rnd))
    (setq ok (logand ok (gtd-check d "E5B9G9R9" +texdec-e5b9g9r9+ 4 1 1 1 0 4 1 8 2)))
    (setf (aref *td-blk* 0) (logior #x42 (ash 8 13) (ash 10 17) (ash (logand 200 #x7F) 25))
          (aref *td-blk* 1) (logior (ash 200 -7) (ash 20 1) (ash 180 9) (ash 30 17) (ash (logand 160 #x7F) 25))
          (aref *td-blk* 2) (ash 160 -7) (aref *td-blk* 3) #xA55A3C3C
          (aref *td-blk* 4) (logior #x42 (ash 1 11) (ash 42 13))
          (aref *td-blk* 5) #xE0C04020 (aref *td-blk* 6) #x109030B0 (aref *td-blk* 7) #x78563412)
    (setq ok (logand ok (gtd-check d "ASTC-4x4-UNORM" +texdec-astc+ 8 4 4 4 0 2 4 4 0)))
    (setf (aref *td-blk* 0) #xFFFFFDFC (aref *td-blk* 1) #xFFFFFFFF
          (aref *td-blk* 2) (logior #x00FF (ash #x4080 16)) (aref *td-blk* 3) (logior #xFFFF (ash #x8000 16)))
    (setq ok (logand ok (gtd-check d "ASTC-4x4-SRGB" +texdec-astc+ 4 4 4 4 1 1 4 4 0)))
    (setf (aref *td-blk* 0) (logior #x42 (ash #x20 17) (ash (logand #xE0 #x7F) 25))
          (aref *td-blk* 1) (ash #xE0 -7) (aref *td-blk* 2) #x55AA33CC (aref *td-blk* 3) #xF0F00F0F)
    (setq ok (logand ok (gtd-check d "ASTC-8x8-UNORM" +texdec-astc+ 8 8 8 8 0 1 4 4 0)))
    ok))
