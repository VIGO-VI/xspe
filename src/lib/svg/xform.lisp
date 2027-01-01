;;;; xform.lisp - 2x3 affine transforms and viewBox fitting for LIB.SVG.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; A 2x3 affine matrix is stored as 6 f64-bit slots (a, b, c, d, e, f):
;;;;   x' = a*x + c*y + e
;;;;   y' = b*x + d*y + f

(in-package :lib.svg)

(defconstant +svg-pi+ (fconst :f64 3.141592653589793d0))

(defun svg-cos-sin (deg out)
  "compute cos(DEG) -> OUT[0] and sin(DEG) -> OUT[1] in f64 bits (range-reduced Taylor)"
  (declare (type u64 deg))
  (let* ((rad (fmul :f64 :rne deg (fdiv :f64 :rne (fconst :f64 3.141592653589793d0) (fconst :f64 180.0d0))))
         (two-pi (fconst :f64 6.283185307179586d0))
         (q (fround-int :f64 :rne (fdiv :f64 :rne rad two-pi)))
         (x (fsub :f64 :rne rad (fmul :f64 :rne q two-pi)))
         (x2 (fmul :f64 :rne x x))
         ;; 7-term Taylor for sin and cos on [-pi, pi]
         (s x)
         (c (fconst :f64 1.0d0))
         (st x)
         (ct (fconst :f64 1.0d0))
         (k 1))
    (declare (type u64 rad two-pi q x x2 s c st ct) (type u32 k))
    (loop while (<= k 10) do
      (let ((d1 (int-to-f :f64 :rne (* 2 k)))
            (d2 (int-to-f :f64 :rne (+ (* 2 k) 1)))
            (d0 (int-to-f :f64 :rne (- (* 2 k) 1))))
        (declare (type u64 d1 d2 d0))
        (setq ct (fneg :f64 (fdiv :f64 :rne (fmul :f64 :rne ct x2) (fmul :f64 :rne d0 d1)))
              st (fneg :f64 (fdiv :f64 :rne (fmul :f64 :rne st x2) (fmul :f64 :rne d1 d2)))
              c (fadd :f64 :rne c ct)
              s (fadd :f64 :rne s st)))
      (setq k (+ k 1)))
    (setf (aref out 0) c
          (aref out 1) s))
  nil)

(defun svg-xf-ident (m at)
  "store identity 2x3 matrix at M[AT..AT+5]"
  (declare (type u32 at))
  (setf (aref m at) (fconst :f64 1.0d0)
        (aref m (+ at 1)) (fconst :f64 0.0d0)
        (aref m (+ at 2)) (fconst :f64 0.0d0)
        (aref m (+ at 3)) (fconst :f64 1.0d0)
        (aref m (+ at 4)) (fconst :f64 0.0d0)
        (aref m (+ at 5)) (fconst :f64 0.0d0))
  nil)

(defun svg-xf-mul (out o-at a a-at b b-at)
  "OUT[O-AT..] = A[A-AT..] * B[B-AT..] (2x3 affine matrix multiply)"
  (declare (type u32 o-at a-at b-at))
  (let ((aa (aref a a-at)) (ab (aref a (+ a-at 1))) (ac (aref a (+ a-at 2)))
        (ad (aref a (+ a-at 3))) (ae (aref a (+ a-at 4))) (af (aref a (+ a-at 5)))
        (ba (aref b b-at)) (bb (aref b (+ b-at 1))) (bc (aref b (+ b-at 2)))
        (bd (aref b (+ b-at 3))) (be (aref b (+ b-at 4))) (bf (aref b (+ b-at 5))))
    (declare (type u64 aa ab ac ad ae af ba bb bc bd be bf))
    (setf (aref out o-at) (fadd :f64 :rne (fmul :f64 :rne aa ba) (fmul :f64 :rne ac bb))
          (aref out (+ o-at 1)) (fadd :f64 :rne (fmul :f64 :rne ab ba) (fmul :f64 :rne ad bb))
          (aref out (+ o-at 2)) (fadd :f64 :rne (fmul :f64 :rne aa bc) (fmul :f64 :rne ac bd))
          (aref out (+ o-at 3)) (fadd :f64 :rne (fmul :f64 :rne ab bc) (fmul :f64 :rne ad bd))
          (aref out (+ o-at 4)) (fadd :f64 :rne (fadd :f64 :rne (fmul :f64 :rne aa be) (fmul :f64 :rne ac bf)) ae)
          (aref out (+ o-at 5)) (fadd :f64 :rne (fadd :f64 :rne (fmul :f64 :rne ab be) (fmul :f64 :rne ad bf)) af)))
  nil)

