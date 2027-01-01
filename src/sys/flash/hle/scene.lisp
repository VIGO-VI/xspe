;;;; scene.lisp - the scenes and labels of a MovieClip, and the Transform of a display object.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; [SWF19] DefineSceneAndFrameLabelData, [RUFFLE core/src/avm2/globals/flash/display/movie_clip.rs]
;;;; and [RUFFLE core/src/avm2/globals/flash/geom/transform.rs].
;;;;
;;;; Not described: a 3D matrix, pixelBounds, and the skew of an object that no timeline placed.

(in-package :sys.flash)

;;; ---- scenes --------------------------------------------------------------------------------

(declaim (type u32 *sc-p* *sc-start* *sc-len* *sc-name* *sc-n*))
(defparameter *sc-p* 0)
(defparameter *sc-start* 1)             ; the first frame of the scene that SCENE-AT found
(defparameter *sc-len* 0)
(defparameter *sc-name* 0)
(defparameter *sc-n* 0)

(defun scene-u32 ()
  "the EncodedU32 at *SC-P*, which moves past it"
  (let ((r 0) (k 0))
    (declare (type u32 r k))
    (loop
      (let ((b (mem-read 8 *sc-p*)))
        (declare (type u32 b))
        (setq *sc-p* (+ *sc-p* 1) r (logior r (wrap 32 (ash (logand b 127) k))) k (+ k 7))
        (when (or (< b 128) (>= k 35)) (return r))))))

