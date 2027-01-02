;;;; symbits.lisp - the AVM2 classes whose symbol is a bitmap character.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; SymbolClass gives a bitmap character a subclass of BitmapData, or of Bitmap (the [Embed] of a
;;;; compiler). The constructor of the player's class takes the pixels from the tag and ignores the
;;;; size arguments. A bitmap that the timeline places is a Bitmap, and a BitmapData subclass is
;;;; the class of its bitmapData [RUFFLE core/src/display_object/bitmap.rs].

(in-package :sys.flash)

(defun symbits-slot (cpu o)
  "the dictionary slot of the bitmap that is the symbol of O's class, decoded, or #xFFFFFFFF"
  (declare (type isa.avm2:avm2 cpu) (type u32 o))
  (when (or (= o 0) (= *rt-sym-n* 0)) (return-from symbits-slot #xFFFFFFFF))
  (let ((s (tree-symbol-slot cpu (avm2-obj-cls o))))
    (declare (type u32 s))
    (when (= s #xFFFFFFFF) (return-from symbits-slot s))
    (if (and (= (bitmap-tag-p (aref *ch-type* s)) 1) (/= (bitmap-decode s) 0)) s #xFFFFFFFF)))

(defun symbits-fill (cpu bd s)
  "give the BitmapData BD a copy of the picture of slot S, which a script can change -> 1, or 0"
  (declare (type isa.avm2:avm2 cpu) (type u32 bd s))
  (let* ((pic (bitmap-decode s)) (w (aref *ch-w* s)) (h (aref *ch-h* s))
         (px (if (= pic 0) 0 (gch-alloc-bytes-uninit (wrap 32 (* w h 4))))))
    (declare (type u32 pic w h px))
    (when (= px 0) (return-from symbits-fill 0))
    (let ((nbytes (wrap 32 (* w h 4)))
          (i 0))
      (declare (type u32 nbytes i))
      (loop while (<= (+ i 32) nbytes) do
        (mem-write 64 (+ px i) (mem-read 64 (+ pic i)))
        (mem-write 64 (+ px i 8) (mem-read 64 (+ pic i 8)))
        (mem-write 64 (+ px i 16) (mem-read 64 (+ pic i 16)))
        (mem-write 64 (+ px i 24) (mem-read 64 (+ pic i 24)))
        (setq i (+ i 32)))
      (loop while (<= (+ i 8) nbytes) do
        (mem-write 64 (+ px i) (mem-read 64 (+ pic i)))
        (setq i (+ i 8)))
      (when (< i nbytes)
        (mem-write 32 (+ px i) (mem-read 32 (+ pic i)))))
    (hle-obj-set-int cpu bd *hle-bw-str* w)
    (hle-obj-set-int cpu bd *hle-bh-str* h)
    (hle-obj-set-int cpu bd *hle-bd-px-str* px)
    (isa.avm2:avm2-obj-set cpu bd *hle-bd-tr-str* isa.avm2:+t-bool+ 1)
    1))

(defun hle-avm2-bits-data (cpu bd)
  "the constructor of BitmapData runs on BD: take the pixels of its symbol -> 1, or 0 without one"
  (declare (type isa.avm2:avm2 cpu) (type u32 bd))
  (let ((s (symbits-slot cpu bd)))
    (declare (type u32 s))
    (if (= s #xFFFFFFFF) 0 (symbits-fill cpu bd s))))

(defun symbits-show (cpu o s)
  "give the Bitmap O a BitmapData of its own with the picture of slot S"
  (declare (type isa.avm2:avm2 cpu) (type u32 o s))
  (let ((bd (avm2-make-instance cpu *hle-bitmapdata-class*)))
    (declare (type u32 bd))
    (when (and (/= bd 0) (= (symbits-fill cpu bd s) 1))
      (isa.avm2:avm2-obj-set cpu o *hle-bmpdata-str* isa.avm2:+t-obj+ (wrap 64 bd))))
  nil)

(defun hle-avm2-bits-shown (cpu o)
  "the constructor of Bitmap ran on O: without a BitmapData it shows its symbol"
  (declare (type isa.avm2:avm2 cpu) (type u32 o))
  (when (= (hle-obj-ref o *hle-bmpdata-str*) 0)
    (let ((s (symbits-slot cpu o)))
      (declare (type u32 s))
      (when (/= s #xFFFFFFFF) (symbits-show cpu o s))))
  nil)

(defun symbits-place (cpu rec s)
  "make the Bitmap of the bitmap character in slot S, of the class REC or 0, that a timeline
   places, and queue the constructor of REC -> the object, or 0"
  (declare (type isa.avm2:avm2 cpu) (type u32 rec s))
  (let* ((data (sys-child-of rec *hle-bitmapdata-class*))
         (o (avm2-make-instance cpu (if (or (= rec 0) (= data 1)) (api-class "Bitmap") rec))))
    (declare (type u32 data o))
    (cond ((= o 0) nil)
          ((= data 1)
           (let ((bd (avm2-make-instance cpu rec)))
             (declare (type u32 bd))
             (isa.avm2:avm2-obj-set cpu o *hle-bmpdata-str* isa.avm2:+t-obj+ (wrap 64 bd))
             (hle-avm2-clip-queue rec bd)))
          ((= rec 0) (when (/= (bitmap-decode s) 0) (symbits-show cpu o s)))
          (t (hle-avm2-clip-queue rec o)))
    o))

(defun hle-avm2-clip-args (rec)
  "how many arguments, each 1, the player gives the constructor of a placed character of class REC:
   the size of a BitmapData, and no argument to any other [RUFFLE]"
  (declare (type u32 rec))
  (if (= (sys-child-of rec *hle-bitmapdata-class*) 1) 2 0))
