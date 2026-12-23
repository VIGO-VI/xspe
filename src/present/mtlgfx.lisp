;;;; mtlgfx.lisp - Metal 4's own part of the shared draw replay: stage functions, bindings, the draw, read-back.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; src/core/gfx/replay.lisp is the PRESENT-REPLAY-* interface for every host; mtlhook.lisp gives it Metal's calls, and
;;;; this file what takes more than one (vkgfx.lisp's place on Vulkan). A stage is a core:grv graph through grvair.lisp;
;;;; it names no guest GPU.

(in-package :present)

(defmacro present-mtl-snapshots () 8)

(defstruct (mtlgfx (:include replay) (:conc-name mgx-))
  (closing 0 :type u1)                  ; the GPU is idle for good: an object is released at once
  (kept 0 :type u32)                    ; objects the full retirement ring could not take: they live until the end
  ;; the copies of targets that a draw samples and draws to at once: the target, how often its number was reused, the copy
  (snap-image (make-array 8 :element-type 'u32 :initial-element 0) :type (simple-array u32 (8)))
  (snap-gen (make-array 8 :element-type 'u32 :initial-element 0) :type (simple-array u32 (8)))
  (snap-copy (make-array 8 :element-type 'u32 :initial-element 0) :type (simple-array u32 (8)))
  (snap-next 0 :type u32)
  (snapshots 0 :type u32)               ; the times one was filled
  (unsnapped 0 :type u32)               ; the times one could not be
  (writebacks 0 :type u32))

(declaim (type mtlgfx *mtlgfx*))
(defparameter *mtlgfx* (make-mtlgfx))

;;; ---- objects: freed when no frame in flight uses them ----

(defun present-mtl-kept (c)
  "an object the full retirement ring could not take is kept, never freed under the GPU; said once"
  (declare (type mtlgfx c))
  (when (= (mgx-kept c) 0)
    (host-write-string "present: more Metal objects were replaced in one frame than are kept for release; the rest live until the end")
    (host-newline))
  (setf (mgx-kept c) (+ (mgx-kept c) 1))
  nil)

(defun present-mtl-retire (p handle)
  "release the Metal object HANDLE after the frames in flight"
  (declare (type present p) (type u64 handle))
  (cond ((= handle 0) nil)
        ((= (mgx-closing *mtlgfx*) 1) (present-release-retired p handle))
        ((= (present-retire-object p handle) 0) (present-mtl-kept *mtlgfx*)))
  nil)

(defun present-mtl-image-free (image)
  "free IMAGE after the frames in flight, its views first: a view keeps its texture's memory"
  (declare (type u32 image))
  (let ((p *present*) (c *mtlgfx*))
    (unless (= image 0)
      (pair-forget-views (mgx-pc c) p image)
      (cond ((= (mgx-closing c) 1) (host-mtlp-image-free image))
            ((= (present-retire-image p image) 0) (present-mtl-kept c)))))
  nil)

(defun present-gpu-image-gone (p image)
  "a target's IMAGE was replaced by another (PRESENT-TARGET)"
  (declare (type present p) (ignorable p) (type u32 image))
  (present-mtl-image-free image)
  nil)

(defun present-gpu-open (p)
  "an empty replay state on presenter open"
  (declare (type present p) (ignorable p))
  (let ((c *mtlgfx*))
    (pair-cache-open (mgx-pc c))
    (progs-reset)
    (progs-async-reset)
    (replay-reset c 0)
    (setf (mgx-closing c) 0 (mgx-kept c) 0 (mgx-snap-next c) 0 (mgx-snapshots c) 0 (mgx-writebacks c) 0)
    (dotimes (i (present-mtl-snapshots)) (setf (aref (mgx-snap-image c) i) 0 (aref (mgx-snap-copy c) i) 0)))
  nil)

(defun present-mtl-release-stages (p sc)
  "release the functions of stage cache SC"
  (declare (type present p) (type stage-cache sc))
  (dotimes (i (sc-count sc))
    (present-release-retired p (aref (sc-handle sc) i))
    (setf (aref (sc-handle sc) i) 0))
  nil)

(defun present-gpu-close (p)
  "release what the replay layer made: PRESENT-CLOSE has waited for the GPU"
  (declare (type present p))
  (let ((c *mtlgfx*))
    (setf (mgx-closing c) 1)
    (dotimes (i (pc-mod-count (mgx-pc c))) (present-release-retired p (aref (pc-mod-handle (mgx-pc c)) i)))
    (pair-cache-close (mgx-pc c) p)
    (dotimes (i 10)
      (unless (= (aref (mgx-dummy c) i) 0) (host-mtlp-image-free (aref (mgx-dummy c) i))))
    (dotimes (i (present-mtl-snapshots))
      (unless (= (aref (mgx-snap-copy c) i) 0) (host-mtlp-image-free (aref (mgx-snap-copy c) i)))
      (setf (aref (mgx-snap-copy c) i) 0 (aref (mgx-snap-image c) i) 0))
    (present-mtl-release-stages p (mgx-vs-cache c))
    (present-mtl-release-stages p (mgx-fs-cache c))
    (replay-reset c 0)
    (dotimes (k 3) (declare (ignore k)) (present-destroy-retired p)))
  nil)

;;; ---- textures ----

(defmacro define-present-mtl-block ()
  "(PRESENT-MTL-BLOCK FORMAT): the block of an MTLPixelFormat, width | height << 8 | bytes << 16, 0 when no texfmt has it"
  (let ((seen nil) (clauses nil))
    (dolist (f *texfmts*)
      (when (and (tf-host f) (intersection '(:sampled :color :depth) (getf (tf-props f) :features))
                 (not (member (tf-code f) seen)))
        (push (tf-code f) seen)
        (push `(,(tf-code f) ,(logior (if (tf-block f) (first (tf-block f)) 1)
                                      (ash (if (tf-block f) (second (tf-block f)) 1) 8) (ash (texfmt-block-bytes f) 16)))
              clauses)))
    `(defun present-mtl-block (format)
       (declare (type u32 format))
       (case format ,@clauses (otherwise 0)))))
(define-present-mtl-block)

(defun present-mtl-texture-copy (image level layer w h d at)
  "copy the packed rows at AT of the upload space into LEVEL and LAYER (or the D slices) of IMAGE"
  (declare (type u32 image level layer w h d at))
  (let* ((b (present-mtl-block (host-mtlp-image-format image))) (bw (max 1 (ldb (byte 8 0) b))))
    (declare (type u32 b bw))
    (unless (= b 0)
      (host-mtlp-texture-copy image level layer w h d (* (ceiling w bw) (ash b -16)) at)))
  nil)

(defun present-mtl-view-type (kind)
  "the MTLTextureType of texture kind KIND"
  (declare (type u8 kind))
  (cond ((gfx-texture-cube-p kind) (mtl-value MTLTextureTypeCube))
        ((gfx-texture-cube-array-p kind) (mtl-value MTLTextureTypeCubeArray))
        ((gfx-texture-d2-array-p kind) (mtl-value MTLTextureType2DArray))
        ((gfx-texture-3d-p kind) (mtl-value MTLTextureType3D))
        (t (mtl-value MTLTextureType2D))))

(defun present-mtl-rtt-view-format (surface code)
  "the 32-bit format whose view reads a target of MTLPixelFormat SURFACE as guest format CODE, SURFACE for any other"
  (declare (type u32 surface code))
  (if (or (= surface (mtl-value MTLPixelFormatBGRA8Unorm)) (= surface (mtl-value MTLPixelFormatR32Float)))
      (let ((f (mtl-format-of code :texture)))
        (declare (type u32 f))
        (cond ((or (= f (mtl-value MTLPixelFormatRG16Float)) (= f (mtl-value MTLPixelFormatRG16Unorm))
                   (= f (mtl-value MTLPixelFormatR32Float)) (= f (mtl-value MTLPixelFormatBGRA8Unorm)))
               f)
              ((= f (mtl-value MTLPixelFormatRGBA8Unorm)) (mtl-value MTLPixelFormatBGRA8Unorm))
              (t surface)))
      surface))

(defun present-mtl-storage-format (format)
  "the storage image code of an MTLPixelFormat (RH-STORAGE-FORMAT), 0 when no dispatch stores to it"
  (declare (type u32 format))
  (cond ((= format (mtl-value MTLPixelFormatRGBA32Float)) 1)
        ((= format (mtl-value MTLPixelFormatRGBA16Float)) 2)
        ((= format (mtl-value MTLPixelFormatR32Float)) 3)
        ((= format (mtl-value MTLPixelFormatRGBA8Unorm)) 4)
        ((= format (mtl-value MTLPixelFormatRGBA8Snorm)) 5)
        (t 0)))

(defun present-mtl-storage-target (p i)
  "target I's image for a dispatch to store to. A target is made without that use, which costs it its compression: the first
   dispatch to store to one moves it to an image that has it -> the image, 0 when it cannot be"
  (declare (type present p) (type u32 i))
  (let ((image (aref (pr-target-image p) i)) (w (aref (pr-target-width p) i)) (h (aref (pr-target-height p) i)))
    (declare (type u32 image w h))
    (when (= (host-mtlp-image-writable image) 1) (return-from present-mtl-storage-target image))
    (present-end-pass p)
    (let ((new (host-mtlp-texture w h 1 1 1 (host-mtlp-image-format image) (logior 1 2 16))))
      (declare (type u32 new))
      (when (= new 0) (return-from present-mtl-storage-target 0))
      (when (= (host-mtlp-image-copy image new 0 0 w h) 0)
        (host-mtlp-image-free new)
        (return-from present-mtl-storage-target 0))
      (setf (aref (pr-target-image p) i) new)
      (present-mtl-image-free image)
      new)))

(defun present-mtl-attached-p (p g image)
  "1 when IMAGE is a target that a draw of G renders to"
  (declare (type present p) (type gfx g) (type u32 image))
  (dotimes (i (pr-target-count p) 0)
    (when (= (aref (pr-target-image p) i) image)
      (let ((address (aref (pr-target-address p) i)) (code (aref (pr-target-format p) i)))
        (declare (type u64 address) (type u32 code))
        (dotimes (k (min 4 (gfx-ref g color-target count)))
          (when (and (= (gfx-ref g attachment k address) address) (= (gfx-ref g color-target k format) code))
            (return-from present-mtl-attached-p 1)))
        (return (if (and (= (gfx-ref g depth-attachment address) address) (= (gfx-ref g depth-target format) code)) 1 0))))))

(defun present-mtl-snapshot-slot (c image w h)
  "the slot of the copy of target IMAGE, W x H, made when there is none; 8 when it cannot be"
  (declare (type mtlgfx c) (type u32 image w h))
  (let ((gen (host-mtlp-image-gen image)))
    (declare (type u32 gen))
    (dotimes (i (present-mtl-snapshots))
      (when (and (= (aref (mgx-snap-image c) i) image) (= (aref (mgx-snap-gen c) i) gen))
        (return-from present-mtl-snapshot-slot i)))
    (let ((copy (host-mtlp-texture w h 1 1 1 (host-mtlp-image-format image) 16)) (i (mgx-snap-next c)))
      (declare (type u32 copy i))
      (when (= copy 0) (return-from present-mtl-snapshot-slot (present-mtl-snapshots)))
      (unless (= (aref (mgx-snap-copy c) i) 0) (present-mtl-image-free (aref (mgx-snap-copy c) i)))
      (setf (mgx-snap-next c) (mod (+ i 1) (present-mtl-snapshots))
            (aref (mgx-snap-image c) i) image (aref (mgx-snap-gen c) i) gen (aref (mgx-snap-copy c) i) copy)
      i)))

(defun present-mtl-sampled-image (p g image)
  "the image that a draw of G samples for target IMAGE: IMAGE itself, its pass ended, or a copy when the draw renders to
   it. The copy is the target as it was before the draw"
  (declare (type present p) (type gfx g) (type u32 image))
  (let ((attached (present-mtl-attached-p p g image)))
    (declare (type u1 attached))
    (when (= (pr-pass-open p) 1)
      (let ((mine attached))
        (declare (type u1 mine))
        (when (= (pr-pass-depth p) image) (setq mine 1))
        (dotimes (i 4) (when (= (aref (pr-pass-color p) i) image) (setq mine 1)))
        (when (= mine 1) (present-end-pass p))))
    (when (= attached 0) (return-from present-mtl-sampled-image image))
    (let* ((c *mtlgfx*) (w (gfx-ref g pass width)) (h (gfx-ref g pass height))
           (slot (present-mtl-snapshot-slot c image w h)))
      (declare (type u32 w h slot))
      (if (or (= slot (present-mtl-snapshots))
              (= (host-mtlp-image-copy image (aref (mgx-snap-copy c) slot) 0 0 w h) 0))
          (progn
            (when (= (mgx-unsnapped c) 0)
              (host-write-string "present: a target that a draw samples and draws to was not copied: the draw reads its memory, not the pass's")
              (host-newline))
            (setf (mgx-unsnapped c) (+ (mgx-unsnapped c) 1))
            image)
          (progn (setf (mgx-snapshots c) (+ (mgx-snapshots c) 1))
                 (aref (mgx-snap-copy c) slot))))))

;;; ---- stages ----

(defun present-replay-iface ()
  "the interface a machine's pair describes a stage in"
  (setf (sif-clip-z isel::*ga-iface*) 1)
  isel::*ga-iface*)

(defun present-replay-shade-debug () "the shaders' debug output: none here" 0)

(defun present-replay-stage-cache-load (p sc frag-p hash state-key guest-hash guest-bytes allow-fpow)
  "0: a stage is not kept on disk here; Metal's own archive has the pipelines (HOST-MTLP-BINARY-ARCHIVE)"
  (declare (type present p) (type stage-cache sc) (type u1 frag-p allow-fpow)
           (type u64 hash state-key guest-hash guest-bytes)
           (ignore p sc frag-p hash state-key guest-hash guest-bytes allow-fpow))
  0)

(defun present-replay-compile-stage-cache (p sc frag-p hash aux allow-fpow
                                           &optional (state-key 0) (guest-hash 0) (guest-bytes 0))
  "the active graph and its interface as a function, kept in SC by HASH -> its slot + 1, 0 when it is refused"
  (declare (type present p) (type stage-cache sc) (type u1 frag-p allow-fpow)
           (type u64 hash state-key guest-hash guest-bytes) (type u32 aux)
           (ignore allow-fpow state-key guest-hash guest-bytes))
  (let* ((c *mtlgfx*) (n (isel::grvair-compile-iface (present-replay-iface)))
         (handle (if (= n 0)
                     0
                     (present-mtl-program-bytes *present-arena* (pr-device p)
                                                (if (= frag-p 1) (gfx-code shade-stage fragment) (gfx-code shade-stage vertex))
                                                isel::*ga-sh* n))))
    (declare (type u32 n) (type u64 handle))
    (when (= handle 0)
      (setf (mgx-failed c) (+ (mgx-failed c) 1))
      (return-from present-replay-compile-stage-cache 0))
    (let ((slot (stage-cache-store sc p hash handle (if (= frag-p 1) 0 (sif-in-used (present-replay-iface)))
                                   (sif-sampler-used (present-replay-iface)) aux)))
      (declare (type u32 slot))
      (setf (mgx-made c) (+ (mgx-made c) 1))
      (+ slot 1))))

(defun present-replay-stage-load (p stage key sb-readonly lds-dwords local-x local-y local-z)
  "0: no module is kept on disk here (PRESENT-REPLAY-STAGE-CACHE-LOAD)"
  (declare (type present p) (type u8 stage) (type u64 key) (type u32 sb-readonly lds-dwords local-x local-y local-z)
           (ignore p stage key sb-readonly lds-dwords local-x local-y local-z))
  0)

(defun present-replay-stage-make (p stage key iface sb-readonly lds-dwords local-x local-y local-z)
  "the active graph, STAGE of interface IFACE, as its function, a dispatch's as its library -> the handle, 0 when it is
   refused, 1 when Metal makes none of it"
  (declare (type present p) (type u8 stage) (type u64 key) (type shade-iface iface)
           (type u32 sb-readonly lds-dwords local-x local-y local-z) (ignore key sb-readonly local-x local-y local-z))
  (let ((n (isel::grvair-compile-iface iface :lds-dwords lds-dwords)) (a *present-arena*))
    (declare (type u32 n))
    (cond ((= n 0) 0)
          ((= stage (gfx-code shade-stage compute))
           (prog1 (max 1 (mtl-load-air-bytes a (pr-device p) isel::*ga-sh* n)) (mtla-reset a)))
          (t (max 1 (present-mtl-program-bytes a (pr-device p) stage isel::*ga-sh* n))))))

;;; ---- the draw ----

(defun present-ubo-alloc (p bytes)
  "BYTES of the upload space for a constant bank, 256-byte aligned -> their offset, or #xFFFFFFFF"
  (declare (type present p) (type u32 bytes))
  (let ((at (logand (+ (pr-upload p) 255) (lognot 255))))
    (declare (type u32 at))
    (if (> (+ at bytes) (pr-upload-size p)) #xFFFFFFFF (progn (setf (pr-upload p) (+ at bytes)) at))))

(defun present-prepare-pipeline-gfx (p pg g vs fs)
  "copy guest state G into pipeline state PG, with the open pass's Metal formats and the functions VS and FS"
  (declare (type present p) (type gfx pg g) (type u64 vs fs))
  (present-copy-gfx pg g)
  (dotimes (i 8)
    (setf (gfx-ref pg color-target i format)
          (if (or (>= i 4) (= (aref (pr-pass-color p) (logand i 3)) 0))
              0
              (present-surface-mtl-format (gfx-ref g color-target i format)))))
  (setf (gfx-ref pg program (gfx-code shade-stage vertex) identity) vs
        (gfx-ref pg program (gfx-code shade-stage fragment) identity) fs
        (gfx-ref pg viewport count) 1 (gfx-ref pg scissor count) 1 (gfx-ref pg multisample samples) 1
        (gfx-ref pg primitive restart) 0
        (gfx-ref pg depth-target format)
        (if (= (pr-pass-depth p) 0) 0 (present-surface-mtl-format (gfx-ref g depth-target format)))
        (gfx-ref pg depth-target stencil-format) (present-mtl-stencil-format (gfx-ref pg depth-target format))
        ;; what the pipeline's stencil format is read under (MTL-EMIT-RENDER-PIPELINE), a constant of its key
        (gfx-ref pg depth-attachment stencil-view) (gfx-ref pg depth-target stencil-format))
  (when (= (pr-pass-depth p) 0)
    (setf (gfx-ref pg depth test) 0 (gfx-ref pg depth write) 0))
  (when (= (gfx-ref pg depth-target stencil-format) 0)
    (setf (gfx-ref pg stencil test) 0))
  nil)

(defun present-replay-bind-programs (up vp fp)
  "the constant banks' places in the upload space of generation UP: both stages read both, the first at VP"
  (declare (type u32 up vp fp))
  (let ((c *mtlgfx*))
    (setf (mgx-bound-up c) up (mgx-bound-vp c) vp (mgx-bound-fp c) fp))
  nil)

(defun present-mtl-upload-address (p at)
  "the GPU's address of upload offset AT"
  (declare (type present p) (type u32 at))
  (+ (present-upload-buffer-of p at) (present-upload-local p at)))

(defun present-mtl-bind-textures (p tex-mask)
  "the textures and samplers of the units of TEX-MASK that have both, in the two stages' argument tables"
  (declare (type present p) (type u32 tex-mask))
  (let ((vt (pr-arg-table-vs p)) (ft (pr-arg-table p)) (pc (mgx-pc *mtlgfx*)) (a *present-arena*))
    (declare (type u64 vt ft))
    ;; a unit from 16 on is the vertex stage's, at that table's slot U - 16 (src/isa/air/shade.lisp)
    (dotimes (u 20)
      (when (and (logbitp u tex-mask) (/= (aref (pc-views pc) u) 0) (/= (aref (pc-samplers pc) u) 0))
        (if (< u 16)
            (mtl-emit-argument-table-entry a ft u (aref (pc-views pc) u) (aref (pc-samplers pc) u))
            (mtl-emit-argument-table-entry a vt (- u 16) (aref (pc-views pc) u) (aref (pc-samplers pc) u))))))
  nil)

(defun present-mtl-bind-draw (p c a)
  "the draw's vertex buffers and banks in the two stages' argument tables"
  (declare (type present p) (type mtlgfx c) (type mtl-arena a))
  (let ((vt (pr-arg-table-vs p)) (ft (pr-arg-table p)) (pg *present-gfx*) (pc (mgx-pc c))
        (vp (present-mtl-upload-address p (mgx-bound-vp c))) (fp (present-mtl-upload-address p (mgx-bound-fp c))))
    (declare (type u64 vt ft vp fp))
    (dotimes (b (pc-vb-count pc))
      (mtl-emit-vertex-buffer a vt b (present-mtl-upload-address p (aref (pc-vb-offsets pc) b))
                              (gfx-ref pg vertex-binding b stride)))
    (dotimes (s 2)
      (let ((table (if (= s 0) vt ft)))
        (declare (type u64 table))
        (mtl-emit-argument-buffer a table isa.air::+air-param-bank-base+ vp)
        (mtl-emit-argument-buffer a table (+ isa.air::+air-param-bank-base+ 1) fp))))
  nil)

(defun present-mtl-draw (p enc topology indices index-count vertex-offset first count)
  "COUNT vertices from FIRST, or with INDEX-COUNT that many u32 indices at upload offset INDICES, the tables' bindings as
   they are -> 1"
  (declare (type present p) (type u64 enc) (type u8 topology) (type u32 indices index-count vertex-offset first count))
  (let ((a *present-arena*))
    (present-set-tables p enc)
    (if (= index-count 0)
        (mtl-emit-draw a enc topology first count 1 0)
        (mtl-emit-draw-indexed a enc topology index-count (gfx-code index-type uint32)
                               (present-mtl-upload-address p indices) (* 4 index-count) 1 vertex-offset 0))
    (mtla-reset a))
  (maybe-prof-dispatch)
  1)

(defun present-replay-commit-draw (p g pg topology indexed listed indices index-count count first-sub vertex-offset tex-mask)
  "the pipeline of PG, the dynamic state of G, the bindings and the draw -> 1, 0 when there is no pipeline"
  (declare (type present p) (type gfx g pg) (type u8 topology) (type u1 listed)
           (type u32 indices index-count count first-sub vertex-offset tex-mask))
  (let ((c *mtlgfx*) (a *present-arena*) (enc (pr-enc p)))
    (declare (type u64 enc))
    (setf (gfx-ref pg primitive topology) topology
          ;; the stages leave z in [0, w] and cover the whole target; the viewport's own depth range stays
          (gfx-ref pg raster depth-negative-one) 0
          (gfx-ref pg viewport 0 x) 0.0 (gfx-ref pg viewport 0 y) 0.0
          (gfx-ref pg viewport 0 width) (float (pr-pass-width p) 1.0)
          (gfx-ref pg viewport 0 height) (float (pr-pass-height p) 1.0))
    (gfx-clamp-scissor pg g 0 (pr-pass-width p) (pr-pass-height p))
    (dotimes (i 16)
      (when (= (gfx-ref pg vertex-attribute i enable) 1)
        (let ((v (mtl-vertex-format-of (gfx-ref pg vertex-attribute i format))))
          (declare (type u32 v))
          (when (= v 0) (return-from present-replay-commit-draw 0))
          (setf (gfx-ref pg vertex-attribute i format) v))))
    ;; an array of one element for all vertices: Metal's constant step, whose stride is not 0
    (dotimes (b (pc-vb-count (mgx-pc c)))
      (when (= (gfx-ref pg vertex-binding b stride) 0)
        (setf (gfx-ref pg vertex-binding b stride) 16
              (gfx-ref pg vertex-binding b input-rate) (gfx-code input-rate constant))))
    (when (= (present-use-pipeline p a enc pg) 0) (return-from present-replay-commit-draw 0))
    (present-emit-dynamic-state p a enc pg)
    (present-mtl-bind-draw p c a)
    (present-mtl-bind-textures p tex-mask)
    (setf (pr-draws p) (+ (pr-draws p) 1))
    (if (or indexed (= listed 1))
        (present-mtl-draw p enc topology indices index-count (if indexed vertex-offset 0) 0 0)
        (present-mtl-draw p enc topology 0 0 0 first-sub count))))

(defun present-replay-commit-data (p pg indices index-count count tex-mask)
  "the draw that PG, whole, describes, its data block bound: COUNT vertices, or INDEX-COUNT u32 indices at INDICES when that
   is not 0 -> 1, 0 when there is no pipeline"
  (declare (type present p) (type gfx pg) (type u32 indices index-count count tex-mask))
  (let ((a *present-arena*) (enc (pr-enc p)) (data (present-mtl-upload-address p (mgx-data-at *mtlgfx*))))
    (declare (type u64 enc data))
    ;; the state's viewport has clip space's y down, Metal's has it up
    (setf (gfx-ref pg viewport 0 y) (+ (gfx-ref pg viewport 0 y) (gfx-ref pg viewport 0 height))
          (gfx-ref pg viewport 0 height) (- (gfx-ref pg viewport 0 height)))
    (when (= (present-use-pipeline p a enc pg) 0) (return-from present-replay-commit-data 0))
    (present-emit-dynamic-state p a enc pg)
    (mtl-emit-argument-buffer a (pr-arg-table-vs p) isa.air::+air-data-buffer-slot+ data)
    (mtl-emit-argument-buffer a (pr-arg-table p) isa.air::+air-data-buffer-slot+ data)
    (present-mtl-bind-textures p tex-mask)
    (present-mtl-draw p enc (gfx-ref pg primitive topology) indices index-count 0 0 count)))

(defun present-replay-commit-dispatch (p pipe data mask nunits nsto gx gy gz tx ty tz)
  "GX x GY x GZ groups of TX x TY x TZ threads of PIPE, on the data block at DATA (storage binding 0),
   the units of MASK among NUNITS and the NSTO storage images -> 1"
  (declare (type present p) (type u64 pipe) (type u32 data mask nunits nsto gx gy gz tx ty tz))
  (let ((table (pr-arg-table p)) (pc (mgx-pc *mtlgfx*)))
    (declare (type u64 table))
    (host-mtlp-compute-begin pipe table)
    (host-mtlp-compute-address table 0 (present-mtl-upload-address p data))
    (dotimes (u nunits)
      (when (and (logbitp u mask) (/= (aref (pc-views pc) u) 0) (/= (aref (pc-samplers pc) u) 0))
        (host-mtlp-compute-texture table u (aref (pc-views pc) u))
        (host-mtlp-compute-sampler table u (aref (pc-samplers pc) u))))
    (dotimes (i nsto)
      (host-mtlp-compute-texture table (+ isa.air::+air-storage-image-slot+ i) (aref (pc-sto-view pc) i)))
    (host-mtlp-compute-dispatch gx gy gz tx ty tz)
    (host-mtlp-compute-end)
    (host-mtlp-pass-barrier))
  1)

;;; ---- read-back: at once, as Metal's frame is submitted and waited for ----

(defun present-writeback-sync-p (mode)
  (declare (type u8 mode))
  (if (>= mode 2) 1 0))

(defun present-read-image-wait (p image w h texel &optional (wait-last 0))
  "IMAGE's W x H texels of TEXEL bytes at the start of the upload space, the frame submitted and done -> 0, or negative"
  (declare (type present p) (type u32 image w h texel) (type u8 wait-last) (ignore wait-last))
  (present-frame p)
  (present-end-pass p)
  (let ((r (host-mtlp-read-image image w h 0 texel)))
    (declare (type s32 r))
    (when (= r 0)
      (maybe-prof-wait 0 (host-mtlp-wait))
      ;; the native layer has gone to its next frame
      (setf (pr-slot p) (mod (+ (pr-slot p) 1) (max 1 (pr-in-flight p)))
            (pr-cb p) 0 (pr-enc p) 0 (pr-pipeline p) 0 (pr-depth-stencil p) 0 (pr-depth-clip p) 0))
    r))

(defun present-writeback-slot (p slot bytes pitch)
  "colour target SLOT - 1 into guest memory, its rows PITCH apart (at least packed) -> the bytes they span, or 0"
  (declare (type present p) (type u32 slot bytes pitch))
  (let* ((i (- slot 1)) (code (aref (pr-target-format p) i)) (swap (mtl-format-transform code :color))
         (w (aref (pr-target-width p) i)) (h (aref (pr-target-height p) i)) (stride (max pitch (* w bytes))))
    (declare (type u32 i code swap w h stride))
    (when (or (= swap 1) (mtl-depth-format-p (present-surface-mtl-format code))
              (/= (present-read-image-wait p (aref (pr-target-image p) i) w h bytes) 0))
      (return-from present-writeback-slot 0))
    (host-mtlp-get-guest-rect (wrap 32 (aref (pr-target-address p) i)) 0 (* w bytes) h stride swap)
    (setf (mgx-writebacks *mtlgfx*) (+ (mgx-writebacks *mtlgfx*) 1))
    (* h stride)))

(defun present-replay-record-readback (p slot bpp write-back)
  "0: nothing is recorded ahead; PRESENT-WRITEBACK-DISPLAY reads the target itself"
  (declare (type present p) (type u32 slot bpp) (type u8 write-back) (ignore p slot bpp write-back))
  0)

(defun present-writeback-display (p slot bytes pitch mode finish-p)
  "the picture just shown, target SLOT - 1, into guest memory unless MODE is 0 -> the bytes it spans there, or 0"
  (declare (type present p) (type u32 slot bytes pitch) (type u8 mode) (ignore finish-p))
  (cond ((= slot 0) 0)
        ((= mode 0) (* (aref (pr-target-height p) (- slot 1))
                       (max pitch (* bytes (aref (pr-target-width p) (- slot 1))))))
        (t (present-writeback-slot p slot bytes pitch))))
