;;;; guest-gxm.lisp - the Vita's GXM draw read as guest work: the keys, the indices and the programs.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The GXM state (src/isa/gxm) gives each draw's programs, its textures and
;;;; its indices. What the guest itself says, before any host sees it, is read
;;;; here: the translation's key (each attribute's kind and each texture
;;;; unit's format), the indices as the index format gives them, and the
;;;; USSE program translated to SPIR-V (ussespv.lisp). The GXM -> Vulkan pair
;;;; (gxmvk.lisp) and a GXM -> Metal pair read this one file, so the guest
;;;; side is written once.

(in-package :isel)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (export '(*vita-key* vita-key vita-index vita-max-index vita-translate))

  (declaim (type usse-shade-key *vita-key*))
  (defparameter *vita-key* (make-usse-shade-key))  ; the key of the program translated next (VITA-KEY)

  (defun vita-key (g stage depth-form local-read)
    "the translation's key (*VITA-KEY*, a USSE-SHADE-KEY) for STAGE (0 vertex, 1 fragment) from G -> its hash,
     for the presenter's module cache: each attribute's kind (0, floats: every attribute is fed as its
     format's plan gives, VITA-VERTEX-INPUT) and the SceGxmTextureFormat of each texture unit the stage
     reads (a fragment program's units 0-15, a vertex program's 16-19 as its units 0-3). DEPTH-FORM and
     LOCAL-READ are the host's choices: the depth transform's form and whether the device reads the target's
     colour"
    (declare (type isa.gxm:sgx g) (type u32 stage depth-form local-read))
    (let ((k *vita-key*))
      (dotimes (i 16)
        (let* ((u (if (= stage 0) (if (< i 4) (+ 16 i) 0) i))
               (t0 (aref (isa.gxm:sgx-tex g) (* 4 u)))
               (t1 (aref (isa.gxm:sgx-tex g) (+ (* 4 u) 1)))
               (t3 (aref (isa.gxm:sgx-tex g) (+ (* 4 u) 3))))
          (declare (type u32 u))
          (setf (aref (usk-attr-kind k) i) 0
                (aref (usk-tex-format k) i) (if (and (= stage 0) (>= i 4)) 0 (isa.gxm:gxm-tex-format t0 t1 t3)))))
      (setf (usk-harness k) 0 (usk-local-read k) local-read
            (usk-depth-form k) (if (= depth-form 1) 1 0))
      (ussespv-key-hash k)))

  (defun vita-index (g k)
    "index K of G's draw, 16 or 32-bit as the index format gives it"
    (declare (type isa.gxm:sgx g) (type u32 k))
    (if (= (isa.gxm:sgx-index-format g) 0)
        (mem-read 16 (wrap 32 (+ (isa.gxm:sgx-indices g) (* 2 k))) :le)
        (mem-read 32 (wrap 32 (+ (isa.gxm:sgx-indices g) (* 4 k))) :le)))

  (defun vita-max-index (g)
    "the largest index the draw reads"
    (declare (type isa.gxm:sgx g))
    (let ((m 0))
      (declare (type u32 m))
      (dotimes (k (isa.gxm:sgx-count g)) (setq m (max m (vita-index g k))))
      m))

  (defun vita-translate (gxp stage key)
    "translate the GXP at GXP for STAGE (0 vertex, 1 fragment) under KEY -> the USM: its words, its
     interface and, when it fails, why"
    (declare (type u32 gxp stage) (type usse-shade-key key))
    (ussespv-program gxp (if (= stage 0) (gfx-code shade-stage vertex) (gfx-code shade-stage fragment)) key)))
