;; The state a draw of the RSX depends on, each piece where a host API has
;; other rules than the RSX: which vertex of each primitive gives a flat
;; colour, polygons and fans, z clipped to [-w, w], a pass's depth and
;; stencil kept while other surfaces are drawn, clears of one aspect, a
;; depth offset that ends with the draw it was set for, clip planes, points,
;; culled faces, runs of indices, and a target that is sampled while it is
;; drawn to. One 16 x 16 display buffer; each step clears it to CLEAR, draws and flips,
;; and prints pixels next to the colour the RSX's rules give them, worked
;; out here, not read from a host. The same program runs on Vulkan
;; (tests/present/gpu.cmake) and on Metal (mtlgpu.cmake).
;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :sys.ps3.present)

(defconstant +io+ #x10000000)           ; IO offset 0
(defconstant +control+ #x0FFFF000)
(defconstant +local+ #xC0000000)

(defmacro define-words (name form)
  (let ((words (eval form)))
    `(progn
       (declaim (type (simple-array (unsigned-byte 32) (,(length words))) ,name))
       (defparameter ,name (make-array ,(length words) :element-type '(unsigned-byte 32)
                                                       :initial-contents ',words)))))

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defconstant +clear+ #x204060)
  (defconstant +r+ #xFF0000) (defconstant +g+ #x00FF00) (defconstant +b+ #x0000FF) (defconstant +w+ #xFFFFFF)
  (defconstant +c+ #x00FFFF) (defconstant +m+ #xFF00FF) (defconstant +y+ #xFFFF00)

  (defun state-vp-words ()
    "o[0] = v[0], o[1] = v[3], o[5] = v[4]: the position, the colour, the distances of clip planes 0 to 2 in y, z, w"
    (loop for (dst input end) in '((0 0 nil) (1 3 nil) (5 4 t))
          append (let ((i (isa.rsx::vp-assemble :vec 'isa.rsx::vmov :vres t :dst dst :isrc input
                                                :src0 (isa.rsx::vp-src-bits :input 0) :end end)))
                   (loop for k below 4 collect (ldb (byte 32 (* 32 (- 3 k))) i)))))

  (defun pad (words) (append words (loop repeat (- 64 (length words)) collect 0)))

  (defun state-fp-words ()
    "at #x20000 R0 = COL0; at #x20100 R0 = TEX0 at (0.5, 0.5, 0.875), its red and blue exchanged"
    (append (pad (isa.rsx::fp-memory-words
                  (list (isa.rsx::fp-assemble 'isa.rsx::mov :dst 0 :attr 1 :src0 (isa.rsx::fp-src-bits :input 0) :end t))))
            (pad (isa.rsx::fp-memory-words
                  (list (isa.rsx::fp-assemble 'isa.rsx::mov :dst 1 :src0 (isa.rsx::fp-src-bits :const 0))
                        (isa.rsx::fp-constant 0.5 0.5 0.875 0.0)
                        (isa.rsx::fp-assemble 'isa.rsx::tex :dst 1 :tex 0 :src0 (isa.rsx::fp-src-bits :temp 1))
                        (isa.rsx::fp-assemble 'isa.rsx::mov :dst 0
                                              :src0 (isa.rsx::fp-src-bits :temp 1 :swz "zyxw") :end t))))))

  (defun surface (offset)
    "the 16 x 16 A8R8G8B8 surface at OFFSET, the one Z24S8 surface at #x10000 with each"
    `((NV4097_SET_SURFACE_CLIP_HORIZONTAL ,(ash 16 16) ,(ash 16 16) #x148 64 ,offset #x10000)
      (NV4097_SET_SURFACE_PITCH_Z 64)))

  (defun clear (colour &optional (mask #xF3))
    `((NV4097_SET_COLOR_CLEAR_VALUE ,(logior #xFF000000 colour)) (NV4097_CLEAR_SURFACE ,mask)))

  (defun px (x) "the clip coordinate of pixel edge X" (/ (- x 8.0) 8.0))

  (defun prim (kind &rest vertices)
    "a primitive of immediate VERTICES (x y colour &optional (z 0.0) (clip 1.0)), in pixels"
    `((NV4097_SET_BEGIN_END ,kind)
      ,@(loop for (x y colour z clip) in vertices
              append `(((NV4097_SET_VERTEX_DATA4UB_M 3)
                        ,(logior #xFF000000 (ash (ldb (byte 8 0) colour) 16) (ash (ldb (byte 8 8) colour) 8)
                                 (ldb (byte 8 16) colour)))
                       ((NV4097_SET_VERTEX_DATA4F_M 16) 0.0 ,(or clip 1.0) 1.0 1.0)
                       (NV4097_SET_VERTEX_DATA3F_M ,(px x) ,(px y) ,(or z 0.0))))
      (NV4097_SET_BEGIN_END 0)))

  (defun box (colour &optional (z 0.0) (x0 0.0) (y0 0.0) (x1 16.0) (y1 16.0))
    (prim 8 (list x0 y0 colour z) (list x1 y0 colour z) (list x1 y1 colour z) (list x0 y1 colour z)))

  (defparameter *array-positions*
    (loop for (x y) in '((0 0) (0 16) (5 0) (5 16) (11 0) (11 16) (16 0) (16 16))
          append (mapcar #'f32-bits (list (px x) (px y) 0.0 1.0))))
  (defparameter *array-colours* (append (loop repeat 4 collect #xFF0000FF) (loop repeat 4 collect #x00FF00FF)))
  (defparameter *array-indices* '(0 1 2 3 #xFFFF 4 5 6 7  0 1 3 2 #xFFFF 4 5 7 6  0 1 3 2 0 #xFFFF 4 5 7 6))

  (defun indexed (kind first count)
    "a draw of COUNT u16 indices from FIRST, over the arrays in main memory, with a restart index; the arrays off again"
    `((NV4097_SET_VERTEX_DATA_ARRAY_OFFSET #x80100000 0 0 #x80100100)
      (NV4097_SET_VERTEX_DATA_ARRAY_FORMAT #x1042 0 0 #x0444)
      (NV4097_SET_INDEX_ARRAY_ADDRESS #x00100200 #x11)
      (NV4097_SET_RESTART_INDEX_ENABLE 1) (NV4097_SET_RESTART_INDEX #xFFFF)
      (NV4097_SET_BEGIN_END ,kind) (NV4097_DRAW_INDEX_ARRAY ,(logior first (ash (- count 1) 24))) (NV4097_SET_BEGIN_END 0)
      (NV4097_SET_RESTART_INDEX_ENABLE 0) (NV4097_SET_VERTEX_DATA_ARRAY_FORMAT 2 2 2 2)))

  (defun texture (offset dimension depth)
    "texture 0: A8R8G8B8, 16 x 16 x DEPTH, linear, nearest texel, rows 64 bytes apart"
    `((NV4097_SET_TEXTURE_OFFSET ,offset ,(logior 1 8 (ash dimension 4) (ash #xA5 8) (ash 1 16)) #x00030303
                                 #x80000000 #xAAE4 ,(logior (ash 1 16) (ash 1 24)) ,(logior (ash 16 16) 16))
      (NV4097_SET_TEXTURE_CONTROL3 ,(logior (ash depth 20) 64))))

  ;; (label commands (x y colour)...)
  (defparameter *steps-source*
    `(;; the last vertex gives a triangle's colour, a strip's and a fan's (nv4097.lisp, RSX-RESET-CLIP)
      ("flat triangle" (,@(prim 5 `(-16.0 0.0 ,+r+) `(16.0 0.0 ,+g+) `(16.0 32.0 ,+b+))) (12 3 ,+b+))
      ("flat strip" (,@(prim 6 `(0.0 0.0 ,+r+) `(0.0 16.0 ,+g+) `(8.0 0.0 ,+b+) `(8.0 16.0 ,+c+) `(16.0 0.0 ,+m+)))
       (1 2 ,+b+) (6 13 ,+c+) (9 2 ,+m+))
      ("flat fan" (,@(prim 7 `(0.0 0.0 ,+r+) `(16.0 0.0 ,+g+) `(16.0 16.0 ,+b+) `(0.0 16.0 ,+c+)))
       (13 3 ,+b+) (3 13 ,+c+))
      ;; a quad's fourth vertex, for both of its halves ([GLPROV], table 2.12: 4i, and 2i + 2 of a strip)
      ("flat quads" (,@(prim 8 `(0.0 0.0 ,+r+) `(8.0 0.0 ,+g+) `(8.0 16.0 ,+b+) `(0.0 16.0 ,+w+)
                             `(8.0 0.0 ,+r+) `(16.0 0.0 ,+g+) `(16.0 16.0 ,+b+) `(8.0 16.0 ,+m+)))
       (6 2 ,+w+) (1 13 ,+w+) (14 2 ,+m+) (9 13 ,+m+))
      ("flat quad strip" (,@(prim 9 `(0.0 0.0 ,+r+) `(0.0 16.0 ,+g+) `(8.0 0.0 ,+b+) `(8.0 16.0 ,+w+) `(16.0 0.0 ,+c+)
                                  `(16.0 16.0 ,+m+)))
       (1 2 ,+w+) (6 13 ,+w+) (9 2 ,+m+) (14 13 ,+m+))
      ;; a polygon's first
      ("flat polygon" (,@(prim 10 `(0.0 0.0 ,+y+) `(16.0 0.0 ,+g+) `(16.0 16.0 ,+b+) `(0.0 16.0 ,+c+)))
       (13 3 ,+y+) (3 13 ,+y+))
      ("flat lines, the closing one" (,@(prim 3 `(2.5 2.5 ,+r+) `(13.5 2.5 ,+g+) `(13.5 13.5 ,+b+) `(2.5 13.5 ,+c+)))
       (8 2 ,+g+) (13 8 ,+b+) (8 13 ,+c+) (2 8 ,+r+))
      ("smooth polygon, fan" ((NV4097_SET_SHADE_MODE #x1D01)
                              ,@(prim 10 `(0.0 0.0 ,+y+) `(8.0 0.0 ,+y+) `(8.0 16.0 ,+y+) `(0.0 16.0 ,+y+))
                              ,@(prim 7 `(8.0 0.0 ,+c+) `(16.0 0.0 ,+c+) `(16.0 16.0 ,+c+) `(8.0 16.0 ,+c+)))
       (1 13 ,+y+) (6 2 ,+y+) (9 13 ,+c+) (14 2 ,+c+))
      ;; z from -w to w is drawn, what is beyond is not
      ("clip z" (,@(box +r+ -0.9 0.0 0.0 5.0 16.0) ,@(box +g+ 0.9 5.0 0.0 10.0 16.0) ,@(box +b+ -1.1 10.0 0.0 13.0 16.0)
                 ,@(box +b+ 1.1 13.0 0.0 16.0 16.0))
       (2 8 ,+r+) (7 8 ,+g+) (11 8 ,+clear+) (14 8 ,+clear+))
      ("depth, less" ((NV4097_SET_DEPTH_TEST_ENABLE 1) (NV4097_SET_DEPTH_FUNC #x201)
                      ,@(box +r+ -0.5) ,@(box +g+ 0.5) ,@(box +b+ -0.75 0.0 0.0 8.0 16.0))
       (4 8 ,+b+) (12 8 ,+r+))
      ("depth kept while another surface is drawn"
       (,@(box +r+ -0.5) (NV4097_SET_DEPTH_TEST_ENABLE 0) ,@(surface #x40000) ,@(clear #x010203 #xF0) ,@(surface 0)
        (NV4097_SET_DEPTH_TEST_ENABLE 1) ,@(box +g+ 0.0) ,@(box +b+ -0.75 0.0 0.0 8.0 16.0))
       (4 8 ,+b+) (12 8 ,+r+))
      ("depth alone cleared" (,@(box +r+ -0.5) ,@(clear 0 1) ,@(box +g+ 0.0 0.0 0.0 8.0 16.0)) (4 8 ,+g+) (12 8 ,+r+))
      ("colour alone cleared" (,@(box +r+ -0.5) ,@(clear +m+ #xF0) ,@(box +g+ 0.0)) (4 8 ,+m+))
      ("stencil alone cleared"
       (,@(box +r+ -0.5) (NV4097_SET_ZSTENCIL_CLEAR_VALUE #xFFFFFF05) ,@(clear 0 2) (NV4097_SET_ZSTENCIL_CLEAR_VALUE #xFFFFFF00)
        (NV4097_SET_STENCIL_TEST_ENABLE 1) (NV4097_SET_STENCIL_FUNC #x202) (NV4097_SET_STENCIL_FUNC_REF 5)
        (NV4097_SET_STENCIL_FUNC_MASK #xFF)
        ,@(box +g+ 0.0 0.0 0.0 8.0 16.0) ,@(box +b+ -0.75 8.0 0.0 16.0 16.0)
        (NV4097_SET_STENCIL_FUNC_REF 4) ,@(box +y+ -0.9 0.0 8.0 16.0 16.0) (NV4097_SET_STENCIL_TEST_ENABLE 0))
       (4 4 ,+r+) (12 4 ,+b+) (4 12 ,+r+) (12 12 ,+b+))
      ;; one draw's offset does not reach the next
      ("depth offset ended" (,@(box +r+ 0.0) (NV4097_SET_POLY_OFFSET_FILL_ENABLE 1)
                             (NV4097_SET_POLYGON_OFFSET_SCALE_FACTOR 0.0) (NV4097_SET_POLYGON_OFFSET_BIAS -100000.0)
                             ,@(box +b+ 0.0 0.0 0.0 8.0 16.0) (NV4097_SET_POLY_OFFSET_FILL_ENABLE 0)
                             ,@(box +g+ 0.0 8.0 0.0 16.0 16.0) (NV4097_SET_DEPTH_TEST_ENABLE 0))
       (4 8 ,+b+) (12 8 ,+r+))
      ;; plane 0 keeps where its distance is at least 0: from 1 at the left to -1 at the right
      ("clip plane" ((NV4097_SET_USER_CLIP_PLANE_CONTROL 2)
                     ,@(prim 8 `(0.0 0.0 ,+g+ 0.0 1.0) `(16.0 0.0 ,+g+ 0.0 -1.0) `(16.0 16.0 ,+g+ 0.0 -1.0)
                             `(0.0 16.0 ,+g+ 0.0 1.0))
                     (NV4097_SET_USER_CLIP_PLANE_CONTROL 0))
       (2 8 ,+g+) (6 8 ,+g+) (9 8 ,+clear+) (13 8 ,+clear+))
      ("point of 4" ((NV4097_SET_POINT_SIZE 4.0) ,@(prim 1 `(8.0 8.0 ,+w+)))
       (6 6 ,+w+) (9 9 ,+w+) (5 5 ,+clear+) (10 10 ,+clear+))
      ;; the first of the two goes round counter-clockwise on the screen, the front here; the second clockwise
      ("back faces culled" ((NV4097_SET_CULL_FACE #x405) (NV4097_SET_FRONT_FACE #x901) (NV4097_SET_CULL_FACE_ENABLE 1)
                            ,@(prim 5 `(0.0 0.0 ,+r+) `(0.0 16.0 ,+r+) `(8.0 16.0 ,+r+))
                            ,@(prim 5 `(8.0 0.0 ,+g+) `(16.0 16.0 ,+g+) `(8.0 16.0 ,+g+))
                            (NV4097_SET_CULL_FACE_ENABLE 0))
       (2 12 ,+r+) (9 13 ,+clear+))
      ;; index #xFFFF ends a run: vertices 0 to 3 are the left of the picture, 4 to 7 the right, nothing between
      ("restart, strips" (,@(indexed 6 0 9)) (2 8 ,+r+) (8 8 ,+clear+) (13 8 ,+g+))
      ("restart, fans" (,@(indexed 7 9 9)) (1 13 ,+r+) (3 2 ,+r+) (8 8 ,+clear+) (12 13 ,+g+) (14 2 ,+g+))
      ;; the first run's fifth vertex is of no quad
      ("restart, quads" (,@(indexed 8 18 10)) (1 13 ,+r+) (3 2 ,+r+) (8 8 ,+clear+) (12 13 ,+g+) (14 2 ,+g+))
      ;; three vertices are no quad: nothing is drawn, and nothing is refused
      ("no whole quad" (,@(prim 8 `(0.0 0.0 ,+r+) `(16.0 0.0 ,+r+) `(16.0 16.0 ,+r+))) (13 3 ,+clear+))
      ;; the target's texel at (8, 8), drawn just before and left alone by the draws that sample it, red and blue
      ;; exchanged
      ("a target sampled by a draw to it" (,@(box +r+ 0.0 5.0 0.0 11.0 16.0)
                                           (NV4097_SET_SHADER_PROGRAM #x20101) ,@(texture 0 2 1)
                                           ,@(box 0 0.0 0.0 0.0 5.0 16.0) ,@(box 0 0.0 11.0 0.0 16.0 16.0))
       (3 3 ,+b+) (13 13 ,+b+) (8 8 ,+r+))
      ;; z 0.875 of four slices is in the fourth
      ("a volume" (,@(texture #x50000 3 4) ,@(box 0)) (3 3 #xDDEEFF))))

  (defparameter *state-source*
    `((NV4097_SET_CONTEXT_DMA_COLOR_A #xFEED0000 #xFEED0000)
      (NV4097_SET_SURFACE_COLOR_TARGET 1) (NV4097_SET_COLOR_MASK #x01010101)
      ,@(surface 0)
      (NV4097_SET_VIEWPORT_HORIZONTAL ,(ash 16 16) ,(ash 16 16))
      (NV4097_SET_VIEWPORT_OFFSET 8.0 8.0 0.5 0.0 8.0 8.0 0.5 0.0)
      (NV4097_SET_SCISSOR_HORIZONTAL ,(ash 16 16) ,(ash 16 16))
      (NV4097_SET_CLEAR_RECT_HORIZONTAL ,(ash 16 16) ,(ash 16 16))
      (NV4097_SET_ZSTENCIL_CLEAR_VALUE #xFFFFFF00)
      (NV4097_SET_TRANSFORM_PROGRAM_LOAD 0) (NV4097_SET_TRANSFORM_PROGRAM ,@(state-vp-words))
      (NV4097_SET_TRANSFORM_PROGRAM_START 0) (NV4097_SET_VERTEX_ATTRIB_OUTPUT_MASK 1)
      (NV4097_SET_SHADER_CONTROL #x40) (NV4097_SET_SHADER_PROGRAM #x20001)
      (NV4097_SET_SHADE_MODE #x1D00)
      ,@(loop for (nil commands) in *steps-source* for k from 1
              append (clear +clear+) append commands
              append `((GCM_FLIP_COMMAND 0) ,(intern (format nil "STEP-~D" k))))
      (:jump ,(intern (format nil "STEP-~D" (length *steps-source*)))))))

(define-words *stream* (rsx-assemble #x1000 *state-source*))
(define-words *fragment-programs* (state-fp-words))
(define-words *positions* *array-positions*)
(define-words *colours* *array-colours*)
(define-words *indices* (loop for (a b) on *array-indices* by #'cddr collect (logior (ash a 16) (or b 0))))
(define-words *ends* (let ((labels (rsx-assemble-labels #x1000 *state-source*)))
                       (loop for k from 1 to (length *steps-source*)
                             collect (cdr (assoc (format nil "STEP-~D" k) labels :key #'symbol-name :test #'string=)))))

(declaim (type rsx *rsx*))
(defvar *rsx* (make-rsx))

(defmacro put-words (ea words)
  `(dotimes (i (length ,words)) (mem-write 32 (+ ,ea (* 4 i)) (aref ,words i))))

(defun state-step (end label)
  (declare (type (unsigned-byte 32) end))
  (mem-write 32 +control+ end)
  (rsx-run *rsx* 10000)
  (host-write-string label)
  (unless (= (rsx-status *rsx*) +rsx-idle+)
    (host-write-string ": status ") (host-write-udec (rsx-status *rsx*)))
  nil)

(defun state-pixel (x y want)
  (declare (type (unsigned-byte 32) x y want))
  (let ((got (ash (present::rh-pixel x y) -8)))
    (declare (type (unsigned-byte 32) got))
    (host-write-string " ") (host-write-hex got 6)
    (unless (= got want)
      (host-write-string "(not ") (host-write-hex want 6) (host-write-string ")")))
  nil)

(defmacro run-steps ()
  `(progn
     ,@(loop for (label nil . pixels) in *steps-source* for k from 0
             append `((state-step (aref *ends* ,k) ,(concatenate 'string label ":"))
                      ,@(loop for (x y want) in pixels collect `(state-pixel ,x ,y ,want))
                      (host-newline)))))

(define-entry main "main" ()
  (let ((r *rsx*))
    (setf (rsx-io-base r) +io+ (rsx-io-size r) #x1000000 (rsx-control r) +control+ (rsx-label-base r) #x0FF00000
          (aref (rsx-display-width r) 0) 16 (aref (rsx-display-height r) 0) 16
          (aref (rsx-display-pitch r) 0) 64 (rsx-display-count r) 1)
    (isa.rsx::rsx-reset-clip r)         ; as the machine does: z clipped to [-w, w], the last vertex provokes
    (put-words (+ +local+ #x20000) *fragment-programs*)
    (put-words (+ +io+ #x1000) *stream*)
    (put-words (+ +io+ #x100000) *positions*)
    (put-words (+ +io+ #x100100) *colours*)
    (put-words (+ +io+ #x100200) *indices*)
    (dotimes (i 1024) (mem-write 32 (+ +local+ #x50000 (* 4 i)) (if (< i 768) #xFF010101 #xFFFFEEDD)))
    (mem-write 32 (+ +control+ 4) #x1000)
    (when (/= (present-open 16 16 2) 0)
      (host-write-string "SKIP: no GPU device") (host-newline)
      (return-from main nil))
    (run-steps)
    (host-write-string "skipped ") (host-write-udec (pr-skipped *present*)) (host-newline)
    (present-close)))