(defun svg-xf-apply (m at x y out)
  "transform point (X, Y) by M[AT..] into OUT[0..1]"
  (declare (type u32 at) (type u64 x y))
  (let ((nx (fadd :f64 :rne (fadd :f64 :rne (fmul :f64 :rne (aref m at) x)
                                            (fmul :f64 :rne (aref m (+ at 2)) y))
                  (aref m (+ at 4))))
        (ny (fadd :f64 :rne (fadd :f64 :rne (fmul :f64 :rne (aref m (+ at 1)) x)
                                            (fmul :f64 :rne (aref m (+ at 3)) y))
                  (aref m (+ at 5)))))
    (declare (type u64 nx ny))
    (setf (aref out 0) nx
          (aref out 1) ny))
  nil)

(declaim (type (simple-array u64 (6)) *svg-xf-tmp*)
         (type (simple-array u64 (2)) *svg-cs-tmp*))
(defparameter *svg-xf-tmp* (make-array 6 :element-type 'u64 :initial-element 0))
(defparameter *svg-cs-tmp* (make-array 2 :element-type 'u64 :initial-element 0))

(defun svg-xf-kw (ea pos len k0 k1 k2 k3 k4)
  (declare (type u32 ea pos len) (type u8 k0 k1 k2 k3 k4))
  (b2i (and (<= (+ pos 5) len)
            (= (mem-read 8 (+ ea pos)) k0)
            (= (mem-read 8 (+ ea pos 1)) k1)
            (= (mem-read 8 (+ ea pos 2)) k2)
            (= (mem-read 8 (+ ea pos 3)) k3)
            (= (mem-read 8 (+ ea pos 4)) k4))))

(defun svg-xf-parse (ea len out at)
  "parse SVG transform attribute [EA, EA+LEN) into 2x3 matrix OUT[AT..AT+5].
   Supports matrix, translate, scale, rotate (with optional cx, cy), skewX, skewY.
   Returns 1 on success, 0 on syntax error."
  (declare (type u32 ea len at))
  (svg-xf-ident out at)
  (let ((pos 0)
        (tmp *svg-num-tmp*)
        (m *svg-xf-tmp*)
        (cs *svg-cs-tmp*))
    (declare (type u32 pos))
    (loop
      (setq pos (svg-skip-sep ea len pos))
      (when (>= pos len) (return 1))
      (let ((start pos))
        (declare (type u32 start))
        (loop while (and (< pos len)
                         (let ((c (mem-read 8 (+ ea pos))))
                           (or (and (>= c 65) (<= c 90))
                               (and (>= c 97) (<= c 122))))) do
          (setq pos (+ pos 1)))
        (let ((nlen (- pos start)))
          (declare (type u32 nlen))
          (setq pos (svg-skip-sep ea len pos))
          (when (or (>= pos len) (/= (mem-read 8 (+ ea pos)) 40)) ; (
            (return 0))
          (setq pos (+ pos 1))
          (svg-xf-ident m 0)
          (cond
            ((and (= nlen 6) (= (svg-xf-kw ea start len 109 97 116 114 105) 1)) ; matrix
             (let ((i 0))
               (declare (type u32 i))
               (loop while (< i 6) do
                 (let ((np (svg-parse-num ea len pos tmp)))
                   (declare (type u32 np))
                   (when (= np pos) (return-from svg-xf-parse 0))
                   (setf (aref m i) (aref tmp 0) pos np))
                 (setq i (+ i 1)))))
            ((and (= nlen 9) (= (svg-xf-kw ea start len 116 114 97 110 115) 1)) ; translate
             (let ((p1 (svg-parse-num ea len pos tmp)))
               (declare (type u32 p1))
               (when (= p1 pos) (return 0))
               (setf (aref m 4) (aref tmp 0) pos p1)
               (let ((p2 (svg-parse-num ea len pos tmp)))
                 (declare (type u32 p2))
                 (when (/= p2 pos) (setf (aref m 5) (aref tmp 0) pos p2)))))
            ((and (= nlen 5) (= (svg-xf-kw ea start len 115 99 97 108 101) 1)) ; scale
             (let ((p1 (svg-parse-num ea len pos tmp)))
               (declare (type u32 p1))
               (when (= p1 pos) (return 0))
               (let ((sx (aref tmp 0)))
                 (declare (type u64 sx))
                 (setf (aref m 0) sx (aref m 3) sx pos p1)
                 (let ((p2 (svg-parse-num ea len pos tmp)))
                   (declare (type u32 p2))
                   (when (/= p2 pos) (setf (aref m 3) (aref tmp 0) pos p2))))))
            ((and (= nlen 6) (= (svg-xf-kw ea start len 114 111 116 97 116) 1)) ; rotate
             (let ((p1 (svg-parse-num ea len pos tmp)))
               (declare (type u32 p1))
               (when (= p1 pos) (return 0))
               (svg-cos-sin (aref tmp 0) cs)
               (setq pos p1)
               (let ((co (aref cs 0)) (si (aref cs 1)))
                 (declare (type u64 co si))
                 (setf (aref m 0) co
                       (aref m 1) si
                       (aref m 2) (fneg :f64 si)
                       (aref m 3) co)
                 (let ((p2 (svg-parse-num ea len pos tmp)))
                   (declare (type u32 p2))
                   (when (/= p2 pos)
                     (let ((cx (aref tmp 0))
                           (p3 (svg-parse-num ea len p2 tmp)))
                       (declare (type u64 cx) (type u32 p3))
                       (when (= p3 p2) (return 0))
                       (let ((cy (aref tmp 0)))
                         (declare (type u64 cy))
                         (setf (aref m 4) (fsub :f64 :rne cx (fsub :f64 :rne (fmul :f64 :rne co cx) (fmul :f64 :rne si cy)))
                               (aref m 5) (fsub :f64 :rne cy (fadd :f64 :rne (fmul :f64 :rne si cx) (fmul :f64 :rne co cy)))
                               pos p3))))))))
            ((and (= nlen 5) (= (svg-xf-kw ea start len 115 107 101 119 88) 1)) ; skewX
             (let ((p1 (svg-parse-num ea len pos tmp)))
               (declare (type u32 p1))
               (when (= p1 pos) (return 0))
               (svg-cos-sin (aref tmp 0) cs)
               (setf (aref m 2) (fdiv :f64 :rne (aref cs 1) (aref cs 0)) pos p1)))
            ((and (= nlen 5) (= (svg-xf-kw ea start len 115 107 101 119 89) 1)) ; skewY
             (let ((p1 (svg-parse-num ea len pos tmp)))
               (declare (type u32 p1))
               (when (= p1 pos) (return 0))
               (svg-cos-sin (aref tmp 0) cs)
               (setf (aref m 1) (fdiv :f64 :rne (aref cs 1) (aref cs 0)) pos p1)))
            (t (return 0)))
          (setq pos (svg-skip-sep ea len pos))
          (when (or (>= pos len) (/= (mem-read 8 (+ ea pos)) 41)) ; )
            (return 0))
          (setq pos (+ pos 1))
          (svg-xf-mul out at out at m 0))))))

(defun svg-viewbox-fit (vx vy vw vh dw dh out at)
  "compute default SVG preserveAspectRatio=xMidYMid meet 2x3 transform from
   viewBox (VX, VY, VW, VH) into viewport (DW, DH) at OUT[AT..AT+5]."
  (declare (type u64 vx vy vw vh dw dh) (type u32 at))
  (svg-xf-ident out at)
  (when (or (fzero-p :f64 vw) (fzero-p :f64 vh))
    (return-from svg-viewbox-fit nil))
  (let* ((sx (fdiv :f64 :rne dw vw))
         (sy (fdiv :f64 :rne dh vh))
         (sc (if (= (flt :f64 sx sy) 1) sx sy))
         (tx (fsub :f64 :rne (fmul :f64 :rne (fsub :f64 :rne dw (fmul :f64 :rne vw sc)) (fconst :f64 0.5d0))
                   (fmul :f64 :rne vx sc)))
         (ty (fsub :f64 :rne (fmul :f64 :rne (fsub :f64 :rne dh (fmul :f64 :rne vh sc)) (fconst :f64 0.5d0))
                   (fmul :f64 :rne vy sc))))
    (declare (type u64 sx sy sc tx ty))
    (setf (aref out at) sc
          (aref out (+ at 3)) sc
          (aref out (+ at 4)) tx
          (aref out (+ at 5)) ty))
  nil)
