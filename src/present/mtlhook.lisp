;;;; mtlhook.lisp - what the shared replay layer asks of its host GPU, as Metal's calls.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The RH-* forms of src/core/gfx/pairtab.lisp and src/core/gfx/replay.lisp for Metal 4 (Vulkan's: vkhook.lisp). The
;;;; ones that need more than one call are functions of mtlgfx.lisp.

(in-package :present)

;;; ---- the upload space ----

(defmacro rh-put32 (at v) `(host-mtlp-put32 ,at ,v))
(defmacro rh-put-guest (at ea bytes swap) `(host-mtlp-put-guest ,at ,ea ,bytes ,swap))
(defmacro rh-put-guest-strided (at ea count stride bytes step swap)
  `(host-mtlp-put-guest-strided ,at ,ea ,count ,stride ,bytes ,step ,swap))
(defmacro rh-put-constants (at words bytes) `(host-mtlp-put-constants ,at ,words ,bytes))
(defmacro rh-put-indices (at ea count wide restart restart-index)
  "the guest's COUNT indices as u32 at AT -> the largest, #xFFFFFFFF when they do not fit"
  `(host-mtlp-put-indices ,at ,ea ,count ,wide ,restart ,restart-index))
(defmacro rh-put-quad-indices (at quads first) `(host-mtlp-put-quad-indices ,at ,quads ,first))

;;; ---- images, views, samplers, modules ----

(defmacro rh-texture (w h d layers levels format flags)
  "a sampled texture: FLAGS bit 0 a cube, 1 a volume, 2 viewed in its _sRGB format too, which are bits 2 to 4 here"
  `(host-mtlp-texture ,w ,h ,d ,layers ,levels ,format (ash ,flags 2)))
(defmacro rh-texture-copy (image level layer w h d at) `(present-mtl-texture-copy ,image ,level ,layer ,w ,h ,d ,at))
(defmacro rh-image-use (image use) "Metal has no layouts: the passes' barriers order the uses" (declare (ignore image use)) nil)
(defmacro rh-image-free (image) `(present-mtl-image-free ,image))
(defmacro rh-image-gen (image) "how often IMAGE's number was given to a new image" `(host-mtlp-image-gen ,image))
(defmacro rh-image-copy (src dst level layer w h) `(host-mtlp-image-copy ,src ,dst ,level ,layer ,w ,h))
(defmacro rh-view-make (p image format view-type swizzle aspect levels layers)
  "a view; a depth format's view is of its depth: Metal has no aspect (ASPECT is always RH-ASPECT's 0)"
  (declare (ignore aspect))
  `(prog1 (mtl-emit-texture-view *present-arena* (pr-device ,p) (host-mtlp-image-handle ,image)
                                 ,format ,view-type ,swizzle ,levels ,layers)
     (mtla-reset *present-arena*)))
(defmacro rh-view-free (p view) "after the frames in flight" `(present-mtl-retire ,p ,view))
(defmacro rh-sampler-make (p g u)
  `(prog1 (mtl-emit-sampler *present-arena* (pr-device ,p) ,g ,u) (mtla-reset *present-arena*)))
(defmacro rh-sampler-free (p sampler) `(present-mtl-retire ,p ,sampler))
(defmacro rh-module-free (device module)
  "a stage's function: a cached pipeline's key holds its address, which a new function must not have, so it stays"
  (declare (ignore device module))
  nil)
(defmacro rh-pipeline-free (p pipeline) `(present-mtl-retire ,p ,pipeline))

(defmacro rh-layout (use) "Metal has no layouts" (ecase use ((:sampled :depth :self) 0)))
(defmacro rh-sampled-image (p g image self)
  "IMAGE, a target a draw of G samples, made ready -> the image to sample: a copy of it when the draw's pass has it (SELF
   or its depth), as a tile's memory is not what the sampler reads"
  (declare (ignore self))
  `(present-mtl-sampled-image ,p ,g ,image))
(defmacro rh-view-type (kind) `(present-mtl-view-type ,kind))
(defmacro rh-view-2d () `(mtl-value MTLTextureType2D))
(defmacro rh-view-cube () `(mtl-value MTLTextureTypeCube))
(defmacro rh-aspect (depth stencil) (declare (ignore depth stencil)) 0)

;;; ---- formats: a guest format's plan on this host (src/lib/texfmt) ----

