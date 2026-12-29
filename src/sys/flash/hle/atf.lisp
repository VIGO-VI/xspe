;;;; atf.lisp - AVM2 textures in Adobe's ATF files: the blocks of DXT1 and DXT5.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The file is that of [RUFFLE] render/src/atf.rs. A file with JPEG XR pictures or with packed blocks is
;;;; refused by name. The colours of a block are those of the BC1 and BC3 formats, which docs/texfmt.md names.

(in-package :sys.flash)

(declaim (type u32 *atf-at* *atf-end*))
(defparameter *atf-at* 0)                ; the next byte
(defparameter *atf-end* 0)               ; the byte after the file

(defun atf-number (n)
  "the next N bytes as a number, the highest first; 0 past the end"
  (declare (type u32 n))
  (let ((v 0))
    (declare (type u32 v))
    (dotimes (i n)
      (setq v (wrap 32 (ash v 8)))
      (when (< *atf-at* *atf-end*)
        (setq v (logior v (mem-read 8 *atf-at*)) *atf-at* (+ *atf-at* 1))))
    v))

(defun atf-565 (v)
  "the 16-bit colour V as #xFFRRGGBB"
  (declare (type u32 v))
  (logior #xFF000000 (ash (s3-widen (ash v -11) 5) 16) (ash (s3-widen (logand (ash v -5) 63) 6) 8)
          (s3-widen (logand v 31) 5)))

(defun atf-mix (a b wa wb)
  "the colour between A and B with the weights WA and WB; it is opaque"
  (declare (type u32 a b wa wb))
  (let ((n (+ wa wb)) (r #xFF))
    (declare (type u32 n r))
    (macrolet ((part (sh) `(setq r (logior (ash r 8)
                                           (floor (+ (* wa (logand (ash a ,sh) 255)) (* wb (logand (ash b ,sh) 255))
                                                     (ash n -1))
                                                  n)))))
      (part -16) (part -8) (part 0))
    r))

(defun atf-color (ea k three)
  "the colour of the texel K in the colour block at EA; THREE is 1 if a block may have three colours"
  (declare (type u32 ea k three))
  (let* ((c0 (mem-read 16 ea :le)) (c1 (mem-read 16 (+ ea 2) :le)) (a (atf-565 c0)) (b (atf-565 c1))
         (few (b2i (and (= three 1) (<= c0 c1)))))
    (declare (type u32 c0 c1 a b few))
    (case (logand (ash (mem-read 32 (+ ea 4) :le) (- (* 2 k))) 3)
      (0 a)
      (1 b)
      (2 (if (= few 1) (atf-mix a b 1 1) (atf-mix a b 2 1)))
      (otherwise (if (= few 1) 0 (atf-mix a b 1 2))))))

(defun atf-alpha (ea k)
  "the alpha of the texel K in the alpha block at EA"
  (declare (type u32 ea k))
  (let* ((a (mem-read 8 ea)) (b (mem-read 8 (+ ea 1))) (bit (* 3 k)) (i 0))
    (declare (type u32 a b bit i))
    (dotimes (j 3)
      (let ((q (+ bit j)))
        (declare (type u32 q))
        (setq i (logior i (ash (logand (ash (mem-read 8 (+ ea 2 (ash q -3))) (- (logand q 7))) 1) j)))))
    (cond ((= i 0) a)
          ((= i 1) b)
          ((> a b) (floor (+ (* (- 8 i) a) (* (- i 1) b) 3) 7))
          ((= i 6) 0)
          ((= i 7) 255)
          (t (floor (+ (* (- 6 i) a) (* (- i 1) b) 2) 5)))))

(defun atf-blocks (dst w h src alpha)
  "decode the blocks at SRC to the W by H texels at DST; ALPHA is 1 for DXT5"
  (declare (type u32 dst w h src alpha))
  (let ((step (if (= alpha 1) 16 8)) (across (ash (+ w 3) -2)))
    (declare (type u32 step across))
    (dotimes (y h)
      (dotimes (x w)
        (let* ((ea (+ src (* step (+ (* across (ash y -2)) (ash x -2))))) (k (+ (* 4 (logand y 3)) (logand x 3)))
               (c (if (= alpha 1)
                      (logior (logand (atf-color (+ ea 8) k 0) #xFFFFFF) (ash (atf-alpha ea k) 24))
                      (atf-color ea k 1))))
          (declare (type u32 ea k c))
          (mem-write 32 (+ dst (* 4 (+ (* y w) x))) c :le)))))
  nil)

(defun atf-upload (cpu x cube o off)
  "put the ATF file in the ByteArray O from OFF into the texture X -> 1, or 0"
  (declare (type isa.avm2:avm2 cpu) (type u32 x cube o off))
  (let ((d (hle-obj-get-int o (lit "d"))) (len (hle-obj-get-int o (lit "length"))) (old 1) (kind 0) (w 0) (h 0) (lvls 1) (n 0))
    (declare (type u32 d len old kind w h lvls n))
    (when (or (= d 0) (> off len) (< (- len off) 10))
      (g3-throw cpu (lit "EOFError") 2030 (lit "End of file was encountered."))
      (return-from atf-upload 0))
    (setq *atf-at* (+ d off) *atf-end* (+ d len))
    (when (/= (atf-number 3) #x415446)   ; "ATF"
      (g3-throw cpu (lit "Error") 3675 (lit "Texture format mismatch."))
      (return-from atf-upload 0))
    (when (= (mem-read 8 (+ *atf-at* 3)) 255)
      (setq old 0 *atf-at* (+ *atf-at* 5)))
    (atf-number (if (= old 1) 3 4))      ; the length of the file
    (setq kind (atf-number 1))
    (setq w (atf-number 1))
    (setq h (atf-number 1))
    (setq lvls (atf-number 1))           ; mipmap count
    (cond
      ((or (> w 12) (> h 12) (/= (ash 1 w) (tex3 x w)) (/= (ash 1 h) (tex3 x h)))
       (g3-throw cpu (lit "ArgumentError") 3679 (lit "Texture size does not match."))
       (return-from atf-upload 0))
      ((/= (ash kind -7) cube)
       (g3-throw cpu (lit "ArgumentError") 3675 (lit "Texture format mismatch."))
       (return-from atf-upload 0)))
    (setq w (tex3 x w) h (tex3 x h) kind (logand kind 127))
    (when (and (/= kind 3) (/= kind 5))
      (s3-gap 2 "ATF textures with JPEG XR or packed data")
      (return-from atf-upload 0))
    (let ((faces (if (= cube 1) 6 1))
          (need (* (ash (+ w 3) -2) (ash (+ h 3) -2) (if (= kind 5) 16 8)))
          (len-bytes (if (= old 1) 3 4))
          (face-bytes (* w h 4))
          (alpha (b2i (= kind 5))))
      (declare (type u32 faces need len-bytes face-bytes alpha))
      (dotimes (f faces)
        (setq n (atf-number len-bytes))
        (when (or (< n need) (> n (- *atf-end* *atf-at*)))
          (s3-gap 6 "ATF textures without DXT data")
          (return-from atf-upload 0))
        (atf-blocks (+ (tex3 x px) (* f face-bytes)) w h *atf-at* alpha)
        (setq *atf-at* (+ *atf-at* n))
        ;; skip any remaining mip levels for this face before reading the next cube face
        (when (> lvls 1)
          (dotimes (m (- lvls 1))
            (let ((mn (atf-number len-bytes)))
              (declare (type u32 mn))
              (when (> mn (- *atf-end* *atf-at*))
                (return-from atf-upload 1))
              (setq *atf-at* (+ *atf-at* mn)))))))
    1))
