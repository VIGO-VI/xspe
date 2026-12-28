;;;; props.lisp - native AVM2 properties that start with a value of the player, and small methods.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; A script that sets one of these properties stores it on the object, and a read finds it there
;;;; first. The values are those of [RUFFLE] core/src/avm2/globals.

(in-package :sys.flash)

(defun prop-str (cpu s)
  "return the string S, or null for 0, from a getter"
  (declare (type isa.avm2:avm2 cpu) (type u32 s))
  (hle-avm2-get-ret cpu (if (= s 0) isa.avm2:+t-null+ isa.avm2:+t-str+) (wrap 64 s)))

(defun prop-request (cpu o a)
  "the property A of the URLRequest O that no script set -> 1, or 0"
  (declare (type isa.avm2:avm2 cpu) (type u32 o a))
  (cond ((= a (lit "requestHeaders")) (sys-make cpu o a *hle-array-class*))
        ((= a (lit "method")) (prop-str cpu (lit "GET")))
        ((= a (lit "contentType")) (prop-str cpu (lit "application/x-www-form-urlencoded")))
        ((or (= a (lit "data")) (= a (lit "digest")) (= a (lit "url"))) (prop-str cpu 0))
        (t 0)))

(defun prop-stage (cpu o a)
  "the property A of the Stage O that no script set -> 1, or 0"
  (declare (type isa.avm2:avm2 cpu) (type u32 o a))
  (cond ((= a (lit "quality")) (prop-str cpu (lit "HIGH")))
        ((= a (lit "align")) (prop-str cpu (lit "")))
        ((= a (lit "scaleMode")) (prop-str cpu (lit "showAll")))
        ((= a (lit "displayState")) (prop-str cpu (lit "normal")))
        ((or (= a (lit "stageFocusRect")) (= a (lit "showDefaultContextMenu")))
         (hle-avm2-get-ret cpu isa.avm2:+t-bool+ 1))
        ((or (= a (lit "wmodeGPU")) (= a (lit "allowsFullScreen")) (= a (lit "allowsFullScreenInteractive")))
         (hle-avm2-get-ret cpu isa.avm2:+t-bool+ 0))
        ((= a (lit "stage3Ds")) (s3-stages cpu o a))
        (t 0)))

(defun prop-bitmap-rect (cpu o)
  "a new Rectangle of the size of the BitmapData O -> 1"
  (declare (type isa.avm2:avm2 cpu) (type u32 o))
  (let ((r (avm2-make-instance cpu *hle-rect-class*)))
    (declare (type u32 r))
    (when (/= r 0)
      (hle-obj-set-int cpu r (lit "x") 0)
      (hle-obj-set-int cpu r (lit "y") 0)
      (hle-obj-set-int cpu r (lit "width") (hle-obj-get-int o *hle-bw-str*))
      (hle-obj-set-int cpu r (lit "height") (hle-obj-get-int o *hle-bh-str*)))
    (hle-avm2-get-ret cpu isa.avm2:+t-obj+ (wrap 64 r))))

