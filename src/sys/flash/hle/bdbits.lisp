;;;; bdbits.lisp - AVM2 BitmapData: its pixels as a ByteArray or a Vector, and back.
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

(defmacro do-bits ((p i o) &body body)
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
  (do-bits (p i o) (hle-ba-write-value cpu v (bd-unpremul-argb (mem-read 32 p :le)) 4))
  nil)

(defun hle-bdbits-call (cpu tag val a nargs base)
  "the native method A of (TAG, VAL) -> 1 with the result in *RT-FIND-TAG* and *RT-FIND-VAL*, or 0"
  (declare (type isa.avm2:avm2 cpu) (type u8 tag) (type u64 val) (type u32 a nargs) (type u16 base))
  (let ((o (wrap 32 val)) (r 0) (v 0) (n 0) (clear 0)
        (op (cond ((= a (lit "getPixels")) 1) ((= a (lit "copyPixelsToByteArray")) 2) ((= a (lit "setPixels")) 3)
                  ((= a (lit "getVector")) 4) ((= a (lit "setVector")) 5) (t 0))))
    (declare (type u32 o r v n clear op))
    (when (or (= op 0) (/= tag isa.avm2:+t-obj+) (= o 0) (/= (sys-child-of (avm2-obj-cls o) (api-class "BitmapData")) 1)
              (= (hle-obj-get-int o *hle-bd-px-str*) 0))
      (return-from hle-bdbits-call 0))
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
           (do-bits (p i o)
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
           (do-bits (p i o)
             (isa.avm2:avm2-elem-set cpu v i isa.avm2:+t-uint+ (wrap 64 (bd-unpremul-argb (mem-read 32 p :le))))))
         (g3-ret-obj v))
      (otherwise
       (when (< (avm2-arr-len v) n)
         (g3-throw cpu (lit "RangeError") 2006 (lit "The supplied index is out of bounds."))
         (return-from hle-bdbits-call 1))
       (do-bits (p i o)
         (isa.avm2:avm2-elem-get cpu v i)
         (mem-write 32 p (bd-premul-argb (isa.avm2:avm2-to-u32 isa.avm2:*avm2-res-tag* isa.avm2:*avm2-res-val*) clear)
                    :le))
       (g3-done)))))
