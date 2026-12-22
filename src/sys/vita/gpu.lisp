;;;; gpu.lisp - the PS Vita's GPU in the machine: its time, the values it writes when a scene is done, its draws.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The GPU's state is src/isa/gxm's (*SGX*), which the driver writes (the
;;;; HLE's SceGxm). Here is what the machine adds:
;;;;
;;;;   time     a scene is the GPU's from its end on, and done at
;;;;            *GPU-DONE-AT* (in the guest's instructions): its end, or the
;;;;            previous scene's done, plus +GPU-SCENE-INSNS+ and
;;;;            +GPU-DRAW-INSNS+ a draw (a model of the GPU's time, not a
;;;;            measurement)
;;;;   fences   the values the GPU writes to memory when the work before them
;;;;            is done (a scene's notifications): queued with the done time,
;;;;            written by GPU-TICK, in order, once the guest's time is there
;;;;   events   GXM-EVENT (src/isa/gxm/state.lisp) defined again: each draw's
;;;;            abstract state derived, then drawn by the presenter
;;;;            when it is open
;;;;
;;;; Nothing here depends on the HLE. The display (display.lisp) shows a
;;;; frame buffer the GPU drew from the presenter's image of it.

(in-package :sys.vita)

(defconstant +gpu-scene-insns+ (* 50 +insns-per-usec+))   ; 50 us a scene
(defconstant +gpu-draw-insns+ (* 2 +insns-per-usec+))     ; 2 us a draw
(defconstant +gpu-fences+ 64)

(declaim (type u64 *gpu-done-at* *gpu-scene-draws* *gpu-fences-written*)
         (type u32 *gpu-fence-count*)
         (type (simple-array u32 (64)) *gpu-fence-address* *gpu-fence-value*)
         (type (simple-array u64 (64)) *gpu-fence-due*))
(defparameter *gpu-done-at* 0)
(defparameter *gpu-scene-draws* 0)
(defparameter *gpu-fences-written* 0)
(defparameter *gpu-fence-count* 0)
(defparameter *gpu-fence-address* (make-array 64 :element-type 'u32 :initial-element 0))
(defparameter *gpu-fence-value* (make-array 64 :element-type 'u32 :initial-element 0))
(defparameter *gpu-fence-due* (make-array 64 :element-type 'u64 :initial-element 0))

(defun gpu-write-fences (n)
  "write the N oldest fences"
  (declare (type u32 n))
  (dotimes (i n)
    (mem-write 32 (aref *gpu-fence-address* i) (aref *gpu-fence-value* i) :le))
  (dotimes (i (- *gpu-fence-count* n))
    (setf (aref *gpu-fence-address* i) (aref *gpu-fence-address* (+ i n))
          (aref *gpu-fence-value* i) (aref *gpu-fence-value* (+ i n))
          (aref *gpu-fence-due* i) (aref *gpu-fence-due* (+ i n))))
  (setq *gpu-fence-count* (- *gpu-fence-count* n) *gpu-fences-written* (+ *gpu-fences-written* n))
  nil)

(defun gpu-tick ()
  "the fences whose time has come, written"
  (let ((n 0))
    (declare (type u32 n))
    (loop while (and (< n *gpu-fence-count*) (<= (aref *gpu-fence-due* n) *cpu-insns*)) do (setq n (+ n 1)))
    (unless (= n 0) (gpu-write-fences n)))
  nil)

(defun gpu-fence (address value)
  "VALUE written at ADDRESS once the GPU's work so far is done (the oldest written now when the queue is full)"
  (declare (type u32 address value))
  (when (= *gpu-fence-count* +gpu-fences+) (gpu-write-fences 1))
  (setf (aref *gpu-fence-address* *gpu-fence-count*) address (aref *gpu-fence-value* *gpu-fence-count*) value
        (aref *gpu-fence-due* *gpu-fence-count*) (max *gpu-done-at* *cpu-insns*))
  (setq *gpu-fence-count* (+ *gpu-fence-count* 1))
  nil)

(defun gpu-fence-due (address)
  "the time the last pending fence at ADDRESS is written, 0 when none is pending"
  (declare (type u32 address))
  (let ((due 0))
    (declare (type u64 due))
    (dotimes (i *gpu-fence-count*)
      (when (= (aref *gpu-fence-address* i) address) (setq due (aref *gpu-fence-due* i))))
    due))

(defun gpu-scene-end ()
  "the scene being recorded is the GPU's: its done time"
  (setq *gpu-done-at* (+ (max *gpu-done-at* *cpu-insns*) +gpu-scene-insns+ (* *gpu-scene-draws* +gpu-draw-insns+))
        *gpu-scene-draws* 0)
  *gpu-done-at*)

;;; ---- the presenter, by the names it has on every GPU host (src/present/vkgfx.lisp, mtlgfx.lisp) ----------

(declaim (type isel:usse-shade-key *gpu-key*))
(defparameter *gpu-key* (isel:make-usse-shade-key))

(declaim (type u32 *gpu-filled* *gpu-one-sample* *gpu-loads* *gpu-writebacks* *gpu-wb-refused* *gpu-wb-said* *gpu-yuv*))
(defparameter *gpu-filled* 0)              ; draws whose polygon mode is not fill, filled
(defparameter *gpu-one-sample* 0)          ; multisampled draws, drawn at one sample
(defparameter *gpu-loads* 0)               ; colour surfaces loaded from guest memory,
(defparameter *gpu-writebacks* 0)          ; written back to it,
(defparameter *gpu-wb-refused* 0)          ; and neither
(defparameter *gpu-wb-said* 0)             ; the reasons said, a bit each
(defparameter *gpu-yuv* 0)                 ; YUV texture levels not made

(present:present-replay-define-detile (x y mode pitch log2 tiles)
  (if (= mode 0) (gxm-morton-yx x y log2)
      (if (= mode 1) (gxm-tile32 x y tiles) (+ (* y pitch) x)))
  :layouts *gxm-layout-forms*)

(defun gpu-upload-level (p g u image level layer base)
  (declare (type present:present p) (type gfx g) (type u8 u) (type u32 image level layer base))
  (let* ((code (gfx-ref g texture u format)) (cls (gfx-ref g texture u tile-mode))
         (entries (gxm-palette-entries cls)) (block (gxm-format-block-side code))
         (w (max 1 (ash (gfx-ref g texture u width) (- level)))) (h (max 1 (ash (gfx-ref g texture u height) (- level))))
         (cols (floor (+ w block -1) block)) (rows (floor (+ h block -1) block))
         (mode (gxm-layout-mode (gfx-ref g texture u layout)))
         (pcols (gxm-padded-extent mode cols)) (prows (gxm-padded-extent mode rows))
         (pitch (gfx-ref g texture u pitch)) (ml2 (min (gxm-log2 pcols) (gxm-log2 prows))))
    (declare (type u32 code cls entries block w h cols rows mode pcols prows pitch ml2))
    (cond ((/= entries 0)
           (present:present-replay-upload-tex-paletted
            p base (gfx-ref g texture u clut-address) entries pcols prows mode pitch w h image level layer ml2))
          ((/= cls +gxm-class-plain+) (setq *gpu-yuv* (+ *gpu-yuv* 1)) 2)
          ((= mode 2)
           (present:present-replay-upload-tex-linear p code base pitch cols rows (gxm-format-bytes code) image level layer w h))
          (t (present:present-replay-upload-tex-detile
              p code base (gxm-format-bytes code) pcols prows cols rows mode w h image level layer ml2)))))

(defun gpu-upload-tex (p g u image)
  (declare (type present:present p) (type gfx g) (type u8 u) (type u32 image))
  (multiple-value-bind (bytes block) (gxm-texture-upload-unit (gfx-ref g texture u format) (gfx-ref g texture u tile-mode))
    (declare (type u32 bytes block))
    (let* ((cube (= (gfx-ref g texture u kind) (gfx-code texture-kind cube)))
           (w (gfx-ref g texture u width)) (h (gfx-ref g texture u height)) (levels (gfx-ref g texture u levels))
           (type (gxm-texture-layout-type (gfx-ref g texture u layout) levels cube))
           (face (if cube (gxm-cube-face-bytes (if (= levels 1) 15 0) w h bytes block) 0)) (r 0))
      (declare (type u32 w h levels type face r))
      (dotimes (f (if cube 6 1))
        (dotimes (l levels)
          (when (= r 0)
            (setq r (gpu-upload-level p g u image l f
                                      (wrap 32 (+ (gfx-ref g texture u address) (* f face)
                                                  (gxm-level-offset type (if (= levels 1) 1 0) w h bytes block l))))))))
      (when (= r 0) (present:present-replay-tex-finish-upload image))
      r)))

(defun gpu-texture-image (p g u)
  (declare (type present:present p) (type gfx g) (type u8 u))
  (let* ((addr (wrap 32 (gfx-ref g texture u address)))
         (key (present:present-mix (present:present-mix (present:present-texture-shape-key g u)
                                                        (logior (gfx-ref g texture u levels) (ash (gfx-ref g texture u kind) 16)))
                                   (gfx-ref g texture u clut-address)))
         (hbytes (min #x1000000 (* (max 1 (gfx-ref g texture u pitch)) (gfx-ref g texture u height) 2))))
    (declare (type u32 addr hbytes) (type u64 key))
    (present:present-replay-ensure-cube-tex
      (p g u addr key hbytes image :clut-addr (wrap 32 (gfx-ref g texture u clut-address)) :clut-bytes 1024)
      (gpu-upload-tex p g u image))))

(defun gpu-wb-refused (why address)
  (declare (type u32 why address))
  (setq *gpu-wb-refused* (+ *gpu-wb-refused* 1))
  (unless (logbitp why *gpu-wb-said*)
    (setq *gpu-wb-said* (logior *gpu-wb-said* (ash 1 why)))
    (say-on 0 "gxmvk: the colour surface at " (hex address 8) " is not loaded from or written back to guest memory (")
    (host-write-string (case why
                         (0 "its format's host bytes are not the guest's")
                         (1 "it is multisampled, drawn at one sample")
                         (t "it is larger than the write-back or the upload buffer, 16 MiB")))
    (say 0 ")"))
  nil)

(defun gpu-surface-refused-p (g code w h address)
  (declare (type sgx g) (type u32 code w h address))
  (let ((why (cond ((not (present:present-replay-color-format-ok-p code)) 0)
                   ((/= (sgx-target-msaa g) 0) 1)
                   ((> (* w h (gxm-format-bytes code)) (* 16 1024 1024)) 2)
                   (t 3))))
    (declare (type u32 why))
    (when (< why 3) (gpu-wb-refused why address) t)))

(defun gpu-load-color (p g)
  (declare (type present:present p) (type sgx g))
  (let* ((gfx (sgx-gfx g)) (address (sgx-color-data g)) (code (gfx-ref gfx color-target 0 format))
         (w (gfx-ref gfx pass width)) (h (gfx-ref gfx pass height)))
    (declare (type u32 address code w h))
    (when (or (= address 0) (= code 0) (= w 0) (= h 0) (gpu-surface-refused-p g code w h address))
      (return-from gpu-load-color nil))
    (let* ((image (present:present-target p address w h code)) (bytes (gxm-format-bytes code))
           (stride (* (max (sgx-color-stride g) w) bytes))
           (layout (gxm-color-surface-layout (sgx-color-type g) w h bytes)))
      (declare (type u32 image bytes stride layout))
      (when (= image 0) (return-from gpu-load-color nil))
      (unless (present:present-replay-with-image-upload (p at image w h (* w h bytes))
                (present:present-replay-transfer-surface (address code w h bytes stride layout at t x y)
                  (gxm-surface-pixel-address layout address stride x y w h bytes)))
        (return-from gpu-load-color (gpu-wb-refused 2 address)))
      (let ((cur (rtcache-slot-of image)) (slot (rtcache-pick-slot address)))
        (declare (type u32 cur slot))
        (when (and (< cur (+rtcache-entries+)) (/= cur slot)) (rtcache-clear-slot *rtcache* cur))
        (rtcache-record slot image 1 address w h (present:present-replay-surface-format code) code layout stride 0 (* (the u64 stride) h) 0))
      (setq *gpu-loads* (+ *gpu-loads* 1))))
  nil)

(defun gpu-present-scene-begin (g)
  (declare (type sgx g))
  (let ((p present:*present*))
    (when (= (present:pr-open p) 0) (return-from gpu-present-scene-begin nil))
    (present:present-frame p)
    (gpu-load-color p g)
    (let ((gfx (sgx-gfx g)))
      (when (and (= (present:present-pass p gfx) 1) (/= (present:pr-pass-depth p) 0) (= (sgx-depth-load g) 0))
        (present:present-clear-pass-rect p (logior 2 (if (= (gfx-ref gfx depth-target stencil-format) 0) 0 4))
                                         0 0.0 0.0 0.0 0.0 (min 1.0 (max 0.0 (bits-f32 (sgx-depth-background g))))
                                         (sgx-stencil-background g) 0 0 (present:pr-pass-width p) (present:pr-pass-height p)))))
  nil)

(defun gpu-present-scene-end (g)
  (declare (type sgx g))
  (let* ((p present:*present*) (address (sgx-color-data g))
         (slot (if (or (= (present:pr-open p) 0) (= address 0)) 0 (present:present-color-target-at p address))))
    (declare (type u32 slot))
    (when (/= slot 0)
      (let* ((i (- slot 1)) (code (aref (present:pr-target-format p) i)) (image (aref (present:pr-target-image p) i))
             (w (aref (present:pr-target-width p) i)) (h (aref (present:pr-target-height p) i))
             (bytes (gxm-format-bytes code)) (stride (* (max (sgx-color-stride g) w) bytes))
             (layout (gxm-color-surface-layout (sgx-color-type g) w h bytes)) (rslot (rtcache-slot-of image)))
        (declare (type u32 i code image w h bytes stride layout rslot))
        (unless (gpu-surface-refused-p g code w h address)
          (let ((at (present:present-replay-read-back p image w h bytes)))
            (declare (type u32 at))
            (if (= at #xFFFFFFFF)
                (gpu-wb-refused 2 address)
                (progn
                  (setq *gpu-writebacks* (+ *gpu-writebacks* 1))
                  (present:present-replay-transfer-surface (address code w h bytes stride layout at nil x y)
                    (gxm-surface-pixel-address layout address stride x y w h bytes))
                  (when (< rslot (+rtcache-entries+)) (present:rtcache-finish-writeback rslot address)))))))))
  nil)

(defun gpu-key (g stage)
  (declare (type sgx g) (type u32 stage))
  (let ((k *gpu-key*) (df (present:present-replay-depth-form "gxmvk" *fmt-verbose*)))
    (declare (type u32 df))
    (dotimes (i 16)
      (let* ((u (if (= stage 0) (if (< i 4) (+ 16 i) 0) i))
             (t0 (aref (sgx-tex g) (* 4 u))) (t1 (aref (sgx-tex g) (+ (* 4 u) 1))) (t3 (aref (sgx-tex g) (+ (* 4 u) 3))))
        (declare (type u32 u))
        (setf (aref (isel:usk-attr-kind k) i) 0
              (aref (isel:usk-tex-format k) i) (if (and (= stage 0) (>= i 4)) 0 (gxm-tex-format t0 t1 t3)))))
    (setf (isel:usk-harness k) 0 (isel:usk-local-read k) (present:present-replay-local-read-p)
          (isel:usk-depth-form k) (if (= df 1) 1 0))
    (isel:ussegrv-key-hash k)))

(defun gpu-module (p gxp stage key)
  (declare (type present:present p) (type u32 gxp) (type u8 stage) (type u64 key))
  (when (= (gxp-p gxp) 0) (return-from gpu-module 0))
  (present:present-replay-progs-module
    (p gxp (gxp-size gxp) stage key :nunits 15 :unit-var c
     :translate (isel:ussegrv-translate-graph (present:present-replay-iface) gxp
                                              (if (= stage 0) (gfx-code shade-stage vertex) (gfx-code shade-stage fragment))
                                              *gpu-key*)
     :unit-words-form (min 4096 (gxm-gxp-container-words gxp c))
     :on-fail (when (>= *fmt-verbose* 1)
                (host-write-string "gxmvk: the program (stage ") (host-write-udec stage)
                (host-write-string ") at ") (host-write-hex gxp 8) (host-write-string " is not translated (")
                (host-write-udec isel:*ug-why*) (host-write-string ": ")
                (isel:ussegrv-say-why isel:*ug-why* isel:*ug-fail-op* isel:*ug-fail-pc*)
                (host-write-string "); its draws are skipped") (host-newline)))))

(defun gpu-draw (g)
  (declare (type sgx g))
  (let* ((gfx (sgx-gfx g)) (vs 0) (fs 0) (last 0) (df 0) (v (sgx-viewport g)))
    (declare (type u32 vs fs last df))
    (present:present-replay-draw-vb
      (gfx p pg :vp-limit 32768.0
       :vs-handle (progn (setq vs (gpu-module p (sgx-vertex-gxp g) 0 (gpu-key g 0)) df (isel:usk-depth-form *gpu-key*))
                         (if (= vs 0) 0 (present:progs-handle (- vs 1))))
       :fs-handle (progn (setq fs (gpu-module p (sgx-fragment-gxp g) 1 (gpu-key g 1)))
                         (if (= fs 0) 0 (present:progs-handle (- fs 1))))
       :prepare-textures
       (present:present-replay-prepare-masked-textures
         (p gfx (logior (logand (ldb (byte 32 0) (present:progs-extra (- fs 1))) #xFFFF)
                           (logand (ldb (byte 32 0) (present:progs-extra (- vs 1))) #xF0000))
          20 u)
         (gxm-derive-texture g gfx u)
         (gpu-texture-image p gfx u))
       :stage-data
       (present:present-replay-uniform-data
         (p vs fs s c (f32-bits (aref v 4)) (f32-bits (aref v 5)) (sgx-viewport-on g)
          (f32-bits (float (gfx-ref gfx pass width) 1.0)) (f32-bits (float (gfx-ref gfx pass height) 1.0)))
         (aref (sgx-uniform g) (+ c (* 16 s))))
       :index-bytes-form (* (sgx-count g) (if (= (sgx-index-format g) 0) 2 4))
       :index-addr-form (sgx-indices g) :index-u32-p (/= (sgx-index-format g) 0)
       :want-read-form (ldb (byte 1 32) (present:progs-extra (- fs 1)))
       :vertex-input-form
       (progn
         (setq last (gxm-max-index g))
         (present:present-replay-upload-vertices
           (p pg (sgx-attr-count g) (ldb (byte 32 0) (present:progs-mask (- vs 1))) k
            (gxp-attribute-location (sgx-vertex-gxp g) (aref (sgx-attr-register g) k))
            (gxm-attribute-format (aref (sgx-attr-format g) k) (aref (sgx-attr-components g) k))
            (if (logbitp 1 (aref (sgx-stream-source g) (aref (sgx-attr-stream g) k))) (max 1 (sgx-instances g)) (+ last 1))
            (aref (sgx-stream-stride g) (aref (sgx-attr-stream g) k))
            (gxm-format-bytes (gxm-attribute-format (aref (sgx-attr-format g) k) (aref (sgx-attr-components g) k)))
            (wrap 32 (+ (aref (sgx-stream-address g) (aref (sgx-attr-stream g) k)) (aref (sgx-attr-offset g) k)))
            (logbitp 1 (aref (sgx-stream-source g) (aref (sgx-attr-stream g) k))))))
       :patch-pipeline
       (progn
         (when (> (gfx-ref gfx multisample samples) 1) (setq *gpu-one-sample* (+ *gpu-one-sample* 1)))
         (unless (and (= (gfx-ref gfx raster polygon-mode-front) (gfx-code polygon-mode fill))
                      (= (gfx-ref gfx raster polygon-mode-back) (gfx-code polygon-mode fill)))
           (setq *gpu-filled* (+ *gpu-filled* 1)))
         (setf (gfx-ref pg raster polygon-mode-front) (gfx-code polygon-mode fill)
               (gfx-ref pg raster polygon-mode-back) (gfx-code polygon-mode fill)
               (gfx-ref pg raster depth-negative-one) (if (= df 1) 1 0)))
       :vp-x (gfx-ref gfx viewport 0 x) :vp-y (gfx-ref gfx viewport 0 y)
       :vp-w (gfx-ref gfx viewport 0 width) :vp-h (gfx-ref gfx viewport 0 height)
       :vp-min-d (if (and (= df 1) (= (sgx-viewport-on g) 1)) (- (aref v 4) (aref v 5)) (min 1.0 (max 0.0 (gfx-ref gfx viewport 0 min-depth))))
       :vp-max-d (if (and (= df 1) (= (sgx-viewport-on g) 1)) (+ (aref v 4) (aref v 5)) (min 1.0 (max 0.0 (gfx-ref gfx viewport 0 max-depth))))
       :sc-x (min (gfx-ref gfx scissor 0 x) (present:pr-pass-width p))
       :sc-y (min (gfx-ref gfx scissor 0 y) (present:pr-pass-height p))
       :sc-w (min (gfx-ref gfx scissor 0 width) (- (present:pr-pass-width p) (min (gfx-ref gfx scissor 0 x) (present:pr-pass-width p))))
       :sc-h (min (gfx-ref gfx scissor 0 height) (- (present:pr-pass-height p) (min (gfx-ref gfx scissor 0 y) (present:pr-pass-height p))))
       :count-form (sgx-count g) :instances-form (max 1 (sgx-instances g))
       :on-drawn (unless (= (aref (present:pr-pass-color p) 0) 0) (rtcache-mark-dirty (aref (present:pr-pass-color p) 0))))))
  nil)

(defun gpu-say-status ()
  (say 0 "gxmvk: draws " (udec (present:present-replay-draws)) ", skipped " (udec (present:present-replay-skips))
       " (programs " (udec (present:present-replay-why-count 1)) ", data " (udec (present:present-replay-why-count 2))
       ", vertices " (udec (present:present-replay-why-count 3)) ", pass " (udec (present:present-replay-why-count 4))
       ", pipeline " (udec (present:present-replay-why-count 5)) ", viewport " (udec (present:present-replay-why-count 6))
       ", indices " (udec (present:present-replay-why-count 7)) ", descriptors " (udec (present:present-replay-why-count 8))
       "), modules " (udec (present:present-replay-made)) " made " (udec (present:present-replay-failed))
       " failed, filled " (udec *gpu-filled*) ", one-sample " (udec *gpu-one-sample*) ", surfaces loaded "
       (udec *gpu-loads*) ", written back " (udec *gpu-writebacks*) " (not: " (udec *gpu-wb-refused*) ")")
  (say 0 "gxmvk: textures " (udec (present:present-replay-tex-stat 0)) ", uploads " (udec (present:present-replay-tex-stat 1))
       " (dispatches " (udec (present:present-replay-tex-stat 2)) "), hits " (udec (present:present-replay-tex-stat 3))
       ", render to texture " (udec (present:present-replay-tex-stat 4)) ", full " (udec (present:present-replay-tex-stat 5))
       ", not made " (udec (present:present-replay-tex-stat 6)) " (YUV " (udec *gpu-yuv*) ")")
  nil)

;;; ---- the events ----------------------------------------------------------------------------------------

(defun isa.gxm:gxm-event (g kind)
  (declare (type sgx g) (type u8 kind))
  (cond ((= kind +gxm-event-draw+)
         (setq *gpu-scene-draws* (+ *gpu-scene-draws* 1))
         (gxm-derive g)
         (gxm-trace-draw g)
         (gpu-draw g))
        ((= kind +gxm-event-scene-begin+)
         (say 2 "gxm: scene " (udec (sgx-scenes g)) " " (udec (sgx-target-width g)) "x" (udec (sgx-target-height g))
              " colour " (hex (sgx-color-data g) 8) " format " (hex (sgx-color-format g) 8) " stride "
              (udec (sgx-color-stride g)) " type " (hex (sgx-color-type g) 8) " depth " (hex (sgx-depth-data g) 8)
              " format " (hex (sgx-depth-format g) 8))
         (gxm-derive g)
         (gpu-present-scene-begin g))
        ((= kind +gxm-event-scene-end+)
         (gpu-present-scene-end g)))
  nil)
