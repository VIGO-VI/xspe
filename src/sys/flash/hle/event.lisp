;;;; event.lisp - the constructors and methods of events, and how a dispatcher sends one.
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
  ;; what toString names past eventPhase, where that is not the list of the constructor
  (defparameter *event-texts*
    '(("ErrorEvent" "text") ("IOErrorEvent" "text") ("SecurityErrorEvent" "text")
      ("HTTPStatusEvent" "status" "redirected" "responseURL")
      ("MouseEvent" "localX" "localY" "stageX" "stageY" "relatedObject" "ctrlKey" "altKey" "shiftKey"
       "buttonDown" "delta")))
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
    ((= rec (api-class "EventDispatcher"))
     (when (and (>= nargs 1) (= (tag-at (+ ridx 1)) isa.avm2:+t-obj+) (/= (val-at (+ ridx 1)) 0))
       (isa.avm2:avm2-obj-set cpu o (lit "__hle_target") isa.avm2:+t-obj+ (val-at (+ ridx 1))))
     0)
    ((= rec (api-class "SimpleButton")) (button-construct cpu o ridx nargs) 0)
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

(defmacro ev-ret (tag val)
  "the result of a method; VAL comes first, as its code can set the result too"
  `(progn (setq *rt-find-val* ,val *rt-find-tag* ,tag) 1))

;;; ---- clone and toString ---------------------------------------------------

(defun event-copy (cpu to from key)
  "the event TO gets the property KEY of the event FROM, if FROM holds it"
  (declare (type isa.avm2:avm2 cpu) (type u32 to from key))
  (when (= (hle-obj-find from key) 1)
    (isa.avm2:avm2-obj-set cpu to key (wrap 8 *rt-find-tag*) *rt-find-val*))
  nil)

(defun event-type (ev)
  "the type of the event EV, a string record, or 0"
  (declare (type u32 ev))
  (if (and (= (hle-obj-find ev *hle-type-str*) 1) (= *rt-find-tag* isa.avm2:+t-str+)) (wrap 32 *rt-find-val*) 0))

(defun event-clone (cpu ev)
  "a new event of the builtin class of EV with what its constructor takes [RUFFLE] -> its object, or 0"
  (declare (type isa.avm2:avm2 cpu) (type u32 ev))
  (let* ((rec (event-builtin ev)) (o (isa.avm2:avm2-make-obj cpu rec 8)))
    (declare (type u32 rec o))
    (when (= o 0) (return-from event-clone 0))
    (hle-avm2-event-init cpu o (event-type ev) 0 (hle-obj-get-int ev *hle-ev-bubbles-str*)
                         (hle-obj-get-int ev *hle-ev-cancelable-str*) 2)
    (macrolet ((copies ()
                 `(cond ,@(loop for (name nil nil . fields) in *event-ctors*
                                when fields
                                  collect `((= rec (api-class ,name))
                                            ,@(loop for f in fields
                                                    collect `(event-copy cpu o ev (lit ,(first f)))))))))
      (copies))
    ;; the player holds these two, where the class computes them from the target
    (when (= rec (api-class "MouseEvent"))
      (event-copy cpu o ev (lit "stageX"))
      (event-copy cpu o ev (lit "stageY")))
    o))

(defun event-text (cpu ev s tag val)
  "S and the text of the property of EV that (TAG, VAL) names: a space, the name, = and the value,
   a String in quotes -> a string record, or 0 with *VM2-ERR* set"
  (declare (type isa.avm2:avm2 cpu) (type u32 ev s) (type u8 tag) (type u64 val))
  (let ((key (hle-avm2-val-to-str cpu tag val)) (v 0) (str 0))
    (declare (type u32 key v str))
    (when (or (= s 0) (= key 0) (= *vm2-err* 1)) (return-from event-text 0))
    (when (= (isa.avm2:avm2-mn-bytes cpu (+ key isa.avm2:+avm2-str-data+) (hle-str-len key)) 0)
      (return-from event-text s))
    (avm2-push-rt cpu isa.avm2:+t-obj+ (wrap 64 ev))
    (when (= (vm2-sync cpu +sy-get+ 0 0 0) 0) (return-from event-text 0))
    (setq str (b2i (= isa.avm2:*avm2-res-tag* isa.avm2:+t-str+))
          v (hle-avm2-val-to-str cpu isa.avm2:*avm2-res-tag* isa.avm2:*avm2-res-val*))
    (when (= *vm2-err* 1) (return-from event-text 0))
    (setq s (vm2-cat cpu (vm2-cat cpu (vm2-cat cpu s (lit " ")) key) (if (= str 1) (lit "=\"") (lit "="))))
    (vm2-cat cpu s (if (= str 1) (vm2-cat cpu v (lit "\"")) v))))

