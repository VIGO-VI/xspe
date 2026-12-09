;;;; texdecg.lisp - the compressed texture decoders as grv: texdec.lisp's shaders where SX's sink is grv (sxgrv.lisp).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The same decoders as texdec.lisp's SPIR-V (core's bc.lisp and astc.lisp through sxgcd.lisp's builders),
;;;; the same parameter block (texdec.lisp's header: words 0 to 9) at binding 1 (sxgrv.lisp), two words
;;;; more for the codecs' tables (sxgcd.lisp):
;;;;   10  the constant pool's byte offset (*SXG-CD-POOL-DATA*)
;;;;   11  the scratch's byte offset (TEXDECG-FRAME x 64 bytes a thread of 16 invocations)
;;;; Invocation i is texel i (BC4 in R16: texels 2i and 2i + 1); a thread group is 16 invocations.
;;;;
;;;;   (texdecg-body kind float)   the graph of decoder KIND (SXG-BEGIN to SXG-END) -> 1
;;;;   (texdecg-frame kind)        the words of its frame
;;;; Not yet: the float outputs (BC4 and BC5 with flag bit 1): refused, *TEXDECG-WHY* 1.

(in-package :present)

(define-sxg-codecs)

(defparameter *texdecg-why* 0 "0, or why a body was not built: 1 a float output")

(defun texdecg-src (off)
  "source word OFF (a node) of the block, clamped to the last (word 5)"
  (declare (type u32 off))
  (let ((idx (sxg-node "add" (sxg-param (sxg-const 1)) off)) (lim (sxg-param (sxg-const 5))))
    (declare (type u32 idx lim))
    (sxg-param (sxg-node "select" (sxg-node "ult" idx lim) idx lim))))

(defun texdecg-store (off v)
  "output word OFF (a node) := V"
  (declare (type u32 off v))
  (sxg-store 1 (sxg-node "add" (sxg-node "param" :imm 0)
                         (sxg-node "shl" (sxg-node "add" (sxg-param (sxg-const 2)) off) (sxg-const 2)))
             v))

(defun texdecg-bc4 (snorm t4)
  "texel T4 (a node) of a BC4 texture, UNORM or SNORM (SNORM 1), R16"
  (declare (type u32 snorm t4))
  (let* ((w (sxg-param (sxg-const 3))) (c4 (sxg-const 4))
         (py (sxg-node "udiv" t4 w)) (px (sxg-node "urem" t4 w))
         (bidx (sxg-node "add" (sxg-node "udiv" px c4) (sxg-node "mul" (sxg-node "udiv" py c4) (sxg-param (sxg-const 4)))))
         (wb (sxg-node "shl" bidx (sxg-const 1)))
         (lo (texdecg-src wb)) (hi (texdecg-src (sxg-node "add" wb (sxg-const 1))))
         (lx (sxg-node "urem" px c4)) (ly (sxg-node "urem" py c4)))
    (declare (type u32 w c4 py px bidx wb lo hi lx ly))
    (if (= snorm 1)
        (sxg-codec-call core::bc4-snorm-texel lo hi lx ly)
        (sxg-codec-call core::bc4-unorm-texel lo hi lx ly))))

(defun texdecg-px-store (out)
  "the four 16-bit channels *BC6-PX* holds, packed, to output words OUT and OUT + 1"
  (declare (type u32 out))
  (let* ((r (sxg-codec-aref core::*bc6-px* (sxg-const 0)))
         (g (sxg-codec-aref core::*bc6-px* (sxg-const 1)))
         (b (sxg-codec-aref core::*bc6-px* (sxg-const 2)))
         (a (sxg-codec-aref core::*bc6-px* (sxg-const 3))))
    (declare (type u32 r g b a))
    (texdecg-store out (sxg-node "or" r (sxg-node "shl" g (sxg-const 16))))
    (texdecg-store (sxg-node "add" out (sxg-const 1)) (sxg-node "or" b (sxg-node "shl" a (sxg-const 16)))))
  nil)

(defun texdecg-frame (kind)
  "the words of decoder KIND's frame: its scratch is 64 bytes a word for each thread of 16 invocations"
  (declare (type u32 kind))
  (case kind
    (1 (sxg-codec-frame core::bc1-texel))
    (2 (sxg-codec-frame core::bc2-texel-words))
    (3 (sxg-codec-frame core::bc3-texel-words))
    (4 (sxg-codec-frame core::bc4-unorm-texel))
    (5 (sxg-codec-frame core::bc4-snorm-texel))
    (6 (sxg-codec-frame core::bc5-unorm-texel))
    (7 (sxg-codec-frame core::bc5-snorm-texel))
    ((8 9) (sxg-codec-frame core::bc6h-texel-words))
    (10 (sxg-codec-frame core::bc7-texel))
    (11 (sxg-codec-frame core::e5b9g9r9-texel-words))
    (t (sxg-codec-frame core::astc-texel))))

(defun texdecg-body (kind float)
  "the graph of decoder KIND, its float output when FLOAT 1 -> 1, or 0 (*TEXDECG-WHY*)"
  (declare (type u32 kind float))
  (setq *texdecg-why* 0)
  (when (= float 1) (setq *texdecg-why* 1) (return-from texdecg-body 0))
  (sxg-begin)
  (let* ((tidx (sx (+ (sxg-gid 0) (* (sxg-gid 1) (param 6))))) (texels (sxg-param (sxg-const 0))))
    (declare (type u32 tidx texels))
    (sxg-codec-begin (sxg-param (sxg-const 10)) (sxg-param (sxg-const 11)) tidx (texdecg-frame kind))
    (case kind
      (1 (sxg-codec-zero core::bc1-texel))
      (2 (sxg-codec-zero core::bc2-texel-words))
      (3 (sxg-codec-zero core::bc3-texel-words))
      (4 (sxg-codec-zero core::bc4-unorm-texel))
      (5 (sxg-codec-zero core::bc4-snorm-texel))
      (6 (sxg-codec-zero core::bc5-unorm-texel))
      (7 (sxg-codec-zero core::bc5-snorm-texel))
      ((8 9) (sxg-codec-zero core::bc6h-texel-words))
      (10 (sxg-codec-zero core::bc7-texel))
      (11 (sxg-codec-zero core::e5b9g9r9-texel-words))
      (12 (sxg-codec-zero core::astc-texel)))
    (if (or (= kind +texdec-bc4-unorm+) (= kind +texdec-bc4-snorm+))
        ;; R16, two texels an invocation: 2i, and 2i + 1 when there is one
        (let* ((t0 (sxg-node "shl" tidx (sxg-const 1))) (m (sxg-when-begin (sxg-node "ult" t0 texels))))
          (declare (type u32 t0 m))
          (let* ((sn (if (= kind +texdec-bc4-snorm+) 1 0)) (v0 (texdecg-bc4 sn t0))
                 (t1 (sxg-node "add" t0 (sxg-const 1))) (tok (sxg-if-begin (sxg-node "ult" t1 texels))))
            (declare (type u32 sn v0 t1 tok))
            (setf (aref *sxg-vals* 0) (texdecg-bc4 sn t1) (aref *sxg-vtys* 0) isel::+grv-u32+)
            (sxg-if-else tok 1)
            (setf (aref *sxg-vals* 0) (sxg-const 0) (aref *sxg-vtys* 0) isel::+grv-u32+)
            (sxg-if-end tok 1)
            (texdecg-store tidx (sxg-node "or" v0 (sxg-node "shl" (aref *sxg-vals* 0) (sxg-const 16)))))
          (sxg-when-end m))
        (let ((m (sxg-when-begin (sxg-node "ult" tidx texels))))
          (declare (type u32 m))
          (if (= kind +texdec-e5b9g9r9+)
              (progn
                (sxg-codec-call core::e5b9g9r9-texel-words (texdecg-src tidx))
                (texdecg-px-store (sxg-node "shl" tidx (sxg-const 1))))
              (let* ((astc (if (= kind +texdec-astc+) 1 0))
                     (w (sxg-param (sxg-const 3)))
                     (bw (if (= astc 1) (sxg-param (sxg-const 8)) (sxg-const 4)))
                     (bh (if (= astc 1) (sxg-param (sxg-const 9)) (sxg-const 4)))
                     (py (sxg-node "udiv" tidx w)) (px (sxg-node "urem" tidx w))
                     (lx (sxg-node "urem" px bw)) (ly (sxg-node "urem" py bh))
                     (bidx (sxg-node "add" (sxg-node "udiv" px bw)
                                     (sxg-node "mul" (sxg-node "udiv" py bh) (sxg-param (sxg-const 4)))))
                     (wb (sxg-node "shl" bidx (sxg-const (if (= kind +texdec-bc1+) 1 2))))
                     (w0 (texdecg-src wb)) (w1 (texdecg-src (sxg-node "add" wb (sxg-const 1)))))
                (declare (type u32 astc w bw bh py px lx ly bidx wb w0 w1))
                (if (= kind +texdec-bc1+)
                    (texdecg-store tidx (sxg-codec-call core::bc1-texel w0 w1 lx ly))
                    (let ((w2 (texdecg-src (sxg-node "add" wb (sxg-const 2))))
                          (w3 (texdecg-src (sxg-node "add" wb (sxg-const 3)))))
                      (declare (type u32 w2 w3))
                      (case kind
                        (2 (texdecg-store tidx (sxg-codec-call core::bc2-texel-words w0 w1 w2 w3 lx ly)))
                        (3 (texdecg-store tidx (sxg-codec-call core::bc3-texel-words w0 w1 w2 w3 lx ly)))
                        (6 (texdecg-store tidx (sxg-codec-call core::bc5-unorm-texel w0 w1 w2 w3 lx ly)))
                        (7 (texdecg-store tidx (sxg-codec-call core::bc5-snorm-texel w0 w1 w2 w3 lx ly)))
                        ((8 9)
                         (sxg-codec-call core::bc6h-texel-words w0 w1 w2 w3 lx ly
                                         (sxg-const (if (= kind +texdec-bc6h-sf16+) 1 0)))
                         (texdecg-px-store (sxg-node "shl" tidx (sxg-const 1))))
                        (10 (texdecg-store tidx (sxg-codec-call core::bc7-texel w0 w1 w2 w3 lx ly)))
                        (t (texdecg-store tidx (sxg-codec-call core::astc-texel w0 w1 w2 w3 bw bh lx ly
                                                               (sxg-node "and" (sxg-param (sxg-const 7))
                                                                         (sxg-const 1))))))))))
          (sxg-when-end m))))
  (sxg-end)
  1)
