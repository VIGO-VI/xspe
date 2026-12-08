;; swscene.lisp - a hand-built RSX frame that exercises the rasterization rules, drawn by every GPU host the same:
;; the software rasterizer (swscene_sw.lisp) and Vulkan (swscene_vk.lisp), whose frames tests/present/ppmdiff.c
;; compares. A 128 x 96 A8R8G8B8 target with a Z24S8 depth buffer, cleared, then:
;;   1, 2  smooth triangles with fractional vertices, one through the other (depth LESS, the line where they meet)
;;   3     a triangle with W 1, 3 and 2 at its vertices: perspective-correct colours
;;   4     a triangle beyond the left and bottom edges: clipped
;;   5     six triangles around a point, added (ONE ONE) with the depth test off: a pixel two of them cover shows
;;   6     a quad blended by its alpha (SRC_ALPHA, ONE_MINUS_SRC_ALPHA)
;;   7     a triangle over the target, scissored to x 96..119, y 8..39
;;   8     a triangle with flat shading (SET_SHADE_MODE FLAT): the provoking vertex's colour
;; The vertex program passes v[0] (position) and v[3] (colour) through, the fragment program COL0.

(defpackage :swscene
  (:use :cl :core :isa.rsx)
  (:export #:scene-run #:+scene-w+ #:+scene-h+ #:*scene-rsx*))

(in-package :swscene)

(defconstant +scene-w+ 128)
(defconstant +scene-h+ 96)
(defconstant +io+ #x10000000)
(defconstant +control+ #x0FFFF000)
(defconstant +labels+ #x0FF00000)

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
    (isa.rsx::fp-memory-words (list (isa.rsx::fp-assemble 'isa.rsx::mov :dst 0 :attr 1
                                                          :src0 (isa.rsx::fp-src-bits :input 0) :end t))))

  (defun hexagon (cx cy r colour)
    "six triangles around (CX, CY): (centre, corner k, corner k + 1)"
    (loop for k below 6
          append (flet ((corner (i) (let ((a (+ 0.3 (* i (/ 3.14159265358979d0 3)))))
                                      (list (float (+ cx (* r (cos a))) 1.0) (float (+ cy (* r (sin a))) 1.0) 0.5 1.0 colour))))
                   (list (list cx cy 0.5 1.0 colour) (corner k) (corner (+ k 1))))))

  ;; (x y z w colour): x y z already multiplied by w; colour #xRRGGBBAA
  (defparameter *scene-vertices*
    (append
     ;; 1, 2 (vertices 0..5)
     '((-0.93 -0.91 0.5 1.0 #xFF0000FF) (0.61 -0.83 0.5 1.0 #x00FF00FF) (-0.71 0.87 0.5 1.0 #x0000FFFF)
       (-0.17 -0.97 0.2 1.0 #xFFFF00FF) (0.97 0.13 0.8 1.0 #x00FFFFFF) (-0.43 0.69 0.8 1.0 #xFF00FFFF))
     ;; 3 (6..8)
     '((0.2 0.2 0.3 1.0 #xFFFFFFFF) (2.85 0.9 0.9 3.0 #xFF0000FF) (1.2 1.9 0.6 2.0 #x000000FF))
     ;; 4 (9..11)
     '((-1.7 0.4 0.1 1.0 #x00FF00FF) (-0.6 1.6 0.1 1.0 #x0000FFFF) (-0.5 0.3 0.1 1.0 #xFF0000FF))
     ;; 5 (12..29)
     (hexagon 0.31 -0.47 0.3 #x404040FF)
     ;; 6 (30..35)
     '((-0.2 0.5 0.5 1.0 #xFF800080) (0.4 0.5 0.5 1.0 #xFF800080) (0.4 0.9 0.5 1.0 #xFF800080)
       (-0.2 0.5 0.5 1.0 #xFF800080) (0.4 0.9 0.5 1.0 #xFF800080) (-0.2 0.9 0.5 1.0 #xFF800080))
     ;; 7 (36..38)
     '((-1.0 -1.0 0.5 1.0 #x20C060FF) (3.0 -1.0 0.5 1.0 #x20C060FF) (-1.0 3.0 0.5 1.0 #x20C060FF))
     ;; 8 (39..41)
     '((0.62 0.55 0.5 1.0 #xFF0000FF) (0.98 0.6 0.5 1.0 #x00FF00FF) (0.75 0.97 0.5 1.0 #x0000FFFF))))

  (defun draw (first count)
    `((NV4097_SET_BEGIN_END 5) (NV4097_DRAW_ARRAYS ,(logior first (ash (- count 1) 24))) (NV4097_SET_BEGIN_END 0)))

  (defparameter *scene-source*
    `((NV4097_SET_CONTEXT_DMA_COLOR_A #xFEED0000 #xFEED0000)
      ;; colour at local 0 (pitch 512), depth at local #x10000 (pitch 512)
      (NV4097_SET_SURFACE_CLIP_HORIZONTAL ,(ash 128 16) ,(ash 96 16) #x148 512 0 #x10000)
      (NV4097_SET_SURFACE_PITCH_Z 512)
      (NV4097_SET_SURFACE_COLOR_TARGET 1)
      (NV4097_SET_VIEWPORT_HORIZONTAL ,(ash 128 16) ,(ash 96 16))
      (NV4097_SET_VIEWPORT_OFFSET 64.0 48.0 0.5 0.0 64.0 48.0 0.5 0.0)
      (NV4097_SET_SCISSOR_HORIZONTAL ,(ash 128 16) ,(ash 96 16))
      (NV4097_SET_COLOR_CLEAR_VALUE #xFF204080)
      (NV4097_SET_ZSTENCIL_CLEAR_VALUE #xFFFFFF00)
      (NV4097_SET_CLEAR_RECT_HORIZONTAL ,(ash 128 16) ,(ash 96 16))
      (NV4097_CLEAR_SURFACE #xF3)
      (NV4097_SET_TRANSFORM_PROGRAM_LOAD 0)
      (NV4097_SET_TRANSFORM_PROGRAM ,@(vp-words))
      (NV4097_SET_TRANSFORM_PROGRAM_START 0)
      (NV4097_SET_VERTEX_ATTRIB_OUTPUT_MASK 3)
      (NV4097_SET_SHADER_CONTROL #x40)
      (NV4097_SET_SHADER_PROGRAM #x20001)
      ;; arrays in main memory: 0 float4 positions (stride 16), 3 ubyte4 colours (stride 4)
      (NV4097_SET_VERTEX_DATA_ARRAY_OFFSET #x80100000 0 0 #x80101000)
      (NV4097_SET_VERTEX_DATA_ARRAY_FORMAT #x1042 0 0 #x0444)
      ;; 1 2 3 4: the depth test
      (NV4097_SET_DEPTH_TEST_ENABLE 1) (NV4097_SET_DEPTH_MASK 1) (NV4097_SET_DEPTH_FUNC #x201)
      ,@(draw 0 6) ,@(draw 6 3) ,@(draw 9 3)
      ;; 5: added, no depth test
      (NV4097_SET_DEPTH_TEST_ENABLE 0)
      (NV4097_SET_BLEND_ENABLE 1) (NV4097_SET_BLEND_FUNC_SFACTOR #x00010001) (NV4097_SET_BLEND_FUNC_DFACTOR #x00010001)
      (NV4097_SET_BLEND_EQUATION #x80068006)
      ,@(draw 12 18)
      ;; 6: by alpha
      (NV4097_SET_BLEND_FUNC_SFACTOR #x03020302) (NV4097_SET_BLEND_FUNC_DFACTOR #x03030303)
      ,@(draw 30 6)
      ;; 7: scissored
      (NV4097_SET_BLEND_ENABLE 0)
      (NV4097_SET_SCISSOR_HORIZONTAL ,(logior 96 (ash 24 16)) ,(logior 8 (ash 32 16)))
      ,@(draw 36 3)
      (NV4097_SET_SCISSOR_HORIZONTAL ,(ash 128 16) ,(ash 96 16))
      ;; 8: flat
      (NV4097_SET_SHADE_MODE #x1D00)
      ,@(draw 39 3)
      (NV4097_SET_SHADE_MODE #x1D01)
      (GCM_FLIP_COMMAND 0)
      done
      (:jump done))))

(define-words *scene* (rsx-assemble #x1000 *scene-source*))
(define-words *scene-positions*
  (loop for (x y z w) in *scene-vertices* append (mapcar #'f32-bits (list x y z w))))
(define-words *scene-colours* (mapcar #'fifth *scene-vertices*))
(define-words *scene-fp* (fp-words))
(defmacro scene-end () (cdr (assoc 'done (rsx-assemble-labels #x1000 *scene-source*))))

(declaim (type rsx *scene-rsx*))
(defvar *scene-rsx* (make-rsx))

(defun scene-run ()
  "the frame into guest memory, run by the RSX (the presenter open) -> the commands run"
  (let ((r *scene-rsx*))
    (setf (rsx-io-base r) +io+ (rsx-io-size r) #x1000000 (rsx-control r) +control+ (rsx-label-base r) +labels+
          (aref (rsx-display-width r) 0) +scene-w+ (aref (rsx-display-height r) 0) +scene-h+
          (aref (rsx-display-pitch r) 0) (* 4 +scene-w+) (rsx-display-count r) 1)
    (dotimes (i (length *scene-positions*)) (mem-write 32 (+ +io+ #x100000 (* 4 i)) (aref *scene-positions* i)))
    (dotimes (i (length *scene-colours*)) (mem-write 32 (+ +io+ #x101000 (* 4 i)) (aref *scene-colours* i)))
    (dotimes (i (length *scene-fp*)) (mem-write 32 (+ #xC0020000 (* 4 i)) (aref *scene-fp* i)))
    (dotimes (i (length *scene*)) (mem-write 32 (+ +io+ #x1000 (* 4 i)) (aref *scene* i)))
    (mem-write 32 (+ +control+ 4) #x1000)
    (mem-write 32 +control+ (scene-end))
    (rsx-run r 1000)))
