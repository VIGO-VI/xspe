;;;; ras3d.lisp - AVM2 Context3D.drawTriangles: the triangles of a draw, pixel by pixel.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The programs run on the shading machine (src/isa/agal). The rules are those of WebGPU, through which
;;;; [RUFFLE] draws (render/wgpu/src/context3d): a position has 8 bits below the pixel, a pixel belongs to
;;;; the triangle that covers its centre, and one on an edge to the triangle that has it as its top or left
;;;; edge. A triangle that is clockwise on the screen shows its front.

(in-package :sys.flash)

(defconstant +ras-words+ 44)            ; a vertex: the position, then 10 varyings
(defconstant +ras-cache+ 64)            ; vertices that the vertex program has done

(declaim (type (simple-array (unsigned-byte 32) (2816)) *ras-vtx*)
         (type (simple-array (unsigned-byte 32) (64)) *ras-tag*)
         (type (simple-array (unsigned-byte 32) (704)) *ras-poly*)
         (type (simple-array (unsigned-byte 64) (12)) *ras-xy*)
         (type u32 *ras-front* *ras-test-sten*))
(defparameter *ras-vtx* (make-array 2816 :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *ras-tag* (make-array 64 :element-type '(unsigned-byte 32) :initial-element 0))
; the corners of a triangle while it is clipped: two sets of 8
(defparameter *ras-poly* (make-array 704 :element-type '(unsigned-byte 32) :initial-element 0))
;; the three corners on the screen: x and y with 8 bits below the pixel, then z and 1/w as doubles
(defparameter *ras-xy* (make-array 12 :element-type '(unsigned-byte 64) :initial-element 0))
(defparameter *ras-front* 0)            ; 0 if the triangle shows its front, or 1
(defparameter *ras-test-sten* 0)        ; the stencil value that a pixel leaves

;;; ---- textures ----------------------------------------------------------------------------------

(defun tex-wrap (i n repeat)
  "the texel I of N: again from the start, or the nearest one"
  (declare (type s32 i) (type u32 n repeat))
  (cond ((= repeat 1) (wrap 32 (mod i (sext 32 n))))
        ((< i 0) 0)
        ((>= i (sext 32 n)) (- n 1))
        (t (wrap 32 i))))

(defun tex-color (c)
  "the colour #xAARRGGBB as a vector of red, green, blue and alpha"
  (declare (type u32 c))
  (macrolet ((part (sh) `(fdiv :f32 :rne (int-to-f :f32 :rne (logand (ash c ,sh) 255)) (fconst :f32 255.0))))
    (vec4-bits (part -16) (part -8) (part 0) (part -24))))

(defun tex-at (px w h u v filter wrap)
  "the texels at PX of W by H at the place (U, V), which goes from 0 to 1"
  (declare (type u32 px w h u v filter wrap))
  (let* ((ru (b2i (or (= wrap 1) (= wrap 3)))) (rv (b2i (or (= wrap 1) (= wrap 2))))
         (x (fmul :f32 :rne (if (= ru 1) (f32-fract u) u) (int-to-f :f32 :rne w)))
         (y (fmul :f32 :rne (if (= rv 1) (f32-fract v) v) (int-to-f :f32 :rne h))))
    (declare (type u32 ru rv x y))
    (macrolet ((texel (i j) `(tex-color (mem-read 32 (+ px (* 4 (+ (* w (tex-wrap ,j h rv)) (tex-wrap ,i w ru)))) :le)))
               (whole (f) `(fcvt-to-int :f32 :rtz (f32-floor ,f) -65536 65536)))
      (when (= filter 0)
        (return-from tex-at (texel (whole x) (whole y))))
      (setq x (fsub :f32 :rne x (fconst :f32 0.5)) y (fsub :f32 :rne y (fconst :f32 0.5)))
      (let ((i (whole x)) (j (whole y)) (fx (f32-fract x)) (fy (f32-fract y)))
        (declare (type s32 i j) (type u32 fx fy))
        (macrolet ((mix (a b f) `(fmap (a b) (fadd :f32 :rne a (fmul :f32 :rne ,f (fsub :f32 :rne b a))) ,a ,b)))
          (let ((top (mix (texel i j) (texel (+ i 1) j) fx)) (low (mix (texel i (+ j 1)) (texel (+ i 1) (+ j 1)) fx)))
            (declare (type vec4 top low))
            (mix top low fy)))))))

(defun shade-sample (sh unit dim coords lod-kind lod dx dy flags)
  "the texture that the context has at UNIT; it has one level"
  (declare (type shade sh) (type u8 unit dim lod-kind flags) (type vec4 coords dx dy) (type u32 lod)
           (ignore sh dim lod-kind lod dx dy flags))
  (let* ((x (cx3 *cx* tex (logand unit 7))) (s (cx3 *cx* samp (logand unit 7)))
         (filter (b2i (/= (logand (ash s -8) 15) 0))) (u (vec4-ref coords 0)) (v (vec4-ref coords 1)))
    (declare (type u32 x s filter u v))
    (when (= x 0) (return-from shade-sample 0))
    (when (= (tex3 x faces) 1)
      (return-from shade-sample (tex-at (tex3 x px) (tex3 x w) (tex3 x h) u v filter (logand s 15))))
    ;; a cube: the face that the longest component points to, in the order +x -x +y -y +z -z
    (let* ((z (vec4-ref coords 2)) (au (fabs :f32 u)) (av (fabs :f32 v)) (az (fabs :f32 z)) (face 0) (m 0) (a 0) (b 0))
      (declare (type u32 z au av az face m a b))
      (cond
        ((and (= (fle :f32 av au) 1) (= (fle :f32 az au) 1))
         (setq face (fsign :f32 u) m au a (if (= face 0) (fneg :f32 z) z) b (fneg :f32 v)))
        ((= (fle :f32 az av) 1)
         (setq face (+ 2 (fsign :f32 v)) m av a u b (if (= face 2) z (fneg :f32 z))))
        (t (setq face (+ 4 (fsign :f32 z)) m az a (if (= face 4) u (fneg :f32 u)) b (fneg :f32 v))))
      (macrolet ((place (c) `(f32e (* 0.5 (+ (/ ,c m) 1)))))
        (tex-at (s3-face x face) (tex3 x w) (tex3 x h) (place a) (place b) filter 0)))))

;;; ---- vertices ----------------------------------------------------------------------------------

(defun ras-attribute (i k)
  "attribute I of the vertex K -> 1, or 0 past the end of its buffer"
  (declare (type u32 i k))
  (let* ((b (cx3 *cx* sbuf i)) (f (cx3 *cx* sfmt i)) (n (if (= f 0) 1 f)) (off (cx3 *cx* soff i)) (v 0))
    (declare (type u32 b f n off) (type vec4 v))
    (when (or (>= k (buf3 b n)) (> (+ off n) (buf3 b stride))) (return-from ras-attribute 0))
    (let ((ea (+ (buf3 b data) (* 4 (+ off (* k (buf3 b stride)))))))
      (declare (type u32 ea))
      (if (= f 0)
          (macrolet ((part (i) `(fdiv :f32 :rne (int-to-f :f32 :rne (mem-read 8 (+ ea ,i))) (fconst :f32 255.0))))
            (setq v (vec4-bits (part 0) (part 1) (part 2) (part 3))))
          (macrolet ((part (i) `(if (< ,i n) (mem-read 32 (+ ea ,(* 4 i)) :le) ,(if (= i 3) '(fconst :f32 1.0) 0))))
            (setq v (vec4-bits (part 0) (part 1) (part 2) (part 3))))))
    (shade-set-in (isa.agal:agal-lane 0) i v)
    1))

(defun ras-vertex (p k)
  "run the vertex program of P for the vertex K, unless it was -> its place in *RAS-VTX*, or #xFFFFFFFF"
  (declare (type u32 p k))
  (let* ((e (logand k (- +ras-cache+ 1))) (at (* e +ras-words+)))
    (declare (type u32 e at))
    (when (= (aref *ras-tag* e) k) (return-from ras-vertex at))
    (dotimes (i 8)
      (when (and (/= (logand (ash (prg3 p attrs) (- i)) 1) 0) (= (ras-attribute i k) 0))
        (return-from ras-vertex #xFFFFFFFF)))
    (dotimes (i 11) (shade-set-out (isa.agal:agal-lane 0) i 0))
    (isa.agal:agal-run (isa.agal:agal-lane 0) (prg3 p vp) (prg3 p vn))
    (dotimes (i 11)
      (let ((v (shade-out (isa.agal:agal-lane 0) i)))
        (declare (type vec4 v))
        (dotimes (j 4) (setf (aref *ras-vtx* (+ at (* 4 i) j)) (vec4-ref v j)))))
    (setf (aref *ras-tag* e) k)
    at))

(defun ras-plane (at plane)
  "how far the corner AT is inside PLANE: 0 a little before the eye, 1 the near one, 2 the far one"
  (declare (type u32 at plane))
  (let ((z (aref *ras-poly* (+ at 2))) (w (aref *ras-poly* (+ at 3))))
    (declare (type u32 z w))
    (case plane
      (0 (fsub :f32 :rne w (fconst :f32 1e-6)))
      (1 z)
      (otherwise (fsub :f32 :rne w z)))))

(defun ras-clip (from n plane)
  "cut the polygon of N corners in the set FROM at PLANE, into the other set -> its corners"
  (declare (type u32 from n plane))
  (let ((to (* (- 1 from) 8 +ras-words+)) (base (* from 8 +ras-words+)) (m 0))
    (declare (type u32 to base m))
    (dotimes (i n)
      (let* ((a (+ base (* i +ras-words+))) (b (+ base (* (if (= (+ i 1) n) 0 (+ i 1)) +ras-words+)))
             (da (ras-plane a plane)) (db (ras-plane b plane)) (ia (fle :f32 0 da)) (ib (fle :f32 0 db)))
        (declare (type u32 a b da db ia ib))
        (when (= ia 1)
          (dotimes (j +ras-words+) (setf (aref *ras-poly* (+ to (* m +ras-words+) j)) (aref *ras-poly* (+ a j))))
          (setq m (+ m 1)))
        (when (/= ia ib)
          (let ((s (fdiv :f32 :rne da (fsub :f32 :rne da db))))
            (declare (type u32 s))
            (dotimes (j +ras-words+)
              (let ((x (aref *ras-poly* (+ a j))) (y (aref *ras-poly* (+ b j))))
                (declare (type u32 x y))
                (setf (aref *ras-poly* (+ to (* m +ras-words+) j))
                      (fadd :f32 :rne x (fmul :f32 :rne s (fsub :f32 :rne y x))))))
            (setq m (+ m 1))))))
    m))

;;; ---- pixels ------------------------------------------------------------------------------------

(defmacro ras-compare (op a b lt eq)
  "1 if A is to B what the code OP says; LT and EQ compare two values"
  `(let ((less ,(subst a 'x (subst b 'y lt))) (same ,(subst a 'x (subst b 'y eq))) (op ,op))
     (declare (type u32 less same op))
     ;; the code is a set: 1 less, 2 equal, 4 greater
     (if (= less 1) (logand op 1) (if (= same 1) (logand (ash op -1) 1) (logand (ash op -2) 1)))))

(defun ras-stencil-op (op old)
  (declare (type u32 op old))
  (case op
    (0 old)
    (1 0)
    (2 (cx3 *cx* sref))
    (3 (if (= old 255) 255 (+ old 1)))
    (4 (if (= old 0) 0 (- old 1)))
    (5 (logxor old 255))
    (6 (logand (+ old 1) 255))
    (otherwise (logand (+ old 255) 255))))

(defun ras-test (i z)
  "the stencil and the depth test of the pixel I -> 1 if it is drawn; *RAS-TEST-STEN* is its new stencil value"
  (declare (type u32 i z))
  (let ((c *cx*) (dep (cx3 *cx* tdep)) (old 0) (op 0) (r 1))
    (declare (type u32 c dep old op r))
    (when (= dep 0) (return-from ras-test 1))
    (setq old (mem-read 8 (+ (cx3 c tsten) i)))
    (let ((a (logand (cx3 c sref) (cx3 c srmask))) (b (logand old (cx3 c srmask))))
      (declare (type u32 a b))
      (cond
        ((= (ras-compare (cx3 c scmp *ras-front*) a b (b2i (< x y)) (b2i (= x y))) 0)
         (setq r 0 op (cx3 c ssfail *ras-front*)))
        (t
         (let ((d (mem-read 32 (+ dep (* 4 i)))))
           (declare (type u32 d))
           (setq r (ras-compare (cx3 c dcmp) z d (flt :f32 x y) (feq :f32 x y))
                 op (if (= r 1) (cx3 c sboth *ras-front*) (cx3 c sdfail *ras-front*)))))))
    (setq *ras-test-sten*
          (if (= op 0)
              old
              (logior (logand old (logxor (cx3 c swmask) 255)) (logand (ras-stencil-op op old) (cx3 c swmask)))))
    r))

(defun ras-factor (code k s d)
  "the blend factor CODE for the component K of the source S and the destination D"
  (declare (type u32 code k) (type vec4 s d))
  (let ((v (case code
             ((0 1) 0)
             ((2 3) (vec4-ref s 3))
             ((4 5) (vec4-ref d 3))
             ((6 7) (vec4-ref s k))
             (otherwise (vec4-ref d k)))))
    (declare (type u32 v))
    (if (= (logand code 1) 1) (fsub :f32 :rne (fconst :f32 1.0) v) v)))

(defun ras-write (i z drawn color)
  "end the pixel I: its stencil value, and its depth and COLOR if DRAWN is 1"
  (declare (type u32 i z drawn) (type vec4 color))
  (let ((c *cx*))
    (declare (type u32 c))
    (when (/= (cx3 c tdep) 0)
      (mem-write 8 (+ (cx3 c tsten) i) *ras-test-sten*)
      (when (and (= drawn 1) (= (cx3 c dmask) 1)) (mem-write 32 (+ (cx3 c tdep) (* 4 i)) z)))
    (when (= drawn 1)
      (let* ((p (+ (cx3 c tcol) (* 4 i))) (old (mem-read 32 p :le)) (sf (cx3 c sfac)) (df (cx3 c dfac))
             (mask (cx3 c cmask)) (new 0))
        (declare (type u32 p old sf df mask new))
        (when (or (/= sf 1) (/= df 0))
          (let ((s (vec4-bits (fsat (vec4-ref color 0)) (fsat (vec4-ref color 1)) (fsat (vec4-ref color 2))
                              (fsat (vec4-ref color 3))))
                (d (tex-color old)))
            (declare (type vec4 s d))
            (macrolet ((part (k) `(fadd :f32 :rne (fmul :f32 :rne (vec4-ref s ,k) (ras-factor sf ,k s d))
                                        (fmul :f32 :rne (vec4-ref d ,k) (ras-factor df ,k s d)))))
              (setq color (vec4-bits (part 0) (part 1) (part 2) (part 3))))))
        (setq new (logior (ash (s3-unorm (vec4-ref color 3)) 24) (ash (s3-unorm (vec4-ref color 0)) 16)
                          (ash (s3-unorm (vec4-ref color 1)) 8) (s3-unorm (vec4-ref color 2))))
        (mem-write 32 p (logior (logand new mask) (logand old (logxor mask #xFFFFFFFF))) :le))))
  nil)

;;; ---- a triangle --------------------------------------------------------------------------------

(defun ras-place (k at)
  "the corner at AT is corner K of the triangle on the screen"
  (declare (type u32 k at))
  (macrolet ((of (i) `(f32<> (aref *ras-poly* (+ at ,i))))
             (fixed (v n) `(wrap 64 (fcvt-to-int :f64 :rne (f64e (* ,v (/ (int-to-f :f64 :rne ,n) 2) 256))
                                              -268435456 268435456))))
    (let* ((q (f64e (/ 1 (of 3)))) (x (f64e (+ (* (of 0) q) 1))) (y (f64e (- 1 (* (of 1) q)))) (o (* 4 k)))
      (declare (type u64 q x y) (type u32 o))
      (setf (aref *ras-xy* o) (fixed x (cx3 *cx* tw))
            (aref *ras-xy* (+ o 1)) (fixed y (cx3 *cx* th))
            (aref *ras-xy* (+ o 2)) (f64e (* (of 2) q))
            (aref *ras-xy* (+ o 3)) q)))
  nil)

(defun ras-inputs (sh varys a b c e1 e2 area)
  "the varyings of the pixel with the edge values E1 and E2, corners at A, B and C in *RAS-POLY* -> its depth"
  (declare (type shade sh) (type u32 varys a b c) (type s64 e1 e2) (type u64 area))
  (let* ((l1 (f64e (/ (int-to-f :f64 :rne e1) area))) (l2 (f64e (/ (int-to-f :f64 :rne e2) area)))
         (l0 (f64e (- 1 l1 l2)))
         (w0 (f64e (* l0 (aref *ras-xy* 3)))) (w1 (f64e (* l1 (aref *ras-xy* 7)))) (w2 (f64e (* l2 (aref *ras-xy* 11))))
         (sum (f64e (+ w0 w1 w2))) (m1 (f64<> (f64e (/ w1 sum)))) (m2 (f64<> (f64e (/ w2 sum)))))
    (declare (type u64 l1 l2 l0 w0 w1 w2 sum) (type u32 m1 m2))
    (dotimes (i 10)
      (when (/= (logand (ash varys (- i)) 1) 0)
        (macrolet ((part (j)
                     `(let ((x (aref *ras-poly* (+ a ,j 4 (* 4 i)))) (y (aref *ras-poly* (+ b ,j 4 (* 4 i))))
                            (z (aref *ras-poly* (+ c ,j 4 (* 4 i)))))
                        (declare (type u32 x y z))
                        (f32e (+ x (* m1 (- y x)) (* m2 (- z x)))))))
          (shade-set-in sh i (vec4-bits (part 0) (part 1) (part 2) (part 3))))))
    (f64<> (f64e (+ (* l0 (aref *ras-xy* 2)) (* l1 (aref *ras-xy* 6)) (* l2 (aref *ras-xy* 10)))))))

(defmacro ras-xc (k) `(sext 64 (aref *ras-xy* ,(* 4 k))))
(defmacro ras-yc (k) `(sext 64 (aref *ras-xy* ,(+ 1 (* 4 k)))))

(defmacro ras-edge (from to x y)
  "twice the area between the edge and the point (X, Y), above 0 inside"
  `(- (* (- (ras-xc ,to) (ras-xc ,from)) (- ,y (ras-yc ,from)))
      (* (- (ras-yc ,to) (ras-yc ,from)) (- ,x (ras-xc ,from)))))

(defmacro ras-own (from to)
  "0 if a point on the edge is in the triangle (a top or a left edge), or 1"
  `(let ((dy (- (ras-yc ,to) (ras-yc ,from))) (dx (- (ras-xc ,to) (ras-xc ,from))))
     (declare (type s64 dy dx))
     (if (or (< dy 0) (and (= dy 0) (> dx 0))) 0 1)))

(defun ras-triangle (p a b c)
  "draw the triangle of the corners at A, B and C in *RAS-POLY* with the program P"
  (declare (type u32 p a b c))
  (ras-place 0 a) (ras-place 1 b) (ras-place 2 c)
  (let ((area (ras-edge 0 1 (ras-xc 2) (ras-yc 2))) (cull (cx3 *cx* cull)))
    (declare (type s64 area) (type u32 cull))
    (setq *ras-front* (b2i (< area 0)))
    (when (or (= area 0) (= (logand (ash cull (- *ras-front*)) 1) 1)) (return-from ras-triangle nil))
    (when (< area 0)
      (setq area (- 0 area))
      (let ((s b)) (declare (type u32 s)) (setq b c c s))
      (ras-place 1 b) (ras-place 2 c))
    (let* ((x0 0) (y0 0) (x1 (sext 64 (cx3 *cx* tw))) (y1 (sext 64 (cx3 *cx* th)))
           (o0 (ras-own 1 2)) (o1 (ras-own 2 0)) (o2 (ras-own 0 1)) (area-f (int-to-f :f64 :rne area))
           (varys (prg3 p varys)) (kills (prg3 p kills)) (tw (cx3 *cx* tw))
           (dx0 (* -256 (- (ras-yc 2) (ras-yc 1)))) (dx1 (* -256 (- (ras-yc 0) (ras-yc 2))))
           (dx2 (* -256 (- (ras-yc 1) (ras-yc 0)))))
      (declare (type s64 x0 y0 x1 y1 dx0 dx1 dx2) (type u32 o0 o1 o2 varys kills tw) (type u64 area-f))
      (macrolet ((low (of) `(ash (min (min (,of 0) (,of 1)) (,of 2)) -8))
                 (high (of) `(+ 1 (ash (max (max (,of 0) (,of 1)) (,of 2)) -8))))
        (setq x0 (max x0 (low ras-xc)) x1 (min x1 (high ras-xc)) y0 (max y0 (low ras-yc)) y1 (min y1 (high ras-yc))))
      (when (= (cx3 *cx* scissor) 1)
        (setq x0 (max x0 (sext 32 (cx3 *cx* sx))) y0 (max y0 (sext 32 (cx3 *cx* sy)))
              x1 (min x1 (+ (sext 32 (cx3 *cx* sx)) (sext 32 (cx3 *cx* sw))))
              y1 (min y1 (+ (sext 32 (cx3 *cx* sy)) (sext 32 (cx3 *cx* sh))))))
      (if (= (prg3 p derives) 1)
          ;; four pixels at one time, also those of them that are outside
          (let ((qy (logand y0 -2)))
            (declare (type s64 qy))
            (loop while (< qy y1) do
              (let ((qx (logand x0 -2)))
                (declare (type s64 qx))
                (loop while (< qx x1) do
                  (ras-quad p a b c qx qy x0 y0 x1 y1 area-f o0 o1 o2)
                  (setq qx (+ qx 2))))
              (setq qy (+ qy 2))))
          (loop while (< y0 y1) do
            (let* ((x x0) (cx (+ (* 256 x0) 128)) (cy (+ (* 256 y0) 128))
                   (e0 (ras-edge 1 2 cx cy)) (e1 (ras-edge 2 0 cx cy)) (e2 (ras-edge 0 1 cx cy)))
              (declare (type s64 x cx cy e0 e1 e2))
              (loop while (< x x1) do
                (when (and (>= e0 o0) (>= e1 o1) (>= e2 o2))
                  (let* ((i (wrap 32 (+ (* y0 tw) x)))
                         (z (ras-inputs (isa.agal:agal-lane 0) varys a b c e1 e2 area-f)) (r (ras-test i z)))
                    (declare (type u32 i z r))
                    (cond
                      ((and (= r 0) (= kills 0)) (ras-write i z 0 0))
                      (t
                       (setf (sh-killed (isa.agal:agal-lane 0)) 0)
                       (isa.agal:agal-run (isa.agal:agal-lane 0) (prg3 p fp) (prg3 p fn))
                       (when (= (sh-killed (isa.agal:agal-lane 0)) 0)
                         (ras-write i z r (shade-out (isa.agal:agal-lane 0) 0)))))))
                (setq x (+ x 1) e0 (+ e0 dx0) e1 (+ e1 dx1) e2 (+ e2 dx2))))
            (setq y0 (+ y0 1))))))
  nil)

(defmacro ras-lanes (&rest body)
  "BODY for each of the four pixels: SH its machine, LANE its number"
  `(progn ,@(loop for i below 4 collect `(let ((sh (isa.agal:agal-lane ,i)))
                                           (declare (type shade sh))
                                           ,@(subst i 'lane body)))))

(declaim (type (simple-array (unsigned-byte 32) (4)) *ras-z* *ras-in*))
(defparameter *ras-z* (make-array 4 :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *ras-in* (make-array 4 :element-type '(unsigned-byte 32) :initial-element 0))

(defun ras-quad (p a b c qx qy x0 y0 x1 y1 area o0 o1 o2)
  "the four pixels from (QX, QY), of which those in the box (X0, Y0, X1, Y1) and the triangle are drawn"
  (declare (type u32 p a b c o0 o1 o2) (type s64 qx qy x0 y0 x1 y1) (type u64 area))
  (let ((any 0))
    (declare (type u32 any))
    (ras-lanes
      (let* ((x (+ qx (logand lane 1))) (y (+ qy (ash lane -1))) (cx (+ (* 256 x) 128)) (cy (+ (* 256 y) 128))
             (e0 (ras-edge 1 2 cx cy)) (e1 (ras-edge 2 0 cx cy)) (e2 (ras-edge 0 1 cx cy))
             (in (b2i (and (>= e0 o0) (>= e1 o1) (>= e2 o2) (>= x x0) (< x x1) (>= y y0) (< y y1)))))
        (declare (type s64 x y cx cy e0 e1 e2) (type u32 in))
        (setf (aref *ras-in* lane) in
              (aref *ras-z* lane) (ras-inputs sh (prg3 p varys) a b c e1 e2 area)
              (sh-killed sh) 0
              (sh-ifs sh) 0)
        (setq any (logior any in))))
    (when (= any 1)
      (isa.agal:agal-run-quad (prg3 p fp) (prg3 p fn))
      (ras-lanes
        (when (and (= (aref *ras-in* lane) 1) (= (sh-killed sh) 0))
          (let* ((i (wrap 32 (+ (* (+ qy (ash lane -1)) (sext 64 (cx3 *cx* tw))) qx (logand lane 1))))
                 (z (aref *ras-z* lane)) (r (ras-test i z)))
            (declare (type u32 i z r))
            (ras-write i z r (shade-out sh 0)))))))
  nil)

;;; ---- a draw ------------------------------------------------------------------------------------

(defun ras-ready (p)
  "1 if the target, the streams and the textures that the program P names are there; a draw without one of
   them draws nothing [RUFFLE]"
  (declare (type u32 p))
  (when (or (= (cx3 *cx* tcol) 0) (= p 0)) (return-from ras-ready 0))
  (when (or (= (prg3 p vp) 0) (= (prg3 p fp) 0)) (return-from ras-ready 0))
  (dotimes (i 8)
    (when (and (/= (logand (ash (prg3 p attrs) (- i)) 1) 0) (= (cx3 *cx* sbuf i) 0)) (return-from ras-ready 0))
    (when (and (/= (prg3 p samp i) 0) (= (cx3 *cx* tex i) 0)) (return-from ras-ready 0)))
  1)

(defun ras-constants (sh from)
  "give the machine SH the constants at FROM"
  (declare (type shade sh) (type u32 from))
  (dotimes (i +s3-consts+)
    (let ((ea (+ from (* 16 i))))
      (declare (type u32 ea))
      (shade-set-const sh i (vec4-bits (mem-read 32 ea) (mem-read 32 (+ ea 4)) (mem-read 32 (+ ea 8))
                                       (mem-read 32 (+ ea 12))))))
  nil)

(defun ras-draw (b first count)
  "draw COUNT triangles, or all for #xFFFFFFFF, from the index FIRST of the index buffer B"
  (declare (type u32 b first count))
  (let ((p (cx3 *cx* prog)))
    (declare (type u32 p))
    (when (or (= b 0) (= (ras-ready p) 0)) (return-from ras-draw nil))
    (when (> first (buf3 b n)) (return-from ras-draw nil))
    (let ((most (floor (- (buf3 b n) first) 3)))
      (declare (type u32 most))
      (when (> count most) (setq count most)))
    (dotimes (i +ras-cache+) (setf (aref *ras-tag* i) #xFFFFFFFF))
    ;; the vertex program and the fragment program share a machine, so the vertices of a few triangles
    ;; go first
    (let ((k 0))
      (declare (type u32 k))
      (loop while (< k count) do
        (setq k (ras-batch p b (+ first (* 3 k)) k count)))))
  nil)

(defconstant +ras-batch+ 512)           ; triangles whose corners are done before their pixels
(declaim (type (simple-array (unsigned-byte 32) (67584)) *ras-tri*))
(defparameter *ras-tri* (make-array 67584 :element-type '(unsigned-byte 32) :initial-element 0))

(defun ras-batch (p b first k count)
  "draw the triangles from K, whose first index is at FIRST -> the triangle after them"
  (declare (type u32 p b first k count))
  (let ((n (- count k)) (used 0))
    (declare (type u32 n used))
    (when (> n +ras-batch+) (setq n +ras-batch+))
    (ras-constants (isa.agal:agal-lane 0) (+ *cx* +cx3-vconst+))
    (dotimes (i n)
      (let ((ok 1))
        (declare (type u32 ok))
        (dotimes (j 3)
          (let ((at (ras-vertex p (mem-read 16 (+ (buf3 b data) (* 2 (+ first (* 3 i) j))) :le)))
                (to (* +ras-words+ (+ (* 3 used) j))))
            (declare (type u32 at to))
            (if (= at #xFFFFFFFF)
                (setq ok 0)
                (dotimes (w +ras-words+) (setf (aref *ras-tri* (+ to w)) (aref *ras-vtx* (+ at w)))))))
        (setq used (+ used ok))))
    (ras-constants (isa.agal:agal-lane 0) (+ *cx* +cx3-fconst+))
    (when (= (prg3 p derives) 1)
      (ras-constants (isa.agal:agal-lane 1) (+ *cx* +cx3-fconst+))
      (ras-constants (isa.agal:agal-lane 2) (+ *cx* +cx3-fconst+))
      (ras-constants (isa.agal:agal-lane 3) (+ *cx* +cx3-fconst+)))
    (dotimes (i used)
      (dotimes (w (* 3 +ras-words+))
        (setf (aref *ras-poly* w) (aref *ras-tri* (+ w (* i 3 +ras-words+)))))
      (let ((m 3))
        (declare (type u32 m))
        (setq m (ras-clip 0 m 0))
        (setq m (ras-clip 1 m 1))
        (setq m (ras-clip 0 m 2))
        (when (> m 2)
          (dotimes (j (- m 2))
            (let ((base (* 8 +ras-words+)))
              (declare (type u32 base))
              (ras-triangle p base (+ base (* +ras-words+ (+ j 1))) (+ base (* +ras-words+ (+ j 2)))))))))
    (+ k n)))
