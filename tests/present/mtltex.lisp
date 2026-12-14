;;;; mtltex.lisp - a live Metal test: the RSX samples a 2D texture through the Metal pair.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Two frames. The first draws a full-screen quad with a `tex` fragment
;;;; that samples unit 0, a solid red 4 x 4 A8R8G8B8 texture: the pixels
;;;; must be the texture's red, not the clear. The second disables unit 0
;;;; and draws again: the fragment still samples it, so the pair must bind
;;;; its dummy, and the quad must be the dummy's zero. It is the live
;;;; exercise of rsxmtltx.lisp's cache, views, samplers, dummy and binds.

(in-package :rsxmtl)

(defconstant +io+ #x10000000)
(defconstant +control+ #x0FFFF000)
(defconstant +labels+ #x0FF00000)
(defconstant +local+ #xC0000000)

(defmacro define-words (name form)
  (let ((words (eval form)))
    `(progn
       (declaim (type (simple-array (unsigned-byte 32) (,(length words))) ,name))
       (defparameter ,name (make-array ,(length words) :element-type '(unsigned-byte 32)
                                                       :initial-contents ',words)))))

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun vp-words ()
    (loop for i in (list (isa.rsx::vp-assemble :vec 'isa.rsx::vmov :vres t :dst 0 :isrc 0
                                               :src0 (isa.rsx::vp-src-bits :input 0))
                         (isa.rsx::vp-assemble :vec 'isa.rsx::vmov :vres t :dst 1 :isrc 3
                                               :src0 (isa.rsx::vp-src-bits :input 0) :end t))
          append (loop for k below 4 collect (ldb (byte 32 (* 32 (- 3 k))) i))))

  (defun fp-words ()
    (isa.rsx::fp-memory-words (list (isa.rsx::fp-assemble 'isa.rsx::tex :dst 0 :tex 0 :attr 1
                                                          :src0 (isa.rsx::fp-src-bits :input 0) :end t))))

  (defun fp-colour-words ()
    (isa.rsx::fp-memory-words (list (isa.rsx::fp-assemble 'isa.rsx::mov :dst 0 :attr 1
                                                          :src0 (isa.rsx::fp-src-bits :input 0) :end t))))

  (defun fp2-words ()
    "unit 0 then unit 5 sampled at unit 0's result: the argument table and the AIR interface at
   sparse indices. (An additive version is blocked in the presenter: see the PR notes.)"
    (isa.rsx::fp-memory-words
     (list (isa.rsx::fp-assemble 'isa.rsx::tex :dst 0 :tex 0 :attr 1
                                 :src0 (isa.rsx::fp-src-bits :input 0))
           (isa.rsx::fp-assemble 'isa.rsx::tex :dst 4 :tex 5 :attr 1
                                 :src0 (isa.rsx::fp-src-bits :input 0))
           (isa.rsx::fp-assemble 'isa.rsx::add :dst 0 :src0 (isa.rsx::fp-src-bits :temp 0)
                                 :src1 (isa.rsx::fp-src-bits :temp 4) :end t))))

  (defparameter *frame-source*
    `(;; colour A8R8G8B8 at local 0 (pitch 256), depth Z24S8 at local #x10000: 64 x 32
      (NV4097_SET_CONTEXT_DMA_COLOR_A #xFEED0000 #xFEED0000)
      (NV4097_SET_SURFACE_CLIP_HORIZONTAL ,(ash 64 16) ,(ash 32 16) #x148 256 0 #x10000)
      (NV4097_SET_SURFACE_PITCH_Z 256)
      (NV4097_SET_SURFACE_COLOR_TARGET 1)
      (NV4097_SET_VIEWPORT_HORIZONTAL ,(ash 64 16) ,(ash 32 16))
      (NV4097_SET_VIEWPORT_OFFSET 32.0 16.0 0.5 0.0 32.0 16.0 0.5 0.0)
      (NV4097_SET_SCISSOR_HORIZONTAL ,(ash 64 16) ,(ash 32 16))
      (NV4097_SET_COLOR_CLEAR_VALUE #xFF204080)
      (NV4097_SET_ZSTENCIL_CLEAR_VALUE #xFFFFFF00)
      (NV4097_SET_CLEAR_RECT_HORIZONTAL ,(ash 64 16) ,(ash 32 16))
      (NV4097_CLEAR_SURFACE #xF3)
      ;; texture unit 0: A8R8G8B8 4 x 4, linear, at local 0
      ((NV4097_SET_TEXTURE_OFFSET 0) 0)
      ((NV4097_SET_TEXTURE_FORMAT 0) ,(logior 1 8 (ash 2 4) (ash (logior #x85 #x20) 8) (ash 1 16)))
      ((NV4097_SET_TEXTURE_ADDRESS 0) #x00030303)
      ((NV4097_SET_TEXTURE_CONTROL0 0) #x80000000)
      ((NV4097_SET_TEXTURE_CONTROL1 0) #xAAE4)
      ((NV4097_SET_TEXTURE_FILTER 0) #x01010000)
      ((NV4097_SET_TEXTURE_IMAGE_RECT 0) ,(logior (ash 4 16) 4))
      ((NV4097_SET_TEXTURE_CONTROL3 0) 16)
      (NV4097_SET_TRANSFORM_PROGRAM_LOAD 0)
      (NV4097_SET_TRANSFORM_PROGRAM ,@(vp-words))
      (NV4097_SET_TRANSFORM_PROGRAM_START 0)
      (NV4097_SET_VERTEX_ATTRIB_OUTPUT_MASK 3)
      (NV4097_SET_SHADER_CONTROL #x40)
      (NV4097_SET_SHADER_PROGRAM #x20001)
      (NV4097_SET_VERTEX_DATA_ARRAY_OFFSET #x80100000 0 0 #x80100010)
      (NV4097_SET_VERTEX_DATA_ARRAY_FORMAT #x1442 0 0 #x1444)
      (NV4097_SET_BEGIN_END 8) (NV4097_DRAW_ARRAYS ,(ash 4 24)) (NV4097_SET_BEGIN_END 0)
      (GCM_FLIP_COMMAND 0)
      done
      (:jump done)))

  (defparameter *frame-b-source*
    `(;; the same quad, but unit 0 is off: the fragment samples a dummy
      (NV4097_SET_COLOR_CLEAR_VALUE #xFF204080)
      (NV4097_SET_ZSTENCIL_CLEAR_VALUE #xFFFFFF00)
      (NV4097_SET_CLEAR_RECT_HORIZONTAL ,(ash 64 16) ,(ash 32 16))
      (NV4097_CLEAR_SURFACE #xF3)
      ((NV4097_SET_TEXTURE_CONTROL0 0) 0)
      (NV4097_SET_BEGIN_END 8) (NV4097_DRAW_ARRAYS ,(ash 4 24)) (NV4097_SET_BEGIN_END 0)
      (GCM_FLIP_COMMAND 0)
      done
      (:jump done)))

  (defparameter *frame-c-source*
    `(;; the same quad with unit 0 on and its BX2 control set: the sample is x*2-1
      (NV4097_SET_COLOR_CLEAR_VALUE #xFF204080)
      (NV4097_SET_ZSTENCIL_CLEAR_VALUE #xFFFFFF00)
      (NV4097_SET_CLEAR_RECT_HORIZONTAL ,(ash 64 16) ,(ash 32 16))
      (NV4097_CLEAR_SURFACE #xF3)
      ((NV4097_SET_TEXTURE_CONTROL0 0) #x80000000)
      ((NV4097_SET_TEXTURE_ADDRESS 0) #x00031303)
      (NV4097_SET_BEGIN_END 8) (NV4097_DRAW_ARRAYS ,(ash 4 24)) (NV4097_SET_BEGIN_END 0)
      (GCM_FLIP_COMMAND 0)
      done
      (:jump done)))

  (defparameter *frame-d-source*
    `(;; the same quad with unit 0's sRGB (gamma) mask on: the view decodes R G B
      (NV4097_SET_COLOR_CLEAR_VALUE #xFF204080)
      (NV4097_SET_ZSTENCIL_CLEAR_VALUE #xFFFFFF00)
      (NV4097_SET_CLEAR_RECT_HORIZONTAL ,(ash 64 16) ,(ash 32 16))
      (NV4097_CLEAR_SURFACE #xF3)
      ((NV4097_SET_TEXTURE_CONTROL0 0) #x80000000)
      ((NV4097_SET_TEXTURE_ADDRESS 0) #x00730303)
      (NV4097_SET_BEGIN_END 8) (NV4097_DRAW_ARRAYS ,(ash 4 24)) (NV4097_SET_BEGIN_END 0)
      (GCM_FLIP_COMMAND 0)
      done
      (:jump done)))

  (defparameter *frame-e-source*
    `(;; the same quad with unit 0's signed filter: an unsigned byte read as a signed one
      (NV4097_SET_COLOR_CLEAR_VALUE #xFF204080)
      (NV4097_SET_ZSTENCIL_CLEAR_VALUE #xFFFFFF00)
      (NV4097_SET_CLEAR_RECT_HORIZONTAL ,(ash 64 16) ,(ash 32 16))
      (NV4097_CLEAR_SURFACE #xF3)
      ((NV4097_SET_TEXTURE_CONTROL0 0) #x80000000)
      ((NV4097_SET_TEXTURE_ADDRESS 0) #x00030303)
      ((NV4097_SET_TEXTURE_FILTER 0) #xF1010000)
      (NV4097_SET_BEGIN_END 8) (NV4097_DRAW_ARRAYS ,(ash 4 24)) (NV4097_SET_BEGIN_END 0)
      (GCM_FLIP_COMMAND 0)
      done
      (:jump done)))

  (defparameter *frame-f-source*
    `(;; the same quad with unit 0's alpha kill on and a zero-alpha texel: the fragment is discarded
      (NV4097_SET_COLOR_CLEAR_VALUE #xFF204080)
      (NV4097_SET_ZSTENCIL_CLEAR_VALUE #xFFFFFF00)
      (NV4097_SET_CLEAR_RECT_HORIZONTAL ,(ash 64 16) ,(ash 32 16))
      (NV4097_CLEAR_SURFACE #xF3)
      ((NV4097_SET_TEXTURE_CONTROL0 0) #x80000004)
      ((NV4097_SET_TEXTURE_ADDRESS 0) #x00030303)
      ((NV4097_SET_TEXTURE_FILTER 0) #x01010000)
      (NV4097_SET_BEGIN_END 8) (NV4097_DRAW_ARRAYS ,(ash 4 24)) (NV4097_SET_BEGIN_END 0)
      (GCM_FLIP_COMMAND 0)
      done
      (:jump done)))

  (defparameter *frame-g-source*
    `(;; the same quad with unit 0 unnormalised (RECT): the coords are texels, divided by the size
      (NV4097_SET_COLOR_CLEAR_VALUE #xFF204080)
      (NV4097_SET_ZSTENCIL_CLEAR_VALUE #xFFFFFF00)
      (NV4097_SET_CLEAR_RECT_HORIZONTAL ,(ash 64 16) ,(ash 32 16))
      (NV4097_CLEAR_SURFACE #xF3)
      ((NV4097_SET_TEXTURE_CONTROL0 0) #x80000000)
      ((NV4097_SET_TEXTURE_FORMAT 0) ,(logior 1 8 (ash 2 4) (ash (logior #x85 #x20 #x40) 8) (ash 1 16)))
      ((NV4097_SET_TEXTURE_ADDRESS 0) #x00030303)
      ((NV4097_SET_TEXTURE_CONTROL1 0) #xAAE4)
      ((NV4097_SET_TEXTURE_FILTER 0) #x01010000)
      ((NV4097_SET_TEXTURE_IMAGE_RECT 0) ,(logior (ash 4 16) 4))
      ((NV4097_SET_TEXTURE_CONTROL3 0) 16)
      (NV4097_SET_BEGIN_END 8) (NV4097_DRAW_ARRAYS ,(ash 4 24)) (NV4097_SET_BEGIN_END 0)
      (GCM_FLIP_COMMAND 0)
      done
      (:jump done)))

  (defparameter *frame-h-source*
    `(;; units 0 and 5 sampled in one fragment and added: red plus green
      (NV4097_SET_COLOR_CLEAR_VALUE #xFF204080)
      (NV4097_SET_ZSTENCIL_CLEAR_VALUE #xFFFFFF00)
      (NV4097_SET_CLEAR_RECT_HORIZONTAL ,(ash 64 16) ,(ash 32 16))
      (NV4097_CLEAR_SURFACE #xF3)
      ((NV4097_SET_TEXTURE_OFFSET 0) 0)
      ((NV4097_SET_TEXTURE_FORMAT 0) ,(logior 1 8 (ash 2 4) (ash (logior #x85 #x20) 8) (ash 1 16)))
      ((NV4097_SET_TEXTURE_ADDRESS 0) #x00030303)
      ((NV4097_SET_TEXTURE_CONTROL0 0) #x80000000)
      ((NV4097_SET_TEXTURE_CONTROL1 0) #xAAE4)
      ((NV4097_SET_TEXTURE_FILTER 0) #x01010000)
      ((NV4097_SET_TEXTURE_IMAGE_RECT 0) ,(logior (ash 4 16) 4))
      ((NV4097_SET_TEXTURE_CONTROL3 0) 16)
      ((NV4097_SET_TEXTURE_OFFSET 5) #x1000)
      ((NV4097_SET_TEXTURE_FORMAT 5) ,(logior 1 8 (ash 2 4) (ash (logior #x85 #x20) 8) (ash 1 16)))
      ((NV4097_SET_TEXTURE_ADDRESS 5) #x00030303)
      ((NV4097_SET_TEXTURE_CONTROL0 5) #x80000000)
      ((NV4097_SET_TEXTURE_CONTROL1 5) #xAAE4)
      ((NV4097_SET_TEXTURE_FILTER 5) #x01010000)
      ((NV4097_SET_TEXTURE_IMAGE_RECT 5) ,(logior (ash 4 16) 4))
      ((NV4097_SET_TEXTURE_CONTROL3 5) 16)
      (NV4097_SET_SHADER_PROGRAM #x20001)
      (NV4097_SET_BEGIN_END 8) (NV4097_DRAW_ARRAYS ,(ash 4 24)) (NV4097_SET_BEGIN_END 0)
      (GCM_FLIP_COMMAND 0)
      done
      (:jump done)))

  (defparameter *frame-flat-source*
    `(;; one triangle, flat shading, three distinct colours: the hardware takes the last
      (NV4097_SET_COLOR_CLEAR_VALUE #xFF204080)
      (NV4097_SET_ZSTENCIL_CLEAR_VALUE #xFFFFFF00)
      (NV4097_SET_CLEAR_RECT_HORIZONTAL ,(ash 64 16) ,(ash 32 16))
      (NV4097_CLEAR_SURFACE #xF3)
      (NV4097_SET_SHADE_MODE #x1D00)
      (NV4097_SET_VERTEX_ATTRIB_OUTPUT_MASK 3)
      (NV4097_SET_SHADER_CONTROL #x40)
      (NV4097_SET_SHADER_PROGRAM #x20001)
      (NV4097_SET_VERTEX_DATA_ARRAY_OFFSET #x80100000 0 0 #x80100010)
      (NV4097_SET_VERTEX_DATA_ARRAY_FORMAT #x1442 0 0 #x1444)
      (NV4097_SET_TRANSFORM_PROGRAM_LOAD 0)
      (NV4097_SET_TRANSFORM_PROGRAM ,@(vp-words))
      (NV4097_SET_TRANSFORM_PROGRAM_START 0)
      (NV4097_SET_BEGIN_END 5) (NV4097_DRAW_ARRAYS ,(ash 3 24)) (NV4097_SET_BEGIN_END 0)
      (GCM_FLIP_COMMAND 0)
      done
      (:jump done)))

  (defun vertex-words ()
    (mapcar #'f32-bits
            '(-1.0 -1.0 0.5 1.0   1.0 -1.0 0.5 1.0   1.0 1.0 0.5 1.0   -1.0 1.0 0.5 1.0)))

  ;; the UV as the u8x4 colour: (0.5, 0.5, 0, 0) normalized
  (defun uv-words () (list #x00808000 #x00808000 #x00808000 #x00808000)))

(define-words *frame* (rsx-assemble #x1000 *frame-source*))
(define-words *frame-b* (rsx-assemble #x2000 *frame-b-source*))
(define-words *frame-c* (rsx-assemble #x3000 *frame-c-source*))
(define-words *frame-d* (rsx-assemble #x4000 *frame-d-source*))
(define-words *frame-e* (rsx-assemble #x5000 *frame-e-source*))
(define-words *frame-f* (rsx-assemble #x6000 *frame-f-source*))
(define-words *frame-g* (rsx-assemble #x7000 *frame-g-source*))
(define-words *frame-h* (rsx-assemble #x8000 *frame-h-source*))
(define-words *positions* (vertex-words))
(define-words *uvs* (uv-words))
(define-words *fragment-program* (fp-words))
(define-words *fragment-program-2* (fp2-words))
(define-words *fragment-colour* (fp-colour-words))
(define-words *frame-flat* (rsx-assemble #x9000 *frame-flat-source*))
(defmacro frame-flat-end () (cdr (assoc 'done (rsx-assemble-labels #x9000 *frame-flat-source*))))
(define-words *flat-vertices* (list
                               #xBF800000 #xBF800000 #x3F000000 #x3F800000 #xFF0000FF
                               #x3F800000 #xBF800000 #x3F000000 #x3F800000 #xFF00FF00
                               #x00000000 #x3F800000 #x3F000000 #x3F800000 #x0000FFFF))
(define-words *texels* (make-list 16 :initial-element #xFFFF0000))
(defmacro frame-end () (cdr (assoc 'done (rsx-assemble-labels #x1000 *frame-source*))))
(defmacro frame-b-end () (cdr (assoc 'done (rsx-assemble-labels #x2000 *frame-b-source*))))
(defmacro frame-c-end () (cdr (assoc 'done (rsx-assemble-labels #x3000 *frame-c-source*))))
(defmacro frame-d-end () (cdr (assoc 'done (rsx-assemble-labels #x4000 *frame-d-source*))))
(defmacro frame-e-end () (cdr (assoc 'done (rsx-assemble-labels #x5000 *frame-e-source*))))
(defmacro frame-f-end () (cdr (assoc 'done (rsx-assemble-labels #x6000 *frame-f-source*))))
(defmacro frame-g-end () (cdr (assoc 'done (rsx-assemble-labels #x7000 *frame-g-source*))))
(defmacro frame-h-end () (cdr (assoc 'done (rsx-assemble-labels #x8000 *frame-h-source*))))

(declaim (type rsx *rsx*))
(defvar *rsx* (make-rsx))

(defun rsx-event (rsx kind)
  "the RSX's events while the Metal presenter is open: the pair's draws and flips"
  (declare (type rsx rsx) (type u8 kind))
  (let ((p *present*))
    (when (= (pr-open p) 1)
      (cond ((= kind +rsx-event-clear+) (present-clear p (rsx-gfx rsx)))
            ((= kind +rsx-event-draw+) (rsxmtl-draw p rsx))
            ((= kind +rsx-event-flip+) (rsxmtl-flip p rsx))
            ((= kind +rsx-event-sync+) (rsxmtl-sync p rsx)))))
  nil)

(defun show (label x)
  (declare (type (unsigned-byte 32) x))
  (host-write-string label) (host-write-string " ") (host-write-hex x 8) (host-newline))

(defun count-line (label x)
  (declare (type (unsigned-byte 32) x))
  (host-write-string label) (host-write-string " ") (host-write-udec x) (host-newline))

(define-entry main "main" ()
  (let ((r *rsx*))
    (rsx-reset r)
    (setf (rsx-io-base r) +io+ (rsx-io-size r) #x1000000 (rsx-control r) +control+ (rsx-label-base r) +labels+
          (rsx-local-base r) +local+
          (aref (rsx-display-width r) 0) 64 (aref (rsx-display-height r) 0) 32 (rsx-display-count r) 1)
    (dotimes (v 4)
      (dotimes (k 4) (mem-write 32 (+ +io+ #x100000 (* 20 v) (* 4 k)) (aref *positions* (+ (* 4 v) k))))
      (mem-write 32 (+ +io+ #x100010 (* 20 v)) (aref *uvs* v)))
    (dotimes (i 16) (mem-write 32 (+ +local+ (* 4 i)) (aref *texels* i)))
    (dotimes (i (length *fragment-program*)) (mem-write 32 (+ #xC0020000 (* 4 i)) (aref *fragment-program* i)))
    (dotimes (i (length *frame*)) (mem-write 32 (+ +io+ #x1000 (* 4 i)) (aref *frame* i)))
    (mem-write 32 (+ +control+ 4) #x1000)
    (mem-write 32 +control+ (frame-end))
    (if (/= (present-open 64 32 2) 0)
        (progn (host-write-string "SKIP: no Metal device") (host-newline))
        (let ((p *present*))
          (count-line "commands" (rsx-run r 1000))
          (count-line "status" (rsx-status r))
          (count-line "frames" (pr-frames p))
          (count-line "clears" (pr-clears p))
          (count-line "draws" (pr-draws p))
          (count-line "skipped" (pr-skipped p))
          (count-line "skip program" (wrap 32 (aref (pr-skip-why p) 0)))
          (count-line "skip pass" (wrap 32 (aref (pr-skip-why p) 1)))
          (count-line "skip indices" (wrap 32 (aref (pr-skip-why p) 2)))
          (count-line "skip vertex" (wrap 32 (aref (pr-skip-why p) 3)))
          (count-line "skip pipeline" (wrap 32 (aref (pr-skip-why p) 4)))
          (count-line "program fail" *rsxmtl-prog-fail*)
          (count-line "vs failures" *rsxmtl-vs-failures*)
          (count-line "fs failures" *rsxmtl-fs-failures*)
          (count-line "fail src" isel::*rsx-air-fail-src*)
          (count-line "fail write" isel::*rsx-air-fail-write*)
          (count-line "fail plan" isel::*rsx-air-fail-plan*)
          (count-line "fail flow" isel::*rsx-air-fail-flow*)
          (count-line "uploads" (tc-uploads *texcache*))
          (count-line "unit levels" (gfx-ref (rsx-gfx r) texture 0 levels))
          (count-line "unit width" (gfx-ref (rsx-gfx r) texture 0 width))
          (count-line "unit height" (gfx-ref (rsx-gfx r) texture 0 height))
          (show "unit format" (gfx-ref (rsx-gfx r) texture 0 format))
          (show "center (32,16)" (host-mtlp-pixel 32 16))
          (show "quad (1,1)" (host-mtlp-pixel 1 1))
          (dotimes (i (length *frame-b*)) (mem-write 32 (+ +io+ #x2000 (* 4 i)) (aref *frame-b* i)))
          (mem-write 32 (+ +control+ 4) #x2000)
          (mem-write 32 +control+ (frame-b-end))
          (count-line "commands 2" (rsx-run r 1000))
          (count-line "frames 2" (pr-frames p))
          (count-line "draws 2" (pr-draws p))
          (count-line "uploads 2" (tc-uploads *texcache*))
          (show "unbound (32,16)" (host-mtlp-pixel 32 16))
          (dotimes (i 16) (mem-write 32 (+ +local+ (* 4 i)) #x80808080))
          (dotimes (i (length *frame-c*)) (mem-write 32 (+ +io+ #x3000 (* 4 i)) (aref *frame-c* i)))
          (mem-write 32 (+ +control+ 4) #x3000)
          (mem-write 32 +control+ (frame-c-end))
          (count-line "commands 3" (rsx-run r 1000))
          (count-line "frames 3" (pr-frames p))
          (count-line "draws 3" (pr-draws p))
          (show "bx2 (32,16)" (host-mtlp-pixel 32 16))
          (dotimes (i 16) (mem-write 32 (+ +local+ (* 4 i)) #xFF808080))
          (dotimes (i (length *frame-d*)) (mem-write 32 (+ +io+ #x4000 (* 4 i)) (aref *frame-d* i)))
          (mem-write 32 (+ +control+ 4) #x4000)
          (mem-write 32 +control+ (frame-d-end))
          (count-line "commands 4" (rsx-run r 1000))
          (count-line "frames 4" (pr-frames p))
          (count-line "draws 4" (pr-draws p))
          (show "srgb (32,16)" (host-mtlp-pixel 32 16))
          (dotimes (i 16) (mem-write 32 (+ +local+ (* 4 i)) #x7F808080))
          (dotimes (i (length *frame-e*)) (mem-write 32 (+ +io+ #x5000 (* 4 i)) (aref *frame-e* i)))
          (mem-write 32 (+ +control+ 4) #x5000)
          (mem-write 32 +control+ (frame-e-end))
          (count-line "commands 5" (rsx-run r 1000))
          (count-line "frames 5" (pr-frames p))
          (count-line "draws 5" (pr-draws p))
          (show "signed (32,16)" (host-mtlp-pixel 32 16))
          (dotimes (i 16) (mem-write 32 (+ +local+ (* 4 i)) #x00FFFFFF))
          (dotimes (i (length *frame-f*)) (mem-write 32 (+ +io+ #x6000 (* 4 i)) (aref *frame-f* i)))
          (mem-write 32 (+ +control+ 4) #x6000)
          (mem-write 32 +control+ (frame-f-end))
          (count-line "commands 6" (rsx-run r 1000))
          (count-line "frames 6" (pr-frames p))
          (count-line "draws 6" (pr-draws p))
          (show "kill (32,16)" (host-mtlp-pixel 32 16))
          (mem-write 32 +local+ #xFFFF0000)
          (dotimes (i 15) (mem-write 32 (+ +local+ (* 4 (+ i 1))) #xFF00FF00))
          (dotimes (i (length *frame-g*)) (mem-write 32 (+ +io+ #x7000 (* 4 i)) (aref *frame-g* i)))
          (mem-write 32 (+ +control+ 4) #x7000)
          (mem-write 32 +control+ (frame-g-end))
          (count-line "commands 7" (rsx-run r 1000))
          (count-line "frames 7" (pr-frames p))
          (count-line "draws 7" (pr-draws p))
          (show "unnormalised (32,16)" (host-mtlp-pixel 32 16))
          (dotimes (i 16) (mem-write 32 (+ +local+ (* 4 i)) #xFFFF0000))
          (dotimes (i 16) (mem-write 32 (+ +local+ #x1000 (* 4 i)) #xFF00FF00))
          (dotimes (i (length *fragment-program-2*))
            (mem-write 32 (+ #xC0020000 (* 4 i)) (aref *fragment-program-2* i)))
          (dotimes (i (length *frame-h*)) (mem-write 32 (+ +io+ #x8000 (* 4 i)) (aref *frame-h* i)))
          (mem-write 32 (+ +control+ 4) #x8000)
          (mem-write 32 +control+ (frame-h-end))
          (count-line "commands 8" (rsx-run r 1000))
          (count-line "frames 8" (pr-frames p))
          (count-line "draws 8" (pr-draws p))
          (show "two units (32,16)" (host-mtlp-pixel 32 16))
          (dotimes (i (length *flat-vertices*))
            (mem-write 32 (+ +io+ #x100000 (* 4 i)) (aref *flat-vertices* i)))
          (dotimes (i (length *fragment-colour*))
            (mem-write 32 (+ #xC0020000 (* 4 i)) (aref *fragment-colour* i)))
          (dotimes (i (length *frame-flat*)) (mem-write 32 (+ +io+ #x9000 (* 4 i)) (aref *frame-flat* i)))
          (mem-write 32 (+ +control+ 4) #x9000)
          (mem-write 32 +control+ (frame-flat-end))
          (count-line "commands 9" (rsx-run r 1000))
          (count-line "draws 9" (pr-draws p))
          (show "flat last vertex (32,16)" (host-mtlp-pixel 32 16))
          (show "shade model" (gfx-ref (rsx-gfx r) raster shade-model))
          (show "provoking" (gfx-ref (rsx-gfx r) raster provoking-vertex))
          (host-mtlp-dump "present.ppm")
          (present-close))))
  0)
