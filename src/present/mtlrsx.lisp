;;;; mtlrsx.lisp - the pair RSX -> Metal: the RSX's draws and flips through the Metal presenter.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The presenter (src/present) draws the abstract graphics state on Metal
;;;; whatever GPU wrote it; what only the RSX needs is this pair's
;;;; (src/present/mtlrsx*.lisp, loaded when the build's GPUs include the RSX):
;;;;
;;;;   rsxmtl.lisp   draws: the RSX's arrays and indices in guest memory
;;;;                 (topologies Metal lacks as the core rewrites them, the
;;;;                 restart index), the pipeline state with the translated
;;;;                 programs, the dynamic state;
;;;;                 flips: the display buffer's image shown
;;;;   rsxmtlpg.lisp the RSX's programs as AIR modules (src/isel/guest-rsx.lisp)
;;;;   rsxmtlsf.lisp surfaces and guest memory: write-back, CPU-drawn buffers
;;;;   rsxmtltx.lisp the texture cache: RSX textures as Metal textures, samplers
;;;;   rsxmtlvx.lisp the RSX's vertex arrays as vertex input

(defpackage :rsxmtl
  (:use :cl :core :lib :isa.rsx :isa.mtl :isa.air :present :isel)
  (:import-from :rsxpair
    #:present-vertex-input #:present-vertex-cache-reset
    #:present-texture-kind #:present-texture-key #:present-texture-faces
    #:present-texture-shadow-p #:present-texture-bytes
    #:present-texture-control #:present-srgb-by-view
    #:present-host-block-bytes #:present-convert #:present-display-address)
  (:export
    #:rsxmtl-draw #:rsxmtl-flip #:rsxmtl-sync
    #:present-texture-kind #:present-texture-control #:present-prepare-textures #:present-bind-textures
    #:*texcache* #:present-program-texture-mask #:present-programs
    #:*present-write-back*))

(in-package :rsxmtl)

(declaim (type (unsigned-byte 8) *present-write-back*))
(defvar *present-write-back* 1 "1: display buffers are written back to guest memory at each flip")

;;; ---- guest bytes to host bytes -------------------------------------------------------------------
;;;
;;; The format's Metal plan says how its bytes become the host's (0 copy,
;;; 1 repack, n swap every n bytes, src/isa/mtl/format.lisp). These two
;;; macros are the plan's reader and writer, as the Vulkan pair's are.

(defmacro present-guest-word (bytes offset)
  `(mem-read ,(* 8 bytes) (+ src ,offset)))

(defmacro present-host-word (bytes offset value)
  `(,(ecase bytes (1 'host-mtlp-put8) (2 'host-mtlp-put16) (4 'host-mtlp-put32)) (+ dst ,offset) ,value))

(defmacro define-present-convert (name use)
  "NAME: N blocks of format CODE (USE) from guest SRC to upload DST, by its plan"
  `(defun ,name (code src dst n gbytes hbytes)
     ,(format nil "N blocks of format CODE (~(~A~)) from guest SRC (GBYTES apart) to upload DST (HBYTES
   apart): copied, swapped or repacked by the format's plan" use)
     (declare (type u32 code src dst n gbytes hbytes))
     (let ((transform (mtl-format-transform code ,use)))
       (declare (type u32 transform))
       (if (= transform 1)
           (dotimes (k n)
             (let ((src (wrap 32 (+ src (* k gbytes)))) (dst (+ dst (* k hbytes))))
               (declare (type u32 src dst) (ignorable src dst))
               (mtl-repack code ,use present-guest-word present-host-word)))
           (if (= gbytes (rsx-format-bytes code))
               (host-mtlp-put-guest dst src (* n gbytes) transform)
               (dotimes (k n)
                 (host-mtlp-put-guest (+ dst (* k hbytes)) (wrap 32 (+ src (* k gbytes))) hbytes transform))))
       nil)))

;;; ---- the presenter's hooks -----------------------------------------------------------------------

(defun present-gpu-open (p)
  "the RSX's caches start empty: textures, samplers, vertex arrays"
  (declare (type present p))
  (present-vertex-cache-reset)
  (present-mtl-texcache-open p)
  nil)

(defun present-gpu-close (p)
  "the device is closing: free the cached textures, samplers and views"
  (declare (type present p))
  (present-vertex-cache-reset)
  (present-mtl-texcache-close p)
  nil)

;;; ---- the RSX's topologies and indices ------------------------------------------------------------

(defun present-topology (topology)
  "the Metal topology (a canonical code) a draw of TOPOLOGY is drawn as: its own, or its
   rewrite (DEFGFXREWRITE, src/core/gfx.lisp); #xFF: not drawn"
  (declare (type u8 topology))
  (let ((h (gfx-rewrite-topology topology)))
    (if (> h (gfx-code topology triangle-fan)) #xFF h)))

(defun present-guest-index (rsx k)
  "index K of the RSX's index array (big-endian u16 or u32), with the restart index as #xFFFFFFFF"
  (declare (type rsx rsx) (type u32 k))
  (let* ((g (rsx-gfx rsx))
         (wide (= (gfx-ref g index type) (gfx-code index-type uint32)))
         (at (wrap 32 (+ (gfx-ref g index address) (* (if wide 4 2) k))))
         (i (if wide (mem-read 32 at) (mem-read 16 at))))
    (if (and (= (gfx-ref g primitive restart) 1)
             (= i (logand (gfx-ref g primitive restart-index) (if wide #xFFFFFFFF #xFFFF))))
        #xFFFFFFFF
        i)))

(defun present-upload-indices (p rsx topology indexed count first)
  "the list a draw of COUNT vertices of TOPOLOGY from FIRST is drawn over
   (GFX-REWRITE-SOURCE), as u32 indices in the upload buffer: the guest's
   (INDEXED 1: its index array, the restart index as all ones) or the
   vertices' numbers -> the largest index, or #xFFFFFFFF when there is no room"
  (declare (type present p) (type rsx rsx) (type u8 topology) (type u1 indexed) (type u32 count first))
  (let ((n (gfx-rewrite-count topology count)) (at (present-align p)) (largest 0)
        (flat (if (= (gfx-ref (rsx-gfx rsx) raster shade-model) (gfx-code shade-model flat)) 1 0)))
    (declare (type u32 n largest) (type u1 flat))
    (when (> (+ at (* 4 n)) (pr-upload-size p))
      (return-from present-upload-indices #xFFFFFFFF))
    (dotimes (h n)
      ;; Metal's flat shading takes the FIRST vertex of a triangle; the RSX takes the last
      ;; ([HWTEST-RPCS3-19251]). Rotate each triangle [a b c] -> [c a b], as KosmicKrisp does
      ;; ([KOSMICKRISP]): winding and the index count stay, and only flat draws pay.
      (let* ((k (if (= flat 1)
                     (+ first (* 3 (floor h 3))
                        (case (mod h 3) (0 2) (1 0) (otherwise 1)))
                     (+ first (gfx-rewrite-source topology h count))))
             (i (if (= indexed 1) (present-guest-index rsx k) k)))
        (unless (= i #xFFFFFFFF)
          (setq largest (max largest i)))
        (host-mtlp-put32 (+ at (* 4 h)) i)))
    (setf (pr-upload p) (+ at (* 4 n)))
    largest))

;;; ---- the draw ------------------------------------------------------------------------------------

(defun rsxmtl-draw (p rsx)
  "one RSX draw through the Metal presenter -> 1, or 0 when it was skipped"
  (declare (type present p) (type rsx rsx))
  (present-frame p)
  (let* ((g (rsx-gfx rsx)) (pg *present-gfx*)
         (guest (gfx-ref g primitive topology))
         (topology (present-topology guest))
         (listed (gfx-rewrite-indexed guest))
         (indexed (if (= (gfx-ref g draw kind) (gfx-code draw-kind indexed)) 1 0))
         (count (gfx-ref g draw count)) (first (gfx-ref g draw first))
         (vertex-offset (max 0 (gfx-ref g draw vertex-offset)))
         (flat (if (= (gfx-ref g raster shade-model) (gfx-code shade-model flat)) 1 0))
         (last 0) (indices 0) (index-count count))
    (declare (type u8 guest topology) (type u1 listed indexed flat)
             (type u32 count first last indices index-count) (type s32 vertex-offset))
    (unless (or (= topology #xFF) (= count 0))
      (when (= (present-programs p rsx) 0)
        (return-from rsxmtl-draw (present-skip p 0)))
      (present-prepare-textures p rsx (present-program-texture-mask p)))
    (when (or (= topology #xFF) (= count 0)
              (<= (gfx-ref g viewport 0 width) 0.0) (= (gfx-ref g viewport 0 height) 0.0)
              (= (gfx-ref g scissor 0 width) 0) (= (gfx-ref g scissor 0 height) 0))
      (return-from rsxmtl-draw (present-skip p 1)))
    (when (= (present-pass-rsx p g) 0)
      (return-from rsxmtl-draw (present-skip p 1)))
    ;; a flat draw needs its indices even when the guest drew arrays: the provoking vertex
    ;; must lead each triangle for Metal, which takes the first ([HWFLAT], [KOSMICKRISP])
    (if (or (= indexed 1) (= listed 1) (= flat 1))
        (progn
          (setq indices (present-align p))
          (let ((largest (present-upload-indices p rsx guest indexed count first)))
            (when (= largest #xFFFFFFFF)
              (return-from rsxmtl-draw (present-skip p 2)))
            (setq last (+ largest (if (= indexed 1) vertex-offset 0))
                  index-count (gfx-rewrite-count guest count))))
        (setq last (+ first count -1)))
    (present-copy-gfx pg g)
    (unless (= (present-vertex-input p rsx pg last) 0)
      (return-from rsxmtl-draw (present-skip p 3)))
    (setf (gfx-ref pg program (gfx-code shade-stage vertex) identity) (present-program-vs)
          (gfx-ref pg program (gfx-code shade-stage fragment) identity) (present-program-fs)
          (gfx-ref pg primitive topology) topology
          (gfx-ref pg primitive restart) 0
          (gfx-ref pg multisample samples) 1
          (gfx-ref pg viewport count) 1
          (gfx-ref pg viewport 0 x) 0.0 (gfx-ref pg viewport 0 y) 0.0
          (gfx-ref pg viewport 0 width) (float (max 1 (pr-pass-width p)) 1.0)
          (gfx-ref pg viewport 0 height) (float (max 1 (pr-pass-height p)) 1.0)
          (gfx-ref pg viewport 0 min-depth) (gfx-ref g viewport 0 min-depth)
          (gfx-ref pg viewport 0 max-depth) (gfx-ref g viewport 0 max-depth)
          (gfx-ref pg scissor count) 1)
    (let ((x (min (max (gfx-ref g scissor 0 x) 0) (pr-pass-width p)))
          (y (min (max (gfx-ref g scissor 0 y) 0) (pr-pass-height p))))
      (declare (type u32 x y))
      (setf (gfx-ref pg scissor 0 x) x
            (gfx-ref pg scissor 0 y) y
            (gfx-ref pg scissor 0 width) (min (gfx-ref g scissor 0 width) (- (pr-pass-width p) x))
            (gfx-ref pg scissor 0 height) (min (gfx-ref g scissor 0 height) (- (pr-pass-height p) y))))
    (present-bind-program-data p rsx)
    (present-bind-textures p rsx (present-program-texture-mask p))
    (setf (pr-vertices-converted p) 1)
    (let ((ibuf 0) (ilen 0))
      (declare (type u64 ibuf) (type u32 ilen))
      (when (or (= indexed 1) (= listed 1) (= flat 1))
        (setq ibuf (wrap 64 (+ (pr-upload-buffer p) indices)) ilen (* 4 index-count)))
      (present-draw p pg count index-count first 0 (if (or (= indexed 1) (= listed 1) (= flat 1)) 1 0)
                    index-count ibuf ilen (gfx-code index-type uint32)
                    (if (= indexed 1) vertex-offset 0)))
    1))

;;; ---- flips ---------------------------------------------------------------------------------------

(defun rsxmtl-flip (p rsx)
  "show the RSX's display buffer: a target the GPU drew, or the CPU's picture"
  (declare (type present p) (type rsx rsx))
  (let ((image (present-display-target p rsx)))
    (declare (type u32 image))
    (if (= image 0)
        (rsxmtl-show-display p rsx)
        (let ((written (present-write-back-record p rsx image)))
          (declare (type u32 written))
          (present-frame-end p image)
          (present-write-back-finish p rsx written))))
  nil)

(defun rsxmtl-sync (p rsx)
  (declare (type present p) (type rsx rsx))
  (present-sync-rsx p rsx)
  nil)

;;; ---- the shared presenter entry, so the PS3 glue names no pair ------------------------------------

(defun rsxpair:present-rsx-draw (p rsx)
  "one RSX draw through the Metal presenter"
  (declare (type present p) (type rsx rsx))
  (rsxmtl-draw p rsx))

(defun rsxpair:present-rsx-flip (p rsx)
  "show the RSX's display buffer on Metal"
  (declare (type present p) (type rsx rsx))
  (rsxmtl-flip p rsx))

(defun rsxpair:present-rsx-sync (p rsx)
  "wait for the RSX's Metal work"
  (declare (type present p) (type rsx rsx))
  (rsxmtl-sync p rsx))
