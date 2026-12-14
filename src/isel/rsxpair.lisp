;;;; rsxpair.lisp - the RSX's vertex arrays and texture keys, shared by every host pair.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The RSX's vertex fetch is one algorithm for every host. A pair says how
;;;; its host binds vertex buffers (RSXPAIR-VERTEX-MODE):
;;;;
;;;;   :interleaved    one binding, the enabled arrays' blocks at their
;;;;                   offsets within one stride (Metal 4, which binds a buffer
;;;;                   by address and stride in its argument table)
;;;;   :per-attribute  binding i per attribute i (Vulkan, whose pipeline state
;;;;                   names a binding for each location)
;;;;
;;;; and gives the host calls:
;;;;
;;;;   RSXPAIR-FORMAT, RSXPAIR-HOST-BYTES, RSXPAIR-TRANSFORM
;;;;                   the host format plan of a guest format code
;;;;   RSXPAIR-CONVERT the upload of N blocks by the plan
;;;;   RSXPAIR-PUT32, RSXPAIR-PUT-CONSTANTS
;;;;                   a word and the constant bank into the upload buffer
;;;;   RSXPAIR-COPY-STRIDED
;;;;                   the bulk interleaved copy when the host has one (Vulkan),
;;;;                   0 when the pair must copy a vertex at a time
;;;;   RSXPAIR-CONSTANT-FORMAT
;;;;                   the host format of an attribute's four-float constant
;;;;
;;;; A pair defines the hooks again (declaim notinline, docs/lisp.md, "A name
;;;; has one definition") and keeps only them. The pure texture-key helpers
;;;; that both hosts use are here too.

(defpackage :rsxpair
  (:use :cl :core :isa.rsx :present)
  (:export
    #:present-vertex-input #:present-vertex-cache-reset
    #:present-texture-kind #:present-texture-key #:present-texture-faces
    #:present-texture-shadow-p #:present-texture-bytes #:present-texture-hash
    #:present-texture-control #:present-srgb-by-view #:present-swizzle-word
    #:present-dummy #:rsxpair-dummy-reset
    #:rsxpair-cache-lookup #:rsxpair-level #:rsxpair-view-kind
    #:rsxpair-dummy-image #:rsxpair-dummy-upload #:rsxpair-dummy-bind
    #:present-host-block-bytes #:present-convert
    #:*present-vertex-offsets*
    #:rsxpair-format #:rsxpair-host-bytes #:rsxpair-transform #:rsxpair-convert
    #:rsxpair-put32 #:rsxpair-put-constants #:rsxpair-copy-strided
    #:rsxpair-constant-format #:rsxpair-vertex-mode
    #:rsxpair-srgb-source #:rsxpair-srgb-format #:rsxpair-texture-channel #:rsxpair-srgb-channel
    #:rsxpair-texture-convert #:rsxpair-shade-debug
    #:present-texture-name #:present-texture-no-format #:present-format-why
    #:texrefusal #:make-texrefusal #:texrefusal-reset #:texrefusal-record
    #:texrefusal-count #:texrefusal-said
    #:present-display-address #:present-texture-remap
    #:present-rsx-draw #:present-rsx-flip #:present-rsx-sync
    #:rsxpair-present-status-suffix
    #:*rsxpair-vfmt-code* #:*rsxpair-vfmt-host*
    #:*rsxpair-vup-count* #:*rsxpair-vup-hbytes* #:*rsxpair-vup-at* #:*rsxpair-vup-size*))

(in-package :rsxpair)

;;; ---- the host hooks ------------------------------------------------------------------------------
;;; A pair defines each of these again; the default here keeps the name defined
;;; and is never reached in a build whose pair uses the vertex fetch.

(declaim (notinline rsxpair-format rsxpair-host-bytes rsxpair-transform rsxpair-convert
                    rsxpair-put32 rsxpair-put-constants rsxpair-copy-strided
                    rsxpair-constant-format rsxpair-vertex-mode))

(defun rsxpair-format (code use)
  "the host format of guest format CODE for USE (0: none)"
  (declare (type u32 code))
  (declare (ignore code use))
  0)

(defun rsxpair-host-bytes (code use)
  "the bytes of one host block of guest format CODE for USE"
  (declare (type u32 code))
  (declare (ignore code use))
  0)

(defun rsxpair-transform (code use)
  "how guest bytes of CODE become host bytes for USE: 0 copy, 1 repack, n swap every n bytes"
  (declare (type u32 code))
  (declare (ignore code use))
  0)

(defun rsxpair-convert (code src dst n gbytes hbytes)
  "N blocks of format CODE from guest SRC to upload DST, converted by the host plan"
  (declare (type u32 code src dst n gbytes hbytes))
  (declare (ignore code src dst n gbytes hbytes))
  nil)

(defun rsxpair-put32 (offset value)
  "VALUE at OFFSET of the upload buffer"
  (declare (type u32 offset value))
  (declare (ignore offset value))
  nil)

(defun rsxpair-put-constants (offset constants bytes)
  "BYTES of the constant bank at OFFSET of the upload buffer"
  (declare (type u32 offset bytes) (type (simple-array (unsigned-byte 32) (1872)) constants))
  (dotimes (i (ash bytes 2))
    (rsxpair-put32 (wrap 32 (+ offset (* 4 i))) (aref constants i)))
  nil)

(defun rsxpair-copy-strided (at address count stride gbytes hbytes transform)
  "the enabled arrays' COUNT blocks of guest memory at ADDRESS, STRIDE apart, copied interleaved to
   AT in one host call -> 1, or 0 when the host has no such call"
  (declare (type u32 at address count stride gbytes hbytes transform))
  (declare (ignore at address count stride gbytes hbytes transform))
  0)

(defun rsxpair-constant-format ()
  "the host format of an attribute's four-float constant"
  0)

(defun rsxpair-vertex-mode ()
  "how the host binds vertex buffers: :interleaved or :per-attribute"
  :per-attribute)

;;; ---- the texture control and the texture upload, shared ------------------------------------------

(declaim (notinline rsxpair-srgb-source rsxpair-srgb-format rsxpair-texture-channel
                    rsxpair-srgb-channel rsxpair-texture-convert))

(defun rsxpair-srgb-source (code)
  "the host format of guest CODE whose sRGB sibling a view of it may use (0: none)"
  (declare (type u32 code))
  (declare (ignore code))
  0)

(defun rsxpair-srgb-format (fmt)
  "the sampled _sRGB sibling of host format FMT (0: none)"
  (declare (type u32 fmt))
  (declare (ignore fmt))
  0)

(defun rsxpair-texture-channel (code c)
  "the guest component a view of CODE reads for host channel C (0..3)"
  (declare (type u32 code) (type u8 c))
  (declare (ignore code c))
  0)

(defun rsxpair-srgb-channel (code c)
  "the guest component a view of CODE's sRGB plan reads for host channel C (0..3)"
  (declare (type u32 code) (type u8 c))
  (rsxpair-texture-channel code c))

(defmacro rsxpair-level (g u use level base)
  "the geometry of one texture level, both pairs' upload loops: (values CODE LAYOUT W H D PITCH BORDER
   WB HB DL GBYTES HBYTES START SIZE) from guest BASE"
  `(let* ((code (gfx-ref ,g texture ,u format)) (layout (gfx-ref ,g texture ,u layout))
          (w (gfx-ref ,g texture ,u width)) (h (gfx-ref ,g texture ,u height))
          (d (gfx-ref ,g texture ,u depth)) (pitch (gfx-ref ,g texture ,u pitch))
          (border (gfx-ref ,g texture ,u border))
          (wb (rsx-level-blocks code w ,level)) (hb (rsx-level-blocks code h ,level))
          (dl (rsx-level-extent d ,level))
          (gbytes (rsx-format-bytes code)) (hbytes (present-host-block-bytes code ,use))
          (start (wrap 32 (+ ,base (rsx-texture-level-offset code layout w h d pitch border ,level))))
          (size (* wb hb dl hbytes)))
     (values code layout w h d pitch border wb hb dl gbytes hbytes start size)))

(defun rsxpair-view-kind (g u)
  "unit U's view kind: 0 two-dimensional, 1 three-dimensional, 2 cube (a cube shadow too)"
  (declare (type gfx g) (type u8 u))
  (let ((k (gfx-ref g texture u kind)))
    (cond ((= k (gfx-code texture-kind d3)) 1)
          ((or (= k (gfx-code texture-kind cube)) (= k (gfx-code texture-kind cube-shadow))) 2)
          (t 0))))

;;; ---- the dummy texture of an unbound but sampled unit, shared -----------------------------------
;;;
;;; The policy is here: one 1 x 1 zero per texture kind, six layers for a cube, depth for a
;;; shadow. The host parts are the pair's hooks: make the image, upload the zero, and give the
;;; value the argument table binds.

(declaim (notinline rsxpair-dummy-image rsxpair-dummy-upload rsxpair-dummy-bind))

(defvar *rsxpair-dummy* (make-array 6 :element-type '(unsigned-byte 32) :initial-element 0)
  "one dummy image per texture kind, made on first use")

(defun rsxpair-dummy-reset ()
  "forget the dummy images (the device was opened or closed)"
  (dotimes (i 6) (setf (aref *rsxpair-dummy* i) 0))
  nil)

(defun rsxpair-dummy-image (p k depth cube layers)
  "a 1 x 1 image for texture kind K -> its registry id, 0 for none"
  (declare (type present p) (type u32 k layers) (type u1 depth cube))
  (declare (ignore p k depth cube layers))
  0)

(defun rsxpair-dummy-upload (p image layers depth)
  "write the zero into IMAGE's LAYERS faces (DEPTH: it is a depth image)"
  (declare (type present p) (type u32 image layers) (type u1 depth))
  (declare (ignore p image layers depth))
  nil)

(defun rsxpair-dummy-bind (p image layers depth)
  "the value the argument table binds for IMAGE"
  (declare (type present p) (type u32 image layers) (type u1 depth))
  (declare (ignore p image layers depth))
  0)

(defun present-dummy (p kind)
  "the dummy bound for an unset unit of KIND -> the value to bind, 0 for none"
  (declare (type present p) (type u8 kind))
  (let* ((k (if (= kind (gfx-code texture-kind none)) (gfx-code texture-kind d2) kind))
         (depth (if (or (= k (gfx-code texture-kind d2-shadow))
                        (= k (gfx-code texture-kind cube-shadow))) 1 0))
         (cube (if (or (= k (gfx-code texture-kind cube))
                       (= k (gfx-code texture-kind cube-shadow))) 1 0))
         (layers (if (= cube 1) 6 1)))
    (declare (type u32 k layers) (type u1 depth cube))
    (when (= (aref *rsxpair-dummy* k) 0)
      (let ((image (rsxpair-dummy-image p k depth cube layers)))
        (declare (type u32 image))
        (when (= image 0)
          (return-from present-dummy 0))
        (rsxpair-dummy-upload p image layers depth)
        (setf (aref *rsxpair-dummy* k) image)))
    (rsxpair-dummy-bind p (aref *rsxpair-dummy* k) layers depth)))

(defun rsxpair-texture-convert (code use src dst n gbytes hbytes)
  "N blocks of CODE for USE (0 texture, 1 shadow, 2 colour) from guest SRC to upload DST"
  (declare (type u32 code src dst n gbytes hbytes) (type u8 use))
  (declare (ignore code use src dst n gbytes hbytes))
  nil)

(defun present-srgb-by-view (code srgb)
  "the gamma mask (R G B A) a view of format CODE's plan can decode itself: R G and B only, when
   the plan maps them to the host's R G B and the host has an sRGB format"
  (declare (type u32 code) (type u4 srgb))
  (let ((fmt (rsxpair-srgb-source code)))
    (declare (type u32 fmt))
    (if (and (= (logand srgb 7) 7)
             (/= (rsxpair-srgb-format fmt) 0)
             (<= (gfx-code component-swizzle r) (rsxpair-srgb-channel code 0) (gfx-code component-swizzle b))
             (<= (gfx-code component-swizzle r) (rsxpair-srgb-channel code 1) (gfx-code component-swizzle b))
             (<= (gfx-code component-swizzle r) (rsxpair-srgb-channel code 2) (gfx-code component-swizzle b)))
        7
        0)))

(defun present-swizzle-word (code g u srgb rtt)
  "the view's component mapping for unit U (four canonical codes, R in the low byte): the unit's
   remap over the format's channels, through the plan's mapping (SRGB: the sRGB plan's; RTT: the
   render target's own channels, as they are)"
  (declare (type u32 code) (type gfx g) (type u8 u) (type u1 srgb rtt))
  (let ((w 0))
    (declare (type u32 w))
    (dotimes (o 4)
      (let* ((s (case o (0 (gfx-ref g texture u swizzle-r)) (1 (gfx-ref g texture u swizzle-g))
                  (2 (gfx-ref g texture u swizzle-b)) (otherwise (gfx-ref g texture u swizzle-a))))
             (v (if (< s (gfx-code component-swizzle r))
                    s
                    (let ((ch (- s (gfx-code component-swizzle r))))
                      (cond ((= rtt 1) s)
                            ((= srgb 1) (rsxpair-srgb-channel code ch))
                            (t (rsxpair-texture-channel code ch)))))))
        (setq w (logior w (ash v (* 8 o))))))
    w))

(defun present-texture-control (rsx u)
  "the work the shader does for unit U: bits 0..3 BX2, 4..7 signed, 8..11 sRGB (what no view
   format does), 12 unnormalised coordinates, 13 alpha kill"
  (declare (type rsx rsx) (type u8 u))
  (let* ((g (rsx-gfx rsx))
         (srgb (gfx-ref g texture u srgb))
         (by-view (present-srgb-by-view (gfx-ref g texture u format) srgb)))
    (logior (gfx-ref g texture u control) (ash (logand srgb (lognot by-view)) 8))))

(defun present-host-block-bytes (code use)
  "the host bytes of one block of guest format CODE for USE (0 texture, 1 shadow, 2 colour, 3 texture-srgb)"
  (declare (type u32 code) (type u8 use))
  (rsxpair-host-bytes code (case use (0 :texture) (1 :shadow) (2 :color) (otherwise :texture-srgb))))

(defun present-convert (code use src dst n gbytes hbytes)
  "N blocks of CODE for USE (0 texture, 1 shadow, 2 colour, 3 texture-srgb) from guest SRC to upload DST"
  (declare (type u32 code src dst n gbytes hbytes) (type u8 use))
  (rsxpair-texture-convert code use src dst n gbytes hbytes))

;;; ---- the RSX shade key ---------------------------------------------------------------------------

(declaim (notinline rsxpair-shade-debug))

(defun rsxpair-shade-debug ()
  "the host's shade debug byte for the RSX shade key (0: none)"
  0)

(defun present-texture-remap (rsx u)
  "unit U's four canonical swizzle codes packed 3 bits each (r + g<<3 + b<<6 + a<<9)"
  (declare (type rsx rsx) (type u8 u))
  (let ((g (rsx-gfx rsx)))
    (logior (ldb (byte 3 0) (gfx-ref g texture u swizzle-r))
            (ash (ldb (byte 3 0) (gfx-ref g texture u swizzle-g)) 3)
            (ash (ldb (byte 3 0) (gfx-ref g texture u swizzle-b)) 6)
            (ash (ldb (byte 3 0) (gfx-ref g texture u swizzle-a)) 9))))

(defun present-display-address (rsx)
  "the guest address of the display buffer of the last flip"
  (declare (type rsx rsx))
  (let ((b (ldb (byte 3 0) (rsx-flip-buffer rsx))))
    (wrap 32 (+ (rsx-local-base rsx) (aref (rsx-display-offset rsx) b)))))

;;; ---- the RSX presenter entries, one pair defines each -------------------------------------------

(declaim (notinline present-rsx-draw present-rsx-flip present-rsx-sync))

(defun present-rsx-draw (p rsx)
  "one RSX draw through the presenter -> 1, or 0 when it was skipped"
  (declare (ignore p rsx))
  nil)

(defun present-rsx-flip (p rsx)
  "show the RSX's display buffer"
  (declare (ignore p rsx))
  nil)

(defun present-rsx-sync (p rsx)
  "wait for the RSX's work"
  (declare (ignore p rsx))
  nil)

(declaim (notinline rsxpair-present-status-suffix))

(defun rsxpair-present-status-suffix ()
  "the pair's own counters for the control mode's status line (nothing by default)"
  nil)

;;; ---- the arrays uploaded lately ------------------------------------------------------------------

(declaim (type (simple-array (unsigned-byte 32) (16)) *present-vertex-offsets*))
(defvar *present-vertex-offsets* (make-array 16 :element-type '(unsigned-byte 32) :initial-element 0)
  "this draw's upload offset of each binding")

;; the arrays uploaded lately, by slot: what each was (address, vertices, stride, format with frequency and
;; modulo), where it went, and when: the RSX's run, its copies and blits so far, the upload space's begin
(defconstant +present-array-slots+ 64)
(declaim (type (simple-array (unsigned-byte 32) (64)) *pa-address* *pa-count* *pa-stride* *pa-format* *pa-offset*
               *pa-run* *pa-writes* *pa-uploads*))
(defvar *pa-address* (make-array 64 :element-type '(unsigned-byte 32) :initial-element 0))
(defvar *pa-count* (make-array 64 :element-type '(unsigned-byte 32) :initial-element 0))
(defvar *pa-stride* (make-array 64 :element-type '(unsigned-byte 32) :initial-element 0))
(defvar *pa-format* (make-array 64 :element-type '(unsigned-byte 32) :initial-element 0))
(defvar *pa-offset* (make-array 64 :element-type '(unsigned-byte 32) :initial-element #xFFFFFFFF))
(defvar *pa-run* (make-array 64 :element-type '(unsigned-byte 32) :initial-element 0))
(defvar *pa-writes* (make-array 64 :element-type '(unsigned-byte 32) :initial-element 0))
(defvar *pa-uploads* (make-array 64 :element-type '(unsigned-byte 32) :initial-element 0))

;; the diagnostics of a draw that did not fit, and of a guest format with no host vertex format
(defvar *rsxpair-vfmt-code* 0 "the guest format code whose host vertex plan was missing")
(defvar *rsxpair-vfmt-host* 0 "its host format")
(defvar *rsxpair-vup-count* 0 "the vertices of the upload that did not fit")
(defvar *rsxpair-vup-hbytes* 0)
(defvar *rsxpair-vup-at* 0)
(defvar *rsxpair-vup-size* 0)

(defun present-vertex-cache-reset ()
  (dotimes (i +present-array-slots+)
    (setf (aref *pa-offset* i) #xFFFFFFFF))
  nil)

(defun present-array-writes (rsx)
  "the RSX's own writes to memory so far: its copies and blits"
  (declare (type rsx rsx))
  (wrap 32 (+ (rsx-transfers rsx) (rsx-blits rsx))))

(defun present-array-slot (address count)
  (declare (type u32 address count))
  (logand (logxor (ash address -4) (ash address -12) count) (- +present-array-slots+ 1)))

(defun present-vertex-element (g i v)
  "the element of array I vertex V reads"
  (declare (type gfx g) (type u8 i) (type u32 v))
  (let ((f (gfx-ref g vertex-buffer i frequency)))
    (cond ((<= f 1) v)
          ((= (gfx-ref g vertex-buffer i modulo) 1) (mod v f))
          (t (floor v f)))))

;;; ---- the uploads ---------------------------------------------------------------------------------

(defun present-upload-vertices (p rsx g i last)
  "vertices 0..LAST of array I, converted, or the place this RSX run already put them -> the upload offset,
   #xFFFFFFFF when there is no room"
  (declare (type present p) (type rsx rsx) (type gfx g) (type u8 i) (type u32 last))
  (let* ((code (gfx-ref g vertex-attribute i format))
         (stride (gfx-ref g vertex-binding i stride))
         (address (wrap 32 (gfx-ref g vertex-buffer i address)))
         (gbytes (rsx-format-bytes code))
         (hbytes (rsxpair-host-bytes code :vertex))
         (transform (rsxpair-transform code :vertex))
         (count (if (= stride 0) 1 (+ last 1)))
         (format (logior code (ash (gfx-ref g vertex-buffer i frequency) 8) (ash (gfx-ref g vertex-buffer i modulo) 31)))
         (slot (present-array-slot address count))
         (at (present-align p)))
    (declare (type u32 count format slot at transform))
    (when (and (= (aref *pa-address* slot) address) (= (aref *pa-count* slot) count)
               (= (aref *pa-stride* slot) stride) (= (aref *pa-format* slot) format)
               (= (aref *pa-run* slot) (rsx-runs rsx)) (= (aref *pa-writes* slot) (present-array-writes rsx))
               (= (aref *pa-uploads* slot) (pr-uploads p)) (/= (aref *pa-offset* slot) #xFFFFFFFF))
      (return-from present-upload-vertices (aref *pa-offset* slot)))
    (when (> (+ at (* count hbytes)) (pr-upload-size p))
      (setq *rsxpair-vup-count* count *rsxpair-vup-hbytes* hbytes *rsxpair-vup-at* at
            *rsxpair-vup-size* (pr-upload-size p))
      (return-from present-upload-vertices #xFFFFFFFF))
    (cond ((and (= stride gbytes) (<= (gfx-ref g vertex-buffer i frequency) 1) (/= transform 1))
           (rsxpair-convert code address at count gbytes hbytes))
          ((and (> stride gbytes) (<= (gfx-ref g vertex-buffer i frequency) 1) (/= transform 1)
                (<= (the (unsigned-byte 64) (+ address (* stride (- count 1)) gbytes)) #x100000000)
                (= (rsxpair-copy-strided at address count stride gbytes hbytes transform) 1))
           nil)
          (t
           (dotimes (v count)
             (rsxpair-convert code (wrap 32 (+ address (* stride (present-vertex-element g i v))))
                              (wrap 32 (+ at (* v hbytes))) 1 gbytes hbytes))))
    (setf (pr-upload p) (+ at (* count hbytes))
          (aref *pa-address* slot) address (aref *pa-count* slot) count (aref *pa-stride* slot) stride
          (aref *pa-format* slot) format (aref *pa-offset* slot) at (aref *pa-run* slot) (rsx-runs rsx)
          (aref *pa-writes* slot) (present-array-writes rsx) (aref *pa-uploads* slot) (pr-uploads p))
    at))

(defun present-upload-immediate (p rsx i count)
  "COUNT immediate vertices of attribute I, or of all 16 attributes when the host binds them interleaved
   -> the upload offset, #xFFFFFFFF when there is no room"
  (declare (type present p) (type rsx rsx) (type u8 i) (type u32 count))
  (if (eq (rsxpair-vertex-mode) :interleaved)
      (let ((at (present-align p)) (stride 256))
        (declare (type u32 at stride))
        (when (> (+ at (* count stride)) (pr-upload-size p))
          (setq *rsxpair-vup-count* count *rsxpair-vup-hbytes* stride *rsxpair-vup-at* at
                *rsxpair-vup-size* (pr-upload-size p))
          (return-from present-upload-immediate #xFFFFFFFF))
        (dotimes (v count)
          (dotimes (a 16)
            (dotimes (k 4)
              (rsxpair-put32 (+ at (* stride v) (* 16 a) (* 4 k))
                             (aref (rsx-immediate rsx) (+ (* 64 v) (* 4 a) k))))))
        (setf (pr-upload p) (+ at (* count stride)))
        at)
      (let ((at (present-align p)))
        (declare (type u32 at))
        (when (> (+ at (* count 16)) (pr-upload-size p))
          (setq *rsxpair-vup-count* count *rsxpair-vup-hbytes* 16 *rsxpair-vup-at* at
                *rsxpair-vup-size* (pr-upload-size p))
          (return-from present-upload-immediate #xFFFFFFFF))
        (dotimes (v count)
          (dotimes (k 4)
            (rsxpair-put32 (+ at (* 16 v) (* 4 k))
                           (aref (rsx-immediate rsx) (+ (* 64 v) (* 4 i) k)))))
        (setf (pr-upload p) (+ at (* count 16)))
        at)))

(defun present-upload-interleaved (p g base stride count)
  "the enabled arrays' COUNT vertices, whose blocks lie in [BASE, BASE+STRIDE), copied interleaved into
   the upload buffer at their offsets -> the upload offset, #xFFFFFFFF when there is no room"
  (declare (type present p) (type gfx g) (type u32 base stride count))
  (let ((at (present-align p)))
    (declare (type u32 at))
    (when (> (+ at (* count stride)) (pr-upload-size p))
      (setq *rsxpair-vup-count* count *rsxpair-vup-hbytes* stride *rsxpair-vup-at* at
            *rsxpair-vup-size* (pr-upload-size p))
      (return-from present-upload-interleaved #xFFFFFFFF))
    (dotimes (i 16)
      (let ((code (gfx-ref g vertex-attribute i format)))
        (when (and (= (gfx-ref g vertex-attribute i enable) 1) (/= code 0))
          (let ((address (wrap 32 (gfx-ref g vertex-buffer i address)))
                (gbytes (rsx-format-bytes code))
                (hbytes (rsxpair-host-bytes code :vertex)))
            (declare (type u32 address gbytes hbytes))
            (let ((off (wrap 32 (- address base))))
              (declare (type u32 off))
              (dotimes (v count)
                (rsxpair-convert code (wrap 32 (+ address (* v stride)))
                                 (wrap 32 (+ at off (* v stride))) 1 gbytes hbytes)))))))
    (setf (pr-upload p) (+ at (* count stride))
          (pr-uploads p) (+ (pr-uploads p) 1))
    at))

(defun present-vertex-constant (p rsx i)
  "attribute I's constant as four floats in the upload buffer -> the offset"
  (declare (type present p) (type rsx rsx) (type u8 i))
  (let ((at (present-align p)) (zero 1))
    (declare (type u1 zero))
    (dotimes (k 4)
      (unless (= (aref (rsx-regs rsx) (+ (ash #x1C00 -2) (* 4 i) k)) 0) (setq zero 0)))
    (dotimes (k 4)
      (rsxpair-put32 (+ at (* 4 k)) (if (and (= i 3) (= zero 1))
                                        #x3F800000
                                        (aref (rsx-regs rsx) (+ (ash #x1C00 -2) (* 4 i) k)))))
    (setf (pr-upload p) (+ at 16))
    at))

;;; ---- the draw's vertex input ---------------------------------------------------------------------

(defun present-vertex-input (p rsx pg last)
  "every attribute of the RSX's draw into PG (the pipeline state) and the upload buffer -> 0, or
   1 when the draw cannot be made (no room, a format with no host plan)"
  (declare (type present p) (type rsx rsx) (type gfx pg) (type u32 last))
  (let* ((g (rsx-gfx rsx)) (immediate (rsx-immediate-count rsx))
         (interleaved-mode (eq (rsxpair-vertex-mode) :interleaved))
         (binding 0) (stride 0) (base 0) (interleaved 0))
    (declare (type u8 binding) (type u32 stride base) (type u1 interleaved))
    ;; the enabled arrays whose blocks share one guest stride and lie in one stride window are one
    ;; interleaved vertex buffer: one binding, one layout, each attribute at its own offset
    (when (and interleaved-mode (= immediate 0))
      (let ((n 0) (s 0) (lo #xFFFFFFFF) (hi 0) (ok 1))
        (declare (type u32 n s lo hi ok))
        (dotimes (i 16)
          (let ((code (gfx-ref g vertex-attribute i format)))
            (when (and (= (gfx-ref g vertex-attribute i enable) 1) (/= code 0))
              (let ((address (wrap 32 (gfx-ref g vertex-buffer i address)))
                    (st (gfx-ref g vertex-binding i stride))
                    (gbytes (rsx-format-bytes code))
                    (hbytes (rsxpair-host-bytes code :vertex))
                    (transform (rsxpair-transform code :vertex))
                    (frequency (gfx-ref g vertex-buffer i frequency)))
                (declare (type u32 address st gbytes hbytes transform frequency))
                (when (or (= st 0) (= gbytes 0) (/= gbytes hbytes) (> frequency 1))
                  (setq ok 0))
                (if (= n 0)
                    (setq s st lo address hi (wrap 32 (+ address gbytes)))
                    (progn
                      (unless (= st s) (setq ok 0))
                      (when (< address lo) (setq lo address))
                      (when (> (wrap 32 (+ address gbytes)) hi)
                        (setq hi (wrap 32 (+ address gbytes))))))
                (setq n (+ n 1))))))
        (when (and (= ok 1) (> n 0) (<= hi (wrap 32 (+ lo s))))
          (setq interleaved 1 stride s base lo binding 255)
          (dotimes (i 16)
            (when (and (= binding 255)
                       (= (gfx-ref g vertex-attribute i enable) 1)
                       (/= (gfx-ref g vertex-attribute i format) 0))
              (setq binding i))))))
    (cond
      ((/= immediate 0)
       ;; the run of immediate vertices
       (if interleaved-mode
           ;; one binding, all 16 attributes interleaved, 16 bytes each
           (let ((at (present-upload-immediate p rsx 0 immediate)))
             (when (= at #xFFFFFFFF)
               (return-from present-vertex-input 1))
             (dotimes (i 16)
               (setf (aref *present-vertex-offsets* i) at
                     (gfx-ref pg vertex-attribute i enable) 1
                     (gfx-ref pg vertex-attribute i binding) 0
                     (gfx-ref pg vertex-attribute i offset) (* 16 i)
                     (gfx-ref pg vertex-attribute i format) (rsxpair-constant-format)
                     (gfx-ref pg vertex-binding i stride) 256
                     (gfx-ref pg vertex-binding i input-rate) (gfx-code input-rate vertex)
                     (gfx-ref pg vertex-binding i divisor) 1
                     (gfx-ref pg vertex-buffer i buffer) (+ (pr-upload-buffer p) at))))
           ;; one binding per attribute, four floats each
           (dotimes (i 16)
             (let ((at (present-upload-immediate p rsx i immediate)))
               (when (= at #xFFFFFFFF)
                 (return-from present-vertex-input 1))
               (setf (aref *present-vertex-offsets* i) at
                     (gfx-ref pg vertex-attribute i enable) 1
                     (gfx-ref pg vertex-attribute i binding) i
                     (gfx-ref pg vertex-attribute i offset) 0
                     (gfx-ref pg vertex-attribute i format) (rsxpair-constant-format)
                     (gfx-ref pg vertex-binding i stride) 16
                     (gfx-ref pg vertex-binding i input-rate) (gfx-code input-rate vertex)
                     (gfx-ref pg vertex-binding i divisor) 1)))))
      ((= interleaved 1)
       ;; the interleaved buffer: one binding, each attribute at its offset within the stride
       (dotimes (i 16)
         (let ((code (gfx-ref g vertex-attribute i format)))
           (when (and (= (gfx-ref g vertex-attribute i enable) 1) (/= code 0))
             (let ((host (rsxpair-format code :vertex)))
               (when (= host 0)
                 (setq *rsxpair-vfmt-code* code *rsxpair-vfmt-host* host)
                 (return-from present-vertex-input 1))))))
       (let ((at (present-upload-interleaved p g base stride (wrap 32 (+ last 1)))))
         (when (= at #xFFFFFFFF)
           (return-from present-vertex-input 1))
         (dotimes (i 16)
           (let ((code (gfx-ref g vertex-attribute i format)))
             (if (and (= (gfx-ref g vertex-attribute i enable) 1) (/= code 0))
                 (setf (aref *present-vertex-offsets* i) at
                       (gfx-ref pg vertex-attribute i enable) 1
                       (gfx-ref pg vertex-attribute i binding) binding
                       (gfx-ref pg vertex-attribute i offset)
                       (wrap 32 (- (wrap 32 (gfx-ref g vertex-buffer i address)) base))
                       (gfx-ref pg vertex-attribute i format) code
                       (gfx-ref pg vertex-buffer i buffer) (+ (pr-upload-buffer p) at))
                 (let ((cat (present-vertex-constant p rsx i)))
                   (setf (aref *present-vertex-offsets* i) cat
                         (gfx-ref pg vertex-attribute i enable) 0
                         (gfx-ref pg vertex-attribute i binding) i
                         (gfx-ref pg vertex-attribute i offset) 0
                         (gfx-ref pg vertex-attribute i format) (rsxpair-constant-format)
                         (gfx-ref pg vertex-binding i stride) 16
                         (gfx-ref pg vertex-binding i input-rate) (gfx-code input-rate constant)
                         (gfx-ref pg vertex-binding i divisor) 0
                         (gfx-ref pg vertex-buffer i buffer) (+ (pr-upload-buffer p) cat))))))
         (setf (gfx-ref pg vertex-binding binding stride) stride
               (gfx-ref pg vertex-binding binding input-rate) (gfx-code input-rate vertex)
               (gfx-ref pg vertex-binding binding divisor) 1)))
      (t
       (if interleaved-mode
           ;; Metal's fallback: one binding per attribute
           (dotimes (i 16)
             (let* ((code (gfx-ref g vertex-attribute i format))
                    (host (rsxpair-format code :vertex))
                    (on (and (= (gfx-ref g vertex-attribute i enable) 1) (/= code 0))))
               (when (and on (= host 0))
                 (setq *rsxpair-vfmt-code* code *rsxpair-vfmt-host* host)
                 (return-from present-vertex-input 1))
               (let ((at (if on (present-upload-vertices p rsx g i last) (present-vertex-constant p rsx i))))
                 (when (= at #xFFFFFFFF)
                   (return-from present-vertex-input 1))
                 (setf (aref *present-vertex-offsets* i) at
                       (gfx-ref pg vertex-attribute i enable) 1
                       (gfx-ref pg vertex-attribute i binding) i
                       (gfx-ref pg vertex-attribute i offset) 0
                       (gfx-ref pg vertex-attribute i format) (if on code (rsxpair-constant-format))
                       (gfx-ref pg vertex-binding i stride) (cond ((and on (/= (gfx-ref g vertex-binding i stride) 0))
                                                                   (rsxpair-host-bytes code :vertex))
                                                                  (t 16))
                       (gfx-ref pg vertex-binding i input-rate)
                       (if on (gfx-code input-rate vertex) (gfx-code input-rate constant))
                       (gfx-ref pg vertex-binding i divisor) (if on 1 0)
                       (gfx-ref pg vertex-buffer i buffer) (+ (pr-upload-buffer p) at)))))
           ;; the per-attribute host: binding i, its own vertex buffer
           (dotimes (i 16)
             (let* ((code (gfx-ref g vertex-attribute i format))
                    (host (rsxpair-format code :vertex))
                    (on (and (= immediate 0) (= (gfx-ref g vertex-attribute i enable) 1) (/= code 0))))
               (when (and on (= host 0))
                 (return-from present-vertex-input 1))
               (let ((at (cond ((/= immediate 0) (present-upload-immediate p rsx i immediate))
                               (on (present-upload-vertices p rsx g i last))
                               (t (present-vertex-constant p rsx i)))))
                 (when (= at #xFFFFFFFF)
                   (return-from present-vertex-input 1))
                 (setf (aref *present-vertex-offsets* i) at
                       (gfx-ref pg vertex-attribute i enable) 1 (gfx-ref pg vertex-attribute i binding) i
                       (gfx-ref pg vertex-attribute i offset) 0
                       (gfx-ref pg vertex-attribute i format) (if on host (rsxpair-constant-format))
                       (gfx-ref pg vertex-binding i stride) (cond ((/= immediate 0) 16)
                                                                  ((and on (/= (gfx-ref g vertex-binding i stride) 0))
                                                                   (rsxpair-host-bytes code :vertex))
                                                                  (t 0))
                       (gfx-ref pg vertex-binding i input-rate) (gfx-code input-rate vertex)
                       (gfx-ref pg vertex-binding i divisor) 1)))))))
    ;; the interleaved host's formats are guest codes in PG; a missing host vertex format is named
    (when interleaved-mode
      (dotimes (i 16)
        (when (= (gfx-ref pg vertex-attribute i enable) 1)
          (let ((host (rsxpair-format (gfx-ref pg vertex-attribute i format) :vertex)))
            (when (= host 0)
              (setq *rsxpair-vfmt-code* (gfx-ref pg vertex-attribute i format) *rsxpair-vfmt-host* host))))))
    (setf (gfx-ref pg vertex-binding count) 16)
    0))

;;; ---- the texture key helpers both hosts share ----------------------------------------------------

(defun present-texture-kind (rsx u)
  "the canonical texture-kind of texture unit U (0..15 fragment, 16..19 vertex); none when off"
  (declare (type rsx rsx) (type u8 u))
  (let ((g (rsx-gfx rsx)))
    (if (= (gfx-ref g texture u enable) 0) (gfx-code texture-kind none) (gfx-ref g texture u kind))))

(defun present-texture-key (g u)
  "the hash of unit U's texture shape (everything but the address)"
  (declare (type gfx g) (type u8 u))
  (let ((h #xCBF29CE484222325))
    (declare (type (unsigned-byte 64) h))
    (setq h (present-mix h (gfx-ref g texture u format)))
    (setq h (present-mix h (logior (gfx-ref g texture u width)
                                   (ash (gfx-ref g texture u height) 16)
                                   (ash (gfx-ref g texture u depth) 32)
                                   (ash (gfx-ref g texture u levels) 48))))
    (setq h (present-mix h (logior (gfx-ref g texture u kind)
                                   (ash (gfx-ref g texture u layout) 8)
                                   (ash (gfx-ref g texture u border) 16)
                                   (ash (gfx-ref g texture u pitch) 24))))
    ;; the sRGB choice changes the plan (and so the uploaded bytes) as much as the format does
    (setq h (present-mix h (logior (gfx-ref g texture u srgb)
                                   (ash (present-srgb-by-view (gfx-ref g texture u format)
                                                              (gfx-ref g texture u srgb)) 8))))
    h))

(defun present-texture-faces (g u)
  (declare (type gfx g) (type u8 u))
  (let ((k (gfx-ref g texture u kind)))
    (if (or (= k (gfx-code texture-kind cube)) (= k (gfx-code texture-kind cube-shadow))) 6 1)))

(defun present-texture-shadow-p (g u)
  (declare (type gfx g) (type u8 u))
  (let ((k (gfx-ref g texture u kind)))
    (or (= k (gfx-code texture-kind d2-shadow)) (= k (gfx-code texture-kind cube-shadow)))))

(defun present-texture-bytes (g u)
  "the guest bytes unit U's texture spans"
  (declare (type gfx g) (type u8 u))
  (* (present-texture-faces g u)
     (rsx-texture-face-bytes (gfx-ref g texture u format) (gfx-ref g texture u layout)
                             (gfx-ref g texture u width) (gfx-ref g texture u height)
                             (gfx-ref g texture u depth) (gfx-ref g texture u pitch)
                             (gfx-ref g texture u border) (gfx-ref g texture u levels))))

(defun present-texture-hash (address bytes)
  "the content hash of BYTES of guest memory: all of it up to 64 KiB, else 256 bytes per 4 KiB"
  (declare (type u32 address bytes))
  (if (<= bytes #x10000)
      (host-mem-hash address bytes)
      (let ((h #xCBF29CE484222325))
        (declare (type (unsigned-byte 64) h))
        (loop for o of-type u32 from 0 below bytes by #x1000
              do (setq h (present-mix h (host-mem-hash (wrap 32 (+ address o)) (min 256 (- bytes o))))))
        (present-mix h bytes))))

;;; ---- the texture refusals, shared --------------------------------------------------------------
;;;
;;; A unit whose guest format has no host format is drawn without it, and the status line counts
;;; it. Each pair's texture cache holds one TEXREFUSAL: the count, and the guest formats already
;;; said (8 of them), so that one format is said once and not at every draw. A pair says the rest
;;; of the sentence in its PRESENT-FORMAT-WHY hook.

(defconstant +texrefusal-codes+ 8)

(defstruct (texrefusal (:conc-name texrefusal-))
  (count 0 :type u32)
  (said 0 :type u8)
  (codes (make-array 8 :element-type '(unsigned-byte 32) :initial-element 0)
   :type (simple-array (unsigned-byte 32) (8))))

(defun texrefusal-reset (r)
  "forget the refusals (the device was opened or closed)"
  (declare (type texrefusal r))
  (setf (texrefusal-count r) 0 (texrefusal-said r) 0)
  (dotimes (i +texrefusal-codes+) (setf (aref (texrefusal-codes r) i) 0))
  nil)

(defun texrefusal-record (r code)
  "record guest format CODE as said, once -> 1 when it is new and there is room, else 0"
  (declare (type texrefusal r) (type u32 code))
  (dotimes (i (texrefusal-said r))
    (when (= (aref (texrefusal-codes r) i) code)
      (return-from texrefusal-record 0)))
  (when (< (texrefusal-said r) +texrefusal-codes+)
    (setf (aref (texrefusal-codes r) (texrefusal-said r)) code
          (texrefusal-said r) (+ (texrefusal-said r) 1))
    (return-from texrefusal-record 1))
  0)

(declaim (notinline present-format-why))

(defun present-format-why (code use)
  "why the host has no format for guest format CODE for USE, after its name and code: a pair
   defines this again"
  (declare (type u32 code) (type u8 use))
  (declare (ignore code use))
  (host-write-string " has no host format for this use"))

(defmacro define-present-texture-names ()
  "PRESENT-TEXTURE-NAME of the guests' texture formats, a case table"
  (let ((fs (remove-if-not (lambda (f) (and (not (tf-host f)) (member :texture (tf-usage f)))) *texfmts*)))
    `(defun present-texture-name (code)
       "the name of texture format CODE"
       (declare (type u32 code))
       (case code ,@(mapcar (lambda (f) `(,(tf-code f) ,(string-downcase (symbol-name (tf-name f))))) fs)
         (otherwise "?")))))

(define-present-texture-names)

(defun present-texture-no-format (r code use)
  "count a texture of guest format CODE that has no host format for USE (0 sampled, 1 with a depth
   compare, else as a colour target), drawn without it; the first time for each format (8 of them),
   say so"
  (declare (type texrefusal r) (type u32 code) (type u8 use))
  (setf (texrefusal-count r) (+ (texrefusal-count r) 1))
  (when (= (texrefusal-record r code) 1)
    (host-write-string "present: texture format ")
    (host-write-string (present-texture-name code))
    (host-write-string " (#x") (host-write-hex code 5)
    (host-write-string (case use (0 ") sampled") (1 ") sampled with a depth compare") (otherwise ") as a colour target")))
    (present-format-why code use)
    (host-write-string "; drawn without it, and counted in the status line")
    (host-newline))
  nil)

;;; ---- the texture cache's slot choice, shared ----------------------------------------------------
;;;
;;; Both pairs key a texture by (address, key), re-hash a slot once per frame, and take a free
;;; or least recently checked slot. The algorithm is host-neutral; only the image, the view,
;;; the sampler and the byte upload are the pair's.

(defmacro rsxpair-cache-lookup (address key frame bytes count next max addrs keys hashes checked)
  "find or choose unit texture ADDRESS/KEY's cache slot among the first COUNT: (values SLOT ACTION),
   ACTION 0 unchanged, 1 re-upload (the hash was replaced), 2 new (the caller fills the slot),
   3 no slot. FRAME is the draw's number; BYTES the guest texture's size. A macro: the two caches
   are the pairs' own structures, so it is read once here and expanded over their accessors."
  (let ((a (gensym)) (k (gensym)) (h (gensym)) (c (gensym)) (s (gensym)) (i (gensym)) (jj (gensym)))
    `(let ((,c #xFFFFFFFF))
       (declare (type u32 ,c))
       (dotimes (,i ,count)
         (when (and (= (aref ,addrs ,i) ,address) (= (aref ,keys ,i) ,key))
           (setq ,c ,i)
           (return)))
       (cond
         ((/= ,c #xFFFFFFFF)
          (if (= (aref ,checked ,c) ,frame)
              (values ,c 0)
              (progn
                (setf (aref ,checked ,c) ,frame)
                (let ((,h (rsxpair:present-texture-hash (wrap 32 ,address) ,bytes)))
                  (if (= ,h (aref ,hashes ,c))
                      (values ,c 0)
                      (progn (setf (aref ,hashes ,c) ,h) (values ,c 1)))))))
         ((< ,count ,max) (values ,count 2))
         (t (dotimes (,a ,max)
              (let ((,jj (mod (+ ,next ,a) ,max)))
                (unless (= (aref ,checked ,jj) ,frame)
                  (setq ,c ,jj)
                  (return))))
            (if (= ,c #xFFFFFFFF) (values 0 3) (values ,c 2)))))))