(defun event-to-string (cpu ev)
  "the text of an event, from the list of names of its builtin class -> a string record, or 0"
  (declare (type isa.avm2:avm2 cpu) (type u32 ev))
  (let* ((rec (event-builtin ev)) (s (vm2-cat cpu (lit "[") (cls-word rec isa.avm2:+avm2-cls-name+))))
    (declare (type u32 rec s))
    (macrolet ((name (n) `(setq s (event-text cpu ev s isa.avm2:+t-str+ (wrap 64 (lit ,n)))))
               (names ()
                 `(cond ,@(loop for (class nil nil . fields) in *event-ctors*
                                for names = (or (rest (assoc class *event-texts* :test #'equal))
                                                (mapcar #'first fields))
                                when names
                                  collect `((= rec (api-class ,class))
                                            ,@(loop for n in names collect `(name ,n)))))))
      (name "type") (name "bubbles") (name "cancelable") (name "eventPhase")
      (names))
    (if (= s 0) 0 (vm2-cat cpu s (lit "]")))))

;;; ---- dispatchEvent --------------------------------------------------------
;;;
;;; The listeners run one after another, inside dispatchEvent: the caller goes on when the last one
;;; has returned [RUFFLE core/src/avm2/events.rs, dispatch_event].

(defun event-reach (cpu o target ev typ phase)
  "call the listeners that O has now for the event EV of type TYP on TARGET. An error that one of
   them throws is named and stops no other listener."
  (declare (type isa.avm2:avm2 cpu) (type u32 o target ev typ phase))
  (let ((at (isa.avm2:avm2-sp cpu)) (n 0) (cap (b2i (= phase 1))))
    (declare (type u16 at) (type u32 n cap))
    ;; the listeners wait on the stack, as one of them can add or remove another
    (do-listeners (fn c o typ)
      (when (= c cap)
        (avm2-push-rt cpu isa.avm2:+t-fn+ fn)
        (setq n (+ n 1))))
    (when (> n 0)
      (isa.avm2:avm2-obj-set cpu ev *hle-ev-target-str* isa.avm2:+t-obj+ (wrap 64 target))
      ;; at the target the current one is the target, also for the dispatcher that stands for it
      (hle-avm2-event-set-current cpu ev (if (= phase 2) target o) phase))
    (dotimes (i n)
      (when (and (= *rt-stop* +rt-ok+) (= (hle-obj-get-int ev *hle-ev-stopimm-str*) 0))
        (let ((fv (val-at (+ at i))))
          (declare (type u64 fv))
          ;; the receiver of a listener that is no method is the global object
          (avm2-push-rt cpu isa.avm2:+t-null+ 0)
          (avm2-push-rt cpu isa.avm2:+t-obj+ (wrap 64 ev))
          (when (and (= (vm2-sync cpu +sy-apply+ isa.avm2:+t-fn+ fv 1) 0) (= *vm2-err* 1))
            (vm2-name-uncaught cpu)))))
    (setf (isa.avm2:avm2-sp cpu) at))
  nil)

(defun event-send (cpu o ev)
  "send the event EV to the dispatcher O: the objects above its target from the top down, the
   target, and for an event that bubbles the same objects from the bottom up"
  (declare (type isa.avm2:avm2 cpu) (type u32 o ev))
  (let* ((typ (event-type ev)) (own (hle-obj-ref o (lit "__hle_target"))) (target (if (= own 0) o own))
         (at (isa.avm2:avm2-sp cpu)) (n 0) (cur (hle-obj-ref target *hle-parent-str*)))
    (declare (type u32 typ own target n cur) (type u16 at))
    (when (= typ 0) (return-from event-send nil))
    (loop while (and (/= cur 0) (< n 64)) do
      (avm2-push-rt cpu isa.avm2:+t-obj+ (wrap 64 cur))
      (setq cur (hle-obj-ref cur *hle-parent-str*) n (+ n 1)))
    (macrolet ((reach (obj cur phase)
                 `(let ((r ,obj))
                    (declare (type u32 r))
                    (when (= (hle-avm2-event-skip-p ev r ,phase) 0) (event-reach cpu r ,cur ev typ ,phase)))))
      (dotimes (i n) (reach (wrap 32 (val-at (+ at (- n i 1)))) target 1))
      (reach o target 2)
      (when (/= (hle-obj-get-int ev *hle-ev-bubbles-str*) 0)
        (dotimes (i n) (reach (wrap 32 (val-at (+ at i))) target 3))))
    (setf (isa.avm2:avm2-sp cpu) at))
  nil)

(defun event-again (cpu ev)
  "what dispatchEvent sends for EV: EV itself, or what its method clone makes once EV had a target
   -> an event, or 0 with *VM2-ERR* set"
  (declare (type isa.avm2:avm2 cpu) (type u32 ev))
  (let ((name (lit "clone")))
    (declare (type u32 name))
    (cond
      ((= (hle-obj-ref ev *hle-ev-target-str*) 0) ev)
      ((= (vm2-method-of cpu isa.avm2:+t-obj+ (wrap 64 ev) (+ name isa.avm2:+avm2-str-data+) (hle-str-len name)) 0)
       (event-clone cpu ev))
      (t
       (let ((ft isa.avm2:*avm2-res-tag*) (fv isa.avm2:*avm2-res-val*))
         (declare (type u8 ft) (type u64 fv))
         (avm2-push-rt cpu isa.avm2:+t-obj+ (wrap 64 ev))
         (cond
           ((= (vm2-sync cpu +sy-apply+ ft fv 0) 0) 0)
           ((and (= isa.avm2:*avm2-res-tag* isa.avm2:+t-obj+) (/= isa.avm2:*avm2-res-val* 0))
            (wrap 32 isa.avm2:*avm2-res-val*))
           (t (g3-throw cpu (lit "TypeError") 2007 (lit "Parameter event must be non-null.")))))))))

(defun event-dispatch (cpu o base)
  "dispatchEvent of O with the argument above BASE: the result is false if a listener cancelled it"
  (declare (type isa.avm2:avm2 cpu) (type u32 o) (type u16 base))
  (let ((ev (if (= (tag-at (+ base 1)) isa.avm2:+t-obj+) (wrap 32 (val-at (+ base 1))) 0)))
    (declare (type u32 ev))
    (if (= ev 0)
        (g3-throw cpu (lit "TypeError") 1009
                  (lit "Cannot access a property or method of a null object reference."))
        (setq ev (event-again cpu ev)))
    (when (/= ev 0) (event-send cpu o ev))
    (ev-ret isa.avm2:+t-bool+ (if (= ev 0) 0 (wrap 64 (b2i (= (hle-obj-get-int ev *hle-ev-defprev-str*) 0)))))))

(defun event-will-trigger (o typ)
  "1 if O or an object above it has a listener for the type TYP"
  (declare (type u32 o typ))
  (let ((n 0))
    (declare (type u32 n))
    (loop
      (when (or (= o 0) (= n 64)) (return 0))
      (when (= (hle-listener-has o typ) 1) (return 1))
      (setq o (hle-obj-ref o *hle-parent-str*) n (+ n 1)))))

(defun hle-event-call (cpu o rec a nargs base)
  "the native method of an event or a dispatcher O of the class REC that the atom A names
   -> 1 with its result, or 0 for another method"
  (declare (type isa.avm2:avm2 cpu) (type u32 o rec a nargs) (type u16 base))
  (when (= a 0) (return-from hle-event-call 0))
  (let ((c0 (mem-read 8 (+ a isa.avm2:+avm2-str-data+)))
        (ln (mem-read 32 (+ a isa.avm2:+avm2-str-len+) :le)))
    (declare (type u8 c0) (type u32 ln))
    (when (or (and (/= ln 5) (/= ln 8) (/= ln 11) (/= ln 13) (/= ln 14))
              (and (/= c0 99) (/= c0 100) (/= c0 102) (/= c0 116) (/= c0 119))) ; c, d, f, t, w
      (return-from hle-event-call 0)))
  (cond
    ((and (= a (lit "dispatchEvent")) (= nargs 1)) (event-dispatch cpu o base))
    ((and (= a (lit "willTrigger")) (= nargs 1))
     (ev-ret isa.avm2:+t-bool+
             (wrap 64 (event-will-trigger o (hle-avm2-val-to-str cpu (tag-at (+ base 1)) (val-at (+ base 1)))))))
    ((and (= a (lit "clone")) (/= (sys-child-of rec *hle-eventobj-class*) 0))
     (ev-ret isa.avm2:+t-obj+ (wrap 64 (event-clone cpu o))))
    ((and (= a (lit "toString")) (/= (sys-child-of rec *hle-eventobj-class*) 0))
     (ev-ret isa.avm2:+t-str+ (wrap 64 (event-to-string cpu o))))
    ((and (= a (lit "formatToString")) (>= nargs 1)
          (/= (sys-child-of rec *hle-eventobj-class*) 0))
     (let ((s (vm2-cat cpu (lit "[") (hle-avm2-val-to-str cpu (tag-at (+ base 1)) (val-at (+ base 1))))))
       (declare (type u32 s))
       (loop for i of-type u32 from 2 to nargs do
         (setq s (event-text cpu o s (tag-at (+ base i)) (val-at (+ base i)))))
       (ev-ret isa.avm2:+t-str+ (if (= s 0) 0 (wrap 64 (vm2-cat cpu s (lit "]")))))))
    (t 0)))
