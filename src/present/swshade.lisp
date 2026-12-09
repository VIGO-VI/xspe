;;;; swshade.lisp - the software rasterizer's programs: the hooks a machine's pair defines, each worker's shading machine, texture units sampled.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The SW host runs a machine's own programs on the CPU, on core's shading machine (SHADE,
;;;; src/core/shade.lisp): the same abstract programmable pipeline that the GPU hosts' translators
;;;; match (the RSX's VP-RUN and FP-RUN are its reference interpreters). Each worker of the
;;;; rasterizer's independent loops (docs/ctil.md) has its own SHADE and its own rows of inputs and
;;;; outputs, indexed by (PAR-WORKER) W. The machine's pair defines again:
;;;;
;;;;   (present-sw-program-begin gfx) -> 1, or 0 (the draw skipped): the draw's programs, their
;;;;       constants in every worker's SHADE; it sets *SW-VARYING-MASK* (bit k: varying k is read),
;;;;       *SW-VARYING-INTERP* (a shade-interp code each), *SW-FS-KILLS*, *SW-FS-WRITES-DEPTH*
;;;;   (present-sw-vertex gfx w v) vertex V (the vertex number, the vertex offset added) through the
;;;;       vertex program on (SW-SHADE W): position to (SW-VS-OUT W 0 c), varying k to (SW-VS-OUT W
;;;;       (+ k 1) c). SW-FETCH-ATTRS gives the enabled attributes of the abstract state
;;;;   (present-sw-fragment w) -> 1, or 0 (killed): the fragment program on (SW-SHADE W) from the
;;;;       interpolated (SW-FS-IN W k c), (SW-FS-X W) ... (SW-FS-FACING W); colour target t to
;;;;       (SW-FS-OUT W t c), a depth it writes by SW-FS-SET-DEPTH
;;;;
;;;; Textures: core's SHADE-SAMPLE (the hook every interpreter calls) is defined here over the draw's
;;;; texture units, a snapshot of the state's TEXTURE and SAMPLER groups taken when the draw begins
;;;; (SW-TEXTURES-TAKE), so a worker reads no state that changes. A texel is read through its
;;;; format (core's TEXFMT-TEXEL: its canonical value), at its place in the layout (linear rows,
;;;; morton); the filters, the address modes and the component swizzle as [VKSPEC] (docs/refs.md) says them:
;;;; "Image Operations", "Wrapping Operation" and "Texel Filtering".
;;;;
;;;; Named gaps (counted by SW-REFUSE, said once): mip levels other than the base (the level's place
;;;; is the guest ISA's), cube and 3D textures, the implicit level of detail (a quad's derivatives:
;;;; the base level's minification or magnification filter is the magnification one), block-
;;;; compressed formats (bc.lisp's decoders not wired yet), the convolution filter.

(in-package :present)

(defconstant +sw-varyings+ 16 "varyings between the stages, vec4s")
(defconstant +sw-targets+ 4 "colour targets a fragment writes")

;; the formats' canonical texels, over every format the build registered (the Vulkan host's format file
;; does this in a Vulkan build)
(define-texfmt-texel)

;;; ---- the named gaps: counted, said once ------------------------------------------------------------

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defparameter *sw-reasons*
    '((+sw-r-mips+ "a texture's levels other than the base: the base level sampled (a level's place is the guest's)")
      (+sw-r-dim+ "a cube or 3D texture: not sampled, (0 0 0 1)")
      (+sw-r-codec+ "a block-compressed or unknown texture format: not sampled, (0 0 0 1)")
      (+sw-r-lod+ "an implicit level of detail: the magnification filter (no quad derivatives yet)")
      (+sw-r-topology+ "points and lines: not drawn yet")
      (+sw-r-instances+ "instances after the first: not drawn yet")
      (+sw-r-target+ "a colour or depth target format the rasterizer does not store: the draw skipped")
      (+sw-r-programs+ "no programs from the machine's pair: the draw skipped")
      (+sw-r-vertices+ "more vertices or triangles than a draw holds (65536): the rest not drawn")
      (+sw-r-blend-op+ "a blend operation of the RSX's signed forms: drawn as add")
      (+sw-r-depth-bias+ "depth bias: not applied yet")
      (+sw-r-size+ "a target larger than the surface memory: the draw skipped")
      (+sw-r-viewport+ "a viewport beyond the 16384-pixel guard: the draw skipped")
      (+sw-r-layout+ "a texture layout other than linear and morton: not sampled, (0 0 0 1)"))))