(defun hle-prop-get (cpu tag val a)
  "the property named by the atom A of (TAG, VAL) that no script set -> 1, or 0 for one that is not here"
  (declare (type isa.avm2:avm2 cpu) (type u8 tag) (type u64 val) (type u32 a))
  (let ((o (wrap 32 val)) (rec 0))
    (declare (type u32 o rec))
    (when (= tag isa.avm2:+t-ns+)
      (return-from hle-prop-get
        (cond ((= a (lit "uri")) (prop-str cpu (name-part cpu tag val a)))
              ((= a (lit "prefix")) (hle-avm2-get-ret cpu isa.avm2:+t-undef+ 0))
              (t 0))))
    (when (= (hle-geom3d-get cpu tag val a) 1) (return-from hle-prop-get 1))
    (when (= (hle-ctx3d-get cpu tag val a) 1) (return-from hle-prop-get 1))
    (when (and (= a (lit "fixed")) (= tag isa.avm2:+t-obj+) (/= o 0) (= (vm2-vector-p o) 1))
      (return-from hle-prop-get
        (hle-avm2-get-ret cpu isa.avm2:+t-bool+
                          (b2i (/= (logand (with-isa (isa.avm2:avm2) (mem 32 (+ o isa.avm2:+avm2-obj-flags+)))
                                           isa.avm2:+of-fixed+)
                                   0)))))
    (when (= tag isa.avm2:+t-cls+)
      (return-from hle-prop-get
        (cond ((= o *hle-xml-class*)
               (if (= (hle-xml-static-get cpu a) 1)
                   (hle-avm2-get-ret cpu isa.avm2:*avm2-res-tag* isa.avm2:*avm2-res-val*)
                   0))
              ((/= o (api-class "System")) 0)
              ((or (= a (lit "totalMemory")) (= a (lit "privateMemory")) (= a (lit "totalMemoryNumber")))
               (hle-avm2-get-ret cpu isa.avm2:+t-uint+ (wrap 64 (gch-in-use))))
              ((= a (lit "useCodePage")) (hle-avm2-get-ret cpu isa.avm2:+t-bool+ 0))
              (t 0))))
    (when (or (/= tag isa.avm2:+t-obj+) (= o 0)) (return-from hle-prop-get 0))
    (setq rec (avm2-obj-cls o))
    (cond ((= rec (api-class "URLRequest")) (prop-request cpu o a))
          ((and (= rec (api-class "ApplicationDomain")) (= a (lit "domainMemory")))
           (hle-avm2-get-ret cpu (if (= *hle-dmem* 0) isa.avm2:+t-null+ isa.avm2:+t-obj+) (wrap 64 *hle-dmem*)))
          ((= rec *hle-stage-class*) (prop-stage cpu o a))
          ((and (= a (lit "rect")) (= (sys-child-of rec *hle-bitmapdata-class*) 1)) (prop-bitmap-rect cpu o))
          (t 0))))

;; Every domain shares one domain memory here.
(defun hle-dmem-sync ()
  "the loads and stores of domain memory go to the bytes that its ByteArray has now"
  (let ((cpu *rt-avm2*))
    (declare (type isa.avm2:avm2 cpu))
    (setq isa.avm2:*avm2-dmem* (if (= *hle-dmem* 0) 0 (hle-obj-get-int *hle-dmem* (lit "d")))
          isa.avm2:*avm2-dmem-len* (if (= isa.avm2:*avm2-dmem* 0) 0 (hle-obj-get-int *hle-dmem* (lit "length")))))
  nil)

