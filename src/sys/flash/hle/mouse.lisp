;;;; mouse.lisp - the mouse events of AVM2, and the parts of a button.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The order of the events is that of [RUFFLE core/src/player.rs, update_mouse_state, and
;;;; core/src/display_object/interactive.rs, event_dispatch_to_avm2].

(in-package :sys.flash)

(declaim (type u32 *mouse-over* *mouse-pressed* *mouse-clicked* *mouse-click-at*))
(defparameter *mouse-over* 0)           ; the object under the mouse, 0 for the stage
(defparameter *mouse-pressed* 0)        ; the object that the button went down on, 0 for none
(defparameter *mouse-clicked* 0)        ; the object of the last click, 0 after a double click
(defparameter *mouse-click-at* 0)       ; the time of that click, milliseconds

;;; ---- what is under the mouse -----------------------------------------------------------------
;;;
;;; [RUFFLE core/src/display_object, mouse_pick_avm2 of movie_clip.rs, avm2_button.rs and edit_text.rs]:
;;; the children that can take a mouse event come before those that cannot, each group from the
;;; top down. An object that takes none lets the ones under it have the event.

(defconstant +pick-miss+ 0)
(defconstant +pick-up+ 1)               ; a hit, for the nearest object above that takes the event
(defconstant +pick-kids+ 65536)
(declaim (type (simple-array u32 (65536)) *pick-kids*) (type u32 *pick-n*))
(defparameter *pick-kids* (make-array +pick-kids+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *pick-n* 0)

(defun pick-parent (o r)
  "the pick R of a child of O as O sees it"
  (declare (type u32 o r))
  (cond ((= r +pick-miss+) r)
        ;; the root of a movie is never a target
        ((and (/= r +pick-up+) (= (hle-avm2-mouse-children-p o) 1) (/= r (aref *mv-obj* 0))
              (= (tree-obj-p (hle-obj-ref r *hle-parent-str*) *hle-loader-class*) 0))
         r)
        ((= (hle-avm2-mouse-enabled-p o) 1) o)
        (t +pick-up+)))

(defun pick-clipped-p (o depth from to sx sy)
  "1 if a timeline mask among the siblings FROM to TO of *PICK-KIDS* hides the child O at DEPTH there"
  (declare (type u32 o depth from to) (type s32 sx sy))
  (let ((i from))
    (declare (type u32 i))
    (loop
      (when (>= i to) (return 0))
      (let* ((m (aref *pick-kids* i)) (e (hle-avm2-dl-entry m)))
        (declare (type u32 m e))
        (when (and (/= m o) (/= e #xFFFFFFFF) (< (aref *dl* (+ e +dl-depth+)) depth)
                   (<= depth (aref *dl* (+ e +dl-clip+))) (= (hle-avm2-point-hit m sx sy 1) 0))
          (return 1)))
      (setq i (+ i 1)))))

(defun pick-tree (o level ma mb mc md mtx mty sx sy)
  "the pick at the stage point (SX, SY) of O, which can take mouse events, under the matrix of its parent"
  (declare (type u32 o level) (type s32 ma mb mc md mtx mty sx sy))
  (when (or (= o 0) (>= level 32) (= (hle-avm2-visible-p o) 0)) (return-from pick-tree +pick-miss+))
  (hle-avm2-mat-of o ma mb mc md mtx mty)
  (when (= (hle-avm2-hit-scroll o sx sy) 0) (return-from pick-tree +pick-miss+))
  (let ((a *hle-hit-a*) (b *hle-hit-b*) (c *hle-hit-c*) (d *hle-hit-d*) (tx *hle-hit-tx*) (ty *hle-hit-ty*)
        (mask (hle-obj-ref o *hle-mask-str*)) (from *pick-n*) (to 0) (up 0) (cpu *rt-avm2*)
        (me (hle-avm2-mouse-enabled-p o)))
    (declare (type s32 a b c d tx ty) (type u32 mask from to up me) (type isa.avm2:avm2 cpu))
    (when (and (/= mask 0) (/= mask o) (= (hle-avm2-point-hit mask sx sy 1) 0))
      (return-from pick-tree +pick-miss+))
    (when (or (= (tree-button-p o) 1) (= (tree-obj-p o (api-class "TextField")) 1))
      (return-from pick-tree
        (if (and (= me 1)
                 (or (/= (hle-avm2-hit-tree o level ma mb mc md mtx mty sx sy 1) 0)
                     (and (= (tree-button-p o) 1)
                          (/= (hle-avm2-hit-tree (tree-button-face o) (+ level 1) a b c d tx ty sx sy 1) 0))))
            o
            +pick-miss+)))
    (let ((kid (hle-obj-ref o *hle-first-str*)))
      (declare (type u32 kid))
      (loop while (and (/= kid 0) (< *pick-n* +pick-kids+)) do
        (setf (aref *pick-kids* *pick-n*) kid)
        (setq *pick-n* (+ *pick-n* 1) kid (hle-obj-ref kid *hle-next-str*))))
    (setq to *pick-n*)
    (dotimes (pass 2)
      (let ((i to))
        (declare (type u32 i))
        (loop while (> i from) do
          (setq i (- i 1))
          (let* ((kid (aref *pick-kids* i)) (e (hle-avm2-dl-entry kid)) (r +pick-miss+))
            (declare (type u32 kid e r))
            (when (and (= (b2i (= (tree-obj-p kid (api-class "InteractiveObject")) 0)) pass)
                       (or (= e #xFFFFFFFF) (= (aref *dl* (+ e +dl-clip+)) 0))
                       (= (hle-avm2-kid-is-mask-p o kid) 0))
              (setq r (cond ((= pass 0) (pick-tree kid (+ level 1) a b c d tx ty sx sy))
                            ((= (hle-avm2-hit-tree kid (+ level 1) a b c d tx ty sx sy 1) 0) +pick-miss+)
                            ((= me 1) o)
                            (t +pick-up+)))
              (when (and (/= r +pick-miss+) (/= e #xFFFFFFFF)
                         (= (pick-clipped-p kid (aref *dl* (+ e +dl-depth+)) from to sx sy) 1))
                (setq r +pick-miss+))
              (cond ((= r +pick-up+) (setq up 1))
                    ((/= r +pick-miss+)
                     (setq *pick-n* from)
                     (return-from pick-tree (pick-parent o r)))))))))
    (setq *pick-n* from)
    (when (= up 1) (return-from pick-tree (pick-parent o +pick-up+)))
    (cond ((or (= (hle-avm2-hit-local a b c d tx ty sx sy) 0)
               (= (hle-avm2-own-hit-p o *hle-hit-lx* *hle-hit-ly* 1) 0))
           +pick-miss+)
          ((= me 1) o)
          (t +pick-up+))))

(defun hle-avm2-pointer-target (x y)
  "the object that takes a mouse event at the stage pixel (X, Y), or the stage"
  (declare (type u32 x y))
  (when (= *hle-stage* 0) (return-from hle-avm2-pointer-target 0))
  (hle-avm2-mask-scan)
  (setq *pick-n* 0)
  (let ((r (pick-tree *hle-stage* 0 65536 0 0 65536 0 0 (hle-m32 (* x 65536)) (hle-m32 (* y 65536)))))
    (declare (type u32 r))
    (if (<= r +pick-up+) *hle-stage* r)))

;;; ---- one event ------------------------------------------------------------------------------

(defun mouse-send (cpu o typ related bubbles)
  "send the mouse event TYP to O, or to the stage for 0"
  (declare (type isa.avm2:avm2 cpu) (type u32 o typ related bubbles))
  (when (= o 0) (setq o *hle-stage*))
  (when (or (= o 0) (/= *rt-stop* +rt-ok+)
            (and (= (tree-button-p o) 1) (= (hle-avm2-obj-prop-bool o (lit "enabled") 1) 0)))
    (return-from mouse-send nil))
  (let ((ev (hle-avm2-new-event cpu typ)))
    (declare (type u32 ev))
    (when (= ev 0) (return-from mouse-send nil))
    (hle-avm2-event-init cpu ev typ 0 bubbles 0 2)
    (hle-avm2-parent-mat o)
    (hle-avm2-mat-of o *hle-hit-a* *hle-hit-b* *hle-hit-c* *hle-hit-d* *hle-hit-tx* *hle-hit-ty*)
    (when (= (hle-avm2-hit-local *hle-hit-a* *hle-hit-b* *hle-hit-c* *hle-hit-d* *hle-hit-tx* *hle-hit-ty*
                                 (hle-m32 (* *ptr-x* 65536)) (hle-m32 (* *ptr-y* 65536)))
             0)
      (setq *hle-hit-lx* 0 *hle-hit-ly* 0))
    (macrolet ((num (name v) `(isa.avm2:avm2-obj-set cpu ev (lit ,name) isa.avm2:+t-num+ ,v))
               (twips (v) `(fdiv :f64 :rne (int-to-f :f64 :rne (floor (+ (* ,v 20) 32768) 65536)) (fconst :f64 20.0)))
               (held (name key) `(isa.avm2:avm2-obj-set cpu ev (lit ,name) isa.avm2:+t-bool+
                                                        (wrap 64 (aref *key-down* ,key)))))
      (num "localX" (twips *hle-hit-lx*))
      (num "localY" (twips *hle-hit-ly*))
      (num "stageX" (int-to-f :f64 :rne *ptr-x*))
      (num "stageY" (int-to-f :f64 :rne *ptr-y*))
      (held "ctrlKey" 17) (held "altKey" 18) (held "shiftKey" 16))
    (isa.avm2:avm2-obj-set cpu ev (lit "buttonDown") isa.avm2:+t-bool+ (wrap 64 (b2i (/= *ptr-down* 0))))
    (isa.avm2:avm2-obj-set cpu ev (lit "relatedObject") (if (= related 0) isa.avm2:+t-null+ isa.avm2:+t-obj+)
                           (wrap 64 related))
    (event-send cpu o ev))
  nil)

(defun mouse-above-p (o below)
  "1 if O is BELOW or an object above it"
  (declare (type u32 o below))
  (loop
    (cond ((= below 0) (return 0))
          ((= below o) (return 1)))
    (setq below (hle-obj-ref below *hle-parent-str*))))

(defun mouse-roll (cpu o typ related)
  "send rollOver or rollOut, which do not bubble, to O and to each object above it that RELATED is not in"
  (declare (type isa.avm2:avm2 cpu) (type u32 o typ related))
  (loop while (and (/= o 0) (/= o *hle-stage*) (= (mouse-above-p o related) 0)) do
    ;; a listener can take the object away
    (let ((up (hle-obj-ref o *hle-parent-str*)))
      (declare (type u32 up))
      (mouse-send cpu o typ related 0)
      (setq o up)))
  nil)

(defun mouse-hover (cpu now)
  "the object under the mouse is NOW, or 0"
  (declare (type isa.avm2:avm2 cpu) (type u32 now))
  (let ((was *mouse-over*))
    (declare (type u32 was))
    (when (/= was now)
      (setq *mouse-over* now)
      (when (/= was 0)
        (mouse-send cpu was (lit "mouseOut") now 1)
        (mouse-roll cpu was (lit "rollOut") now))
      (when (/= now 0)
        (mouse-roll cpu now (lit "rollOver") was)
        (mouse-send cpu now (lit "mouseOver") was 1))))
  nil)

(defun mouse-release (cpu)
  "the button went up: a click, if it went down on the same object"
  (declare (type isa.avm2:avm2 cpu))
  (let ((down *mouse-pressed*) (over *mouse-over*))
    (declare (type u32 down over))
    (mouse-send cpu over (lit "mouseUp") 0 1)
    (setq *mouse-pressed* 0)
    (cond
      ((/= down over) (mouse-send cpu down (lit "releaseOutside") 0 1))
      ((and (/= over 0) (= over *mouse-clicked*) (< (wrap 32 (- *timer-clock* *mouse-click-at*)) 500)
            (= (hle-avm2-obj-prop-bool over (lit "doubleClickEnabled") 0) 1))
       (setq *mouse-clicked* 0)
       (mouse-send cpu over (lit "doubleClick") 0 1))
      (t
       (setq *mouse-clicked* over *mouse-click-at* *timer-clock*)
       (mouse-send cpu over (lit "click") 0 1))))
  nil)

(defun hle-avm2-mouse (cpu kind x y)
  "the mouse at (X, Y) moved (KIND 0), went down (1) or up (2), or is where it was (3)
   -> the object that it is on"
  (declare (type isa.avm2:avm2 cpu) (type u32 kind x y))
  (when (= kind 0) (hle-drag-move cpu))
  (let ((o (hle-avm2-pointer-target x y)))
    (declare (type u32 o))
    (when (= o *hle-stage*) (setq o 0))
    (when (= kind 0) (mouse-send cpu o (lit "mouseMove") 0 1))
    (mouse-hover cpu o)
    (case kind
      (1 (setq *mouse-pressed* o)
         (mouse-send cpu o (lit "mouseDown") 0 1))
      (2 (mouse-release cpu)))
    (if (= o 0) *hle-stage* o)))

;;; ---- dragging -------------------------------------------------------------------------------
;;;
;;; [RUFFLE core/src/player.rs, update_drag]: the object goes where the mouse goes, as far as its
;;; bounds let it, before the events of the move.

(declaim (type u32 *drag-obj* *drag-bound*) (type s64 *drag-dx* *drag-dy* *drag-x0* *drag-y0* *drag-x1* *drag-y1*))
(defparameter *drag-obj* 0)             ; the Sprite that the mouse drags, or 0
(defparameter *drag-dx* 0)              ; the place of the Sprite from the mouse, 16.16 pixels of its parent
(defparameter *drag-dy* 0)
(defparameter *drag-bound* 0)           ; 1 if these are the bounds of its place
(defparameter *drag-x0* 0)
(defparameter *drag-y0* 0)
(defparameter *drag-x1* 0)
(defparameter *drag-y1* 0)

(defun drag-mouse (o)
  "the place of the mouse for the parent of O, into *HLE-HIT-LX* and *HLE-HIT-LY* -> 1, or 0"
  (declare (type u32 o))
  (hle-avm2-parent-mat o)
  (hle-avm2-hit-local *hle-hit-a* *hle-hit-b* *hle-hit-c* *hle-hit-d* *hle-hit-tx* *hle-hit-ty*
                      (hle-m32 (* *ptr-x* 65536)) (hle-m32 (* *ptr-y* 65536))))

(defun drag-place (o key e-word)
  "the coordinate KEY of O, or that of its timeline entry in the word E-WORD of its matrix, 16.16 pixels"
  (declare (type u32 o key e-word))
  (let ((e (hle-avm2-dl-entry o)))
    (declare (type u32 e))
    (if (= e #xFFFFFFFF)
        (hle-fix16 (hle-f64-or (hle-mtx-getf o key 0) (fconst :f64 0.0)))
        (hle-m32 (floor (* (sext 32 (aref *dl* (+ e +dl-mat+ e-word))) 65536) 20)))))

(defun hle-drag-move (cpu)
  "the mouse moved: the dragged Sprite follows, and its dropTarget is what is under the mouse without it"
  (declare (type isa.avm2:avm2 cpu))
  (let ((o *drag-obj*))
    (declare (type u32 o))
    (when (or (= o 0) (= (drag-mouse o) 0)) (return-from hle-drag-move nil))
    (let ((x (+ *hle-hit-lx* *drag-dx*)) (y (+ *hle-hit-ly* *drag-dy*)))
      (declare (type s64 x y))
      (when (= *drag-bound* 1)
        (setq x (max *drag-x0* (min *drag-x1* x)) y (max *drag-y0* (min *drag-y1* y))))
      (macrolet ((place (key v)
                   ;; in steps of a twip
                   `(let ((f (fdiv :f64 :rne
                                   (int-to-f :f64 :rne (sext 32 (wrap 32 (floor (+ (* ,v 20) 32768) 65536))))
                                   (fconst :f64 20.0))))
                      (declare (type u64 f))
                      (hle-mtx-setf cpu o ,key f)
                      (hle-avm2-place-set cpu o ,key isa.avm2:+t-num+ f))))
        (place *hle-x-str* x)
        (place *hle-y-str* y)))
    (let ((shown (hle-avm2-obj-prop-bool o *hle-visible-str* 1)) (under 0))
      (declare (type u32 shown under))
      (isa.avm2:avm2-obj-set cpu o *hle-visible-str* isa.avm2:+t-bool+ 0)
      (setq under (hle-avm2-pointer-target *ptr-x* *ptr-y*))
      (isa.avm2:avm2-obj-set cpu o *hle-visible-str* isa.avm2:+t-bool+ (wrap 64 shown))
      (when (= under *hle-stage*) (setq under 0))
      (isa.avm2:avm2-obj-set cpu o (lit "drop target") (if (= under 0) isa.avm2:+t-null+ isa.avm2:+t-obj+)
                             (wrap 64 under))))
  nil)

(defun drag-start (cpu o nargs base)
  "startDrag(lockCenter, bounds) of O"
  (declare (type isa.avm2:avm2 cpu) (type u32 o nargs) (type u16 base))
  (setq *drag-obj* o *drag-bound* 0 *drag-dx* 0 *drag-dy* 0)
  (when (and (or (= nargs 0) (= (isa.avm2:avm2-to-bool (tag-at (+ base 1)) (val-at (+ base 1))) 0))
             (= (drag-mouse o) 1))
    (setq *drag-dx* (- (drag-place o *hle-x-str* 4) *hle-hit-lx*)
          *drag-dy* (- (drag-place o *hle-y-str* 5) *hle-hit-ly*)))
  (when (and (> nargs 1) (= (tag-at (+ base 2)) isa.avm2:+t-obj+) (/= (val-at (+ base 2)) 0))
    (let ((r (wrap 32 (val-at (+ base 2)))))
      (declare (type u32 r))
      (macrolet ((part (key) `(hle-fix16 (hle-f64-or (hle-mtx-getf r ,key 0) (fconst :f64 0.0)))))
        (setq *drag-bound* 1
              *drag-x0* (part *hle-x-str*) *drag-y0* (part *hle-y-str*)
              *drag-x1* (+ *drag-x0* (part *hle-bw-str*)) *drag-y1* (+ *drag-y0* (part *hle-bh-str*))))))
  (hle-drag-move cpu)
  nil)

(defun hle-mouse-call (cpu o rec a nargs base)
  "the method named by the atom A of O, of the class REC -> 1, or 0 for one that is not here"
  (declare (type isa.avm2:avm2 cpu) (type u32 o rec a nargs) (type u16 base))
  (when (= a 0) (return-from hle-mouse-call 0))
  (let ((c0 (mem-read 8 (+ a isa.avm2:+avm2-str-data+)))
        (ln (mem-read 32 (+ a isa.avm2:+avm2-str-len+) :le)))
    (declare (type u8 c0) (type u32 ln))
    (when (or (/= c0 115) (and (/= ln 8) (/= ln 9))) ; s, stopDrag/startDrag
      (return-from hle-mouse-call 0)))
  (when (/= (sys-child-of rec (api-class "Sprite")) 1) (return-from hle-mouse-call 0))
  (cond ((= a (lit "startDrag")) (drag-start cpu o nargs base))
        ((= a (lit "stopDrag"))
         ;; any Sprite ends the drag, wherever the mouse is by now
         (hle-drag-move cpu)
         (setq *drag-obj* 0))
        (t (return-from hle-mouse-call 0)))
  (setq *rt-find-tag* isa.avm2:+t-undef+ *rt-find-val* 0)
  1)
