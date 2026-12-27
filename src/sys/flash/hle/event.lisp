;;;; event.lisp - constructors whose arguments are properties, and the class of each event the player sends.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The parameters and their defaults are those of [RUFFLE core/src/avm2/globals/flash/events/*.as]
;;;; and [RUFFLE core/src/avm2/globals/flash/geom/ColorTransform.as].

(in-package :sys.flash)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defparameter *event-ctors*
    ;; (class bubbles cancelable (property kind default)...), after type, bubbles and cancelable
    '(("Event" 0 0) ("TimerEvent" 0 0)
      ("ActivityEvent" 0 0 ("activating" :bool 0))
      ("AsyncErrorEvent" 0 0 ("text" :str "") ("error" :obj))
      ("ContextMenuEvent" 0 0 ("mouseTarget" :obj) ("contextMenuOwner" :obj))
      ("DataEvent" 0 0 ("data" :str ""))
      ("ErrorEvent" 0 0 ("text" :str "") ("errorID" :int 0))
      ("FocusEvent" 1 0 ("relatedObject" :obj) ("shiftKey" :bool 0) ("keyCode" :int 0))
      ("FullScreenEvent" 0 0 ("fullScreen" :bool 0) ("interactive" :bool 0))
      ("HTTPStatusEvent" 0 0 ("status" :int 0) ("redirected" :bool 0))
      ("IOErrorEvent" 0 0 ("text" :str "") ("errorID" :int 0))
      ("KeyboardEvent" 1 0 ("charCode" :int 0) ("keyCode" :int 0) ("keyLocation" :int 0)
       ("ctrlKey" :bool 0) ("altKey" :bool 0) ("shiftKey" :bool 0))
      ("MouseEvent" 1 0 ("localX" :num #x7FF8000000000000) ("localY" :num #x7FF8000000000000)
       ("relatedObject" :obj) ("ctrlKey" :bool 0) ("altKey" :bool 0) ("shiftKey" :bool 0)
       ("buttonDown" :bool 0) ("delta" :int 0))
      ("NetStatusEvent" 0 0 ("info" :obj))
      ("ProgressEvent" 0 0 ("bytesLoaded" :num 0) ("bytesTotal" :num 0))
      ("SampleDataEvent" 0 0 ("position" :num 0) ("data" :obj))
      ("SecurityErrorEvent" 0 0 ("text" :str "") ("errorID" :int 0))
      ("StatusEvent" 0 0 ("code" :str "") ("level" :str ""))
      ("SyncEvent" 0 0 ("changeList" :obj))
      ("TextEvent" 0 0 ("text" :str ""))
      ("UncaughtErrorEvent" 1 1 ("error" :obj))))
  (defparameter *color-fields*
    '("redMultiplier" "greenMultiplier" "blueMultiplier" "alphaMultiplier"
      "redOffset" "greenOffset" "blueOffset" "alphaOffset"))
  (defun ctor-field (spec at)
    "the form that gives property SPEC the constructor argument AT, or its default"
    (destructuring-bind (name kind &optional (def 0)) spec
      `(ctor-put cpu o ridx nargs ,at (lit ,name) ,(position kind '(:obj :num :int :bool :str))
                 ,(if (stringp def) `(wrap 64 (lit ,def)) def)))))

(defun ctor-put (cpu o ridx nargs at key kind def)
  "give the property KEY of O the constructor argument AT as KIND, 0 object, 1 Number, 2 int,
   3 Boolean or 4 String, or the default DEF"
  (declare (type isa.avm2:avm2 cpu) (type u32 o nargs at key kind) (type u16 ridx) (type u64 def))
  (let ((tg isa.avm2:+t-undef+) (v def) (given (b2i (< at nargs))))
    (declare (type u8 tg) (type u64 v) (type u32 given))
    (when (= given 1) (setq tg (tag-at (+ ridx 1 at)) v (val-at (+ ridx 1 at))))
    (case kind
      (0 (when (<= tg isa.avm2:+t-null+) (setq tg isa.avm2:+t-null+ v 0)))
      (1 (when (= given 1) (setq v (isa.avm2:avm2-to-f64 tg v)))
       (setq tg isa.avm2:+t-num+))
      (2 (when (= given 1) (setq v (wrap 64 (isa.avm2:avm2-to-u32 tg v))))
       (setq tg isa.avm2:+t-int+))
      (3 (when (= given 1) (setq v (wrap 64 (isa.avm2:avm2-to-bool tg v))))
       (setq tg isa.avm2:+t-bool+))
      (t (cond ((= given 0) (setq tg isa.avm2:+t-str+))
               ((<= tg isa.avm2:+t-null+) (setq tg isa.avm2:+t-null+ v 0))
               (t (setq v (wrap 64 (hle-avm2-val-to-str cpu tg v)) tg isa.avm2:+t-str+)))))
    (isa.avm2:avm2-obj-set cpu o key tg v))
  nil)

(defmacro event-fields (rec)
  "store what the constructor of the event class REC stores past type, bubbles and cancelable"
  `(cond ,@(loop for (name nil nil . fields) in *event-ctors*
                 when fields
                   collect `((= ,rec (api-class ,name))
                             ,@(loop for f in fields for i from 3 collect (ctor-field f i))))))

(defmacro event-flag (rec which)
  "the default of bubbles (WHICH 1) or cancelable (WHICH 2) of the event class REC"
  `(b2i (or ,@(loop for c in *event-ctors*
                    when (= (nth which c) 1) collect `(= ,rec (api-class ,(first c)))))))

(defun event-builtin (o)
  "the nearest builtin class of O"
  (declare (type u32 o))
  (let ((c (if (= o 0) 0 (avm2-obj-cls o))))
    (declare (type u32 c))
    (loop
      (when (or (= c 0) (= (cls-word c isa.avm2:+avm2-cls-inst+) 0)) (return c))
      (setq c (cls-word c isa.avm2:+avm2-cls-sup+)))))

(defun hle-avm2-ctor (cpu rec o ridx nargs)
  "run the constructor of the builtin class of O if its arguments are properties; REC is the class
   whose natives O answers -> 1, or 0"
  (declare (type isa.avm2:avm2 cpu) (type u32 rec o nargs) (type u16 ridx))
  (setq rec (event-builtin o))
  (cond
    ((= o 0) 0)
    ((= (sys-child-of rec *hle-eventobj-class*) 1)
     (let ((typ (if (>= nargs 1) (hle-avm2-val-to-str cpu (tag-at (+ ridx 1)) (val-at (+ ridx 1))) 0))
           (bub (if (>= nargs 2) (isa.avm2:avm2-to-bool (tag-at (+ ridx 2)) (val-at (+ ridx 2))) (event-flag rec 1)))
           (can (if (>= nargs 3) (isa.avm2:avm2-to-bool (tag-at (+ ridx 3)) (val-at (+ ridx 3))) (event-flag rec 2))))
       (declare (type u32 typ bub can))
       (hle-avm2-event-init cpu o typ 0 bub can 2)
       (event-fields rec)
       1))
    ((= rec (api-class "ColorTransform"))
     (macrolet ((fields ()
                  `(progn ,@(loop for n in *color-fields* for i from 0
                                  collect (ctor-field (list n :num (if (< i 4) #x3FF0000000000000 0)) i)))))
       (fields))
     1)
    (t 0)))

(defmacro event-class-cases (a &rest cases)
  `(cond ,@(loop for (class . types) in cases
                 collect `((or ,@(loop for ty in types collect `(= ,a (lit ,ty)))) (api-class ,class)))
         (t *hle-eventobj-class*)))

(defun hle-avm2-event-class (cpu typ)
  "the class of the event of type TYP that the player sends"
  (declare (type isa.avm2:avm2 cpu) (type u32 typ))
  (let ((a (isa.avm2:avm2-atom cpu typ)))
    (declare (type u32 a))
    (event-class-cases a
      ("MouseEvent" "click" "doubleClick" "mouseDown" "mouseMove" "mouseOut" "mouseOver" "mouseUp"
                    "mouseWheel" "rollOut" "rollOver" "releaseOutside")
      ("KeyboardEvent" "keyDown" "keyUp")
      ("TimerEvent" "timer" "timerComplete")
      ("FocusEvent" "focusIn" "focusOut" "keyFocusChange" "mouseFocusChange")
      ("ProgressEvent" "progress" "socketData")
      ("IOErrorEvent" "ioError")
      ("SecurityErrorEvent" "securityError")
      ("HTTPStatusEvent" "httpStatus")
      ("NetStatusEvent" "netStatus")
      ("SampleDataEvent" "sampleData")
      ("TextEvent" "link" "textInput"))))

(defun hle-avm2-new-event (cpu typ)
  "a new event of type TYP, of the class that the player sends for it -> its object, or 0"
  (declare (type isa.avm2:avm2 cpu) (type u32 typ))
  (let* ((rec (hle-avm2-event-class cpu typ)) (o (isa.avm2:avm2-make-obj cpu rec 8))
         (ridx 0) (nargs 0))
    (declare (type u32 rec o nargs) (type u16 ridx))
    (when (/= o 0) (event-fields rec))
    o))
