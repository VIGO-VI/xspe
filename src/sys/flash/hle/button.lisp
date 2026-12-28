;;;; button.lisp - the parts of a button, which a script gives it or takes from its symbol.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The button of a symbol draws its records (BUTTON-DRAW) until a script asks for upState,
;;;; overState, downState or hitTestState, or sets one. Then it gets an object for each: the only
;;;; character of the state, or a Sprite with all of them [RUFFLE
;;;; core/src/display_object/avm2_button.rs, create_state].

(in-package :sys.flash)

(defun tree-button-p (o)
  (declare (type u32 o))
  (b2i (and (/= o 0) (= (tree-obj-p o (api-class "SimpleButton")) 1))))

(defun tree-button-state (o)
  "the state that the mouse gives the button O: 0 up, 1 over, 2 down"
  (declare (type u32 o))
  (cond ((= *mouse-pressed* o) (if (= *mouse-over* o) 2 1))
        ((and (= *mouse-over* o) (= *mouse-pressed* 0)) 1)
        (t 0)))

(defun button-part (cpu i)
  "the name of the part I of a button: 0 up, 1 over, 2 down, 3 the area for the mouse"
  (declare (type isa.avm2:avm2 cpu) (type u32 i))
  (case i (0 (lit "upState")) (1 (lit "overState")) (2 (lit "downState")) (otherwise (lit "hitTestState"))))

(defun button-part-p (cpu a)
  (declare (type isa.avm2:avm2 cpu) (type u32 a))
  (dotimes (i 4 0)
    (when (= (button-part cpu i) a) (return 1))))

(defun tree-button-face (o)
  "the object that shows the state of the button O, or 0"
  (declare (type u32 o))
  (if (= (tree-button-p o) 0) 0 (hle-obj-ref o (button-part *rt-avm2* (tree-button-state o)))))

(defun tree-button-area (o)
  "the object that is the area of the button O for the mouse, or 0"
  (declare (type u32 o))
  (if (= (tree-button-p o) 0) 0 (hle-obj-ref o (button-part *rt-avm2* 3))))

(defun button-construct (cpu o ridx nargs)
  "new SimpleButton(up, over, down, hit)"
  (declare (type isa.avm2:avm2 cpu) (type u32 o nargs) (type u16 ridx))
  (dotimes (i (min nargs 4))
    (when (= (tag-at (+ ridx 1 i)) isa.avm2:+t-obj+)
      (isa.avm2:avm2-obj-set cpu o (button-part cpu i) isa.avm2:+t-obj+ (val-at (+ ridx 1 i)))))
  nil)

(defparameter *button-rec* (make-array (* 7 +btn-max+) :element-type '(unsigned-byte 32) :initial-element 0))
(declaim (type (simple-array u32 (1792)) *button-rec*)) ; the character and the matrix of each record of a state

(defun button-state-object (cpu s part)
  "a new object for the state PART of the button character in slot S"
  (declare (type isa.avm2:avm2 cpu) (type u32 s part))
  (let ((n 0) (kids 0) (all 0))
    (declare (type u32 n kids all))
    (button-parse s)
    (dotimes (k *btn-n*)
      (when (= (logand (ash (aref *btn-flags* k) (- part)) 1) 1)
        (setf (aref *button-rec* (* n 7)) (aref *btn-char* k))
        (dotimes (j 6) (setf (aref *button-rec* (+ (* n 7) 1 j)) (wrap 32 (aref *btn-mat* (+ (* k 6) j)))))
        (setq n (+ n 1))))
    (when (/= n 1)
      (setq all (avm2-make-instance cpu (api-class "Sprite")))
      (when (= all 0) (return-from button-state-object 0)))
    (dotimes (k n)
      (let ((o (tree-char-object cpu (aref *button-rec* (* k 7)))))
        (declare (type u32 o))
        (when (/= o 0)
          (macrolet ((m (j) `(sext 32 (aref *button-rec* (+ (* k 7) 1 ,j)))))
            (tree-set-place cpu o (m 0) (m 1) (m 2) (m 3) (m 4) (m 5)))
          (when (= n 1) (return-from button-state-object o))
          (hle-avm2-child-insert cpu all o kids)
          (setq kids (+ kids 1)))))
    all))

(defun button-parts (cpu o)
  "give the button O of a symbol the objects of its states"
  (declare (type isa.avm2:avm2 cpu) (type u32 o))
  (when (or (= (tree-button-p o) 0) (= (hle-obj-get-int o (lit "chr")) 0)
            (= (hle-obj-get-int o (lit "has parts")) 1))
    (return-from button-parts nil))
  (let ((old *mv-cur-dict*) (s (tree-char-slot o)))
    (declare (type u32 old s))
    (hle-obj-set-int cpu o (lit "has parts") 1)
    (when (/= s #xFFFFFFFF)
      (dotimes (i 4)
        (when (= (hle-obj-find o (button-part cpu i)) 0)
          (let ((p (button-state-object cpu s i)))
            (declare (type u32 p))
            (when (/= p 0)
              (isa.avm2:avm2-obj-set cpu o (button-part cpu i) isa.avm2:+t-obj+ (wrap 64 p)))))))
    (setq *mv-cur-dict* old))
  nil)
