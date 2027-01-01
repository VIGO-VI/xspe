;;;; bdbits.lisp - AVM2 BitmapData: its pixels as a ByteArray or a Vector, and back, and the
;;;; Perlin turbulence core of its perlinNoise.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The rules are those of [RUFFLE] core/src/bitmap/operations.rs. A pixel has the form #xAARRGGBB with the
;;;; colour not multiplied by the alpha.

(in-package :sys.flash)

(declaim (type u32 *bits-x* *bits-y* *bits-x1* *bits-y1*))
(defparameter *bits-x* 0)                ; the part of the BitmapData that a call is about
(defparameter *bits-y* 0)
(defparameter *bits-x1* 0)
(defparameter *bits-y1* 0)

(defun bits-area (o r)
  "find the part of the BitmapData O in the Rectangle R -> its pixels"
  (declare (type u32 o r))
  (let ((x (hle-mtx-getf r *hle-x-str* 0)) (y (hle-mtx-getf r *hle-y-str* 0))
        (w (hle-obj-get-int o *hle-bw-str*)) (h (hle-obj-get-int o *hle-bh-str*)))
    (declare (type u64 x y) (type u32 w h))
    (macrolet ((edge (v n) `(wrap 32 (fcvt-to-int :f64 :rne ,v 0 ,n))))
      (setq *bits-x* (edge x (sext 32 w)) *bits-y* (edge y (sext 32 h))
            *bits-x1* (edge (f64e (+ x (hle-mtx-getf r *hle-bw-str* 0))) (sext 32 w))
            *bits-y1* (edge (f64e (+ y (hle-mtx-getf r *hle-bh-str* 0))) (sext 32 h)))
      (when (< *bits-x1* *bits-x*) (setq *bits-x1* *bits-x*))
      (when (< *bits-y1* *bits-y*) (setq *bits-y1* *bits-y*))
      (* (- *bits-x1* *bits-x*) (- *bits-y1* *bits-y*)))))

(defmacro do-bd-bits ((p i o) &body body)
  "BODY for each pixel of the part: P is its address, I its number"
  `(let ((base (hle-obj-get-int ,o *hle-bd-px-str*)) (across (hle-obj-get-int ,o *hle-bw-str*)) (,i 0))
     (declare (type u32 base across ,i))
     (loop for row of-type u32 from *bits-y* below *bits-y1* do
       (loop for col of-type u32 from *bits-x* below *bits-x1* do
         (let ((,p (+ base (* 4 (+ (* row across) col)))))
           (declare (type u32 ,p))
           ,@body)
         (setq ,i (+ ,i 1))))))

(defun bits-to-bytes (cpu o v)
  "write the pixels of the part at the position of the ByteArray V"
  (declare (type isa.avm2:avm2 cpu) (type u32 o v))
  (do-bd-bits (p i o) (hle-ba-write-value cpu v (bd-unpremul-argb (mem-read 32 p :le)) 4))
  nil)

(defun hle-bdbits-call (cpu tag val a nargs base)
  "the native method A of (TAG, VAL) -> 1 with the result in *RT-FIND-TAG* and *RT-FIND-VAL*, or 0"
  (declare (type isa.avm2:avm2 cpu) (type u8 tag) (type u64 val) (type u32 a nargs) (type u16 base))
  (let ((o (wrap 32 val)) (r 0) (v 0) (n 0) (clear 0)
        (op (cond ((= a (lit "getPixels")) 1) ((= a (lit "copyPixelsToByteArray")) 2) ((= a (lit "setPixels")) 3)
                  ((= a (lit "getVector")) 4) ((= a (lit "setVector")) 5) ((= a (lit "perlinNoise")) 6) (t 0))))
    (declare (type u32 o r v n clear op))
    (when (or (= op 0) (/= tag isa.avm2:+t-obj+) (= o 0) (/= (sys-child-of (avm2-obj-cls o) (api-class "BitmapData")) 1)
              (= (hle-obj-get-int o *hle-bd-px-str*) 0))
      (return-from hle-bdbits-call 0))
    (when (= op 6)
      (setq clear (if (= (hle-obj-find o *hle-bd-tr-str*) 1)
                      (isa.avm2:avm2-to-bool *rt-find-tag* *rt-find-val*)
                      1))
      (let ((bx (g3-num cpu base nargs 0))
            (by (g3-num cpu base nargs 1))
            (oct (g3-u32 cpu base nargs 2))
            (seed (sext 32 (g3-u32 cpu base nargs 3)))
            (stitch (if (>= nargs 5) (isa.avm2:avm2-to-bool (tag-at (+ base 5)) (val-at (+ base 5))) 0))
            (fractal (if (>= nargs 6) (isa.avm2:avm2-to-bool (tag-at (+ base 6)) (val-at (+ base 6))) 0))
            (chans (if (>= nargs 7) (g3-u32 cpu base nargs 6) 7))
            (gray (if (>= nargs 8) (isa.avm2:avm2-to-bool (tag-at (+ base 8)) (val-at (+ base 8))) 0))
            (offs (g3-obj cpu base nargs 8)))
        (declare (type u64 bx by) (type u32 oct stitch fractal chans gray offs) (type s64 seed))
        (bits-perlin o clear bx by oct seed stitch fractal chans gray offs))
      (g3-done)
      (return-from hle-bdbits-call 1))
    (setq r (g3-obj cpu base nargs 0) v (g3-obj cpu base nargs 1))
    (when (= r 0) (g3-null cpu (lit "rect")) (return-from hle-bdbits-call 1))
    (when (and (= v 0) (/= op 1) (/= op 4))
      (g3-null cpu (case op (2 (lit "data")) (3 (lit "inputByteArray")) (otherwise (lit "imputVector"))))
      (return-from hle-bdbits-call 1))
    (setq n (bits-area o r) clear (if (= (hle-obj-find o *hle-bd-tr-str*) 1)
                                      (isa.avm2:avm2-to-bool *rt-find-tag* *rt-find-val*)
                                      1))
    (case op
      (1 (setq v (avm2-make-instance cpu *hle-bytearray-class*))
         (when (/= v 0) (bits-to-bytes cpu o v))
         (g3-ret-obj v))
      (2 (bits-to-bytes cpu o v) (g3-done))
      (3 (let* ((pos (hle-obj-get-int v (lit "position"))) (len (hle-obj-get-int v (lit "length")))
                (d (hle-obj-get-int v (lit "d"))) (le (hle-ba-little-endian-p cpu v))
                (have (if (> pos len) 0 (- len pos))))
           (declare (type u32 pos len d le have))
           (do-bd-bits (p i o)
             (when (< (- have (* 4 (min i (ash have -2)))) 4)
               (g3-throw cpu (lit "EOFError") 2030 (lit "End of file was encountered."))
               (hle-obj-set-int cpu v (lit "position") (+ pos (* 4 i)))
               (return-from hle-bdbits-call 1))
             (let ((q (+ d pos (* 4 i))))
               (declare (type u32 q))
               (mem-write 32 p (bd-premul-argb (if (= le 1) (mem-read 32 q :le) (mem-read 32 q)) clear) :le)))
           (hle-obj-set-int cpu v (lit "position") (+ pos (* 4 n)))
           (g3-done)))
      (4 (setq v (g3-list cpu (api-class "uint") n))
         (when (/= v 0)
           (do-bd-bits (p i o)
             (isa.avm2:avm2-elem-set cpu v i isa.avm2:+t-uint+ (wrap 64 (bd-unpremul-argb (mem-read 32 p :le))))))
         (g3-ret-obj v))
      (otherwise
       (when (< (avm2-arr-len v) n)
         (g3-throw cpu (lit "RangeError") 2006 (lit "The supplied index is out of bounds."))
         (return-from hle-bdbits-call 1))
       (do-bd-bits (p i o)
         (isa.avm2:avm2-elem-get cpu v i)
         (mem-write 32 p (bd-premul-argb (isa.avm2:avm2-to-u32 isa.avm2:*avm2-res-tag* isa.avm2:*avm2-res-val*) clear)
                    :le))
       (g3-done)))))

;;; ---- the Perlin turbulence core ------------------------------------------------------------
;;;
;;; The tables and the formulas are those of [RUFFLE], its Turbulence: the Rust port of the
;;; SVG 1.1 feTurbulence reference implementation
;;; (https://www.w3.org/TR/SVG11/filters.html, element feTurbulence). A double moves as the
;;; f64 bits of a u64, as everywhere in this package. Stitching, the tile wrap of
;;; feTurbulence, is deferred to the wiring of perlinNoise.

(defconstant +bdturb-rand-m+ 2147483647)  ; the Park-Miller modulus, 2^31 - 1
(defconstant +bdturb-rand-a+ 16807)       ; the multiplier, 7^5
(defconstant +bdturb-rand-q+ 127773)      ; the modulus divided by the multiplier
(defconstant +bdturb-rand-r+ 2836)        ; the modulus mod the multiplier
(defconstant +bdturb-rand-m1+ 2147483646) ; the modulus less one, the top of the seed range
(defconstant +bdturb-b-size+ 256)         ; the lattice size
(defconstant +bdturb-tab+ 514)            ; the table size, the lattice and its two copies

(declaim (type (simple-array u32 (514)) *bdturb-sel*)
         (type (simple-array u64 (4112)) *bdturb-grad*)
         (type u32 *bdturb-ready*) (type s64 *bdturb-seed*))
(defparameter *bdturb-sel* (make-array +bdturb-tab+ :element-type 'u32 :initial-element 0))
(defparameter *bdturb-grad* (make-array (* 4 +bdturb-tab+ 2) :element-type 'u64 :initial-element 0))
(defparameter *bdturb-ready* 0)
(defparameter *bdturb-seed* 0)            ; the seed the tables hold, when *bdturb-ready* is 1

(defmacro bdturb-g (k i j)
  "component J of the gradient of the channel K at the lattice entry I"
  `(aref *bdturb-grad* (+ (* 1028 ,k) (* 2 ,i) ,j)))   ; 1028: 2 x 514, a channel's stride

(defun bdturb-random (seed)
  "the next value of the Park-Miller stream of SEED, 1 to RAND_M - 1"
  (declare (type s64 seed))
  (let ((r (- (* +bdturb-rand-a+ (rem seed +bdturb-rand-q+))
              (* +bdturb-rand-r+ (truncate seed +bdturb-rand-q+)))))
    (declare (type s64 r))
    (if (<= r 0) (+ r +bdturb-rand-m+) r)))

(defun bdturb-setup (seed)
  "SEED -> the first value of its stream, 1 to RAND_M - 1"
  (declare (type s64 seed))
  (let ((s seed))
    (declare (type s64 s))
    (when (<= s 0) (setq s (+ 1 (- 0 (rem s +bdturb-rand-m1+)))))
    (when (> s +bdturb-rand-m1+) (setq s +bdturb-rand-m1+))
    s))

(defun bdturb-init (seed)
  "build the gradient and lattice tables of SEED -> 1"
  (declare (type s64 seed))
  (let ((s (bdturb-setup seed)))
    (declare (type s64 s))
    (dotimes (k 4)
      (dotimes (i +bdturb-b-size+)
        (setf (aref *bdturb-sel* i) i)
        (let ((v0 0) (v1 0))
          (declare (type s64 v0 v1))
          (loop (setq s (bdturb-random s) v0 (- (rem s 512) 256))
                (setq s (bdturb-random s) v1 (- (rem s 512) 256))
                (when (/= (logior v0 v1) 0) (return)))
          (setf (bdturb-g k i 0) (f64e (/ (int-to-f :f64 :rne v0) 256.0))
                (bdturb-g k i 1) (f64e (/ (int-to-f :f64 :rne v1) 256.0)))
          (let ((l (f64e (sqrt (+ (* (bdturb-g k i 0) (bdturb-g k i 0))
                                  (* (bdturb-g k i 1) (bdturb-g k i 1)))))))
            (declare (type u64 l))
            (setf (bdturb-g k i 0) (f64e (/ (bdturb-g k i 0) l))
                  (bdturb-g k i 1) (f64e (/ (bdturb-g k i 1) l)))))))
    (let ((i 255))
      (declare (type u32 i))
      (loop while (> i 0) do
        (let ((k (aref *bdturb-sel* i)))
          (declare (type u32 k))
          (setq s (bdturb-random s))
          (let ((j (rem s 256)))
            (declare (type u32 j))
            (setf (aref *bdturb-sel* i) (aref *bdturb-sel* j)
                  (aref *bdturb-sel* j) k))
          (setq i (- i 1)))))
    (dotimes (i 258)                       ; B_SIZE + 2, the two copies of the head
      (setf (aref *bdturb-sel* (+ +bdturb-b-size+ i)) (aref *bdturb-sel* i))
      (dotimes (k 4)
        (setf (bdturb-g k (+ +bdturb-b-size+ i) 0) (bdturb-g k i 0)
              (bdturb-g k (+ +bdturb-b-size+ i) 1) (bdturb-g k i 1))))
    (setq *bdturb-seed* seed *bdturb-ready* 1)))

(defun bdturb-noise2 (channel x y stitch wrap-x wrap-y)
  "the Perlin noise of the point (X, Y) in f64 bits, for the channel CHANNEL (0 to 3) of
   the built tables -> its f64 bits. When STITCH is 1, lattice coordinates wrap modulo
   WRAP-X and WRAP-Y around PERLIN_N (4096) [SVG11 feTurbulence]."
  (declare (type u32 channel stitch) (type u64 x y) (type s64 wrap-x wrap-y))
  (let* ((tx (f64e (+ x 4096.0)))          ; + PERLIN_N
         (bx0 (fcvt-to-int :f64 :rtz tx -2147483648 2147483647))
         (bx1 (+ bx0 1))
         (rx0 (f64e (- tx (int-to-f :f64 :rne bx0))))
         (rx1 (f64e (- rx0 1.0)))
         (ty (f64e (+ y 4096.0)))
         (by0 (fcvt-to-int :f64 :rtz ty -2147483648 2147483647))
         (by1 (+ by0 1))
         (ry0 (f64e (- ty (int-to-f :f64 :rne by0))))
         (ry1 (f64e (- ry0 1.0))))
    (declare (type u64 tx ty rx0 rx1 ry0 ry1) (type s64 bx0 bx1 by0 by1))
    (when (and (= stitch 1) (> wrap-x 0))
      (let ((ox0 (rem (- bx0 4096) wrap-x))
            (ox1 (rem (- bx1 4096) wrap-x)))
        (declare (type s64 ox0 ox1))
        (when (< ox0 0) (setq ox0 (+ ox0 wrap-x)))
        (when (< ox1 0) (setq ox1 (+ ox1 wrap-x)))
        (setq bx0 (+ 4096 ox0) bx1 (+ 4096 ox1))))
    (when (and (= stitch 1) (> wrap-y 0))
      (let ((oy0 (rem (- by0 4096) wrap-y))
            (oy1 (rem (- by1 4096) wrap-y)))
        (declare (type s64 oy0 oy1))
        (when (< oy0 0) (setq oy0 (+ oy0 wrap-y)))
        (when (< oy1 0) (setq oy1 (+ oy1 wrap-y)))
        (setq by0 (+ 4096 oy0) by1 (+ 4096 oy1))))
    (let* ((mx0 (logand bx0 255)) (mx1 (logand bx1 255))
           (my0 (logand by0 255)) (my1 (logand by1 255))
           (i (aref *bdturb-sel* mx0)) (j (aref *bdturb-sel* mx1))
           (b00 (aref *bdturb-sel* (+ i my0))) (b10 (aref *bdturb-sel* (+ j my0)))
           (b01 (aref *bdturb-sel* (+ i my1))) (b11 (aref *bdturb-sel* (+ j my1)))
           (sx (f64e (* rx0 rx0 (- 3.0 (* 2.0 rx0)))))
           (sy (f64e (* ry0 ry0 (- 3.0 (* 2.0 ry0)))))
           (u (f64e (+ (* rx0 (bdturb-g channel b00 0)) (* ry0 (bdturb-g channel b00 1)))))
           (v (f64e (+ (* rx1 (bdturb-g channel b10 0)) (* ry0 (bdturb-g channel b10 1)))))
           (u2 (f64e (+ (* rx0 (bdturb-g channel b01 0)) (* ry1 (bdturb-g channel b01 1)))))
           (v2 (f64e (+ (* rx1 (bdturb-g channel b11 0)) (* ry1 (bdturb-g channel b11 1)))))
           (a (f64e (+ u (* sx (- v u)))))
           (b (f64e (+ u2 (* sx (- v2 u2))))))
      (declare (type u64 sx sy u v u2 v2 a b)
               (type u32 mx0 mx1 my0 my1 i j b00 b10 b01 b11))
      (f64e (+ a (* sy (- b a)))))))

(defun bdturb-stitch-freq (freq dim)
  "adjust base frequency FREQ (f64 bits) so an integer number of cells spans DIM pixels"
  (declare (type u64 freq dim))
  (if (or (fzero-p :f64 freq) (fzero-p :f64 dim) (fnan-p :f64 freq))
      (f64e 0.0)
      (let* ((p (f64e (* dim freq)))
             (lo (f64e (/ (fround-int :f64 :rdn p) dim)))
             (hi (f64e (/ (fround-int :f64 :rup p) dim))))
        (declare (type u64 p lo hi))
        (cond ((fzero-p :f64 lo) hi)
              ((fzero-p :f64 hi) lo)
              ((= (flt :f64 (f64e (/ freq lo)) (f64e (/ hi freq))) 1) lo)
              (t hi)))))

(defun bdturb (channel x y fx fy octaves seed stitch wrap-x wrap-y fractal offsets)
  "the turbulence (FRACTAL 0) or the fractal sum (FRACTAL 1) of the Perlin core: the
   channel CHANNEL (0 to 3) at the point (X, Y) in f64 bits, FX and FY the base frequencies
   in f64 bits, OCTAVES the octave count, SEED the table seed, STITCH/WRAP-X/WRAP-Y the
   tile wrap parameters, and OFFSETS the AVM2 Array of the octave Points, or 0 -> the f64
   bits of the sum. The tables are built when they do not hold SEED."
  (declare (type u32 channel octaves stitch fractal offsets) (type s64 seed wrap-x wrap-y)
           (type u64 x y fx fy))
  (when (or (= *bdturb-ready* 0) (/= seed *bdturb-seed*)) (bdturb-init seed))
  (let ((cpu *rt-avm2*) (sum (f64e 0.0)) (ratio (f64e 1.0)) (wx wrap-x) (wy wrap-y) (o 0))
    (declare (type isa.avm2:avm2 cpu) (type u64 sum ratio) (type s64 wx wy) (type u32 o))
    (loop while (< o octaves) do
      (let ((ox 0) (oy 0))
        (declare (type u64 ox oy))
        (when (and (/= offsets 0) (< o (avm2-arr-len offsets)))
          (isa.avm2:avm2-elem-get cpu offsets o)
          (when (= isa.avm2:*avm2-res-tag* isa.avm2:+t-obj+)
            (let ((pt (wrap 32 isa.avm2:*avm2-res-val*)))
              (declare (type u32 pt))
              (setq ox (hle-mtx-getf pt (lit "x") 0)
                    oy (hle-mtx-getf pt (lit "y") 0)))))
        (let ((noise (bdturb-noise2 channel (f64e (* (+ x ox) fx ratio))
                                            (f64e (* (+ y oy) fy ratio))
                                            stitch wx wy)))
          (declare (type u64 noise))
          (setq sum (f64e (+ sum (/ (if (= fractal 1) noise (fabs :f64 noise)) ratio)))
                ratio (f64e (* ratio 2.0))
                wx (* wx 2)
                wy (* wy 2))))
      (setq o (+ o 1)))
    sum))

(defun bdturb-byte (v fractal)
  "map a Perlin turbulence sum V (f64 bits) to a channel byte 0..255"
  (declare (type u64 v) (type u32 fractal))
  (let ((s (if (= fractal 1)
               (f64e (/ (+ (* v 255.0) 255.0) 2.0))
               (f64e (* v 255.0)))))
    (declare (type u64 s))
    (wrap 32 (fcvt-to-int :f64 :rtz s 0 255))))

(defun bits-perlin (o clear bx by octaves seed stitch fractal chans gray offsets)
  "fill BitmapData O with Perlin noise from bdturb [RUFFLE]"
  (declare (type u32 o clear octaves stitch fractal chans gray offsets) (type s64 seed)
           (type u64 bx by))
  (let* ((base (hle-obj-get-int o *hle-bd-px-str*))
         (w (hle-obj-get-int o *hle-bw-str*))
         (h (hle-obj-get-int o *hle-bh-str*))
         (wf (int-to-f :f64 :rne w))
         (hf (int-to-f :f64 :rne h))
         (fx0 (if (or (fzero-p :f64 bx) (fnan-p :f64 bx)) (f64e 0.0) (f64e (/ 1.0 bx))))
         (fy0 (if (or (fzero-p :f64 by) (fnan-p :f64 by)) (f64e 0.0) (f64e (/ 1.0 by))))
         (fx (if (= stitch 1) (bdturb-stitch-freq fx0 wf) fx0))
         (fy (if (= stitch 1) (bdturb-stitch-freq fy0 hf) fy0))
         (wx (if (= stitch 1) (fcvt-to-int :f64 :rne (f64e (* wf fx)) -2147483648 2147483647) 0))
         (wy (if (= stitch 1) (fcvt-to-int :f64 :rne (f64e (* hf fy)) -2147483648 2147483647) 0))
         (rbit (logand chans 1))
         (gbit (logand chans 2))
         (bbit (logand chans 4))
         (abit (logand chans 8)))
    (declare (type u32 base w h rbit gbit bbit abit) (type u64 wf hf fx0 fy0 fx fy) (type s64 wx wy))
    (loop for row of-type u32 from 0 below h do
      (let ((py (int-to-f :f64 :rne row)))
        (declare (type u64 py))
        (loop for col of-type u32 from 0 below w do
          (let ((px (int-to-f :f64 :rne col))
                (rv 0) (gv 0) (bv 0) (av 255))
            (declare (type u64 px) (type u32 rv gv bv av))
            (if (= gray 1)
                (let ((g (bdturb-byte (bdturb 0 px py fx fy octaves seed stitch wx wy fractal offsets) fractal)))
                  (declare (type u32 g))
                  (when (/= rbit 0) (setq rv g))
                  (when (/= gbit 0) (setq gv g))
                  (when (/= bbit 0) (setq bv g)))
                (progn
                  (when (/= rbit 0)
                    (setq rv (bdturb-byte (bdturb 0 px py fx fy octaves seed stitch wx wy fractal offsets) fractal)))
                  (when (/= gbit 0)
                    (setq gv (bdturb-byte (bdturb 1 px py fx fy octaves seed stitch wx wy fractal offsets) fractal)))
                  (when (/= bbit 0)
                    (setq bv (bdturb-byte (bdturb 2 px py fx fy octaves seed stitch wx wy fractal offsets) fractal)))))
            (when (and (= clear 1) (/= abit 0))
              (setq av (bdturb-byte (bdturb 3 px py fx fy octaves seed stitch wx wy fractal offsets) fractal)))
            (let ((argb (logior (ash av 24) (ash rv 16) (ash gv 8) bv))
                  (p (+ base (* 4 (+ (* row w) col)))))
              (declare (type u32 argb p))
              (mem-write 32 p (bd-premul-argb argb clear) :le)))))))
  nil)
