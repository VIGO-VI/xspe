;;;; jpeg.lisp - JPEG's markers and table segments, as data ([T81] Annex B; JFIF's APP0, [JFIF]).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The interchange format of [T81] B.1-B.2 transcribed (syntax.lisp's vocabulary): the markers (B.1.1.3,
;;;; Table B.1), which of them begin a segment with a length (B.1.1.4), the frame header (B.2.2), the scan
;;;; header (B.2.3), the table and miscellaneous segments (B.2.4: DQT B.2.4.1, DHT B.2.4.2, DRI B.2.4.4) and
;;;; JFIF's APP0 ([JFIF] 1.02, "JPEG File Interchange Format"). Segments are byte-aligned, multi-byte values
;;;; big-endian (B.1.1.1). The entropy-coded segments between them (the scans: F.1.2 Huffman, F.1.4 arithmetic,
;;;; with RSTm markers and FF00h stuffing, B.1.1.5) are the derived decoder's (docs/media.md).

(in-package :lib)

(defmediaframing jpeg-markers
  :spec "[T81] B.1.1.3, B.1.1.4, Table B.1"
  :kind :markers :prefix #xFF                ; a marker: FFh (any number of fill FFh, B.1.1.2), then its code
  ;; the codes with no segment after them: TEM, RSTm, SOI, EOI (B.1.1.4)
  :standalone (#x01 #xD0 #xD1 #xD2 #xD3 #xD4 #xD5 #xD6 #xD7 #xD8 #xD9)
  ;; the rest begin a segment of a 16-bit length Lx that counts itself
  :length-bytes 2
  :names ((#xC0 "SOF0" "baseline DCT, Huffman") (#xC1 "SOF1" "extended sequential DCT, Huffman")
          (#xC2 "SOF2" "progressive DCT, Huffman") (#xC3 "SOF3" "lossless, Huffman")
          (#xC4 "DHT" "Huffman tables") (#xC5 "SOF5") (#xC6 "SOF6") (#xC7 "SOF7") (#xC8 "JPG")
          (#xC9 "SOF9" "extended sequential DCT, arithmetic") (#xCA "SOF10") (#xCB "SOF11")
          (#xCC "DAC" "arithmetic conditioning") (#xCD "SOF13") (#xCE "SOF14") (#xCF "SOF15")
          (#xD8 "SOI") (#xD9 "EOI") (#xDA "SOS") (#xDB "DQT") (#xDC "DNL") (#xDD "DRI") (#xDE "DHP")
          (#xDF "EXP") (#xE0 "APP0") (#xFE "COM"))
  :dispatch ((#xC0 jpeg-sof) (#xC1 jpeg-sof) (#xC2 jpeg-sof) (#xC3 jpeg-sof) (#xC5 jpeg-sof) (#xC6 jpeg-sof)
             (#xC7 jpeg-sof) (#xC9 jpeg-sof) (#xCA jpeg-sof) (#xCB jpeg-sof) (#xCD jpeg-sof) (#xCE jpeg-sof)
             (#xCF jpeg-sof) (#xC4 jpeg-dht) (#xDB jpeg-dqt) (#xDA jpeg-sos) (#xDD jpeg-dri) (#xE0 jpeg-app0))
  :stop #xDA)                                 ; the headers end at the first scan

;; the frame header: the picture's size and its components' sampling and quantisation tables (B.2.2)
(defmediasyntax jpeg-sof (:spec "[T81] B.2.2, Figure B.3" :root t :layer :bytes)
  (lf (u 16) :min 8)
  (p (u 8) :doc "sample precision: 8 or 12 for DCT, 2-16 lossless")
  (y (u 16) :doc "lines (0: a DNL segment gives them)")
  (x (u 16) :min 1 :doc "samples a line")
  (nf (u 8) :min 1 :max 4)
  (:check (= lf (+ 8 (* 3 nf))))
  (:repeat (i nf :max 4)
    (c (u 8) :doc "component identifier")
    (h (u 4) :min 1 :max 4)
    (v (u 4) :min 1 :max 4)
    (tq (u 8) :max 3)))

;; the scan header: its components' Huffman tables and the spectral selection (B.2.3)
(defmediasyntax jpeg-sos (:spec "[T81] B.2.3, Figure B.4" :root t :layer :bytes)
  (ls (u 16))
  (ns (u 8) :min 1 :max 4)
  (:check (= ls (+ 6 (* 2 ns))))
  (:repeat (j ns :max 4)
    (cs (u 8))
    (td (u 4) :max 3)
    (ta (u 4) :max 3))
  (ss (u 8) :max 63)
  (se (u 8) :max 63)
  (ah (u 4))
  (al (u 4)))

;; quantisation tables, as many as the segment holds (B.2.4.1)
(defmediasyntax jpeg-dqt (:spec "[T81] B.2.4.1, Figure B.6" :root t :layer :bytes)
  (lq (u 16))
  (:let tables 0 :keep t)
  (:while (> (:bits-left) 0)
    (pq (u 4) :max 1 :local t)
    (tq (u 4) :max 3 :local t)
    (:repeat (k 64 :max 64)
      (q (u (if pq 16 8)) :min 1 :local t))
    (:set tables (+ tables 1))))

;; Huffman tables: the counts of codes of each length 1-16, then the values (B.2.4.2)
(defmediasyntax jpeg-dht (:spec "[T81] B.2.4.2, Figure B.7" :root t :layer :bytes)
  (lh (u 16))
  (:let tables 0 :keep t)
  (:let codes 0 :keep t)
  (:while (> (:bits-left) 0)
    (tc (u 4) :max 1 :local t)
    (th (u 4) :max 3 :local t)
    (:let mt 0)
    (:repeat (i 16 :max 16)
      (l (u 8) :local t)
      (:set mt (+ mt l)))
    (:check (<= mt 256))
    (:repeat (k mt :max 256)
      (val (u 8) :local t))
    (:set codes (+ codes mt))
    (:set tables (+ tables 1))))

(defmediasyntax jpeg-dri (:spec "[T81] B.2.4.4, Figure B.9" :root t :layer :bytes)
  (lr (u 16) :equal 4)
  (ri (u 16)))

(defmediasyntax jpeg-app0 (:spec "[JFIF] 1.02, the JFIF APP0 marker" :root t :layer :bytes)
  (lp (u 16) :min 2)
  (:when (>= lp 16)
    (identifier (u 32) :doc "4A464946h, \"JFIF\" (then a zero byte)")
    (:when (= identifier #x4A464946)
      (zero (u 8) :equal 0)
      (version (u 16))
      (units (u 8) :max 2)
      (xdensity (u 16))
      (ydensity (u 16))
      (xthumbnail (u 8))
      (ythumbnail (u 8)))))
