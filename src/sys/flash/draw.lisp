;;;; draw.lisp - AVM1 MovieClip drawing API: per-clip paths rasterized by shape.lisp.
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :sys.flash)

;; capacities
(defconstant +dr-fill-max+ 64)
(defconstant +dr-line-max+ 16)
(defconstant +dr-edge-max+ 512)

;; per movie clip: style counts, current styles, current and subpath start points,
;; and whether a subpath has edges
(defparameter *dr-fn* (make-array +mv-max+ :element-type '(unsigned-byte 16) :initial-element 0))
(defparameter *dr-ln* (make-array +mv-max+ :element-type '(unsigned-byte 16) :initial-element 0))
(defparameter *dr-cur-f* (make-array +mv-max+ :element-type '(unsigned-byte 16) :initial-element 0))
(defparameter *dr-cur-l* (make-array +mv-max+ :element-type '(unsigned-byte 16) :initial-element 0))
(defparameter *dr-x* (make-array +mv-max+ :element-type '(signed-byte 32) :initial-element 0))
(defparameter *dr-y* (make-array +mv-max+ :element-type '(signed-byte 32) :initial-element 0))
(defparameter *dr-sx* (make-array +mv-max+ :element-type '(signed-byte 32) :initial-element 0))
(defparameter *dr-sy* (make-array +mv-max+ :element-type '(signed-byte 32) :initial-element 0))
(defparameter *dr-open* (make-array +mv-max+ :element-type '(unsigned-byte 8) :initial-element 0))
(defparameter *dr-en* (make-array +mv-max+ :element-type '(unsigned-byte 32) :initial-element 0))

;; style tables per movie clip; style numbers are 1-based as SWF shape styles are
(defparameter *dr-fcol*
  (make-array (* +mv-max+ +dr-fill-max+) :element-type '(unsigned-byte 32) :initial-element 0))
;; fill style kinds: 0 solid or gradient average, 3 repeating bitmap, 4 clamped bitmap
(defparameter *dr-fkind*
  (make-array (* +mv-max+ +dr-fill-max+) :element-type '(unsigned-byte 8) :initial-element 0))
(defparameter *dr-fbpx*
  (make-array (* +mv-max+ +dr-fill-max+) :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *dr-fbw*
  (make-array (* +mv-max+ +dr-fill-max+) :element-type '(unsigned-byte 16) :initial-element 0))
(defparameter *dr-fbh*
  (make-array (* +mv-max+ +dr-fill-max+) :element-type '(unsigned-byte 16) :initial-element 0))
(defparameter *dr-fsmooth*
  (make-array (* +mv-max+ +dr-fill-max+) :element-type '(unsigned-byte 8) :initial-element 0))
(defparameter *dr-fmat*
  (make-array (* +mv-max+ +dr-fill-max+ 6) :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *dr-lcol*
  (make-array (* +mv-max+ +dr-line-max+) :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *dr-lw*
  (make-array (* +mv-max+ +dr-line-max+) :element-type '(unsigned-byte 16) :initial-element 0))

;; edges per movie clip: local twip coordinates with a fill and a line style
(defparameter *dr-x0*
  (make-array (* +mv-max+ +dr-edge-max+) :element-type '(signed-byte 32) :initial-element 0))
(defparameter *dr-y0*
  (make-array (* +mv-max+ +dr-edge-max+) :element-type '(signed-byte 32) :initial-element 0))
(defparameter *dr-x1*
  (make-array (* +mv-max+ +dr-edge-max+) :element-type '(signed-byte 32) :initial-element 0))
(defparameter *dr-y1*
  (make-array (* +mv-max+ +dr-edge-max+) :element-type '(signed-byte 32) :initial-element 0))
(defparameter *dr-ef*
  (make-array (* +mv-max+ +dr-edge-max+) :element-type '(unsigned-byte 16) :initial-element 0))
(defparameter *dr-el*
  (make-array (* +mv-max+ +dr-edge-max+) :element-type '(unsigned-byte 16) :initial-element 0))

(defun draw-clear (mid)
  "forget the drawing state and all edges of clip MID"
  (declare (type u16 mid))
  (when (< mid +mv-max+)
    (setf (aref *dr-fn* mid) 0
          (aref *dr-ln* mid) 0
          (aref *dr-cur-f* mid) 0
          (aref *dr-cur-l* mid) 0
          (aref *dr-x* mid) 0
          (aref *dr-y* mid) 0
          (aref *dr-sx* mid) 0
          (aref *dr-sy* mid) 0
          (aref *dr-open* mid) 0
          (aref *dr-en* mid) 0))
  nil)

(defun draw-copy (dst src)
  "copy the drawing API state and edges of clip SRC into clip DST"
  (declare (type u16 dst src))
  (when (and (< dst +mv-max+) (< src +mv-max+) (/= dst src))
    (draw-clear dst)
    (setf (aref *dr-fn* dst) (aref *dr-fn* src)
          (aref *dr-ln* dst) (aref *dr-ln* src)
          (aref *dr-cur-f* dst) (aref *dr-cur-f* src)
          (aref *dr-cur-l* dst) (aref *dr-cur-l* src)
          (aref *dr-x* dst) (aref *dr-x* src)
          (aref *dr-y* dst) (aref *dr-y* src)
          (aref *dr-sx* dst) (aref *dr-sx* src)
          (aref *dr-sy* dst) (aref *dr-sy* src)
          (aref *dr-open* dst) (aref *dr-open* src)
          (aref *dr-en* dst) (aref *dr-en* src))
    (let ((fn (aref *dr-fn* src))
          (ln (aref *dr-ln* src))
          (en (aref *dr-en* src))
          (fb (* src +dr-fill-max+))
          (db (* dst +dr-fill-max+))
          (lb (* src +dr-line-max+))
          (dlb (* dst +dr-line-max+))
          (eb (* src +dr-edge-max+))
          (deb (* dst +dr-edge-max+)))
      (declare (type u16 fn ln) (type u32 en fb db lb dlb eb deb))
      (dotimes (i fn)
        (setf (aref *dr-fcol* (+ db i)) (aref *dr-fcol* (+ fb i))
              (aref *dr-fkind* (+ db i)) (aref *dr-fkind* (+ fb i))
              (aref *dr-fbpx* (+ db i)) (aref *dr-fbpx* (+ fb i))
              (aref *dr-fbw* (+ db i)) (aref *dr-fbw* (+ fb i))
              (aref *dr-fbh* (+ db i)) (aref *dr-fbh* (+ fb i))
              (aref *dr-fsmooth* (+ db i)) (aref *dr-fsmooth* (+ fb i)))
        (dotimes (k 6)
          (setf (aref *dr-fmat* (+ (* (+ db i) 6) k))
                (aref *dr-fmat* (+ (* (+ fb i) 6) k)))))
      (dotimes (i ln)
        (setf (aref *dr-lcol* (+ dlb i)) (aref *dr-lcol* (+ lb i))
              (aref *dr-lw* (+ dlb i)) (aref *dr-lw* (+ lb i))))
      (dotimes (i en)
        (setf (aref *dr-x0* (+ deb i)) (aref *dr-x0* (+ eb i))
              (aref *dr-y0* (+ deb i)) (aref *dr-y0* (+ eb i))
              (aref *dr-x1* (+ deb i)) (aref *dr-x1* (+ eb i))
              (aref *dr-y1* (+ deb i)) (aref *dr-y1* (+ eb i))
              (aref *dr-ef* (+ deb i)) (aref *dr-ef* (+ eb i))
              (aref *dr-el* (+ deb i)) (aref *dr-el* (+ eb i))))))
  nil)

(defun draw-reset-all ()
  "clear the drawing state of every movie clip"
  (dotimes (i +mv-max+) (draw-clear (wrap 16 i)))
  nil)

(defun draw-edge (mid x0 y0 x1 y1 f l)
  "append one local edge with fill style F and line style L to clip MID"
  (declare (type u16 mid f l) (type s32 x0 y0 x1 y1))
  (let ((n (aref *dr-en* mid)))
    (declare (type u32 n))
    (when (>= n +dr-edge-max+)
      (return-from draw-edge nil))
    (let ((i (+ (* mid +dr-edge-max+) n)))
      (declare (type u32 i))
      (setf (aref *dr-x0* i) x0
            (aref *dr-y0* i) y0
            (aref *dr-x1* i) x1
            (aref *dr-y1* i) y1
            (aref *dr-ef* i) f
            (aref *dr-el* i) l
            (aref *dr-en* mid) (+ n 1))))
  t)

(defun draw-alpha (a)
  "a 0..100 alpha percentage as 0..255"
  (declare (type u32 a))
  (let ((a (if (> a 100) 100 a)))
    (declare (type u32 a))
    (wrap 32 (floor (+ (* a 255) 50) 100))))

(defun draw-begin-fill (mid rgb alpha)
  "begin a solid fill for clip MID with RGB 0xRRGGBB and alpha 0..100"
  (declare (type u16 mid) (type u32 rgb alpha))
  (let ((fn (aref *dr-fn* mid)))
    (declare (type u16 fn))
    (if (>= fn +dr-fill-max+)
        (setf (aref *dr-cur-f* mid) +dr-fill-max+)
        (let ((st (wrap 16 (+ fn 1)))
              (idx (+ (* mid +dr-fill-max+) fn))
              (aa (draw-alpha alpha))
              (rr (logand (ash rgb -16) 255))
              (gg (logand (ash rgb -8) 255))
              (bb (logand rgb 255)))
          (declare (type u16 st) (type u32 idx aa rr gg bb))
          (setf (aref *dr-fcol* idx) (logior (ash aa 24) (ash rr 16) (ash gg 8) bb)
                (aref *dr-fkind* idx) 0
                (aref *dr-fbpx* idx) 0
                (aref *dr-fbw* idx) 0
                (aref *dr-fbh* idx) 0
                (aref *dr-fsmooth* idx) 0
                (aref *dr-fn* mid) st
                (aref *dr-cur-f* mid) st))))
  (setf (aref *dr-open* mid) 0)
  nil)

(defun draw-begin-gradient (mid rgb alpha)
  "begin a gradient fill for clip MID, drawn as one solid average colour"
  (draw-begin-fill mid rgb alpha))

(defun draw-begin-bitmap-fill (mid px bw bh
                                   m0 m1 m2 m3 m4 m5 repeat smooth)
  "begin a bitmap fill for clip MID from the ARGB pixels PX of BW x BH,
   fill matrix M0..M5 (canonical shape fixed matrix), REPEAT and SMOOTH flags"
  (declare (type u16 mid) (type u32 px bw bh repeat smooth)
           (type s32 m0 m1 m2 m3 m4 m5))
  (when (or (>= mid +mv-max+) (= px 0) (= bw 0) (= bh 0)
            (> bw 65535) (> bh 65535))
    (return-from draw-begin-bitmap-fill nil))
  (let ((fn (aref *dr-fn* mid)))
    (declare (type u16 fn))
    (if (>= fn +dr-fill-max+)
        (setf (aref *dr-cur-f* mid) +dr-fill-max+)
        (let ((st (wrap 16 (+ fn 1)))
              (idx (+ (* mid +dr-fill-max+) fn))
              (mb (* (+ (* mid +dr-fill-max+) fn) 6)))
          (declare (type u16 st) (type u32 idx mb))
          (setf (aref *dr-fkind* idx) (if (/= repeat 0) 3 4)
                (aref *dr-fcol* idx) 0
                (aref *dr-fbpx* idx) px
                (aref *dr-fbw* idx) (wrap 16 bw)
                (aref *dr-fbh* idx) (wrap 16 bh)
                (aref *dr-fsmooth* idx) (if (/= smooth 0) 1 0)
                (aref *dr-fmat* (+ mb 0)) (wrap 32 m0)
                (aref *dr-fmat* (+ mb 1)) (wrap 32 m1)
                (aref *dr-fmat* (+ mb 2)) (wrap 32 m2)
                (aref *dr-fmat* (+ mb 3)) (wrap 32 m3)
                (aref *dr-fmat* (+ mb 4)) (wrap 32 m4)
                (aref *dr-fmat* (+ mb 5)) (wrap 32 m5)
                (aref *dr-fn* mid) st
                (aref *dr-cur-f* mid) st))))
  (setf (aref *dr-open* mid) 0)
  nil)

(defun draw-line-style (mid wtwips rgb alpha)
  "set the line style of clip MID; WTWIPS is the width in twips (0 = 1 px hairline)"
  (declare (type u16 mid) (type u32 wtwips rgb alpha))
  (let ((ln (aref *dr-ln* mid))
        (use-w (if (= wtwips 0) 20 wtwips)))
    (declare (type u16 ln) (type u32 use-w))
    (if (>= ln +dr-line-max+)
        (setf (aref *dr-cur-l* mid) +dr-line-max+)
        (let ((st (wrap 16 (+ ln 1)))
              (idx (+ (* mid +dr-line-max+) ln))
              (aa (draw-alpha alpha))
              (rr (logand (ash rgb -16) 255))
              (gg (logand (ash rgb -8) 255))
              (bb (logand rgb 255)))
          (declare (type u16 st) (type u32 idx aa rr gg bb))
          (setf (aref *dr-lcol* idx) (logior (ash aa 24) (ash rr 16) (ash gg 8) bb)
                (aref *dr-lw* idx) (wrap 16 (if (> use-w 65535) 65535 use-w))
                (aref *dr-ln* mid) st
                (aref *dr-cur-l* mid) st))))
  nil)

(defun draw-line-clear (mid)
  "clear the current line style of clip MID"
  (declare (type u16 mid))
  (when (< mid +mv-max+)
    (setf (aref *dr-cur-l* mid) 0))
  nil)

(defun draw-move (mid x y)
  "move the current point of clip MID to the local twip point (X, Y)"
  (declare (type u16 mid) (type s32 x y))
  (setf (aref *dr-x* mid) x
        (aref *dr-y* mid) y
        (aref *dr-sx* mid) x
        (aref *dr-sy* mid) y
        (aref *dr-open* mid) 0)
  nil)

(defun draw-add-point (mid x1 y1)
  "append the line from the current point of clip MID to (X1, Y1)"
  (declare (type u16 mid) (type s32 x1 y1))
  (let ((x0 (aref *dr-x* mid))
        (y0 (aref *dr-y* mid))
        (f (aref *dr-cur-f* mid))
        (l (aref *dr-cur-l* mid)))
    (declare (type s32 x0 y0) (type u16 f l))
    (when (and (/= f 0) (= (aref *dr-open* mid) 0))
      (setf (aref *dr-sx* mid) x0
            (aref *dr-sy* mid) y0))
    (draw-edge mid x0 y0 x1 y1 f l)
    (setf (aref *dr-x* mid) x1
          (aref *dr-y* mid) y1
          (aref *dr-open* mid) 1))
  nil)

(defun draw-curve-to (mid cx cy x1 y1)
  "append the quadratic curve from the current point of clip MID to (X1, Y1)"
  (declare (type u16 mid) (type s32 cx cy x1 y1))
  (let* ((x0 (aref *dr-x* mid))
         (y0 (aref *dr-y* mid)))
    (declare (type s32 x0 y0))
    (let ((x0f (int-to-f :f64 :rne x0))
          (y0f (int-to-f :f64 :rne y0))
          (cxf (int-to-f :f64 :rne cx))
          (cyf (int-to-f :f64 :rne cy))
          (x1f (int-to-f :f64 :rne x1))
          (y1f (int-to-f :f64 :rne y1)))
      (declare (type u64 x0f y0f cxf cyf x1f y1f))
      (let ((px0 x0) (py0 y0))
        (declare (type s32 px0 py0))
        (dotimes (k 8)
          (let* ((tt (int-to-f :f64 :rne (+ k 1)))
                 (uf (int-to-f :f64 :rne (- 8 (+ k 1))))
                 (tt2 (fmul :f64 :rne tt tt))
                 (uf2 (fmul :f64 :rne uf uf))
                 (two-ut (fmul :f64 :rne (fconst :f64 2.0) (fmul :f64 :rne uf tt)))
                 (qx (fcvt-to-int :f64 :rtz
                                  (fdiv :f64 :rne
                                        (fadd :f64 :rne
                                              (fadd :f64 :rne
                                                    (fmul :f64 :rne uf2 x0f)
                                                    (fmul :f64 :rne two-ut cxf))
                                              (fmul :f64 :rne tt2 x1f))
                                        (fconst :f64 64.0))
                                  -2147483648 2147483647))
                 (qy (fcvt-to-int :f64 :rtz
                                  (fdiv :f64 :rne
                                        (fadd :f64 :rne
                                              (fadd :f64 :rne
                                                    (fmul :f64 :rne uf2 y0f)
                                                    (fmul :f64 :rne two-ut cyf))
                                              (fmul :f64 :rne tt2 y1f))
                                        (fconst :f64 64.0))
                                  -2147483648 2147483647)))
            (declare (type s32 qx qy))
            (draw-add-point mid qx qy)
            (setq px0 qx py0 qy)))))
  nil))

(defun draw-end-fill (mid)
  "close the current filled path of clip MID"
  (declare (type u16 mid))
  (let ((f (aref *dr-cur-f* mid)))
    (declare (type u16 f))
    (when (and (> f 0) (/= (aref *dr-open* mid) 0))
      (let ((x (aref *dr-x* mid))
            (y (aref *dr-y* mid))
            (sx (aref *dr-sx* mid))
            (sy (aref *dr-sy* mid)))
        (declare (type s32 x y sx sy))
        (unless (and (= x sx) (= y sy))
          (draw-edge mid x y sx sy f 0)
          (setf (aref *dr-x* mid) sx
                (aref *dr-y* mid) sy))))
    (setf (aref *dr-cur-f* mid) 0
          (aref *dr-open* mid) 0))
  nil)

(defun draw-cx-color (argb cx-base)
  "transform the AARRGGBB colour ARGB by the CXFORM at CX-BASE"
  (declare (type u32 argb cx-base))
  (let ((r (sext 32 (logand (ash argb -16) 255)))
        (g (sext 32 (logand (ash argb -8) 255)))
        (b (sext 32 (logand argb 255)))
        (a (sext 32 (logand (ash argb -24) 255))))
    (declare (type s32 r g b a))
    (let ((rm 256) (gm 256) (bm 256) (am 256)
          (ra 0) (ga 0) (ba 0) (aa 0))
      (declare (type s32 rm gm bm am ra ga ba aa))
      (unless (= cx-base #xFFFFFFFF)
        (setq rm (sext 32 (aref *dl* (+ cx-base 0)))
              gm (sext 32 (aref *dl* (+ cx-base 1)))
              bm (sext 32 (aref *dl* (+ cx-base 2)))
              am (sext 32 (aref *dl* (+ cx-base 3)))
              ra (sext 32 (aref *dl* (+ cx-base 4)))
              ga (sext 32 (aref *dl* (+ cx-base 5)))
              ba (sext 32 (aref *dl* (+ cx-base 6)))
              aa (sext 32 (aref *dl* (+ cx-base 7)))))
      (setq r (clamp255 (+ (ash (* r rm) -8) ra))
            g (clamp255 (+ (ash (* g gm) -8) ga))
            b (clamp255 (+ (ash (* b bm) -8) ba))
            a (clamp255 (+ (ash (* a am) -8) aa))))
    (logior (ash a 24) (ash r 16) (ash g 8) b)))

(defun draw-render (mid cx-base)
  "rasterize the drawn paths of clip MID under the current matrix and CX-BASE"
  (declare (type u16 mid) (type u32 cx-base))
  (when (or (= *fb-ok* 0) (>= mid +mv-max+)) (return-from draw-render nil))
  (let ((en (aref *dr-en* mid)))
    (declare (type u32 en))
    (when (= en 0) (return-from draw-render nil))
    (let ((fn (aref *dr-fn* mid))
          (ln (aref *dr-ln* mid)))
      (declare (type u16 fn ln))
      (setq *se-count* 0 *sf-n* fn *sl-n* ln)
      (dotimes (i fn)
        (let ((st (wrap 16 (+ i 1)))
              (idx (+ (* mid +dr-fill-max+) i)))
          (declare (type u16 st) (type u32 idx))
          (let ((kind (aref *dr-fkind* idx)))
            (declare (type u8 kind))
            (if (or (= kind 3) (= kind 4))
                (let ((mb (* idx 6))
                      (tb (* st 6)))
                  (declare (type u32 mb tb))
                  (setf (aref *sf-kind* st) (if (= kind 3) 6 7)
                        (aref *sf-color* st) 0
                        (aref *sf-bmp* st) (aref *dr-fbpx* idx)
                        (aref *sf-bw* st) (wrap 32 (aref *dr-fbw* idx))
                        (aref *sf-bh* st) (wrap 32 (aref *dr-fbh* idx))
                        (aref *sf-smooth* st) (aref *dr-fsmooth* idx))
                  (dotimes (k 6)
                    (setf (aref *sf-mat* (+ tb k))
                          (aref *dr-fmat* (+ mb k)))))
                (setf (aref *sf-kind* st) 0
                      (aref *sf-color* st) (draw-cx-color (aref *dr-fcol* idx) cx-base)
                      (aref *sf-bmp* st) 0
                      (aref *sf-bw* st) 0
                      (aref *sf-bh* st) 0
                      (aref *sf-smooth* st) 0)))))
      (dotimes (i ln)
        (let ((st (wrap 16 (+ i 1)))
              (idx (+ (* mid +dr-line-max+) i)))
          (declare (type u16 st) (type u32 idx))
          (setf (aref *sl-color* st) (draw-cx-color (aref *dr-lcol* idx) cx-base)
                (aref *sl-width* st) (aref *dr-lw* idx))))
      (let ((base (* mid +dr-edge-max+))
            (i 0))
        (declare (type u32 base i))
        (loop while (< i en) do
          (let ((x0 (aref *dr-x0* (+ base i)))
                (y0 (aref *dr-y0* (+ base i)))
                (x1 (aref *dr-x1* (+ base i)))
                (y1 (aref *dr-y1* (+ base i)))
                (f (aref *dr-ef* (+ base i)))
                (l (aref *dr-el* (+ base i))))
            (declare (type s32 x0 y0 x1 y1) (type u16 f l))
            (shape-pt x0 y0)
            (let ((sx0 *pt-x*) (sy0 *pt-y*))
              (declare (type s32 sx0 sy0))
              (shape-pt x1 y1)
              (let ((sx1 *pt-x*) (sy1 *pt-y*))
                (declare (type s32 sx1 sy1))
                (when (/= f 0) (se-push sx0 sy0 sx1 sy1 f 0))
                (when (/= l 0) (se-push sx0 sy0 sx1 sy1 0 l)))))
          (setq i (+ i 1))))
      (dotimes (i fn)
        (let ((st (wrap 16 (+ i 1))))
          (declare (type u16 st))
          (let ((kind (aref *sf-kind* st)))
            (declare (type u8 kind))
            (shape-fill st (aref *sf-color* st)
                        (if (or (= kind 6) (= kind 7)) 1 0)
                        cx-base))))
      (dotimes (i ln)
        (shape-line-draw (wrap 16 (+ i 1))))))
  nil)