(defmacro define-sw-reasons ()
  `(progn ,@(loop for (name) in *sw-reasons* for i from 0 collect `(defconstant ,name ,i))
          (defconstant +sw-reason-count+ ,(length *sw-reasons*))))
(define-sw-reasons)

(declaim (type (simple-array u32 (16)) *sw-reason-n*) (type (simple-array u8 (16)) *sw-reason-said*))
(defvar *sw-reason-n* (make-array 16 :element-type 'u32 :initial-element 0))
(defvar *sw-reason-said* (make-array 16 :element-type 'u8 :initial-element 0))

(defmacro sw-reason-say (i)
  `(case ,i ,@(loop for (nil text) in *sw-reasons* for k from 0 collect `(,k (host-write-string ,text)))
     (otherwise nil)))

(defun sw-refuse (i)
  "count reason I (serial code only: a worker counts in its own row, SW-NOTE)"
  (declare (type u8 i))
  (setf (aref *sw-reason-n* i) (wrap 32 (+ (aref *sw-reason-n* i) 1)))
  (when (= (aref *sw-reason-said* i) 0)
    (setf (aref *sw-reason-said* i) 1)
    (host-write-string "present: sw: ") (sw-reason-say i) (host-newline))
  nil)

;; a worker's notes: reason i of worker w, gathered by SW-NOTES-GATHER after the loop
(declaim (type (simple-array u8 (512)) *sw-notes*))
(defvar *sw-notes* (make-array 512 :element-type 'u8 :initial-element 0))
(defmacro sw-note (w i) `(setf (aref *sw-notes* (+ (* 16 ,w) ,i)) 1))

(defun sw-notes-gather ()
  (dotimes (w 32)
    (dotimes (i 16)
      (when (= (aref *sw-notes* (+ (* 16 w) i)) 1)
        (setf (aref *sw-notes* (+ (* 16 w) i)) 0)
        (sw-refuse i))))
  nil)

;;; ---- each worker's machine and rows ------------------------------------------------------------------

(declaim (type (simple-array shade (32)) *sw-shades*))
(defparameter *sw-shades* (let ((v (make-array 32))) (dotimes (i 32 v) (setf (aref v i) (make-shade)))))
(defmacro sw-shade (w) `(aref *sw-shades* ,w))

;; the vertex stage's outputs: slot 0 the clip position, slot k + 1 varying k
(declaim (type (simple-array single-float (2176)) *sw-vs*))
(defvar *sw-vs* (make-array 2176 :element-type 'single-float :initial-element 0.0))
(defmacro sw-vs-out (w slot c) `(aref *sw-vs* (+ (* 68 ,w) (* 4 ,slot) ,c)))

;; the fragment stage's inputs and outputs
(declaim (type (simple-array single-float (2048)) *sw-fsi*) (type (simple-array single-float (128)) *sw-fsp*)
         (type (simple-array single-float (512)) *sw-fso*) (type (simple-array single-float (32)) *sw-fsd*)
         (type (simple-array u8 (32)) *sw-fsf* *sw-fsdw*))
(defvar *sw-fsi* (make-array 2048 :element-type 'single-float :initial-element 0.0))
(defvar *sw-fsp* (make-array 128 :element-type 'single-float :initial-element 0.0))
(defvar *sw-fso* (make-array 512 :element-type 'single-float :initial-element 0.0))
(defvar *sw-fsd* (make-array 32 :element-type 'single-float :initial-element 0.0))
(defvar *sw-fsf* (make-array 32 :element-type 'u8 :initial-element 1))
(defvar *sw-fsdw* (make-array 32 :element-type 'u8 :initial-element 0))
(defmacro sw-fs-in (w k c) `(aref *sw-fsi* (+ (* 64 ,w) (* 4 ,k) ,c)))
(defmacro sw-fs-x (w) `(aref *sw-fsp* (* 4 ,w)))
(defmacro sw-fs-y (w) `(aref *sw-fsp* (+ (* 4 ,w) 1)))
(defmacro sw-fs-z (w) `(aref *sw-fsp* (+ (* 4 ,w) 2)))
(defmacro sw-fs-w (w) `(aref *sw-fsp* (+ (* 4 ,w) 3)))      ; 1/w at the fragment
(defmacro sw-fs-facing (w) `(aref *sw-fsf* ,w))
(defmacro sw-fs-out (w tg c) `(aref *sw-fso* (+ (* 16 ,w) (* 4 ,tg) ,c)))
(defmacro sw-fs-set-depth (w z) `(setf (aref *sw-fsd* ,w) ,z (aref *sw-fsdw* ,w) 1))

(declaim (type u32 *sw-varying-mask*) (type u1 *sw-fs-kills* *sw-fs-writes-depth*)
         (type (simple-array u8 (16)) *sw-varying-interp*))
(defparameter *sw-varying-mask* 0)
(defparameter *sw-fs-kills* 1)
(defparameter *sw-fs-writes-depth* 1)
(defvar *sw-varying-interp* (make-array 16 :element-type 'u8 :initial-element 0))

;;; ---- the hooks: a machine's pair defines them again --------------------------------------------------

(declaim (notinline present-sw-program-begin present-sw-vertex present-sw-fragment))

(defun present-sw-program-begin (gfx)
  "the draw's programs -> 1, or 0 (the draw skipped). Here: none"
  (declare (type gfx gfx) (ignorable gfx))
  0)

(defun present-sw-vertex (gfx w v)
  "vertex V through the vertex program on worker W's machine. Here: nothing"
  (declare (type gfx gfx) (type u32 w v) (ignorable gfx w v))
  nil)

(defun present-sw-fragment (w)
  "the fragment program on worker W's machine -> 1 kept, 0 killed. Here: kept"
  (declare (type u32 w) (ignorable w))
  1)

(defun sw-fetch-attrs (gfx sh v)
  "the enabled vertex attributes of vertex V into SH's inputs: attribute i (its location) to input i, its
   format's canonical value (core's TEXFMT-TEXEL; components the format lacks 0 0 0 1); FREQUENCY and MODULO
   as the state says. A disabled attribute's input is left as it was"
  (declare (type gfx gfx) (type shade sh) (type u32 v))
  (dotimes (i 16)
    (when (= (gs vertex-attribute i enable) 1)
      (let* ((b (gs vertex-attribute i binding)) (stride (gs vertex-binding b stride))
             (f (gs vertex-buffer b frequency)) (e v))
        (declare (type u8 b) (type u32 stride f e))
        (when (> f 1)
          (setq e (if (= (gs vertex-buffer b modulo) 1) (mod v f) (floor v f))))
        (let ((x (texfmt-texel (gs vertex-attribute i format)
                               (wrap 32 (+ (gs vertex-buffer b address) (gs vertex-attribute i offset) (* stride e))))))
          (declare (type (unsigned-byte 128) x))
          (dotimes (k 4)
            (setf (aref (sh-in sh) (+ (* 4 i) k)) (ldb (byte 32 (* 32 (- 3 k))) x)))))))
  nil)

;;; ---- the texture units, taken when a draw begins ------------------------------------------------------

(defmacro define-sw-units (&rest specs)
  "an array of 20 for each (name type)"
  `(progn
     ,@(loop for (name type) in specs
             nconc `((declaim (type (simple-array ,type (20)) ,name))
                     (defvar ,name (make-array 20 :element-type ',type :initial-element ,(if (eq type 'single-float) 0.0 0)))))))

(define-sw-units
  (*sw-tx-on* u8) (*sw-tx-kind* u8) (*sw-tx-format* u32) (*sw-tx-address* u32) (*sw-tx-layout* u8)
  (*sw-tx-pitch* u32) (*sw-tx-width* u16) (*sw-tx-height* u16) (*sw-tx-levels* u8) (*sw-tx-swizzle* u16)
  (*sw-tx-control* u16) (*sw-tx-unnorm* u8) (*sw-tx-bytes* u8)
  (*sw-tx-addr-u* u8) (*sw-tx-addr-v* u8) (*sw-tx-min* u8) (*sw-tx-mag* u8)
  (*sw-tx-border* u32))

(defun sw-swizzle-code (s k)
  "component-swizzle S of output K as the channel it reads: 0..3, 4 zero, 5 one"
  (declare (type u8 s k))
  (cond ((= s (gfx-code component-swizzle zero)) 4)
        ((= s (gfx-code component-swizzle one)) 5)
        ((= s (gfx-code component-swizzle r)) 0)
        ((= s (gfx-code component-swizzle g)) 1)
        ((= s (gfx-code component-swizzle b)) 2)
        ((= s (gfx-code component-swizzle a)) 3)
        (t k)))

(defun sw-textures-take (gfx)
  "a snapshot of the state's texture units, for the workers"
  (declare (type gfx gfx))
  (dotimes (u 20)
    (let ((on (gs texture u enable)) (fmt (gs texture u format)))
      (declare (type u8 on) (type u32 fmt))
      (setf (aref *sw-tx-on* u) on (aref *sw-tx-kind* u) (gs texture u kind) (aref *sw-tx-format* u) fmt
            (aref *sw-tx-address* u) (wrap 32 (gs texture u address)) (aref *sw-tx-layout* u) (gs texture u layout)
            (aref *sw-tx-pitch* u) (gs texture u pitch) (aref *sw-tx-width* u) (gs texture u width)
            (aref *sw-tx-height* u) (gs texture u height) (aref *sw-tx-levels* u) (gs texture u levels)
            (aref *sw-tx-control* u) (gs texture u control) (aref *sw-tx-unnorm* u) (gs texture u unnormalized)
            (aref *sw-tx-bytes* u) (if (= on 1) (texfmt-texel-bytes fmt) 0)
            (aref *sw-tx-addr-u* u) (gs sampler u address-u) (aref *sw-tx-addr-v* u) (gs sampler u address-v)
            (aref *sw-tx-min* u) (gs sampler u min-filter) (aref *sw-tx-mag* u) (gs sampler u mag-filter)
            (aref *sw-tx-swizzle* u)
            (logior (sw-swizzle-code (gs texture u swizzle-r) 0) (ash (sw-swizzle-code (gs texture u swizzle-g) 1) 3)
                    (ash (sw-swizzle-code (gs texture u swizzle-b) 2) 6) (ash (sw-swizzle-code (gs texture u swizzle-a) 3) 9))
            (aref *sw-tx-border* u)
            (logior (sw-unorm8 (gs sampler u border-r)) (ash (sw-unorm8 (gs sampler u border-g)) 8)
                    (ash (sw-unorm8 (gs sampler u border-b)) 16) (ash (sw-unorm8 (gs sampler u border-a)) 24)))))
  nil)

(defun sw-unorm8 (f)
  "F in [0, 1] as 8 bits, rounded to nearest"
  (declare (type single-float f))
  (if (not (> f 0.0)) 0 (if (>= f 1.0) 255 (floor (+ (* f 255.0) 0.5)))))

;;; ---- sampling ([VKSPEC] "Wrapping Operation", "Texel Filtering") -------------------------------------------------------------------

(defun sw-wrap (i n mode)
  "texel coordinate I of a level N texels wide, through address MODE -> 0..N-1, or N for the border"
  (declare (type s32 i) (type u32 n) (type u8 mode))
  (let ((m (max n 1)))
    (declare (type u32 m))
    (cond ((= mode (gfx-code address-mode repeat)) (mod i m))
          ((= mode (gfx-code address-mode mirrored-repeat))
           (let ((t2 (mod i (* 2 m))))
             (if (>= t2 m) (- (* 2 m) 1 t2) t2)))
          ((or (= mode (gfx-code address-mode clamp-to-border)) (= mode (gfx-code address-mode mirror-once-clamp-to-border)))
           (if (or (< i 0) (>= i m)) m i))
          ((or (= mode (gfx-code address-mode mirror-clamp-to-edge)) (= mode (gfx-code address-mode mirror-once-clamp)))
           (min (- m 1) (if (< i 0) (- -1 i) i)))
          (t (min (- m 1) (max 0 i))))))

(defun sw-texel (u x y)
  "unit U's texel X Y (wrapped already; the width or height for the border): its canonical value, swizzled"
  (declare (type u8 u) (type u32 x y))
  (let ((w (aref *sw-tx-width* u)) (h (aref *sw-tx-height* u)) (v 0))
    (declare (type u32 w h) (type (unsigned-byte 128) v))
    (if (or (>= x (max w 1)) (>= y (max h 1)))
        (let ((b (aref *sw-tx-border* u)))
          (setq v (vec4-bits (f32-bits (/ (float (ldb (byte 8 0) b) 1.0) 255.0)) (f32-bits (/ (float (ldb (byte 8 8) b) 1.0) 255.0))
                             (f32-bits (/ (float (ldb (byte 8 16) b) 1.0) 255.0)) (f32-bits (/ (float (ldb (byte 8 24) b) 1.0) 255.0)))))
        (let* ((bytes (aref *sw-tx-bytes* u)) (layout (aref *sw-tx-layout* u))
               (at (cond ((= layout (gfx-code texture-layout morton))
                          (* bytes (texfmt-morton-2d (ldb (byte 16 0) x) (ldb (byte 16 0) y)
                                                     (min 16 (integer-length (max 1 (- w 1))))
                                                     (min 16 (integer-length (max 1 (- h 1)))))))
                         (t (+ (* y (if (= (aref *sw-tx-pitch* u) 0) (* w bytes) (aref *sw-tx-pitch* u))) (* x bytes))))))
          (declare (type u8 bytes layout) (type u64 at))
          (setq v (texfmt-texel (aref *sw-tx-format* u) (wrap 32 (+ (aref *sw-tx-address* u) at))))))
    (let ((s (aref *sw-tx-swizzle* u)) (r 0))
      (declare (type u16 s) (type (unsigned-byte 128) r))
      (dotimes (k 4)
        (let ((c (ldb (byte 3 (* 3 k)) s)))
          (setq r (logior (ash r 32) (cond ((= c 4) 0) ((= c 5) #x3F800000) (t (ldb (byte 32 (* 32 (- 3 c))) v)))))))
      r)))

(defun sw-lerp4 (a b f)
  "a + (b - a) f on each component (bits)"
  (declare (type (unsigned-byte 128) a b) (type single-float f))
  (let ((r 0))
    (declare (type (unsigned-byte 128) r))
    (dotimes (k 4)
      (let ((x (bits-f32 (ldb (byte 32 (* 32 (- 3 k))) a))) (y (bits-f32 (ldb (byte 32 (* 32 (- 3 k))) b))))
        (declare (type single-float x y))
        (setq r (logior (ash r 32) (f32-bits (+ (* x (- 1.0 f)) (* y f)))))))
    r))

(defun present-sw-sample (u s tt)
  "unit U sampled at S T (normalised unless the unit says otherwise) with its base level -> a vec4 (bits)"
  (declare (type u8 u) (type single-float s tt))
  (when (or (>= u 20) (= (aref *sw-tx-on* u) 0) (= (aref *sw-tx-bytes* u) 0))
    (sw-note (par-worker) +sw-r-codec+)
    (return-from present-sw-sample (vec4-bits 0 0 0 #x3F800000)))
  (let ((layout (aref *sw-tx-layout* u)))
    (unless (or (= layout (gfx-code texture-layout linear)) (= layout (gfx-code texture-layout morton)))
      (sw-note (par-worker) +sw-r-layout+)
      (return-from present-sw-sample (vec4-bits 0 0 0 #x3F800000))))
  (unless (= (aref *sw-tx-kind* u) (gfx-code texture-kind d2))
    (sw-note (par-worker) +sw-r-dim+)
    (return-from present-sw-sample (vec4-bits 0 0 0 #x3F800000)))
  (when (> (aref *sw-tx-levels* u) 1) (sw-note (par-worker) +sw-r-mips+))
  (let* ((w (max 1 (aref *sw-tx-width* u))) (h (max 1 (aref *sw-tx-height* u)))
         (un (or (= (aref *sw-tx-unnorm* u) 1) (logbitp 12 (aref *sw-tx-control* u))))
         (x (if un s (* s (float w 1.0)))) (y (if un tt (* tt (float h 1.0))))
         (mu (aref *sw-tx-addr-u* u)) (mv (aref *sw-tx-addr-v* u)))
    (declare (type u32 w h) (type single-float x y) (type u8 mu mv))
    (unless (and (< x 1.0e9) (> x -1.0e9) (< y 1.0e9) (> y -1.0e9))
      (setq x 0.0 y 0.0))
    (let ((v (if (= (aref *sw-tx-mag* u) (gfx-code filter linear))
                 (let* ((xs (- x 0.5)) (ys (- y 0.5)) (i0 (floor xs)) (j0 (floor ys))
                        (fx (- xs (float i0 1.0))) (fy (- ys (float j0 1.0)))
                        (xa (sw-wrap i0 w mu)) (xb (sw-wrap (+ i0 1) w mu))
                        (ya (sw-wrap j0 h mv)) (yb (sw-wrap (+ j0 1) h mv)))
                   (declare (type single-float xs ys fx fy) (type s32 i0 j0) (type u32 xa xb ya yb))
                   (sw-lerp4 (sw-lerp4 (sw-texel u xa ya) (sw-texel u xb ya) fx)
                             (sw-lerp4 (sw-texel u xa yb) (sw-texel u xb yb) fx) fy))
                 (sw-texel u (sw-wrap (floor x) w mu) (sw-wrap (floor y) h mv))))
          (ctl (aref *sw-tx-control* u)))
      (declare (type (unsigned-byte 128) v) (type u16 ctl))
      (if (= (logand ctl #xF0F) 0)
          v
          ;; the unit's control ([gfx.lisp] TEXTURE CONTROL): sRGB to linear (bits 8..11), x * 2 - 1 (bits 0..3)
          (let ((r 0))
            (declare (type (unsigned-byte 128) r))
            (dotimes (k 4)
              (let ((c (ldb (byte 32 (* 32 (- 3 k))) v)))
                (declare (type u32 c))
                (when (logbitp (+ 8 k) ctl) (setq c (shade-srgb-decode c)))
                (when (logbitp k ctl) (setq c (f32-bits (- (* 2.0 (bits-f32 c)) 1.0))))
                (setq r (logior (ash r 32) c))))
            r)))))

(defun shade-sample (sh unit dim coords lod-kind lod dx dy flags)
  "core's hook over the draw's texture units: UNIT at COORDS' x and y (2D), the base level"
  (declare (type shade sh) (type u8 unit dim lod-kind flags) (type vec4 coords dx dy) (type u32 lod)
           (ignorable sh dim lod dx dy))
  (let ((s (bits-f32 (vec4-ref coords 0))) (tt (bits-f32 (vec4-ref coords 1))))
    (declare (type single-float s tt))
    (when (logtest flags +shade-sample-project+)
      (let ((q (bits-f32 (vec4-ref coords 3))))
        (declare (type single-float q))
        (unless (= q 0.0) (setq s (/ s q) tt (/ tt q)))))
    (when (= lod-kind (gfx-code shade-lod implicit))
      (when (/= (aref *sw-tx-min* (min unit 19)) (aref *sw-tx-mag* (min unit 19)))
        (sw-note (par-worker) +sw-r-lod+)))
    (present-sw-sample unit s tt)))