(defun scene-tag (mid)
  "the address of the scene data in the timeline of movie MID, or 0"
  (declare (type u16 mid))
  (let ((p (aref *mv-start* mid)) (end (aref *mv-end* mid)))
    (declare (type u32 p end))
    (loop while (< (+ p 2) end) do
      (let* ((cl (le16 p)) (tt (ash cl -6)) (tl (logand cl #x3F)) (hdr 2))
        (declare (type u32 cl tt tl hdr))
        (when (= tl #x3F) (setq tl (le32 (+ p 2)) hdr 6))
        (when (= tt swf-tag-define-scene) (return-from scene-tag (+ p hdr)))
        (when (or (= tt swf-tag-end) (= tt swf-tag-show-frame)) (return-from scene-tag 0))
        (setq p (+ p hdr tl))))
    0))

(defun scene-at (cpu mid i frame)
  "find scene I of movie MID, or the scene of FRAME if FRAME is not 0; *SC-N* is their number"
  (declare (type isa.avm2:avm2 cpu) (type u16 mid) (type u32 i frame))
  (let ((total (if (< (aref *mv-total* mid) 1) 1 (aref *mv-total* mid))))
    (declare (type u32 total))
    (setq *sc-p* (scene-tag mid) *sc-n* 1 *sc-start* 1 *sc-len* total *sc-name* (lit ""))
    (when (= *sc-p* 0) (return-from scene-at nil))
    (setq *sc-n* (scene-u32))
    (when (= *sc-n* 0) (setq *sc-n* 1) (return-from scene-at nil))
    (dotimes (k *sc-n*)
      (let* ((start (+ (scene-u32) 1)) (nm *sc-p*) (len 0))
        (declare (type u32 start nm len))
        (loop while (/= (mem-read 8 (+ nm len)) 0) do (setq len (+ len 1)))
        (setq *sc-p* (+ nm len 1))
        (when (if (= frame 0) (= k i) (<= start frame))
          (setq *sc-start* start *sc-name* (isa.avm2:avm2-make-str cpu nm len)
                *sc-len* (- (if (< (+ k 1) *sc-n*)
                                (let ((at *sc-p*) (next (+ (scene-u32) 1)))
                                  (declare (type u32 at next))
                                  (setq *sc-p* at)
                                  next)
                                (+ total 1))
                            start))))))
  nil)

(defun scene-labels (cpu mid)
  "an Array of the FrameLabel objects of the scene that SCENE-AT found, or 0"
  (declare (type isa.avm2:avm2 cpu) (type u16 mid))
  (let ((arr (avm2-make-instance cpu *hle-array-class*)) (n 0))
    (declare (type u32 arr n))
    (when (= arr 0) (return-from scene-labels 0))
    (dotimes (i *sc-len*)
      (when (= (mv-movie-label mid (+ *sc-start* i) 1) 1)
        (let ((o (avm2-make-instance cpu (api-class "FrameLabel"))))
          (declare (type u32 o))
          (when (= o 0) (return))
          (isa.avm2:avm2-obj-set cpu o (lit "name") isa.avm2:+t-str+
                                 (wrap 64 (isa.avm2:avm2-make-str cpu *mv-label-ea* *mv-label-len*)))
          (hle-obj-set-int cpu o (lit "frame") (+ i 1))
          (hle-avm2-arr-add cpu arr n isa.avm2:+t-obj+ (wrap 64 o))
          (setq n (+ n 1)))))
    arr))

(defun scene-object (cpu mid)
  "the Scene that SCENE-AT found, or 0"
  (declare (type isa.avm2:avm2 cpu) (type u16 mid))
  (let ((o (avm2-make-instance cpu (api-class "Scene"))))
    (declare (type u32 o))
    (when (/= o 0)
      (isa.avm2:avm2-obj-set cpu o (lit "name") isa.avm2:+t-str+ (wrap 64 *sc-name*))
      (hle-obj-set-int cpu o (lit "numFrames") *sc-len*)
      (isa.avm2:avm2-obj-set cpu o (lit "labels") isa.avm2:+t-obj+ (wrap 64 (scene-labels cpu mid))))
    o))

(defun scene-get (cpu o a)
  "the scene property named A of the MovieClip O -> 1, or 0"
  (declare (type isa.avm2:avm2 cpu) (type u32 o a))
  (let ((mid (avm2-mov-of-obj o)) (r 0))
    (declare (type u16 mid) (type u32 r))
    (when (= mid #xFFFF) (return-from scene-get 0))
    (cond
      ((= a (lit "scenes"))
       (setq r (avm2-make-instance cpu *hle-array-class*))
       (scene-at cpu mid 0 0)
       (when (/= r 0)
         (dotimes (i *sc-n*)
           (scene-at cpu mid i 0)
           (hle-avm2-arr-add cpu r i isa.avm2:+t-obj+ (wrap 64 (scene-object cpu mid))))))
      (t
       (scene-at cpu mid 0 (if (= (aref *mv-frame* mid) 0) 1 (aref *mv-frame* mid)))
       (setq r (if (= a (lit "currentScene")) (scene-object cpu mid) (scene-labels cpu mid)))))
    (hle-avm2-get-ret cpu isa.avm2:+t-obj+ (wrap 64 r))))

;;; ---- the Transform of a display object -----------------------------------------------------

(defmacro color-key (i)
  `(case ,i ,@(loop for n in *color-fields* for k from 0 to 6 collect `(,k (lit ,n))) (t (lit "alphaOffset"))))

(defun xform-fix (v)
  (declare (type s32 v))
  (fdiv :f64 :rne (int-to-f :f64 :rne v) (fconst :f64 65536.0)))

(defun xform-matrix (cpu o all)
  "a Matrix with the place of O in its parent, or on the stage if ALL is 1 -> its object, or 0"
  (declare (type isa.avm2:avm2 cpu) (type u32 o all))
  (hle-avm2-local-mat o)
  (let ((m (avm2-make-instance cpu *hle-matrix-class*)) (p (hle-obj-ref o *hle-parent-str*)) (n 0)
        (a (xform-fix *loc-a*)) (b (xform-fix *loc-b*)) (c (xform-fix *loc-c*)) (d (xform-fix *loc-d*))
        (tx (xform-fix *loc-tx*)) (ty (xform-fix *loc-ty*)))
    (declare (type u32 m p n) (type u64 a b c d tx ty))
    (macrolet ((mix (x kx y ky)
                 `(fadd :f64 :rne (fmul :f64 :rne ,x (xform-fix ,kx)) (fmul :f64 :rne ,y (xform-fix ,ky)))))
      (loop while (and (= all 1) (/= p 0) (/= p *hle-stage*) (< n 64)) do
        (hle-avm2-local-mat p)
        (let ((na (mix a *loc-a* b *loc-c*)) (nb (mix a *loc-b* b *loc-d*))
              (nc (mix c *loc-a* d *loc-c*)) (nd (mix c *loc-b* d *loc-d*))
              (nx (fadd :f64 :rne (mix tx *loc-a* ty *loc-c*) (xform-fix *loc-tx*)))
              (ny (fadd :f64 :rne (mix tx *loc-b* ty *loc-d*) (xform-fix *loc-ty*))))
          (declare (type u64 na nb nc nd nx ny))
          (setq a na b nb c nc d nd tx nx ty ny))
        (setq p (hle-obj-ref p *hle-parent-str*) n (+ n 1))))
    (when (/= m 0)
      (hle-mtx-setf cpu m (lit "a") a)
      (hle-mtx-setf cpu m (lit "b") b)
      (hle-mtx-setf cpu m (lit "c") c)
      (hle-mtx-setf cpu m (lit "d") d)
      (hle-mtx-setf cpu m (lit "tx") tx)
      (hle-mtx-setf cpu m (lit "ty") ty))
    m))

(defun xform-hypot (x y)
  (declare (type u64 x y))
  (fsqrt :f64 :rne (fadd :f64 :rne (fmul :f64 :rne x x) (fmul :f64 :rne y y))))

(defun xform-skew (a b c d)
  "the angle in radians from the turn of the x axis to that of the y axis of a matrix [RUFFLE]"
  (declare (type u64 a b c d))
  (fsub :f64 :rne (hle-f64-atan2 (fneg :f64 c) d) (hle-f64-atan2 b a)))

(defun xform-own-place (cpu o e)
  "a script takes over the place of O: what it did not set stays as entry E has it"
  (declare (type isa.avm2:avm2 cpu) (type u32 o e))
  (let ((a (int-to-f :f64 :rne (sext 32 (aref *dl* (+ e +dl-mat+ 0)))))
        (b (int-to-f :f64 :rne (sext 32 (aref *dl* (+ e +dl-mat+ 1)))))
        (c (int-to-f :f64 :rne (sext 32 (aref *dl* (+ e +dl-mat+ 2)))))
        (d (int-to-f :f64 :rne (sext 32 (aref *dl* (+ e +dl-mat+ 3)))))
        (k (fconst :f64 65536.0)))
    (declare (type u64 a b c d k))
    (when (= (hle-obj-find o *hle-scalex-str*) 0)
      (hle-mtx-setf cpu o *hle-scalex-str* (fdiv :f64 :rne (xform-hypot a b) k)))
    (when (= (hle-obj-find o *hle-scaley-str*) 0)
      (hle-mtx-setf cpu o *hle-scaley-str* (fdiv :f64 :rne (xform-hypot c d) k)))
    (when (= (hle-obj-find o *hle-rot-str*) 0)
      (hle-mtx-setf cpu o *hle-rot-str*
                    (fmul :f64 :rne (hle-f64-atan2 b a)
                          (fdiv :f64 :rne (fconst :f64 180.0) (fconst :f64 3.141592653589793)))))
    (when (= (hle-obj-find o (lit "own skew")) 0)
      (hle-mtx-setf cpu o (lit "own skew") (xform-skew a b c d))))
  nil)

(defun xform-set-matrix (cpu o m)
  "place O as the Matrix M says"
  (declare (type isa.avm2:avm2 cpu) (type u32 o m))
  (let* ((one (fconst :f64 1.0)) (e (hle-avm2-dl-entry o))
         (a (hle-f64-or (hle-mtx-getf m (lit "a") one) 0)) (b (hle-f64-or (hle-mtx-getf m (lit "b") 0) 0))
         (c (hle-f64-or (hle-mtx-getf m (lit "c") 0) 0)) (d (hle-f64-or (hle-mtx-getf m (lit "d") one) 0))
         (tx (hle-f64-or (hle-mtx-getf m (lit "tx") 0) 0)) (ty (hle-f64-or (hle-mtx-getf m (lit "ty") 0) 0))
         (sy (xform-hypot c d)))
    (declare (type u64 one a b c d tx ty sy) (type u32 e))
    (hle-mtx-setf cpu o *hle-x-str* tx)
    (hle-mtx-setf cpu o *hle-y-str* ty)
    (hle-mtx-setf cpu o *hle-scalex-str* (xform-hypot a b))
    ;; a mirror image has a skew of half a turn, and no negative scale
    (hle-mtx-setf cpu o *hle-scaley-str* sy)
    (hle-mtx-setf cpu o (lit "own skew") (xform-skew a b c d))
    (hle-mtx-setf cpu o *hle-rot-str*
                  (fmul :f64 :rne (hle-f64-atan2 b a)
                        (fdiv :f64 :rne (fconst :f64 180.0) (fconst :f64 3.141592653589793))))
    (when (/= e #xFFFFFFFF)
      (hle-obj-set-int cpu o (lit "own place") 1)
      (macrolet ((put (i v) `(setf (aref *dl* (+ e +dl-mat+ ,i)) (wrap 32 ,v)))
                 (twips (v) `(fcvt-to-int :f64 :rtz (fmul :f64 :rne ,v (fconst :f64 20.0)) -2147483648 2147483647)))
        (put 0 (hle-fix16 a))
        (put 1 (hle-fix16 b))
        (put 2 (hle-fix16 c))
        (put 3 (hle-fix16 d))
        (put 4 (twips tx))
        (put 5 (twips ty)))))
  nil)

(defun xform-color (cpu o)
  "a ColorTransform with the colours of O -> its object, or 0"
  (declare (type isa.avm2:avm2 cpu) (type u32 o))
  (let ((ct (avm2-make-instance cpu (api-class "ColorTransform"))) (e (hle-avm2-dl-entry o))
        (own (hle-obj-ref o (lit "own color"))))
    (declare (type u32 ct e own))
    (when (/= ct 0)
      (dotimes (i 8)
        (let ((v (if (< i 4) (fconst :f64 1.0) 0)))
          (declare (type u64 v))
          (cond
            ((/= e #xFFFFFFFF)
             (setq v (int-to-f :f64 :rne (sext 32 (aref *dl* (+ e +dl-cx+ i)))))
             (when (< i 4) (setq v (fdiv :f64 :rne v (fconst :f64 256.0)))))
            ((= i 3) (setq v (hle-avm2-obj-prop-f64 o *hle-alpha-str* v)))
            ((/= own 0) (setq v (hle-mtx-getf own (color-key i) v))))
          (hle-mtx-setf cpu ct (color-key i) v))))
    ct))

(defun xform-color-word (ct i)
  "field I of the ColorTransform CT as a display entry holds it"
  (declare (type u32 ct i))
  (let* ((cpu *rt-avm2*) (v (hle-f64-or (hle-mtx-getf ct (color-key i) (if (< i 4) (fconst :f64 1.0) 0)) 0)))
    (declare (type isa.avm2:avm2 cpu) (type u64 v))
    (wrap 32 (fcvt-to-int :f64 :rtz (if (< i 4) (fmul :f64 :rne v (fconst :f64 256.0)) v) -32768 32767))))

(defun xform-set-color (cpu o ct)
  "give O the colours of the ColorTransform CT"
  (declare (type isa.avm2:avm2 cpu) (type u32 o ct))
  (let ((e (hle-avm2-dl-entry o)) (own (avm2-make-instance cpu (api-class "ColorTransform"))))
    (declare (type u32 e own))
    (when (/= own 0)
      (dotimes (i 8)
        (hle-mtx-setf cpu own (color-key i) (hle-mtx-getf ct (color-key i) (if (< i 4) (fconst :f64 1.0) 0)))
        (when (/= e #xFFFFFFFF)
          (setf (aref *dl* (+ e +dl-cx+ i)) (xform-color-word ct i))))
      (isa.avm2:avm2-obj-set cpu o (lit "own color") isa.avm2:+t-obj+ (wrap 64 own))
      (hle-mtx-setf cpu o *hle-alpha-str* (hle-mtx-getf ct (lit "alphaMultiplier") (fconst :f64 1.0)))
      (when (/= e #xFFFFFFFF) (hle-obj-set-int cpu o (lit "own place") 1))))
  nil)

(defun xform-get (cpu o a)
  "the property named A of the Transform O -> 1, or 0"
  (declare (type isa.avm2:avm2 cpu) (type u32 o a))
  (let ((d (hle-obj-ref o (lit "display object"))) (r 0))
    (declare (type u32 d r))
    (when (= d 0) (return-from xform-get 0))
    (when (= a (lit "perspectiveProjection"))
      (setq r (xform-projection cpu d))
      (return-from xform-get
        (hle-avm2-get-ret cpu (if (= r 0) isa.avm2:+t-null+ isa.avm2:+t-obj+) (wrap 64 r))))
    (setq r (cond ((= a (lit "matrix")) (xform-matrix cpu d 0))
                  ((= a (lit "concatenatedMatrix")) (xform-matrix cpu d 1))
                  ((or (= a (lit "colorTransform")) (= a (lit "concatenatedColorTransform"))) (xform-color cpu d))
                  (t 0)))
    (if (= r 0) 0 (hle-avm2-get-ret cpu isa.avm2:+t-obj+ (wrap 64 r)))))

(defun xform-of (cpu o)
  "a Transform of the display object O -> its object, or 0"
  (declare (type isa.avm2:avm2 cpu) (type u32 o))
  (let ((r (avm2-make-instance cpu (api-class "Transform"))))
    (declare (type u32 r))
    (when (/= r 0) (isa.avm2:avm2-obj-set cpu r (lit "display object") isa.avm2:+t-obj+ (wrap 64 o)))
    r))

(defun xform-set (cpu o a val)
  "a script gave the property A of O, a Transform or a display object, the object VAL"
  (declare (type isa.avm2:avm2 cpu) (type u32 o a val))
  (let ((d (hle-obj-ref o (lit "display object"))) (from (if (= val 0) 0 (hle-obj-ref val (lit "display object")))))
    (declare (type u32 d from))
    (avm2-obj-del-raw o (+ a isa.avm2:+avm2-str-data+) (hle-str-len a))
    (cond
      ((and (= a (lit "perspectiveProjection")) (/= d 0)) (xform-set-projection cpu d val))
      ((= val 0) nil)
      ((= a (lit "transform"))
       (when (/= from 0)
         (xform-set-matrix cpu o (xform-matrix cpu from 0))
         (xform-set-color cpu o (xform-color cpu from))))
      ((= d 0) nil)
      ((= a (lit "matrix")) (xform-set-matrix cpu d val))
      ((= a (lit "colorTransform")) (xform-set-color cpu d val))))
  nil)
