;;;; rsxmtltx.lisp - the RSX's textures as Metal textures, and their samplers.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The guest walk and the format plan are the RSX's (src/isa/rsx/texture.lisp)
;;;; and the shared PRESENT-CONVERT. The host calls are the presenter's:
;;;; HOST-MTLP-TEXTURE creates, HOST-MTLP-TEXTURE-COPY uploads, and
;;;; MTL-EMIT-SAMPLER and MTL-EMIT-ARGUMENT-TABLE bind.

(in-package :rsxmtl)

(defmacro present-textures () 32)
(defmacro present-samplers () 64)
(defmacro present-units () 20)

;;; ---- the texture cache --------------------------------------------------------------------------
;;;
;;; The RSX's key is the guest address, the format, the size, the kind (2D,
;;; 3D, cube), the layout, the border and the pitch, and a content hash says
;;; when the bytes changed. The presenter's generic cache (src/present/
;;; texcache.lisp) keys no kind, so a cube and a 2D texture at one address
;;; would collide; this cache carries the kind.

(defstruct (texcache (:conc-name tc-))
  (address (make-array 32 :element-type '(unsigned-byte 64) :initial-element 0)
   :type (simple-array (unsigned-byte 64) (32)))
  (key (make-array 32 :element-type '(unsigned-byte 64) :initial-element 0)
   :type (simple-array (unsigned-byte 64) (32)))
  (hash (make-array 32 :element-type '(unsigned-byte 64) :initial-element 0)
   :type (simple-array (unsigned-byte 64) (32)))
  (image (make-array 32 :element-type '(unsigned-byte 32) :initial-element 0)
   :type (simple-array (unsigned-byte 32) (32)))
  (view (make-array 32 :element-type '(unsigned-byte 64) :initial-element 0)
   :type (simple-array (unsigned-byte 64) (32)))
  (view-image (make-array 32 :element-type '(unsigned-byte 32) :initial-element 0)
   :type (simple-array (unsigned-byte 32) (32)))
  (view-key (make-array 32 :element-type '(unsigned-byte 32) :initial-element 0)
   :type (simple-array (unsigned-byte 32) (32)))
  (view-format (make-array 32 :element-type '(unsigned-byte 32) :initial-element 0)
   :type (simple-array (unsigned-byte 32) (32)))
  (checked (make-array 32 :element-type '(unsigned-byte 32) :initial-element 0)
   :type (simple-array (unsigned-byte 32) (32)))
  (count 0 :type u32)
  (next 0 :type u32)
  ;; this draw's bindings: Metal resource ids and sampler states
  (views (make-array 20 :element-type '(unsigned-byte 64) :initial-element 0)
   :type (simple-array (unsigned-byte 64) (20)))
  (samplers (make-array 20 :element-type '(unsigned-byte 64) :initial-element 0)
   :type (simple-array (unsigned-byte 64) (20)))
  (uploads 0 :type u32)
  (hits 0 :type u32)
  (img-made 0 :type u32)
  (img-retired 0 :type u32)
  (img-freed 0 :type u32)
  (dummy-freed 0 :type u32)
  (device 0 :type u64)
  ;; sampler cache: hash of the SAMPLER fields -> MTLSamplerState handle, kept across draws
  (sampler-key (make-array 64 :element-type '(unsigned-byte 64) :initial-element 0)
   :type (simple-array (unsigned-byte 64) (64)))
  (sampler-handle (make-array 64 :element-type '(unsigned-byte 64) :initial-element 0)
   :type (simple-array (unsigned-byte 64) (64)))
  (sampler-count 0 :type u32)
  (sampler-next 0 :type u32)
  (sampler-made 0 :type u32)
  (sampler-hits 0 :type u32)
  (sampler-retired 0 :type u32)
  (sampler-freed 0 :type u32)
  (refusal (rsxpair:make-texrefusal) :type rsxpair:texrefusal))

(declaim (type texcache *texcache*))
(defvar *texcache* (make-texcache))

(defun present-mtl-texcache-open (p)
  "the device was opened: the texture and sampler caches start empty"
  (declare (type present p))
  (let ((c *texcache*))
    (setf (tc-device c) (pr-device p)
          (tc-count c) 0 (tc-next c) 0 (tc-uploads c) 0 (tc-hits c) 0
          (tc-img-made c) 0 (tc-img-retired c) 0 (tc-img-freed c) 0 (tc-dummy-freed c) 0
          (tc-sampler-count c) 0 (tc-sampler-next c) 0
          (tc-sampler-made c) 0 (tc-sampler-hits c) 0
          (tc-sampler-retired c) 0 (tc-sampler-freed c) 0)
    (rsxpair:texrefusal-reset (tc-refusal c))
    (dotimes (i (present-textures))
      (setf (aref (tc-address c) i) 0 (aref (tc-key c) i) 0
            (aref (tc-image c) i) 0 (aref (tc-hash c) i) 0
            (aref (tc-view c) i) 0 (aref (tc-view-image c) i) 0
            (aref (tc-view-key c) i) 0 (aref (tc-view-format c) i) 0))
    (dotimes (i (present-samplers))
      (setf (aref (tc-sampler-key c) i) 0 (aref (tc-sampler-handle c) i) 0))
    (rsxpair:rsxpair-dummy-reset)
    (dotimes (i (present-units)) (setf (aref (tc-views c) i) 0 (aref (tc-samplers c) i) 0)))
  nil)

(defun present-mtl-texcache-close (p)
  "the device is closing: free the cached samplers, views, images and dummy images; the counters
   stay readable until the next open"
  (declare (type present p))
  (let ((c *texcache*))
    (dotimes (i (tc-sampler-count c))
      (let ((samp (aref (tc-sampler-handle c) i)))
        (declare (type (unsigned-byte 64) samp))
        (when (/= samp 0)
          (host-mtlp-release samp)
          (setf (tc-sampler-freed c) (+ (tc-sampler-freed c) 1))))
      (setf (aref (tc-sampler-key c) i) 0 (aref (tc-sampler-handle c) i) 0))
    (dotimes (i (present-textures))
      (let ((view (aref (tc-view c) i)))
        (declare (type (unsigned-byte 64) view))
        (when (/= view 0)
          (host-mtlp-release view)))
      (setf (aref (tc-view c) i) 0 (aref (tc-view-image c) i) 0
            (aref (tc-view-key c) i) 0 (aref (tc-view-format c) i) 0))
    (dotimes (i (tc-count c))
      (let ((image (aref (tc-image c) i)))
        (declare (type u32 image))
        (when (/= image 0)
          (host-mtlp-image-free image)
          (setf (tc-img-freed c) (+ (tc-img-freed c) 1))))
      (setf (aref (tc-address c) i) 0 (aref (tc-key c) i) 0
            (aref (tc-image c) i) 0 (aref (tc-hash c) i) 0
            (aref (tc-checked c) i) 0))
    (rsxpair:rsxpair-dummy-clear p)
    (setf (tc-count c) 0 (tc-next c) 0 (tc-sampler-count c) 0 (tc-sampler-next c) 0
          (tc-device c) 0)
    (dotimes (i (present-units)) (setf (aref (tc-views c) i) 0 (aref (tc-samplers c) i) 0)))
  nil)

;;; the pair's sentence of a refused texture, and its count in the status line

(defun rsxpair:present-format-why (code use)
  "why Metal has no pixel format for guest format CODE for USE"
  (declare (type u32 code) (type u8 use))
  (declare (ignore code use))
  (host-write-string " has no Metal pixel format for this use"))

(defun rsxpair:rsxpair-present-status-suffix ()
  "the Metal texture cache counters"
  (host-write-string " textures ") (host-write-udec (tc-uploads *texcache*))
  (host-write-string " without a format ") (host-write-udec (rsxpair:texrefusal-count (tc-refusal *texcache*)))
  nil)

;;; ---- the RSX's texture control -------------------------------------------------------------------

(defun rsxpair:rsxpair-srgb-source (code)
  "the Metal pixel format of guest CODE whose sRGB plan and sibling a view of it may use"
  (declare (type u32 code))
  (mtl-format-of code :texture-srgb))

(defun rsxpair:rsxpair-srgb-format (fmt)
  "the sampled _sRGB sibling of Metal pixel format FMT (0: none)"
  (declare (type u32 fmt))
  (mtl-srgb-format fmt))

(defun rsxpair:rsxpair-texture-channel (code c)
  "the guest component a view of CODE reads for Metal channel C"
  (declare (type u32 code) (type u8 c))
  (mtl-texture-channel code c))

(defun rsxpair:rsxpair-srgb-channel (code c)
  "the guest component a view of CODE's sRGB plan reads for Metal channel C"
  (declare (type u32 code) (type u8 c))
  (mtl-texture-channel-use code :texture-srgb c))

;;; ---- the texture cache --------------------------------------------------------------------------

(define-present-convert present-convert-texture :texture)
(define-present-convert present-convert-texture-srgb :texture-srgb)
(define-present-convert present-convert-shadow :shadow)
(define-present-convert present-convert-color :color)

(defun rsxpair:rsxpair-texture-convert (code use src dst n gbytes hbytes)
  "N blocks of CODE for USE (0 texture, 1 shadow, 2 colour, 3 texture-srgb)"
  (declare (type u32 code src dst n gbytes hbytes) (type u8 use))
  (case use
    (0 (present-convert-texture code src dst n gbytes hbytes))
    (1 (present-convert-shadow code src dst n gbytes hbytes))
    (2 (present-convert-color code src dst n gbytes hbytes))
    (otherwise (present-convert-texture-srgb code src dst n gbytes hbytes))))

(defun present-upload-level (p g u use image face level base)
  "level LEVEL of face FACE of unit U's texture (guest BASE) into IMAGE -> 0, or 1 when full"
  (declare (type present p) (type gfx g) (type u8 u use level) (type u32 image face base))
  (multiple-value-bind (code layout w h d pitch border wb hb dl gbytes hbytes start size)
      (rsxpair:rsxpair-level g u use level base)
    (declare (ignore code layout w h d pitch border gbytes))
    (let ((at (present-align p)))
    (declare (type u32 at size))
    (when (> (+ at size) (pr-upload-size p))
      (return-from present-upload-level 1))
    (dotimes (z dl)
      (dotimes (y hb)
        (let ((row (wrap 32 (+ at (* hbytes wb (+ y (* hb z)))))))
          (if (= layout (gfx-code texture-layout linear))
              (present-convert code use
                               (wrap 32 (+ start (rsx-texel-offset code layout w h d pitch border level 0 y z)))
                               row wb gbytes hbytes)
              (dotimes (x wb)
                (present-convert code use
                                 (wrap 32 (+ start (rsx-texel-offset code layout w h d pitch border level x y z)))
                                 (wrap 32 (+ row (* x hbytes)))
                                 1 gbytes hbytes))))))
    (setf (pr-upload p) (+ at size))
    (host-mtlp-texture-copy image level face (rsx-level-extent w level) (rsx-level-extent h level) dl
                            (* wb hbytes) at)
    0)))

(defun present-upload-texture (p g u use image)
  "every level and face of unit U's texture into IMAGE -> 0, 1 when it did not fit"
  (declare (type present p) (type gfx g) (type u8 u use) (type u32 image))
  (let* ((code (gfx-ref g texture u format))
         (face-bytes (rsx-texture-face-bytes code (gfx-ref g texture u layout) (gfx-ref g texture u width)
                                             (gfx-ref g texture u height) (gfx-ref g texture u depth)
                                             (gfx-ref g texture u pitch) (gfx-ref g texture u border)
                                             (gfx-ref g texture u levels)))
         (base (wrap 32 (gfx-ref g texture u address))))
    (dotimes (f (present-texture-faces g u))
      (dotimes (l (gfx-ref g texture u levels))
        (unless (= (present-upload-level p g u use image f l (wrap 32 (+ base (* f face-bytes)))) 0)
          (return-from present-upload-texture 1))))
    (setf (tc-uploads *texcache*) (+ (tc-uploads *texcache*) 1))
    0))

(defun present-upload-entry (p g u use image)
  "unit U's texture into IMAGE, with the open pass ended first (a copy is a compute encoder)"
  (declare (type present p) (type gfx g) (type u8 u use) (type u32 image))
  (present-end-pass p)
  (present-upload-texture p g u use image))

(defun present-mtl-format-use (code use)
  "the Metal pixel format of guest texture CODE for USE (0 texture, 1 shadow, 3 texture-srgb)"
  (declare (type u32 code) (type u8 use))
  (cond ((= use 3) (mtl-format-of code :texture-srgb))
        ((= use 1) (mtl-format-of code :shadow))
        (t (mtl-format-of code :texture))))

(defun present-texture-image (p g u use)
  "unit U's guest texture as a Metal texture, uploaded when new or changed -> the cache entry + 1, or 0"
  (declare (type present p) (type gfx g) (type u8 u use))
  (let* ((c *texcache*) (address (gfx-ref g texture u address)) (key (present-texture-key g u))
         (frame (wrap 32 (+ (pr-frames p) 1))) (bytes (present-texture-bytes g u)))
    (declare (type u32 frame bytes))
    (multiple-value-bind (slot action)
        (rsxpair:rsxpair-cache-lookup address key frame bytes (tc-count c) (tc-next c)
                                      (present-textures) (tc-address c) (tc-key c)
                                      (tc-hash c) (tc-checked c))
      (case action
        (0 (setf (tc-hits c) (+ (tc-hits c) 1)) (+ slot 1))
        (1 (present-upload-entry p g u use (aref (tc-image c) slot))
           (setf (tc-hits c) (+ (tc-hits c) 1))
           (+ slot 1))
        (2
         (let* ((code (gfx-ref g texture u format))
                (mtlf (present-mtl-format-use code use))
                (faces (present-texture-faces g u))
                (flags (logior (if (= (gfx-ref g texture u kind) (gfx-code texture-kind d3)) 2 0)
                               (if (= faces 6) 4 0))))
           (when (= mtlf 0)
             (rsxpair:present-texture-no-format (tc-refusal c) code 0)
             (return-from present-texture-image 0))
           (when (= slot (tc-count c))
             (setf (tc-count c) (+ (tc-count c) 1)))
           (setf (tc-next c) (mod (+ slot 1) (present-textures)))
           ;; the slot's old image may still be read by a frame in flight: retire it
           (let ((old (aref (tc-image c) slot)))
             (declare (type u32 old))
             (when (/= old 0)
               (if (= (present-retire-image p old) 1)
                   (setf (tc-img-retired c) (+ (tc-img-retired c) 1))
                   (progn
                     (host-mtlp-image-free old)
                     (setf (tc-img-freed c) (+ (tc-img-freed c) 1))))))
           ;; host-mtlp-texture takes layers before levels: array layers are the faces
           (let ((image (host-mtlp-texture (gfx-ref g texture u width) (gfx-ref g texture u height)
                                           (gfx-ref g texture u depth) faces
                                           (gfx-ref g texture u levels) mtlf flags)))
             (setf (aref (tc-address c) slot) address
                   (aref (tc-key c) slot) key
                   (aref (tc-image c) slot) image
                   (aref (tc-checked c) slot) frame
                   (aref (tc-hash c) slot) (present-texture-hash (wrap 32 address) bytes))
             (when (= image 0)
               (setf (aref (tc-address c) slot) 0 (aref (tc-key c) slot) 0)
               (return-from present-texture-image 0))
             (setf (tc-img-made c) (+ (tc-img-made c) 1))
             (present-upload-entry p g u use image)
             (+ slot 1))))
        (otherwise 0)))))

;;; ---- views, samplers, and the draw's units --------------------------------------------------------

(defun present-sampler (p g u)
  "unit U's Metal sampler, from the cache or made; a replaced sampler is retired"
  (declare (type present p) (type gfx g) (type u8 u))
  (let* ((c *texcache*) (dev (pr-device p)) (key (present-sampler-key g u)))
    (declare (type (unsigned-byte 64) dev key))
    (when (/= (tc-device c) dev)
      ;; a new device's cache starts empty: the old handles belonged to the old device
      (setf (tc-sampler-count c) 0 (tc-sampler-next c) 0 (tc-device c) dev))
    (dotimes (i (tc-sampler-count c))
      (when (= (aref (tc-sampler-key c) i) key)
        (setf (tc-sampler-hits c) (+ (tc-sampler-hits c) 1))
        (return-from present-sampler (aref (tc-sampler-handle c) i))))
    (let ((samp (mtl-emit-sampler *present-arena* dev g u)))
      (declare (type (unsigned-byte 64) samp))
      (when (= samp 0)
        (return-from present-sampler 0))
      (let ((slot 0))
        (declare (type u32 slot))
        (if (< (tc-sampler-count c) (present-samplers))
            (progn
              (setq slot (tc-sampler-count c))
              (setf (tc-sampler-count c) (+ (tc-sampler-count c) 1)))
            (progn
              (setq slot (tc-sampler-next c))
              (setf (tc-sampler-next c) (mod (+ slot 1) (present-samplers)))
              (let ((old (aref (tc-sampler-handle c) slot)))
                (declare (type (unsigned-byte 64) old))
                (when (/= old 0)
                  (if (= (present-retire-object p old) 1)
                      (setf (tc-sampler-retired c) (+ (tc-sampler-retired c) 1))
                      (progn
                        (host-mtlp-wait)
                        (host-mtlp-release old)
                        (setf (tc-sampler-freed c) (+ (tc-sampler-freed c) 1))))))))
        (setf (aref (tc-sampler-key c) slot) key
              (aref (tc-sampler-handle c) slot) samp
              (tc-sampler-made c) (+ (tc-sampler-made c) 1))
        samp))))

;;; the dummy of an unbound unit: rsxpair's policy over these four host hooks
(defun rsxpair:rsxpair-dummy-image (p k depth cube layers)
  "a 1 x 1 Metal texture for some kind -> its image id"
  (declare (type present p) (type u32 k layers) (type u1 depth cube))
  (declare (ignore p k cube))
  (host-mtlp-texture 1 1 1 layers 1
                     (if (= depth 1) (mtl-value MTLPixelFormatDepth16Unorm)
                         (mtl-value MTLPixelFormatRGBA8Unorm))
                     0))

(defun rsxpair:rsxpair-dummy-free (p image)
  "free dummy IMAGE at close"
  (declare (type present p) (type u32 image))
  (declare (ignore p))
  (host-mtlp-image-free image)
  (setf (tc-dummy-freed *texcache*) (+ (tc-dummy-freed *texcache*) 1))
  nil)

(defun rsxpair:rsxpair-dummy-upload (p image layers depth)
  "write the zero into each of IMAGE's faces"
  (declare (type present p) (type u32 image layers) (type u1 depth))
  (let ((bytes (if (= depth 1) 2 4)))
    (declare (type u32 bytes))
    (let ((at (present-align p)))
      (host-mtlp-put32 at 0)
      (present-end-pass p)
      (dotimes (f layers) (host-mtlp-texture-copy image 0 f 1 1 1 bytes at))
      (setf (pr-upload p) (+ at bytes))))
  nil)

(defun rsxpair:rsxpair-dummy-bind (p image layers depth)
  "the Metal texture handle IMAGE binds"
  (declare (type present p) (type u32 image layers) (type u1 depth))
  (declare (ignore p layers depth))
  (host-mtlp-image-handle image))

(defun present-mtl-view-type (g u)
  "unit U's MTLTextureType: 2D, 3D or cube"
  (declare (type gfx g) (type u8 u))
  (case (rsxpair:rsxpair-view-kind g u)
    (1 (mtl-value MTLTextureType3D))
    (2 (mtl-value MTLTextureTypeCube))
    (otherwise (mtl-value MTLTextureType2D))))

(defun present-prepare-unit (p g u)
  "unit U's Metal view and sampler for this draw"
  (declare (type present p) (type gfx g) (type u8 u))
  (let* ((c *texcache*)
         (code (gfx-ref g texture u format))
         (shadow (present-texture-shadow-p g u))
         (by-view (if (or (= (gfx-ref g texture u enable) 0) shadow) 0
                      (present-srgb-by-view code (gfx-ref g texture u srgb))))
         (use (cond ((/= by-view 0) 3) (shadow 1) (t 0))))
    (declare (type u32 code use))
    (if (or (= (gfx-ref g texture u enable) 0)
            (= (gfx-ref g texture u kind) (gfx-code texture-kind none)))
        (let ((d (rsxpair:present-dummy p (gfx-ref g texture u kind))))
          (setf (aref (tc-views c) u) d
                (aref (tc-samplers c) u) (present-sampler p g u)))
        (let ((entry (present-texture-image p g u use)))
          (if (= entry 0)
              (setf (aref (tc-views c) u) 0 (aref (tc-samplers c) u) 0)
              (let* ((slot (- entry 1))
                     (image (aref (tc-image c) slot))
                     (base (present-mtl-format-use code use))
                     (fmt (if (= by-view 0) base
                              (let ((s (mtl-srgb-format base))) (if (= s 0) base s))))
                     (sw (rsxpair:present-swizzle-word code g u (if (= by-view 0) 0 1) 0)))
                (declare (type u32 slot sw base fmt))
                (when (or (= (aref (tc-view c) slot) 0)
                          (/= (aref (tc-view-image c) slot) image)
                          (/= (aref (tc-view-key c) slot) sw)
                          (/= (aref (tc-view-format c) slot) fmt))
                  (let ((old (aref (tc-view c) slot)))
                    (declare (type (unsigned-byte 64) old))
                    (when (/= old 0)
                      (unless (= (present-retire-object p old) 1)
                        (host-mtlp-wait)
                        (host-mtlp-release old))))
                  (setf (aref (tc-view c) slot)
                        (mtl-emit-texture-view *present-arena* (pr-device p)
                                               (host-mtlp-image-handle image)
                                               fmt
                                               (present-mtl-view-type g u)
                                               sw
                                               (gfx-ref g texture u levels)
                                               (present-texture-faces g u))
                        (aref (tc-view-image c) slot) image
                        (aref (tc-view-key c) slot) sw
                        (aref (tc-view-format c) slot) fmt))
                (setf (aref (tc-views c) u) (aref (tc-view c) slot)
                      (aref (tc-samplers c) u) (present-sampler p g u))))))))

(defun present-prepare-textures (p rsx mask)
  "the texture and sampler of each unit in MASK for the coming draw"
  (declare (type present p) (type rsx rsx) (type u32 mask))
  (let ((g (rsx-gfx rsx)))
    (dotimes (u (present-units))
      (when (logbitp u mask)
        (present-prepare-unit p g u))))
  nil)

(defparameter *vp-views* (make-array 20 :element-type '(unsigned-byte 64) :initial-element 0)
  "the vertex table's four texture views at slots 0..3")
(defparameter *vp-samplers* (make-array 20 :element-type '(unsigned-byte 64) :initial-element 0)
  "the vertex table's four samplers at slots 0..3")

(defun present-bind-textures (p rsx mask)
  "bind the fragment units 0..15 and the vertex units 16..19 through their own tables"
  (declare (type present p) (type rsx rsx) (type u32 mask) (ignore rsx))
  (let ((c *texcache*) (fs (logand mask #xFFFF)) (vs (ash (logand mask #xF0000) -16)))
    (declare (type u32 fs vs))
    (dotimes (u 16)
      (when (or (= (aref (tc-views c) u) 0) (= (aref (tc-samplers c) u) 0))
        (setq fs (logand fs (lognot (ash 1 u))))))
    (dotimes (u 4)
      (let ((g (+ 16 u)))
        (declare (type u32 g))
        (if (or (= (aref (tc-views c) g) 0) (= (aref (tc-samplers c) g) 0))
            (progn
              (setq vs (logand vs (lognot (ash 1 u))))
              (setf (aref *vp-views* u) 0 (aref *vp-samplers* u) 0))
            (setf (aref *vp-views* u) (aref (tc-views c) g)
                  (aref *vp-samplers* u) (aref (tc-samplers c) g)))))
    (when (/= fs 0)
      (mtl-emit-argument-table *present-arena* (pr-enc p) (pr-arg-table p) fs
                               (tc-views c) (tc-samplers c)
                               (mtl-value MTLRenderStageFragment)))
    (when (/= vs 0)
      (mtl-emit-argument-table *present-arena* (pr-enc p) (pr-arg-table-vs p) vs
                               *vp-views* *vp-samplers*
                               (mtl-value MTLRenderStageVertex)))
    nil))