(defmacro rh-format-of (code use) `(mtl-format-of ,code ,use))
(defmacro rh-format-transform (code use) `(mtl-format-transform ,code ,use))
(defmacro rh-format-host-bytes (code use) `(mtl-format-host-bytes ,code ,use))
(defmacro rh-texture-channel (code c) `(mtl-texture-channel ,code ,c))
(defmacro rh-srgb-format (format) `(mtl-srgb-format ,format))
(defmacro rh-depth-format-p (format) `(mtl-depth-format-p ,format))
(defmacro rh-surface-format (code) `(present-surface-mtl-format ,code))
(defmacro rh-rtt-view-format (surface-format code) `(present-mtl-rtt-view-format ,surface-format ,code))
(defmacro rh-dummy-depth-format () `(mtl-value MTLPixelFormatDepth16Unorm))
(defmacro rh-rgba8-format () `(mtl-value MTLPixelFormatRGBA8Unorm))
(defmacro rh-vec4-vertex-format () `(mtl-value MTLPixelFormatRGBA32Float))
(defmacro rh-convert-be (use code src dst n gbytes hbytes)
  "N big-endian guest elements/blocks of CODE from SRC (GBYTES apart) to upload DST (HBYTES apart), as Metal's plan of
   the format says: repacked, or their bytes swapped"
  (let ((cv (gensym "CODE")) (sv (gensym "SRC")) (dv (gensym "DST")) (nv (gensym "N"))
        (gv (gensym "GB")) (hv (gensym "HB")) (tr (gensym "TR")) (kv (gensym "K")) (s (gensym "S")) (d (gensym "D")))
    `(let* ((,cv ,code) (,sv ,src) (,dv ,dst) (,nv ,n) (,gv ,gbytes) (,hv ,hbytes) (,tr (mtl-format-transform ,cv ,use)))
       (declare (type u32 ,cv ,sv ,dv ,nv ,gv ,hv ,tr))
       (if (= ,tr 1)
           (dotimes (,kv ,nv)
             (let ((,s (wrap 32 (+ ,sv (* ,kv ,gv)))) (,d (+ ,dv (* ,kv ,hv))))
               (declare (type u32 ,s ,d) (ignorable ,s ,d))
               (macrolet ((rd (bytes off) `(mem-read ,(* 8 bytes) (+ ,',s ,off)))
                          (wr (bytes off val)
                            (ecase bytes
                              (1 `(host-mtlp-put8 (+ ,',d ,off) ,val))
                              (2 `(host-mtlp-put16 (+ ,',d ,off) ,val))
                              (4 `(host-mtlp-put32 (+ ,',d ,off) ,val))
                              (8 `(let ((v64 ,val))
                                    (host-mtlp-put32 (+ ,',d ,off) (ldb (byte 32 0) v64))
                                    (host-mtlp-put32 (+ ,',d ,off 4) (ldb (byte 32 32) v64)))))))
                 (mtl-repack ,cv ,use rd wr))))
           (if (= ,gv ,hv)
               (host-mtlp-put-guest ,dv ,sv (* ,nv ,gv) ,tr)
               (host-mtlp-put-guest-strided ,dv ,sv ,nv ,gv ,hv ,hv ,tr))))))

;;; ---- a block format the device lacks: none is decoded, one with no plan is refused by name ----

(defmacro rh-decode-kind (code) (declare (ignore code)) 0)
(defmacro rh-decode-format (code) (declare (ignore code)) 0)
(defmacro rh-decode-bytes (code) (declare (ignore code)) 0)
(defmacro rh-decode-astc-p (kind) (declare (ignore kind)) nil)
(defmacro rh-decode-reserve (p src-bytes out-bytes) (declare (ignore p src-bytes out-bytes)) #xFFFFFFFF)
(defmacro rh-decode-dst () 0)
(defmacro rh-decode-slices (&rest args) (declare (ignore args)) 0)

;;; ---- clip space, primitives, the context ----

(defmacro rh-clip-y (y) "a clip-space Y scale or offset, given for Y down, as the host's clip space has it: up" `(- ,y))
(defmacro rh-clip-z-scale (g)
  "z's scale into Metal's clip volume, [0, w]: Metal has no state for a guest whose z is clipped to [-w, w]"
  `(if (= (gfx-ref ,g raster depth-negative-one) 1) 0.5 1.0))
(defmacro rh-clip-z-offset (g) `(if (= (gfx-ref ,g raster depth-negative-one) 1) 0.5 0.0))
(defmacro rh-triangle-fan-p () "1 when the host draws triangle fans" 0)
(defmacro rh-provoking-last-p (g) "Metal takes a flat colour from the first vertex, always" (declare (ignore g)) 0)
(defmacro rh-pixel (x y) "the shown picture's texel, RRGGBBAA (the tests' look at it)" `(host-mtlp-pixel ,x ,y))
(defmacro rh-dump (path) "the shown picture as a PPM file" `(host-mtlp-dump ,path))
(defmacro rh-ctx () "the replay state, a REPLAY" `*mtlgfx*)
