;;;; bitmap.lisp - SWF bitmap characters: decode them once and draw them transformed.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; DefineBitsLossless and DefineBitsLossless2 (tags 20 and 36) hold zlib data
;;;; [SWF19]: 8-bit palette indices, RGB15 or RGB32 pixels, and for version 2 an
;;;; alpha byte in the palette or the pixel. DefineBits and DefineBitsJPEG2 (tags
;;;; 6 and 21) hold JPEG or PNG data, decoded through the lib media layer
;;;; (pure-Lisp or the build's backend) and PNG decoder (src/lib/png.lisp). The
;;;; picture is decoded into the current VM's guest heap the first time the
;;;; character is drawn, and drawn with the display matrix, sampling the nearest
;;;; source pixel.

(in-package :sys.flash)

(defun bitmap-rowbytes (w bpp)
  "a row of W pixels of BPP bytes, padded to a 4-byte boundary"
  (declare (type u32 w bpp))
  (logand (+ (* w bpp) 3) #xFFFFFFFC))

(defparameter *bitmap-dec-w* 0)
(defparameter *bitmap-dec-h* 0)

(defun bitmap-alloc (bytes)
  "allocate BYTES in the current VM's guest heap -> EA, or 0"
  (declare (type u32 bytes))
  (rt-alloc bytes))

(defparameter *bd-unpremul-factor*
  (make-array 256 :element-type '(unsigned-byte 32)
              :initial-contents '(
                0 16678912 8339456 5559638 4169728 3335783 2779819 2386603
                2086230 1855488 1667892 1518251 1391151 1285234 1193302 1111928
                1043895 981113 927744 879275 834621 795535 759126 726358
                695839 668183 642538 618737 596651 576171 555964 538706
                522104 506319 490557 477321 464038 451353 439544 428244
                417582 407500 397768 388535 379630 371117 363179 355235
                348050 340965 334052 327038 321269 315077 309159 303586
                298189 293092 287981 283080 278251 273892 269268 265179
                261087 256971 253160 249322 245508 242164 238575 235245
                231859 228848 225785 222712 219616 216827 213985 211432
                208835 206075 203750 201196 198895 196223 194301 191987
                189686 187636 185559 183426 181453 179444 177638 175855
                174054 171948 170489 168695 166889 165365 163519 162045
                160508 158970 157429 156150 154610 153081 151803 150511
                148986 147709 146420 145116 143868 142586 141545 140277
                139194 137957 136954 135676 134652 133621 132604 131577
                130552 129527 128508 127476 126451 125432 124670 123645
                122818 121847 121082 120060 119288 118263 117502 116720
                115967 115195 114424 113655 112893 112125 111356 110563
                109811 109048 108287 107766 107004 106236 105724 104953
                104434 103676 102904 102375 101879 101119 100604 99834
                99321 98813 98112 97533 97019 96509 95994 95486
                94713 94185 93689 93179 92667 92149 91643 91129
                90621 90068 89597 89342 88829 88318 87804 87294
                87034 86523 85994 85499 85245 84732 84222 83956
                83450 82937 82685 82173 81840 81405 80889 80638
                80127 79862 79354 79103 78590 78332 78077 77565
                77308 76795 76541 76284 75766 75518 75262 74748
                74493 74238 73691 73470 73214 72959 72447 72189
                71935 71671 71166 70911 70651 70399 70140 69886
                69615 69116 68861 68603 68350 68093 67839 67576
                67326 67070 66813 66556 66302 66046 65791 65408)))

(defun bd-premul-channel (c a)
  "truncating premultiply of channel C by alpha A -> 0..255"
  (declare (type u32 c a))
  (floor (* c a) 255))

(defun bd-premul-argb (color tr)
  "COLOR #xAARRGGBB premultiplied for transparency TR [RUFFLE]"
  (declare (type u32 color tr))
  (let* ((a (if (= tr 0) 255 (logand (ash color -24) #xFF)))
         (r (logand (ash color -16) #xFF))
         (g (logand (ash color -8) #xFF))
         (b (logand color #xFF))
         (pr (floor (+ (* r a) 127) 255))
         (pg (floor (+ (* g a) 127) 255))
         (pb (floor (+ (* b a) 127) 255)))
    (declare (type u32 a r g b pr pg pb))
    (logior (ash a 24) (ash pr 16) (ash pg 8) pb)))

(defun bd-unpremul-argb (color)
  "COLOR premultiplied #xAARRGGBB returned as straight ARGB using Flash's table [RUFFLE]"
  (declare (type u32 color))
  (let* ((a (logand (ash color -24) #xFF))
         (r (logand (ash color -16) #xFF))
         (g (logand (ash color -8) #xFF))
         (b (logand color #xFF))
         (f (aref *bd-unpremul-factor* a))
         (ur (logand (ash (+ (* r f) #x8000) -16) #xFF))
         (ug (logand (ash (+ (* g f) #x8000) -16) #xFF))
         (ub (logand (ash (+ (* b f) #x8000) -16) #xFF)))
    (declare (type u32 a r g b f ur ug ub))
    (logior (ash a 24) (ash ur 16) (ash ug 8) ub)))

(defun bd-blend-over-premul (dst src)
  "premultiplied SRC over DST, both #xAARRGGBB, with Flash's blend [RUFFLE]"
  (declare (type u32 dst src))
  (let* ((sa (logand (ash src -24) #xFF))
         (sr (logand (ash src -16) #xFF))
         (sg (logand (ash src -8) #xFF))
         (sb (logand src #xFF))
         (da (logand (ash dst -24) #xFF))
         (dr (logand (ash dst -16) #xFF))
         (dg (logand (ash dst -8) #xFF))
         (db (logand dst #xFF))
         (inv (- 256 sa)))
    (declare (type u32 sa sr sg sb da dr dg db inv))
    (logior (ash (logand (+ sa (ash (* da inv) -8)) #xFF) 24)
            (ash (logand (+ sr (ash (* dr inv) -8)) #xFF) 16)
            (ash (logand (+ sg (ash (* dg inv) -8)) #xFF) 8)
            (logand (+ sb (ash (* db inv) -8)) #xFF))))

(defun bd-straight-channel (c a)
  "recover a straight channel from premultiplied C with alpha A"
  (declare (type u32 c a))
  (if (= a 0)
      0
      (let ((v (floor (+ (* c 255) (ash a -1)) a)))
        (declare (type u32 v))
        (if (> v 255) 255 v))))

(defun bd-copy-alpha-color (src fa)
  "Ruffle copy-with-alpha intermediate premultiplied color from SRC and final alpha FA"
  (declare (type u32 src fa))
  (let* ((sa (logand (ash src -24) #xFF))
         (sr (logand (ash src -16) #xFF))
         (sg (logand (ash src -8) #xFF))
         (sb (logand src #xFF))
         (r (bd-straight-channel sr sa))
         (g (bd-straight-channel sg sa))
         (b (bd-straight-channel sb sa)))
    (declare (type u32 sa sr sg sb r g b))
    (bd-premul-argb (logior (ash fa 24) (ash r 16) (ash g 8) b) 1)))

(defun bd-premul-scale-alpha (color al)
  "scale every channel of premultiplied COLOR by 0..255 object alpha AL"
  (declare (type u32 color al))
  (if (= al 255)
      color
      (let ((a (logand (ash color -24) #xFF))
            (r (logand (ash color -16) #xFF))
            (g (logand (ash color -8) #xFF))
            (b (logand color #xFF)))
        (declare (type u32 a r g b))
        (logior (ash (bd-premul-channel a al) 24)
                (ash (bd-premul-channel r al) 16)
                (ash (bd-premul-channel g al) 8)
                (bd-premul-channel b al)))))

(defun bitmap-lossless (s)
  "decode the DefineBitsLossless(2) character in slot S -> its picture EA, or 0"
  (declare (type u32 s))
  (let* ((ea (aref *ch-ea* s))
         (len (aref *ch-len* s))
         (tt (aref *ch-type* s))
         (alpha2 (if (= tt swf-tag-define-bits-lossless2) 1 0))
         (fmt (mem-read 8 (+ ea 2)))
         (w (le16 (+ ea 3)))
         (h (le16 (+ ea 5)))
         (p (+ ea 7)))
    (declare (type u32 ea len tt alpha2 fmt w h p))
    (when (= (picture-p w h) 0)
      (return-from bitmap-lossless 0))
    (let ((ncolors 0))
      (declare (type u32 ncolors))
      (when (= fmt 3)
        (setq ncolors (mem-read 8 p) p (+ p 1)))
      (let* ((bpp (cond ((= fmt 3) 1) ((= fmt 4) 2) (t 4)))
             (row (bitmap-rowbytes w bpp))
             (pal (if (= fmt 3) (* (+ ncolors 1) (if (= alpha2 1) 4 3)) 0))
             (raw-size (+ (* row h) pal))
             (raw (bitmap-alloc (wrap 32 raw-size)))
             (pic (bitmap-alloc (wrap 32 (* w h 4)))))
        (declare (type u32 bpp row pal raw-size raw pic))
        (when (or (= raw 0) (= pic 0)) (return-from bitmap-lossless 0))
        (let ((r (zlib-inflate p (- len (- p ea)) raw raw-size)))
          (declare (type s64 r))
          (when (< r 0) (return-from bitmap-lossless 0)))
        ;; the palette comes before the indices ([SWF19] COLORMAPDATA)
        (let ((pbase raw))
          (declare (type u32 pbase))
          (dotimes (y h)
            (dotimes (x w)
              (let ((i (+ pal (* y row) (* x bpp)))
                    (o (+ pic (* 4 (+ (* y w) x)))))
                (declare (type u32 i o))
                (cond
                  ((= fmt 3)
                   (let ((ci (mem-read 8 (+ raw i))))
                     (declare (type u32 ci))
                     ;; an entry is R G B, or R G B A with the colour premultiplied
                     (let ((e (+ pbase (* ci (if (= alpha2 1) 4 3)))))
                       (declare (type u32 e))
                       ;; an index past the palette is transparent black, or black
                       (mem-write 32 o
                                  (if (> ci ncolors)
                                      (if (= alpha2 1) 0 #xFF000000)
                                      (logior (ash (if (= alpha2 1) (mem-read 8 (+ e 3)) 255) 24)
                                              (ash (mem-read 8 e) 16)
                                              (ash (mem-read 8 (+ e 1)) 8)
                                              (mem-read 8 (+ e 2))))))))
                  ((= fmt 4)
                   (let ((v (le16 (+ raw i))))
                     (declare (type u32 v))
                     (mem-write 32 o
                                (logior #xFF000000
                                        (ash (logand (ash v -10) #x1F) 19)
                                        (ash (logand (ash v -5) #x1F) 11)
                                        (ash (logand v #x1F) 3)))))
                  (t
                   ;; stored X (or A) R G B, one byte each
                   (let ((b0 (mem-read 8 (+ raw i)))
                         (b1 (mem-read 8 (+ raw i 1)))
                         (b2 (mem-read 8 (+ raw i 2)))
                         (b3 (mem-read 8 (+ raw i 3))))
                     (declare (type u32 b0 b1 b2 b3))
                     (mem-write 32 o (logior (ash (if (= alpha2 1) b0 255) 24)
                                             (ash b1 16) (ash b2 8) b3)))))))))
        (setf (aref *ch-w* s) (wrap 16 w)
              (aref *ch-h* s) (wrap 16 h)
              (aref *ch-data* s) pic)
        pic))))

(defun bitmap-rgba-to-pic (rgba w h)
  "convert the W x H RGBA bytes at RGBA into an ARGB guest picture -> EA, or 0"
  (declare (type u32 rgba w h))
  (let ((n (wrap 32 (* w h))))
    (declare (type u32 n))
    (when (= n 0) (return-from bitmap-rgba-to-pic 0))
    (let ((pic (bitmap-alloc (wrap 32 (* n 4)))))
      (declare (type u32 pic))
      (when (= pic 0) (return-from bitmap-rgba-to-pic 0))
      (let ((i 0))
        (declare (type u32 i))
        (loop while (< i n) do
          (let ((o (* i 4)))
            (declare (type u32 o))
            (let ((r (mem-read 8 (+ rgba o)))
                  (g (mem-read 8 (+ rgba o 1)))
                  (b (mem-read 8 (+ rgba o 2)))
                  (a (mem-read 8 (+ rgba o 3))))
              (declare (type u32 r g b a))
              (let ((pr (bd-premul-channel r a))
                    (pg (bd-premul-channel g a))
                    (pb (bd-premul-channel b a)))
                (declare (type u32 pr pg pb))
                (mem-write 32 (+ pic o)
                           (logior (ash a 24) (ash pr 16) (ash pg 8) pb)))))
          (setq i (+ i 1))))
      pic)))

(defun bitmap-jpeg-pic (src len)
  "decode a baseline or progressive JPEG at SRC/LEN through the media layer into an ARGB picture -> EA, or 0"
  (declare (type u32 src len))
  (when (or (< len 4)
            (/= (mem-read 8 src) #xFF) (/= (mem-read 8 (+ src 1)) #xD8))
    (return-from bitmap-jpeg-pic 0))
  (let ((hd (lib:host-media-open lib:media-jpeg)))
    (declare (type s32 hd))
    (when (< hd 0) (return-from bitmap-jpeg-pic 0))
    (let ((u (wrap 32 hd)))
      (declare (type u32 u))
      (let ((r (lib:host-media-input u src len)))
        (declare (type s32 r))
        (when (< r 0)
          (lib:host-media-close u)
          (return-from bitmap-jpeg-pic 0)))
      (let ((r (lib:host-media-decode u len)))
        (declare (type s32 r))
        (when (< r 1)
          (lib:host-media-close u)
          (return-from bitmap-jpeg-pic 0)))
      (let ((w (lib:host-media-width u))
            (h (lib:host-media-height u)))
        (declare (type u32 w h))
        (when (= (picture-p w h) 0)
          (lib:host-media-close u)
          (return-from bitmap-jpeg-pic 0))
        (let ((rgba (bitmap-alloc (wrap 32 (* w h 4)))))
          (declare (type u32 rgba))
          (when (= rgba 0)
            (lib:host-media-close u)
            (return-from bitmap-jpeg-pic 0))
          (let ((ir (lib:host-media-image u rgba (wrap 32 (* w 4))
                                          lib:media-pixel-rgba)))
            (declare (type s32 ir))
            (lib:host-media-close u)
            (when (/= ir 0)
              (return-from bitmap-jpeg-pic 0)))
          (setq *bitmap-dec-w* w *bitmap-dec-h* h)
          (bitmap-rgba-to-pic rgba w h))))))

(defun bitmap-png-pic (src len)
  "decode a PNG at SRC/LEN into an ARGB picture -> EA, or 0"
  (declare (type u32 src len))
  (when (or (< len 24)
            (/= (mem-read 8 src) 137) (/= (mem-read 8 (+ src 1)) 80)
            (/= (mem-read 8 (+ src 2)) 78) (/= (mem-read 8 (+ src 3)) 71)
            (/= (mem-read 8 (+ src 4)) 13) (/= (mem-read 8 (+ src 5)) 10)
            (/= (mem-read 8 (+ src 6)) 26) (/= (mem-read 8 (+ src 7)) 10))
    (return-from bitmap-png-pic 0))
  (let ((r (lib:png-parse src len 0)))
    (declare (type s32 r))
    (when (/= r fmt-ok) (return-from bitmap-png-pic 0))
    (let ((w lib:*png-width*)
          (h lib:*png-height*)
          (isize lib:*png-idat-size*)
          (rsize (lib:png-raw-size)))
      (declare (type u32 w h isize rsize))
      (when (= (picture-p w h) 0)
        (return-from bitmap-png-pic 0))
      (let ((idat (bitmap-alloc (wrap 32 (if (< isize 1) 1 isize))))
            (raw (bitmap-alloc (wrap 32 (if (< rsize 1) 1 rsize))))
            (rgba (bitmap-alloc (wrap 32 (* w h 4)))))
        (declare (type u32 idat raw rgba))
        (when (or (= idat 0) (= raw 0) (= rgba 0))
          (return-from bitmap-png-pic 0))
        (let ((dr (lib:png-decode src len idat raw rgba (wrap 32 (* w 4))
                                  0 0 255 0)))
          (declare (type s32 dr))
          (when (/= dr fmt-ok) (return-from bitmap-png-pic 0)))
        (setq *bitmap-dec-w* w *bitmap-dec-h* h)
        (bitmap-rgba-to-pic rgba w h)))))

(defun bitmap-tag-p (tt)
  "1 if the tag TT defines a bitmap character"
  (declare (type u16 tt))
  (b2i (or (= tt swf-tag-define-bits) (= tt swf-tag-define-bits-jpeg2)
           (= tt swf-tag-define-bits-jpeg3) (= tt swf-tag-define-bits-jpeg4)
           (= tt swf-tag-define-bits-lossless) (= tt swf-tag-define-bits-lossless2))))

(defun bitmap-jpeg-join (out n from len)
  "append the JPEG segments of the LEN bytes at FROM to the N bytes at OUT -> the new length.
   An SOI or EOI marker before the scan goes away: the tables of a SWF are a stream of their own,
   and old files start with an EOI [SWF19]"
  (declare (type u32 out n from len))
  (let ((p 0))
    (declare (type u32 p))
    (loop
      (when (>= (+ p 1) len) (return n))
      (let ((m (if (= (mem-read 8 (+ from p)) #xFF) (mem-read 8 (+ from p 1)) 0)) (size 0))
        (declare (type u32 m size))
        (cond ((or (= m 0) (= m #xFF)) (setq p (+ p 1)))
              ((<= #xD0 m #xD9) (setq p (+ p 2)))
              (t (setq size (if (or (= m #xDA) (> (+ p 4) len))
                                (- len p)
                                (min (- len p) (+ 2 (mem-read 16 (+ from p 2))))))
                 (dotimes (i size) (mem-write 8 (+ out n i) (mem-read 8 (+ from p i))))
                 (setq n (+ n size) p (+ p size))))))))

(defun bitmap-jpeg-alpha (pic from len)
  "give the picture PIC, *BITMAP-DEC-W* x *BITMAP-DEC-H*, the zlib alpha channel of LEN bytes at FROM"
  (declare (type u32 pic from len))
  (let* ((n (* *bitmap-dec-w* *bitmap-dec-h*)) (al (bitmap-alloc n)))
    (declare (type u32 n al))
    (when (or (= al 0) (/= (zlib-inflate from len al n) n)) (return-from bitmap-jpeg-alpha nil))
    (dotimes (i n)
      (let* ((o (+ pic (* 4 i))) (c (mem-read 32 o)) (a (mem-read 8 (+ al i))))
        (declare (type u32 o c a))
        ;; the colours are premultiplied, and the player clamps those that are not [RUFFLE]
        (mem-write 32 o (logior (ash a 24)
                                (ash (min a (logand (ash c -16) 255)) 16)
                                (ash (min a (logand (ash c -8) 255)) 8)
                                (min a (logand c 255)))))))
  nil)

(defun bitmap-jpeg (s)
  "decode the DefineBits or DefineBitsJPEG2, 3 or 4 character in slot S -> its picture EA, or 0"
  (declare (type u32 s))
  (let* ((ea (aref *ch-ea* s)) (len (aref *ch-len* s)) (tt (aref *ch-type* s)) (d (aref *ch-dict* s))
         (head (cond ((= tt swf-tag-define-bits-jpeg3) 6) ((= tt swf-tag-define-bits-jpeg4) 8) (t 2)))
         (tables (if (= tt swf-tag-define-bits) (aref *ld-jt-len* d) 0)) (size 0) (from (+ ea head)) (pic 0))
    (declare (type u32 ea len tt d head tables size from pic))
    (when (< len (+ head 8)) (return-from bitmap-jpeg 0))
    (setq size (- len head))
    (when (> head 2) (setq size (min size (le32 (+ ea 2)))))
    (when (< size 8) (return-from bitmap-jpeg 0))
    (cond ((= (mem-read 8 from) #xFF)
           (let ((buf (bitmap-alloc (+ 2 tables size))) (n 2))
             (declare (type u32 buf n))
             (when (= buf 0) (return-from bitmap-jpeg 0))
             (mem-write 16 buf #xFFD8)
             (when (> tables 0) (setq n (bitmap-jpeg-join buf n (aref *ld-jt-ea* d) tables)))
             (setq n (bitmap-jpeg-join buf n from size)
                   pic (bitmap-jpeg-pic buf n))
             (when (and (/= pic 0) (> head 2) (> (- len head) size))
               (bitmap-jpeg-alpha pic (+ from size) (- len head size)))))
          ((and (= (mem-read 8 from) 137) (= (mem-read 8 (+ from 1)) 80))
           (setq pic (bitmap-png-pic from size))))
    (when (/= pic 0)
      (setf (aref *ch-data* s) pic
            (aref *ch-w* s) (wrap 16 *bitmap-dec-w*)
            (aref *ch-h* s) (wrap 16 *bitmap-dec-h*)))
    pic))

(defun bitmap-decode (s)
  "the picture of bitmap character slot S, decoded once -> EA, or 0"
  (declare (type u32 s))
  (let ((have (aref *ch-data* s)))
    (declare (type u32 have))
    (if (/= have 0)
        have
        (let ((tt (aref *ch-type* s)))
          (declare (type u16 tt))
          (cond ((or (= tt swf-tag-define-bits-lossless)
                     (= tt swf-tag-define-bits-lossless2))
                 (bitmap-lossless s))
                ((= (bitmap-tag-p tt) 1) (bitmap-jpeg s))
                (t 0))))))

(defun shape-cx-word (color cx-base)
  "COLOR (#XAARRGGBB) after the CXFORM at CX-BASE"
  (declare (type u32 color cx-base))
  (if (= cx-base #xFFFFFFFF)
      color
      (let ((r (sext 32 (logand (ash color -16) #xFF)))
            (g (sext 32 (logand (ash color -8) #xFF)))
            (b (sext 32 (logand color #xFF)))
            (a (sext 32 (ash color -24))))
        (declare (type s32 r g b a))
        (let ((rm (sext 32 (aref *dl* (+ cx-base 0))))
              (gm (sext 32 (aref *dl* (+ cx-base 1))))
              (bm (sext 32 (aref *dl* (+ cx-base 2))))
              (am (sext 32 (aref *dl* (+ cx-base 3))))
              (ra (sext 32 (aref *dl* (+ cx-base 4))))
              (ga (sext 32 (aref *dl* (+ cx-base 5))))
              (ba (sext 32 (aref *dl* (+ cx-base 6))))
              (aa (sext 32 (aref *dl* (+ cx-base 7)))))
          (declare (type s32 rm gm bm am ra ga ba aa))
          (setq r (clamp255 (+ (ash (* r rm) -8) ra))
                g (clamp255 (+ (ash (* g gm) -8) ga))
                b (clamp255 (+ (ash (* b bm) -8) ba))
                a (clamp255 (+ (ash (* a am) -8) aa)))
          (logior (ash a 24) (ash r 16) (ash g 8) b)))))

(defun bitmap-cx-word (color cx-base)
  "premultiplied bitmap COLOR (#XAARRGGBB) after the CXFORM at CX-BASE"
  (declare (type u32 color cx-base))
  (when (= cx-base #xFFFFFFFF)
    (return-from bitmap-cx-word color))
  (when (and (= (sext 32 (aref *dl* (+ cx-base 0))) 256)
             (= (sext 32 (aref *dl* (+ cx-base 1))) 256)
             (= (sext 32 (aref *dl* (+ cx-base 2))) 256)
             (= (sext 32 (aref *dl* (+ cx-base 3))) 256)
             (= (sext 32 (aref *dl* (+ cx-base 4))) 0)
             (= (sext 32 (aref *dl* (+ cx-base 5))) 0)
             (= (sext 32 (aref *dl* (+ cx-base 6))) 0)
             (= (sext 32 (aref *dl* (+ cx-base 7))) 0))
    (return-from bitmap-cx-word color))
  (bd-premul-argb (shape-cx-word (bd-unpremul-argb color) cx-base) 1))

(defun bitmap-draw-pic (pic bw bh cx-base)
  "draw the ARGB picture PIC of BW x BH pixels through the current matrix"
  (declare (type u32 pic bw bh cx-base))
  (when (= pic 0) (return-from bitmap-draw-pic nil))
  (when (or (= bw 0) (= bh 0)) (return-from bitmap-draw-pic nil))
  (when (= *v2d-mode* 1)
    (shape-pt 0 0)
    (let ((x0 *pt-x*) (y0 *pt-y*))
      (declare (type s32 x0 y0))
      (shape-pt (wrap 32 (* bw 20)) 0)
      (let ((x1 *pt-x*) (y1 *pt-y*))
        (declare (type s32 x1 y1))
        (shape-pt (wrap 32 (* bw 20)) (wrap 32 (* bh 20)))
        (let ((x2 *pt-x*) (y2 *pt-y*))
          (declare (type s32 x2 y2))
          (shape-pt 0 (wrap 32 (* bh 20)))
          (let* ((x3 *pt-x*) (y3 *pt-y*)
                 (pa (fdiv :f64 :rne (int-to-f :f64 :rne (sext 32 (aref *mx-stack* (+ *mx-base* 0)))) (fconst :f64 65536.0)))
                 (pb (fdiv :f64 :rne (int-to-f :f64 :rne (sext 32 (aref *mx-stack* (+ *mx-base* 1)))) (fconst :f64 65536.0)))
                 (pc (fdiv :f64 :rne (int-to-f :f64 :rne (sext 32 (aref *mx-stack* (+ *mx-base* 2)))) (fconst :f64 65536.0)))
                 (pd (fdiv :f64 :rne (int-to-f :f64 :rne (sext 32 (aref *mx-stack* (+ *mx-base* 3)))) (fconst :f64 65536.0)))
                 (tx (fdiv :f64 :rne (int-to-f :f64 :rne (sext 32 (aref *mx-stack* (+ *mx-base* 4)))) (fconst :f64 20.0)))
                 (ty (fdiv :f64 :rne (int-to-f :f64 :rne (sext 32 (aref *mx-stack* (+ *mx-base* 5)))) (fconst :f64 20.0)))
                 (det (fsub :f64 :rne (fmul :f64 :rne pa pd) (fmul :f64 :rne pc pb))))
            (declare (type s32 x3 y3) (type u64 pa pb pc pd tx ty det))
            (when (= (feq :f64 det (fconst :f64 0.0)) 1)
              (return-from bitmap-draw-pic nil))
            (when (/= *clip-mode* 0)
              (let ((start *v2d-nedge*) (cnt 0))
                (declare (type u32 start cnt))
                (when (/= y0 y1) (if (= (v2d-edge (ash x0 -8) (ash y0 -8) (ash x1 -8) (ash y1 -8)) 1) (setq cnt (+ cnt 1) *v2d-nedge* (+ *v2d-nedge* 1)) (setq *v2d-mode* 2 *v2d-why* 6)))
                (when (/= y1 y2) (if (= (v2d-edge (ash x1 -8) (ash y1 -8) (ash x2 -8) (ash y2 -8)) 1) (setq cnt (+ cnt 1) *v2d-nedge* (+ *v2d-nedge* 1)) (setq *v2d-mode* 2 *v2d-why* 6)))
                (when (/= y2 y3) (if (= (v2d-edge (ash x2 -8) (ash y2 -8) (ash x3 -8) (ash y3 -8)) 1) (setq cnt (+ cnt 1) *v2d-nedge* (+ *v2d-nedge* 1)) (setq *v2d-mode* 2 *v2d-why* 6)))
                (when (/= y3 y0) (if (= (v2d-edge (ash x3 -8) (ash y3 -8) (ash x0 -8) (ash y0 -8)) 1) (setq cnt (+ cnt 1) *v2d-nedge* (+ *v2d-nedge* 1)) (setq *v2d-mode* 2 *v2d-why* 6)))
                (when (and (= *v2d-mode* 1) (> cnt 0))
                  (when (= (v2d-layer-fill start cnt 0 (ash 2 5)) 0)
                    (setq *v2d-mode* 2 *v2d-why* 7))))
              (return-from bitmap-draw-pic nil))
            (let* ((ia (fdiv :f64 :rne pd det))
                   (ib (fdiv :f64 :rne (fneg :f64 pb) det))
                   (ic (fdiv :f64 :rne (fneg :f64 pc) det))
                   (id (fdiv :f64 :rne pa det))
                   (ie (fneg :f64 (fadd :f64 :rne (fmul :f64 :rne ia tx) (fmul :f64 :rne ic ty))))
                   (iff (fneg :f64 (fadd :f64 :rne (fmul :f64 :rne ib tx) (fmul :f64 :rne id ty))))
                   (fi (v2d-bmp-fill
                        (fcvt :f32 :f64 :rne ia)
                        (fcvt :f32 :f64 :rne ib)
                        (fcvt :f32 :f64 :rne ic)
                        (fcvt :f32 :f64 :rne id)
                        (fcvt :f32 :f64 :rne ie)
                        (fcvt :f32 :f64 :rne iff)
                        pic bw bh 0)))
              (declare (type u64 ia ib ic id ie iff) (type u32 fi))
              (if (= fi #xFFFFFFFF)
                  (setq *v2d-mode* 2 *v2d-why* 1)
                  (let ((start *v2d-nedge*) (cnt 0))
                    (declare (type u32 start cnt))
                    (when (/= y0 y1) (if (= (v2d-edge (ash x0 -8) (ash y0 -8) (ash x1 -8) (ash y1 -8)) 1) (setq cnt (+ cnt 1) *v2d-nedge* (+ *v2d-nedge* 1)) (setq *v2d-mode* 2 *v2d-why* 6)))
                    (when (/= y1 y2) (if (= (v2d-edge (ash x1 -8) (ash y1 -8) (ash x2 -8) (ash y2 -8)) 1) (setq cnt (+ cnt 1) *v2d-nedge* (+ *v2d-nedge* 1)) (setq *v2d-mode* 2 *v2d-why* 6)))
                    (when (/= y2 y3) (if (= (v2d-edge (ash x2 -8) (ash y2 -8) (ash x3 -8) (ash y3 -8)) 1) (setq cnt (+ cnt 1) *v2d-nedge* (+ *v2d-nedge* 1)) (setq *v2d-mode* 2 *v2d-why* 6)))
                    (when (/= y3 y0) (if (= (v2d-edge (ash x3 -8) (ash y3 -8) (ash x0 -8) (ash y0 -8)) 1) (setq cnt (+ cnt 1) *v2d-nedge* (+ *v2d-nedge* 1)) (setq *v2d-mode* 2 *v2d-why* 6)))
                    (when (and (= *v2d-mode* 1) (> cnt 0))
                      (when (= (v2d-layer-fill start cnt fi (ash 3 1)) 0)
                        (setq *v2d-mode* 2 *v2d-why* 7))))))))))
    (return-from bitmap-draw-pic nil))
      ;; the picture's corners, in 16.16 pixels
      (shape-pt 0 0)
      (let ((x0 *pt-x*) (y0 *pt-y*))
        (declare (type s32 x0 y0))
        (shape-pt (wrap 32 (* bw 20)) 0)
        (let ((x1 *pt-x*) (y1 *pt-y*))
          (declare (type s32 x1 y1))
          (shape-pt (wrap 32 (* bw 20)) (wrap 32 (* bh 20)))
          (let ((x2 *pt-x*) (y2 *pt-y*))
            (declare (type s32 x2 y2))
            (shape-pt 0 (wrap 32 (* bh 20)))
            (let ((x3 *pt-x*) (y3 *pt-y*))
              (declare (type s32 x3 y3))
              (let ((minx x0) (maxx x0) (miny y0) (maxy y0))
                (declare (type s32 minx maxx miny maxy))
                (when (< x1 minx) (setq minx x1)) (when (> x1 maxx) (setq maxx x1))
                (when (< x2 minx) (setq minx x2)) (when (> x2 maxx) (setq maxx x2))
                (when (< x3 minx) (setq minx x3)) (when (> x3 maxx) (setq maxx x3))
                (when (< y1 miny) (setq miny y1)) (when (> y1 maxy) (setq maxy y1))
                (when (< y2 miny) (setq miny y2)) (when (> y2 maxy) (setq maxy y2))
                (when (< y3 miny) (setq miny y3)) (when (> y3 maxy) (setq maxy y3))
                (let ((pa (sext 32 (aref *mx-stack* (+ *mx-base* 0))))
                      (pb (sext 32 (aref *mx-stack* (+ *mx-base* 1))))
                      (pc (sext 32 (aref *mx-stack* (+ *mx-base* 2))))
                      (pd (sext 32 (aref *mx-stack* (+ *mx-base* 3))))
                      (ptx (sext 32 (aref *mx-stack* (+ *mx-base* 4))))
                      (pty (sext 32 (aref *mx-stack* (+ *mx-base* 5)))))
                  (declare (type s32 pa pb pc pd ptx pty))
                  (let ((det (fsub :f64 :rne
                                   (fmul :f64 :rne (int-to-f :f64 :rne pa)
                                         (int-to-f :f64 :rne pd))
                                   (fmul :f64 :rne (int-to-f :f64 :rne pb)
                                         (int-to-f :f64 :rne pc)))))
                    (declare (type u64 det))
                    (when (= (feq :f64 det (fconst :f64 0.0)) 1)
                      (return-from bitmap-draw-pic nil))
                    (let ((xa (if (> minx 0) (ash minx -16) 0))
                          (xb (ash (+ maxx 65535) -16))
                          (ya (if (> miny 0) (ash miny -16) 0))
                          (yb (ash (+ maxy 65535) -16)))
                      (declare (type s32 xa xb ya yb))
                      (when (> xb (sext 32 *fb-w*)) (setq xb (sext 32 *fb-w*)))
                      (when (> yb (sext 32 *fb-h*)) (setq yb (sext 32 *fb-h*)))
                      (let ((yy ya))
                        (declare (type s32 yy))
                        (loop while (< yy yb) do
                              (let ((xx xa))
                                (declare (type s32 xx))
                                (loop while (< xx xb) do
                                      ;; the destination pixel centre back to the source
                                      (let* ((X (fmul :f64 :rne (int-to-f :f64 :rne (+ (* xx 20) 10))
                                                      (fconst :f64 65536.0)))
                                             (Y (fmul :f64 :rne (int-to-f :f64 :rne (+ (* yy 20) 10))
                                                      (fconst :f64 65536.0)))
                                             (u (fsub :f64 :rne X (fmul :f64 :rne (int-to-f :f64 :rne ptx) (fconst :f64 65536.0))))
                                             (v (fsub :f64 :rne Y (fmul :f64 :rne (int-to-f :f64 :rne pty) (fconst :f64 65536.0))))
                                             (sx (fdiv :f64 :rne
                                                       (fsub :f64 :rne
                                                             (fmul :f64 :rne (int-to-f :f64 :rne pd) u)
                                                             (fmul :f64 :rne (int-to-f :f64 :rne pc) v))
                                                       det))
                                             (sy (fdiv :f64 :rne
                                                       (fsub :f64 :rne
                                                             (fmul :f64 :rne (int-to-f :f64 :rne pa) v)
                                                             (fmul :f64 :rne (int-to-f :f64 :rne pb) u))
                                                       det)))
                                        (declare (type u64 sx sy))
                                        ;; twips -> source pixel
                                        (let ((bx (fcvt-to-int :f64 :rtz (fdiv :f64 :rne sx (fconst :f64 20.0)) -2147483648 2147483647))
                                              (by (fcvt-to-int :f64 :rtz (fdiv :f64 :rne sy (fconst :f64 20.0)) -2147483648 2147483647)))
                                          (declare (type s32 bx by))
                                          (when (and (>= bx 0) (>= by 0) (< bx (sext 32 bw)) (< by (sext 32 bh)))
                                            (let ((col (mem-read 32 (+ pic (* 4 (+ (* by (sext 32 bw)) bx))))))
                                              (declare (type u32 col))
                                              (fb-put-premul (wrap 32 yy) (wrap 32 xx)
                                                             (bitmap-cx-word col cx-base))))))
                                      (setq xx (+ xx 1)))
                              (setq yy (+ yy 1))))))))))))))

(defun bitmap-draw (s cx-base)
  "draw bitmap character slot S through the current matrix"
  (declare (type u32 s cx-base))
  (let ((pic (bitmap-decode s))
        (bw (wrap 32 (aref *ch-w* s)))
        (bh (wrap 32 (aref *ch-h* s))))
    (declare (type u32 pic bw bh))
    (bitmap-draw-pic pic bw bh cx-base)))

;;; BitmapData pixel helpers: pictures are premultiplied guest words in machine
;;; byte order, #xAARRGGBB, as decoded by bitmap-lossless and bitmap-jpeg.

(defun bitmap-argb-fill (px w h x y rw rh color)
  "fill rectangle X,Y,RW,RH of W x H ARGB pixels PX in COLOR"
  (declare (type u32 px w h color) (type s32 x y rw rh))
  (when (or (= px 0) (= w 0) (= h 0) (<= rw 0) (<= rh 0))
    (return-from bitmap-argb-fill nil))
  (when (< x -4096) (setq x -4096))
  (when (> x 8192) (setq x 8192))
  (when (< y -4096) (setq y -4096))
  (when (> y 8192) (setq y 8192))
  (when (> rw 8192) (setq rw 8192))
  (when (> rh 8192) (setq rh 8192))
  (let ((x0 x) (y0 y) (x1 (+ x rw)) (y1 (+ y rh)))
    (declare (type s32 x0 y0 x1 y1))
    (when (< x0 0) (setq x0 0))
    (when (< y0 0) (setq y0 0))
    (when (> x1 (sext 32 w)) (setq x1 (sext 32 w)))
    (when (> y1 (sext 32 h)) (setq y1 (sext 32 h)))
    (when (and (> x1 x0) (> y1 y0))
      (let ((yy y0))
        (declare (type s32 yy))
        (loop while (< yy y1) do
          (let ((xx x0))
            (declare (type s32 xx))
            (loop while (< xx x1) do
              (mem-write 32 (+ px (* 4 (+ (* yy (sext 32 w)) xx))) color)
              (setq xx (+ xx 1))))
          (setq yy (+ yy 1))))))
  nil)

(defun bitmap-argb-get (px w h x y)
  "the ARGB pixel at X, Y of W x H pixels PX -> u32 or 0"
  (declare (type u32 px w h) (type s32 x y))
  (if (and (/= px 0) (>= x 0) (< x (sext 32 w)) (>= y 0) (< y (sext 32 h)))
      (mem-read 32 (+ px (* 4 (+ (* y (sext 32 w)) x))))
      0))

(defun bitmap-argb-set (px w h x y color)
  "set the ARGB pixel at X, Y of W x H pixels PX to COLOR -> 1 or 0"
  (declare (type u32 px w h color) (type s32 x y))
  (if (and (/= px 0) (>= x 0) (< x (sext 32 w)) (>= y 0) (< y (sext 32 h)))
      (progn
        (mem-write 32 (+ px (* 4 (+ (* y (sext 32 w)) x))) color)
        1)
      0))

(defun bitmap-argb-copy (dst src n)
  "copy N ARGB pixels from SRC to DST -> 1 or 0"
  (declare (type u32 dst src n))
  (when (or (= dst 0) (= src 0)) (return-from bitmap-argb-copy 0))
  (let ((i 0))
    (declare (type u32 i))
    (loop while (< i n) do
      (mem-write 32 (+ dst (* i 4)) (mem-read 32 (+ src (* i 4))))
      (setq i (+ i 1))))
  1)
