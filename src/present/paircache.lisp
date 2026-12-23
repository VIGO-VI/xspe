;;;; paircache.lisp - what a GPU's pair onto Vulkan keeps between draws: its shader modules, samplers, image views, decoded textures, a dummy image.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The pairs src/isel/picavk.lisp (the 3DS's PICA200) and src/isel/gxvk.lisp
;;;; (the GameCube's GX) each keep one PAIR-CACHE: shader modules by the key
;;;; of the state they were written from (64; the vertex shader, made first,
;;;; keeps slot 0 when the cache is full), VkSamplers by the key of a
;;;; sampler's fields (32), image views by image (64), decoded textures by
;;;; address and key (32, each checked against a hash of its bytes once a
;;;; frame by the pair: a full cache replaces one not used this frame), the
;;;; descriptor writes of a draw's textures, and a 1 x 1 image for a unit
;;;; nothing samples. What a pair hashes and decodes is its own; what each reads
;;;; back or loads of a depth image, its texels as integers, is shared.

(in-package :present)

;;; ---- modules --------------------------------------------------------------------------------------

(defmacro define-pair-module (name cache maker g fragment-key pair)
  "(NAME p G kind): the vertex shader (KIND 0) or the fragment shader of state G -> its slot + 1 in CACHE, 0 on
   failure (said, as PAIR's); made by (MAKER arena device G kind), the fragment shader kept by FRAGMENT-KEY, a
   form of the caller's symbol G"
  `(defun ,name (p ,g kind)
     (declare (type present p) (type gfx ,g) (type u8 kind))
     (let* ((key (if (= kind 0) 1 ,fragment-key)) (found (pair-module-find ,cache key)))
       (declare (type u64 key) (type u32 found))
       (unless (= found 0) (return-from ,name found))
       (let ((h (,maker *present-arena* (pr-device p) ,g kind)))
         (declare (type u64 h))
         (vka-reset *present-arena*)
         (when (= h 0)
           (host-write-string (if (= kind 0)
                                  ,(concatenate 'string pair ": the vertex shader could not be made")
                                  ,(concatenate 'string pair ": a fragment shader could not be made")))
           (host-newline)
           (return-from ,name 0))
         (pair-module-store ,cache p key h)))))

(defun pair-view (c p image levels cube)
  "an RGBA8 view of IMAGE's LEVELS levels (CUBE 1: its six layers as a cube), from the cache or made -> its
   handle, 0 on failure"
  (declare (type pair-cache c) (type present p) (type u32 image levels cube))
  (pair-view-of c p image 37 (if (= cube 1) (vk-value VK_IMAGE_VIEW_TYPE_CUBE) (vk-value VK_IMAGE_VIEW_TYPE_2D))
                #x06050403 (vk-value VK_IMAGE_ASPECT_COLOR_BIT) levels (if (= cube 1) 6 1)))

;;; ---- depth texels ---------------------------------------------------------------------------------
;;; A depth image's texel as a copy to or from a buffer holds it: 2 bytes for D16, 4 for the
;;; 24-bit formats (the depth in the low 24 bits) and D32_SFLOAT (its float's bits)

(defun pair-depth-texel (vkf)
  "the bytes of a texel of the depth aspect of Vulkan format VKF in a copy to or from a buffer"
  (declare (type u32 vkf))
  (if (or (= vkf (vk-value VK_FORMAT_D16_UNORM)) (= vkf (vk-value VK_FORMAT_D16_UNORM_S8_UINT))) 2 4))

(defun pair-depth-float-p (vkf)
  (declare (type u32 vkf))
  (or (= vkf (vk-value VK_FORMAT_D32_SFLOAT)) (= vkf (vk-value VK_FORMAT_D32_SFLOAT_S8_UINT))))

(defun pair-depth-to-bits (vkf texel bits)
  "a depth TEXEL of Vulkan format VKF as an integer depth of BITS (16 or 24) bits"
  (declare (type u32 vkf texel) (type u8 bits))
  (let ((top (- (ash 1 bits) 1)))
    (declare (type u32 top))
    (cond ((pair-depth-float-p vkf)
           (let ((d (min 1.0 (max 0.0 (bits-f32 texel)))))
             (declare (type single-float d))
             (min top (truncate (+ (* d (float top 1.0)) 0.5)))))
          ((= (pair-depth-texel vkf) 2)
           (if (= bits 16) (ldb (byte 16 0) texel) (logior (ash (ldb (byte 16 0) texel) 8) (ldb (byte 8 8) texel))))
          (t (let ((v (ldb (byte 24 0) texel)))
               (if (= bits 24) v (ash v -8)))))))

(defun pair-depth-from-bits (vkf v bits)
  "an integer depth V of BITS (16 or 24) bits as a texel of Vulkan format VKF's depth aspect"
  (declare (type u32 vkf v) (type u8 bits))
  (let* ((top (- (ash 1 bits) 1)) (v (min v top)))
    (declare (type u32 top v))
    (cond ((pair-depth-float-p vkf) (f32-bits (/ (float v 1.0) (float top 1.0))))
          ((= (pair-depth-texel vkf) 2) (if (= bits 16) v (ash v -8)))
          (t (if (= bits 24) v (logior (ash v 8) (ash v -8)))))))

(defun pair-put-depth-texel (at idx tb vkf v bits)
  "encode integer depth V (BITS wide) for Vulkan format VKF and write texel IDX (TB bytes) into upload AT"
  (declare (type u32 at idx tb vkf v) (type u8 bits))
  (let ((d (pair-depth-from-bits vkf v bits)) (o (+ at (* tb idx))))
    (declare (type u32 d o))
    (if (= tb 2) (host-vkp-put16 o d) (host-vkp-put32 o d)))
  nil)

(defun pair-get-depth-texel (idx tb vkf bits)
  "read depth texel IDX (TB bytes) of Vulkan format VKF from the readback buffer as a BITS-wide integer"
  (declare (type u32 idx tb vkf) (type u8 bits))
  (pair-depth-to-bits vkf (host-vkp-get (* tb idx) tb) bits))

(defun pair-ready-mask (c n)
  "bitmask of texture units 0..N-1 in pair-cache C having both a non-zero view and a non-zero sampler"
  (declare (type pair-cache c) (type u32 n))
  (let ((m 0))
    (declare (type u32 m))
    (dotimes (u n m)
      (unless (or (= (aref (pc-views c) u) 0) (= (aref (pc-samplers c) u) 0))
        (setq m (logior m (ash 1 u)))))))

;;; ---- a draw's textures ----------------------------------------------------------------------------

(defun pair-bind-textures (c p mask &optional (color-view 0))
  "set 0's descriptors for the draw (after the pipeline) from the bindings in MASK, and with COLOR-VIEW not 0
   that colour attachment read in place (binding 20) -> 1, or 0 when none could be made"
  (declare (type pair-cache c) (type present p) (type u32 mask) (type u64 color-view))
  (let ((m mask) (ok 1))
    (declare (type u32 m ok))
    (dotimes (u 20)
      (when (or (= (aref (pc-views c) u) 0) (= (aref (pc-samplers c) u) 0))
        (setq m (logand m (lognot (ash 1 u))))))
    (unless (and (= m 0) (= color-view 0))
      (let ((writes (vk-texture-writes *present-arena* m (pc-views c) (pc-samplers c) (pc-layouts c) color-view)))
        (declare (type u64 writes))
        (setq ok (if (= writes 0)
                     0
                     (prog1
                         (vk-emit-descriptors *present-arena* (pr-cb p) (pr-layout p) (pr-device p) (host-vkp-texture-pool)
                                              (host-vkp-texture-set-layout)
                                              (+ (logcount m) (if (= color-view 0) 0 1)) writes)
                       (present-vkcache-invalidate-binds)))))
      (vka-reset *present-arena*))
    ok))

(defun pair-bind-upload-vbs (c p)
  "bind this draw's active upload-buffer vertex bindings from pair-cache C"
  (declare (type pair-cache c) (type present p))
  (dotimes (b (pc-vb-count c))
    (present-emit-upload-vb p b (aref (pc-vb-offsets c) b)))
  nil)