(defun hle-prop-set (cpu o a tag val)
  "a script gave the property A of O the value (TAG, VAL), and O holds it now: do what the length of
   a ByteArray and ApplicationDomain.domainMemory need -> 1, or 0 for another property"
  (declare (type isa.avm2:avm2 cpu) (type u32 o a) (type u8 tag) (type u64 val))
  (when (= (hle-geom3d-set cpu o a tag val) 1) (return-from hle-prop-set 1))
  (when (= (hle-ctx3d-set cpu o a tag val) 1) (return-from hle-prop-set 1))
  (when (and (= a (lit "fixed")) (= (vm2-vector-p o) 1))
    (avm2-obj-del-raw o (+ a isa.avm2:+avm2-str-data+) (hle-str-len a))
    (with-isa (isa.avm2:avm2)
      (set-mem 32 (+ o isa.avm2:+avm2-obj-flags+)
               (logior (logand (mem 32 (+ o isa.avm2:+avm2-obj-flags+)) (logxor isa.avm2:+of-fixed+ #xFFFFFFFF))
                       (if (= (isa.avm2:avm2-to-bool tag val) 1) isa.avm2:+of-fixed+ 0))))
    (return-from hle-prop-set 1))
  (when (and (= a (lit "length")) (= (sys-child-of (avm2-obj-cls o) *hle-bytearray-class*) 1))
    (when (> (hle-obj-get-int o a) 67108864)
      (hle-obj-set-int cpu o a 0)
      (vm2-throw cpu (lit "MemoryError") 1000 (lit "The system is out of memory."))
      (return-from hle-prop-set 1))
    (let ((n (hle-obj-get-int o a)) (d (hle-obj-get-int o (lit "d"))) (c (hle-obj-get-int o (lit "c"))))
      (declare (type u32 n d c))
      ;; bytes that the array loses are 0 when it grows again
      (when (/= d 0) (loop while (< n c) do (setq c (- c 1)) (mem-write 8 (+ d c) 0)))
      (hle-ba-ensure cpu o n)
      (when (> (hle-obj-get-int o (lit "position")) n) (hle-obj-set-int cpu o (lit "position") n))
      (when (= o *hle-dmem*) (hle-dmem-sync))
      (return-from hle-prop-set 1)))
  (when (or (/= a (lit "domainMemory")) (/= (avm2-obj-cls o) (api-class "ApplicationDomain")))
    (return-from hle-prop-set 0))
  (avm2-obj-del-raw o (+ a isa.avm2:+avm2-str-data+) (hle-str-len a))
  (setq *hle-dmem* 0)
  (when (= tag isa.avm2:+t-obj+)
    (if (< (hle-obj-get-int (wrap 32 val) (lit "length")) 1024)
        (vm2-throw cpu (lit "RangeError") 1506 (lit "The specified range is invalid."))
        (progn
          (hle-ba-ensure cpu (wrap 32 val) (hle-obj-get-int (wrap 32 val) (lit "length")))
          (setq *hle-dmem* (wrap 32 val)))))
  (hle-dmem-sync)
  1)

(defun prop-bitmap-scroll (o x y)
  "move the pixels of the BitmapData O by (X, Y); the pixels that nothing moves to stay"
  (declare (type u32 o) (type s32 x y))
  (let ((px (hle-obj-get-int o *hle-bd-px-str*)) (w (sext 32 (hle-obj-get-int o *hle-bw-str*)))
        (h (sext 32 (hle-obj-get-int o *hle-bh-str*))) (cols 0) (rows 0) (back 0))
    (declare (type u32 px back) (type s32 w h cols rows))
    (when (or (= px 0) (>= x w) (>= y h) (<= x (- w)) (<= y (- h))) (return-from prop-bitmap-scroll nil))
    (setq cols (- w (if (< x 0) (- x) x))
          rows (- h (if (< y 0) (- y) y))
          ;; a move down or to the right starts at the last pixel, since the two places overlap
          back (b2i (or (> y 0) (and (= y 0) (> x 0)))))
    (dotimes (i rows)
      (dotimes (j cols)
        (let* ((r (if (= back 1) (- rows i 1) i)) (c (if (= back 1) (- cols j 1) j))
               (tx (+ c (if (> x 0) x 0))) (ty (+ r (if (> y 0) y 0))))
          (declare (type s32 r c tx ty))
          (mem-write 32 (+ px (* 4 (+ (* ty w) tx)))
                     (mem-read 32 (+ px (* 4 (+ (* (- ty y) w) (- tx x)))))))))
    nil))

(defparameter *prop-color* (make-array 8 :element-type '(signed-byte 32) :initial-element 0))
(declaim (type (simple-array (signed-byte 32) (8)) *prop-color*))   ; the ColorTransform in use

(defun prop-channel (v i)
  "the channel value V after the multiplier I and the offset I + 4 of *PROP-COLOR*"
  (declare (type u32 v i))
  (let ((r (+ (ash (* (sext 32 v) (aref *prop-color* i)) -8) (aref *prop-color* (+ i 4)))))
    (declare (type s32 r))
    (wrap 32 (if (< r 0) 0 (if (> r 255) 255 r)))))

(defun prop-bitmap-color (o rect ct)
  "apply the ColorTransform CT to the pixels of the BitmapData O in the Rectangle RECT"
  (declare (type u32 o rect ct))
  (let* ((px (hle-obj-get-int o *hle-bd-px-str*)) (w (sext 32 (hle-obj-get-int o *hle-bw-str*)))
         (h (sext 32 (hle-obj-get-int o *hle-bh-str*)))
         (tr (b2i (and (= (hle-obj-find o *hle-bd-tr-str*) 1)
                       (/= (isa.avm2:avm2-to-u32 *rt-find-tag* *rt-find-val*) 0))))
         (x0 (sext 32 (hle-obj-get-int rect *hle-x-str*))) (y0 (sext 32 (hle-obj-get-int rect *hle-y-str*)))
         (x1 (min w (+ x0 (sext 32 (hle-obj-get-int rect *hle-bw-str*)))))
         (y1 (min h (+ y0 (sext 32 (hle-obj-get-int rect *hle-bh-str*))))) (y (max y0 0)))
    (declare (type u32 px tr) (type s32 w h x0 y0 x1 y1 y))
    (when (= px 0) (return-from prop-bitmap-color nil))
    (dotimes (i 8) (setf (aref *prop-color* i) (sext 32 (xform-color-word ct i))))
    (loop while (< y y1) do
      (let ((x (max x0 0)))
        (declare (type s32 x))
        (loop while (< x x1) do
          (let* ((e (+ px (* 4 (+ (* y w) x)))) (c (bd-unpremul-argb (mem-read 32 e :le))))
            (declare (type u32 e c))
            (mem-write 32 e
                       (bd-premul-argb (logior (ash (prop-channel (ash c -24) 3) 24)
                                               (ash (prop-channel (logand (ash c -16) 255) 0) 16)
                                               (ash (prop-channel (logand (ash c -8) 255) 1) 8)
                                               (prop-channel (logand c 255) 2))
                                       tr)
                       :le))
          (setq x (+ x 1))))
      (setq y (+ y 1)))
    nil))

;; a double is two words, and the byte order of the ByteArray says which is first
(defun prop-write-double (cpu o v)
  "write the double V at the position of the ByteArray O"
  (declare (type isa.avm2:avm2 cpu) (type u32 o) (type u64 v))
  (let ((hi (wrap 32 (ash v -32))) (lo (wrap 32 v)) (le (hle-ba-little-endian-p cpu o)))
    (declare (type u32 hi lo) (type u8 le))
    (hle-ba-write-value cpu o (if (= le 1) lo hi) 4)
    (hle-ba-write-value cpu o (if (= le 1) hi lo) 4))
  nil)

(defun prop-read-double (cpu o)
  "the double at the position of the ByteArray O"
  (declare (type isa.avm2:avm2 cpu) (type u32 o))
  (let ((le (hle-ba-little-endian-p cpu o)) (a (hle-ba-read-value cpu o 4)) (b 0))
    (declare (type u8 le) (type u32 a b))
    (setq b (hle-ba-read-value cpu o 4))
    (if (= le 1)
        (logior (ash (the u64 b) 32) a)
        (logior (ash (the u64 a) 32) b))))

(defun hle-prop-call (cpu o rec a nargs base)
  "the method named by the atom A of O, of the class REC -> 1, or 0 for one that is not here. The
   result is in *RT-FIND-TAG* and *RT-FIND-VAL*"
  (declare (type isa.avm2:avm2 cpu) (type u32 o rec a nargs) (type u16 base))
  (let ((tg isa.avm2:+t-undef+) (vl 0))
    (declare (type u8 tg) (type u64 vl))
    (cond
      ((and (= rec *hle-bytearray-class*) (= a (lit "readBoolean")))
       (let ((r (hle-ba-read-value cpu o 1)))
         (declare (type u32 r))
         (setq tg isa.avm2:+t-bool+ vl (if (= r 0) 0 1))))
      ((and (= rec *hle-bytearray-class*) (= a (lit "writeBoolean")) (= nargs 1))
       (hle-ba-write-value cpu o (isa.avm2:avm2-to-bool (tag-at (+ base 1)) (val-at (+ base 1))) 1))
      ((and (= rec *hle-bytearray-class*) (= a (lit "readFloat")))
       (setq tg isa.avm2:+t-num+ vl (fcvt :f64 :f32 :rne (hle-ba-read-value cpu o 4))))
      ((and (= rec *hle-bytearray-class*) (= a (lit "readDouble")))
       (setq tg isa.avm2:+t-num+ vl (prop-read-double cpu o)))
      ((and (= rec *hle-bytearray-class*) (= nargs 1) (= a (lit "writeFloat")))
       (hle-ba-write-value cpu o (wrap 32 (fcvt :f32 :f64 :rne (isa.avm2:avm2-to-f64 (tag-at (+ base 1)) (val-at (+ base 1))))) 4))
      ((and (= rec *hle-bytearray-class*) (= nargs 1) (= a (lit "writeDouble")))
       (prop-write-double cpu o (isa.avm2:avm2-to-f64 (tag-at (+ base 1)) (val-at (+ base 1)))))
      ((/= (sys-child-of rec *hle-bitmapdata-class*) 1) (return-from hle-prop-call 0))
      ((and (= a (lit "scroll")) (= nargs 2))
       (prop-bitmap-scroll o (sext 32 (isa.avm2:avm2-to-i32 (tag-at (+ base 1)) (val-at (+ base 1))))
                           (sext 32 (isa.avm2:avm2-to-i32 (tag-at (+ base 2)) (val-at (+ base 2))))))
      ((and (= a (lit "colorTransform")) (= nargs 2) (/= (val-at (+ base 1)) 0) (/= (val-at (+ base 2)) 0))
       (prop-bitmap-color o (wrap 32 (val-at (+ base 1))) (wrap 32 (val-at (+ base 2)))))
      (t (return-from hle-prop-call 0)))
    (setq *rt-find-tag* tg *rt-find-val* vl)
    1))
