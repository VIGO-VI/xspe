;;;; vm2.lisp - AVM2 names at run time: property access, calls, construction, errors, script start.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; An operation that names a property raises, and this file answers it. The order of a lookup
;;;; is that of the player: traits, elements, dynamic properties, prototypes; a name that none
;;;; of these has goes to the native methods of the builtin class (hle/).
;;;;
;;;; A handler returns one of:
;;;;   1  the result is on the stack (or in *AVM2-RES-...*) and the operation is done
;;;;   2  a guest frame was entered, whose return completes the operation
;;;;   3  an error was thrown to its handler
;;;;   0  the machine stopped

(in-package :sys.flash)

(defmacro tag-at (i) `(aref (isa.avm2:avm2-tags cpu) (wrap 16 ,i)))
(defmacro val-at (i) `(aref (isa.avm2:avm2-vals cpu) (wrap 16 ,i)))
(defmacro link-at (slot) `(val-at (+ (isa.avm2:avm2-fl cpu) ,slot)))
(defmacro lit (s) `(isa.avm2:avm2-make-str-lit cpu ,s))
(defmacro res (tag val)
  ;; VAL can call a function that leaves its own result there, so the tag goes last
  `(progn (setq isa.avm2:*avm2-res-val* ,val isa.avm2:*avm2-res-tag* ,tag) 1))
(defmacro cls-word (rec off) `(mem-read 32 (+ ,rec ,off)))

(declaim (type u32 *rt-name-attr*) (type u8 *rt-find-tag*) (type u64 *rt-find-val*))
(defparameter *rt-name-attr* 0)
(defparameter *rt-find-tag* 0)
(defparameter *rt-find-val* 0)

(declaim (type u32 *vm2-err* *vm2-sync* *vm2-miss-n* *vm2-native-dom* *hle-name-atom*))
(defparameter *vm2-native-dom* 0)       ; the builtin classes by name
(defparameter *hle-name-atom* 0)        ; caller-supplied interned atom for hle-avm2-call/get/set
(defparameter *vm2-err* 0)              ; 1 while a thrown value waits for a native to end
(defparameter *vm2-sync* 0)             ; nesting depth of synchronous calls
(defparameter *vm2-miss-n* 0)
(defparameter *vm2-miss* (make-array 512 :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *vm2-err-seen-n* 0)
(defparameter *vm2-err-seen* (make-array 64 :element-type '(unsigned-byte 32) :initial-element 0))

;;; ---- helpers that the natives share ----------------------------------------------

(defun avm2-push-rt (cpu tg vl)
  (declare (type isa.avm2:avm2 cpu) (type u8 tg) (type u64 vl))
  (let ((s (isa.avm2:avm2-sp cpu)))
    (setf (aref (isa.avm2:avm2-tags cpu) s) tg
          (aref (isa.avm2:avm2-vals cpu) s) vl
          (isa.avm2:avm2-sp cpu) (wrap 16 (+ s 1)))))

(defun avm2-advance (cpu)
  "end the operation that raised -> 1"
  (declare (type isa.avm2:avm2 cpu))
  (let ((npc (isa.avm2:avm2-npc cpu)))
    (setf (isa.avm2:avm2-pc cpu) npc
          (isa.avm2:avm2-exc cpu) 0
          (isa.avm2:avm2-xarg cpu) 0)
    1))

(defun avm2-key-str (cpu tag val)
  "a string record for the property key (TAG, VAL), or 0"
  (declare (type isa.avm2:avm2 cpu) (type u8 tag) (type u64 val))
  (if (or (= tag isa.avm2:+t-str+) (= tag isa.avm2:+t-int+) (= tag isa.avm2:+t-uint+)
          (= tag isa.avm2:+t-num+))
      (isa.avm2:avm2-prim-str cpu tag val)
      0))

(defun avm2-obj-cls (o)
  "the class record of AVM2 object O"
  (declare (type u32 o))
  (when (= o 0) (return-from avm2-obj-cls 0))
  (with-isa (isa.avm2:avm2) (mem 32 (+ o isa.avm2:+avm2-obj-cls+))))

(defun avm2-arr-len (obj)
  "the length of an AVM2 array object"
  (declare (type u32 obj))
  (when (= obj 0) (return-from avm2-arr-len 0))
  (with-isa (isa.avm2:avm2) (mem 32 (+ obj isa.avm2:+avm2-obj-length+))))

(defun avm2-obj-find-raw (obj ea len)
  "find the dynamic or native property of OBJ named by LEN bytes at EA
   -> 1 (setting *RT-FIND-TAG*, *RT-FIND-VAL*) or 0"
  (declare (type u32 obj ea len))
  (if (= (isa.avm2:avm2-obj-get-bytes *rt-avm2* obj ea len) 1)
      (progn (setq *rt-find-tag* isa.avm2:*avm2-res-tag* *rt-find-val* isa.avm2:*avm2-res-val*) 1)
      0))

(defun avm2-obj-del-raw (obj ea len)
  "delete the property named LEN bytes at EA from OBJ -> 1 if removed, or 0"
  (declare (type u32 obj ea len))
  (isa.avm2:avm2-obj-del *rt-avm2* obj ea len))

(defun avm2-class-super (cpu rec)
  "the superclass record of REC, or 0"
  (declare (type isa.avm2:avm2 cpu) (type u32 rec) (ignore cpu))
  (if (= rec 0) 0 (cls-word rec isa.avm2:+avm2-cls-sup+)))

(defun avm2-class-is-display (cpu cls)
  "1 if CLS is a display class, builtin or not"
  (declare (type isa.avm2:avm2 cpu) (type u32 cls))
  (avm2-class-has-super cpu cls (lit "flash.display::DisplayObject")))

(defun avm2-class-has-super (cpu cls name)
  "1 if CLS or a superclass has the qualified name NAME, an atom"
  (declare (type isa.avm2:avm2 cpu) (type u32 cls name) (ignore cpu))
  (let ((c cls) (k 0))
    (declare (type u32 c k))
    (loop
      (when (or (= c 0) (> k 255)) (return 0))
      (when (= (cls-word c isa.avm2:+avm2-cls-name+) name) (return 1))
      (setq c (cls-word c isa.avm2:+avm2-cls-sup+) k (+ k 1)))))

(defun rt-abc-of-ea (ea)
  "the ABC index whose source bytes hold EA -> its address, or 0"
  (declare (type u32 ea))
  (let ((k 0))
    (declare (type u32 k))
    (loop
      (when (>= k *rt-abc-count*) (return 0))
      (let ((a (aref *rt-abcs* k))
            (e (aref *rt-abc-end* k)))
        (declare (type u32 a e))
        (when (and (>= ea a) (< ea e)) (return a)))
      (setq k (+ k 1)))))

(defun rt-class-unit (cpu inst)
  "the ABC index of the unit that holds INST, or the current unit"
  (declare (type isa.avm2:avm2 cpu) (type u32 inst))
  (let ((u (rt-abc-of-ea inst)))
    (declare (type u32 u))
    (if (= u 0) (isa.avm2:avm2-abc cpu) u)))

(defun vm2-slot-named (cpu rec ea len)
  "the slot number of the variable of class REC named LEN bytes at EA, or 0"
  (declare (type isa.avm2:avm2 cpu) (type u32 rec ea len))
  (if (or (= rec 0) (= (isa.avm2:avm2-mn-bytes cpu ea len) 0))
      0
      (let ((e (isa.avm2:avm2-vt-find cpu (cls-word rec isa.avm2:+avm2-cls-vt+) 1)))
        (declare (type u32 e))
        (if (and (/= e 0) (<= (cls-word e isa.avm2:+ve-kind+) isa.avm2:+vk-const+))
            (cls-word e isa.avm2:+ve-slot+)
            0))))

;;; ---- errors ------------------------------------------------------------------------

(defun vm2-cat (cpu a b)
  (declare (type isa.avm2:avm2 cpu) (type u32 a b))
  (isa.avm2:avm2-concat-str cpu a b))

(defun vm2-error-name (rec)
  "the name that an instance of the Error class REC gets [RUFFLE]: the classes of the language set their
   own, and those of flash.errors and of the movie keep that of Error"
  (declare (type u32 rec))
  (loop while (and (/= rec 0) (/= (cls-word rec isa.avm2:+avm2-cls-inst+) 0)) do
    (setq rec (cls-word rec isa.avm2:+avm2-cls-sup+)))
  (if (= (vm2-core-class-p rec) 1)
      (cls-word rec isa.avm2:+avm2-cls-name+)
      (let ((cpu *rt-avm2*)) (declare (type isa.avm2:avm2 cpu)) (lit "Error"))))

(defun vm2-error-fill (cpu o tag val id)
  "give the Error O the message (TAG, VAL), its class's name and the number ID"
  (declare (type isa.avm2:avm2 cpu) (type u32 o id) (type u8 tag) (type u64 val))
  (isa.avm2:avm2-obj-set cpu o (lit "message") tag val)
  (isa.avm2:avm2-obj-set cpu o (lit "name") isa.avm2:+t-str+ (wrap 64 (vm2-error-name (avm2-obj-cls o))))
  (isa.avm2:avm2-obj-set cpu o (lit "errorID") isa.avm2:+t-int+ (wrap 64 id))
  nil)

(defun vm2-make-error (cpu cls msg id)
  "an Error object of the builtin class named by the atom CLS -> its address, or 0"
  (declare (type isa.avm2:avm2 cpu) (type u32 cls msg id))
  (let* ((rec (vm2-builtin cpu cls))
         (o (isa.avm2:avm2-make-obj cpu rec 4)))
    (declare (type u32 rec o))
    (when (/= o 0) (vm2-error-fill cpu o isa.avm2:+t-str+ (wrap 64 msg) id))
    o))

(defun vm2-builtin (cpu name)
  "the record of the builtin class whose unqualified name is the atom NAME, or 0"
  (declare (type isa.avm2:avm2 cpu) (type u32 name) (ignore cpu))
  (let ((r 0))
    (declare (type u32 r))
    (when (and (/= *vm2-native-dom* 0) (/= name 0))
      (isa.avm2:do-vt-named (e *vm2-native-dom* name)
        (setq r (cls-word e isa.avm2:+ve-slot+))
        (return)))
    r))

(defun vm2-throw (cpu cls id msg)
  "throw an error of class CLS (an atom) with the text MSG, a string record -> 3, or 0"
  (declare (type isa.avm2:avm2 cpu) (type u32 cls id msg))
  ;; without the builtin classes (the mle and lle modes) no Error class exists to make: stop, and
  ;; name the class with the reason
  (when (= *vm2-native-dom* 0)
    (let ((s (vm2-cat cpu (vm2-cat cpu cls (lit ": ")) msg)))
      (declare (type u32 s))
      (set-stop-name (+ s isa.avm2:+avm2-str-data+) (hle-str-len s))
      (return-from vm2-throw
        (stop (if (= (isa.avm2:avm2-str-eq cls (lit "ReferenceError")) 1) +rt-no-global+ +rt-pending+) 0))))
  (let* ((head (vm2-cat cpu (lit "Error #") (isa.avm2:avm2-index-str cpu id)))
         (o (vm2-make-error cpu cls (vm2-cat cpu (vm2-cat cpu head (lit ": ")) msg) id)))
    (declare (type u32 head o))
    (when (>= *fmt-verbose* 1)
      (let ((logp (if (>= *fmt-verbose* 2) 1 0)))
        (declare (type u32 logp))
        (when (= logp 0)
          (let ((seen 0))
            (declare (type u32 seen))
            (dotimes (i *vm2-err-seen-n*)
              (when (= (aref *vm2-err-seen* i) id) (setq seen 1)))
            (when (and (= seen 0) (< *vm2-err-seen-n* 64))
              (setf (aref *vm2-err-seen* *vm2-err-seen-n*) id
                    *vm2-err-seen-n* (+ *vm2-err-seen-n* 1))
              (setq logp 1))))
        (when (= logp 1)
          (host-write-string "flash: error #") (host-write-udec id)
          (host-write-string ": ")
          (dotimes (i (min (hle-str-len msg) 120))
            (host-write-char (mem-read 8 (+ msg isa.avm2:+avm2-str-data+ i))))
          (host-newline))))
    (setf (isa.avm2:avm2-xtag cpu) isa.avm2:+t-obj+
          (isa.avm2:avm2-xval cpu) (wrap 64 o))
    (setq *vm2-err* 0)
    (isa.avm2:avm2-deliver cpu)
    3))

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun cat-form (parts)
    (flet ((one (p) (if (stringp p) `(lit ,p) p)))
      (if (rest parts)
          `(vm2-cat cpu ,(cat-form (butlast parts)) ,(one (first (last parts))))
          (one (first parts))))))

(defmacro throw-type (id &rest parts)
  `(vm2-throw cpu (lit "TypeError") ,id ,(cat-form parts)))
(defmacro throw-ref (id &rest parts)
  `(vm2-throw cpu (lit "ReferenceError") ,id ,(cat-form parts)))
(defmacro throw-range (id &rest parts)
  `(vm2-throw cpu (lit "RangeError") ,id ,(cat-form parts)))

(defun vm2-throw-code (cpu id)
  "throw the error ID, whose text has no argument -> 3"
  (declare (type isa.avm2:avm2 cpu) (type u32 id))
  (case id
    (1009 (throw-type 1009 "Cannot access a property or method of a null object reference."))
    (1010 (throw-type 1010 "A term is undefined and has no properties."))
    (1006 (throw-type 1006 "value is not a function."))
    (1007 (throw-type 1007 "Instantiation attempted on a non-constructor."))
    (1040 (throw-type 1040 "The right-hand side of instanceof must be a class or function."))
    (1041 (throw-type 1041 "The right-hand side of operator must be a class."))
    (1506 (throw-range 1506 "The specified range is invalid."))
    (1023 (vm2-throw cpu (lit "StackOverflowError") 1023 (lit "Stack overflow occurred.")))
    (otherwise (throw-type id "Type Coercion failed."))))

(defun vm2-type-name (cpu tag val)
  "the name of the value (TAG, VAL) in an error text"
  (declare (type isa.avm2:avm2 cpu) (type u8 tag) (type u64 val))
  (let ((c (isa.avm2:avm2-val-class cpu tag val)))
    (declare (type u32 c))
    (cond ((and (= tag isa.avm2:+t-obj+) (/= c 0) (/= (cls-word c isa.avm2:+avm2-cls-name+) 0))
           (vm2-dotted cpu (cls-word c isa.avm2:+avm2-cls-name+)))
          ((= tag isa.avm2:+t-obj+) (lit "Object"))
          ((= tag isa.avm2:+t-arr+) (lit "Array"))
          ((= tag isa.avm2:+t-cls+) (lit "Class"))
          ((= tag isa.avm2:+t-fn+) (lit "Function"))
          (t (isa.avm2:avm2-prim-str cpu tag val)))))

(defun vm2-dotted (cpu s)
  "the qualified name S with a dot in place of the two colons"
  (declare (type isa.avm2:avm2 cpu) (type u32 s))
  (let* ((n (hle-str-len s)) (d (+ s isa.avm2:+avm2-str-data+)) (at n))
    (declare (type u32 n d at))
    (dotimes (i n)
      (when (= (mem-read 8 (+ d i)) 58) (setq at i) (return)))
    (if (>= (+ at 2) n)
        s
        (vm2-cat cpu (vm2-cat cpu (isa.avm2:avm2-atom-bytes cpu d at) (lit "."))
                 (isa.avm2:avm2-atom-bytes cpu (+ d at 2) (- n at 2))))))

(defun hle-str-len (s)
  "the byte length of string record S"
  (declare (type u32 s))
  (if (= s 0) 0 (with-isa (isa.avm2:avm2) (mem 32 (+ s isa.avm2:+avm2-str-len+)))))

(defun vm2-missing (cpu tag val)
  "name a native property or method that the kit does not have, one time"
  (declare (type isa.avm2:avm2 cpu) (type u8 tag) (type u64 val))
  (let ((a (vm2-atom cpu)) (seen 0))
    (declare (type u32 a seen))
    (dotimes (i *vm2-miss-n*)
      (when (= (aref *vm2-miss* i) a) (setq seen 1) (return)))
    (when (and (= seen 0) (< *vm2-miss-n* 512) (/= a 0))
      (setf (aref *vm2-miss* *vm2-miss-n*) a)
      (setq *vm2-miss-n* (+ *vm2-miss-n* 1))
      (let ((s (vm2-type-name cpu tag val)))
        (declare (type u32 s))
        (host-write-string "flash: missing ")
        (host-write-bytes (+ s isa.avm2:+avm2-str-data+) (hle-str-len s))
        (host-write-string ".")
        (host-write-bytes (+ a isa.avm2:+avm2-str-data+) (hle-str-len a))
        (host-newline)))
    1))

;;; ---- names -------------------------------------------------------------------------

(defun vm2-atom (cpu)
  "the atom of the loaded name; a number is spelled when it is first needed"
  (declare (type isa.avm2:avm2 cpu))
  (when (and (= isa.avm2:*mn-atom* 0) (/= isa.avm2:*mn-idx* #xFFFFFFFF))
    (setq isa.avm2:*mn-atom* (isa.avm2:avm2-index-atom cpu isa.avm2:*mn-idx*)))
  isa.avm2:*mn-atom*)

(defun vm2-name-value (cpu tag val)
  "make the value (TAG, VAL) the loaded name -> 1, or 0 if its toString threw"
  (declare (type isa.avm2:avm2 cpu) (type u8 tag) (type u64 val))
  (setq isa.avm2:*mn-ktag* tag isa.avm2:*mn-kval* val isa.avm2:*mn-idx* #xFFFFFFFF
        isa.avm2:*mn-atom* 0 isa.avm2:*mn-key* 0)
  (cond
    ((or (= tag isa.avm2:+t-uint+) (and (= tag isa.avm2:+t-int+) (>= (sext 32 val) 0)))
     (setq isa.avm2:*mn-idx* (wrap 32 val)))
    ((and (= tag isa.avm2:+t-num+)
          (= (feq :f64 val (int-to-f :f64 :rne (isa.avm2:avm2-to-u32 tag val))) 1)
          (/= (isa.avm2:avm2-to-u32 tag val) #xFFFFFFFF))
     (setq isa.avm2:*mn-idx* (isa.avm2:avm2-to-u32 tag val)))
    (t
     (let ((s 0) (ns isa.avm2:*mn-ns*) (set isa.avm2:*mn-set*) (un isa.avm2:*mn-unit*)
           (at isa.avm2:*mn-attr*))
       (declare (type u32 s ns set un at))
       (setq s (if (= (isa.avm2:avm2-obj-tag tag) 1)
                   (hle-avm2-val-to-str cpu tag val)
                   (isa.avm2:avm2-prim-str cpu tag val)))
       ;; a toString call can load other names
       (setq isa.avm2:*mn-ns* ns isa.avm2:*mn-set* set isa.avm2:*mn-unit* un isa.avm2:*mn-attr* at
             isa.avm2:*mn-ktag* tag isa.avm2:*mn-kval* val isa.avm2:*mn-key* 0)
       (when (or (= s 0) (= *vm2-err* 1)) (return-from vm2-name-value 0))
       (setq isa.avm2:*mn-atom* (isa.avm2:avm2-atom cpu s)
             isa.avm2:*mn-idx* (isa.avm2:avm2-bytes-index (+ s isa.avm2:+avm2-str-data+) (hle-str-len s))))))
  1)

(defun vm2-name-arg (cpu tag val)
  "make the value (TAG, VAL), which can be a QName, the loaded name -> as VM2-NAME-VALUE"
  (declare (type isa.avm2:avm2 cpu) (type u8 tag) (type u64 val))
  (if (= (hle-avm2-qname-load cpu tag val) 1) 1 (vm2-name-value cpu tag val)))

(defun vm2-dict-p (o)
  "1 if O is a Dictionary"
  (declare (type u32 o))
  (b2i (and (/= o 0) (/= *hle-dictionary-class* 0) (= (vm2-family o) *hle-dictionary-class*))))

(defun vm2-family (o)
  "the builtin class record whose natives the object O answers, or 0"
  (declare (type u32 o))
  (isa.avm2:avm2-class-family (avm2-obj-cls o)))

(defun vm2-load-name (cpu mn above)
  "load multiname MN of the running unit, whose run-time parts are below the ABOVE top
   operands; remove these parts -> the index of the receiver, or #xFFFF after a throw"
  (declare (type isa.avm2:avm2 cpu) (type u32 mn above))
  (let* ((unit (isa.avm2:avm2-abc cpu))
         (n (isa.avm2:avm2-mn-static cpu unit mn))
         (sp (isa.avm2:avm2-sp cpu))
         (at (wrap 16 (- sp above n))))
    (declare (type u32 unit n) (type u16 sp at))
    (setq *rt-name-attr* isa.avm2:*mn-attr*)
    (when (> n 0)
      (let ((lazy (isa.avm2:avm2-mn-lazy-p unit mn)))
        (declare (type u32 lazy))
        (when (or (= n 2) (= lazy 0))
          (let ((ns (hle-avm2-ns-uri cpu (tag-at at) (val-at at))))
            (declare (type u32 ns))
            (setq isa.avm2:*mn-ns* (if (= ns 0) isa.avm2:+ns-any+ ns) isa.avm2:*mn-set* 0)))
        (when (= lazy 1)
          (let* ((k (wrap 16 (+ at (- n 1)))) (tg (tag-at k)) (vl (val-at k))
                 (o (if (= at 0) 0 (if (= (tag-at (- at 1)) isa.avm2:+t-obj+) (wrap 32 (val-at (- at 1))) 0))))
            (declare (type u16 k) (type u8 tg) (type u64 vl) (type u32 o))
            (cond ((and (= (isa.avm2:avm2-obj-tag tg) 1) (= (vm2-dict-p o) 1))
                   (setq isa.avm2:*mn-ktag* tg isa.avm2:*mn-kval* vl))
                  ((= (hle-avm2-qname-load cpu tg vl) 1))
                  ((= (vm2-name-value cpu tg vl) 0) (return-from vm2-load-name #xFFFF))))))
      ;; close the gap of the run-time parts
      (dotimes (i above)
        (setf (tag-at (+ at i)) (tag-at (+ at n i))
              (val-at (+ at i)) (val-at (+ at n i))))
      (setf (isa.avm2:avm2-sp cpu) (wrap 16 (- sp n))))
    (wrap 16 (- at 1))))

(defun vm2-obj-key-p ()
  "1 if the loaded name is an object, a Dictionary key"
  (b2i (and (= isa.avm2:*mn-atom* 0) (= isa.avm2:*mn-idx* #xFFFFFFFF)
            (= (isa.avm2:avm2-obj-tag isa.avm2:*mn-ktag*) 1))))

(defun vm2-ent (cpu o)
  "the entry of the loaded name on O, or 0"
  (declare (type isa.avm2:avm2 cpu) (type u32 o))
  (cond ((= o 0) 0)
        ((= (vm2-obj-key-p) 1) (isa.avm2:avm2-obj-ent o (wrap 32 isa.avm2:*mn-kval*)))
        (t (isa.avm2:avm2-obj-ent o (vm2-atom cpu)))))

(defun vm2-own-ent (cpu tag val)
  "the entry of the loaded name on the value (TAG, VAL) itself, or 0"
  (declare (type isa.avm2:avm2 cpu) (type u8 tag) (type u64 val))
  (when (= tag isa.avm2:+t-cls+) (hle-avm2-class-load cpu (wrap 32 val)))
  (vm2-ent cpu (isa.avm2:avm2-holder cpu tag val)))

(defun vm2-ent-read (e)
  "read the value of the entry E -> 1"
  (declare (type u32 e))
  (with-isa (isa.avm2:avm2)
    (res (wrap 8 (mem 32 (+ e isa.avm2:+avm2-ent-tag+))) (mem 64 (+ e isa.avm2:+avm2-ent-val+)))))

(defun vm2-proto-ent (cpu tag val)
  "the entry of the loaded name on a prototype of (TAG, VAL), or 0"
  (declare (type isa.avm2:avm2 cpu) (type u8 tag) (type u64 val))
  (when (= (vm2-obj-key-p) 1) (return-from vm2-proto-ent 0))
  (let ((o (isa.avm2:avm2-holder cpu tag val)) (e 0) (k 0)
        (c (vm2-value-class cpu tag val)))
    (declare (type u32 o e k c))
    (when (and (/= o 0) (/= tag isa.avm2:+t-cls+))
      (loop
        (setq o (with-isa (isa.avm2:avm2) (mem 32 (+ o isa.avm2:+avm2-obj-proto+))) k (+ k 1))
        (when (or (= o 0) (> k 64)) (return))
        (setq e (isa.avm2:avm2-obj-ent o (vm2-atom cpu)))
        (when (/= e 0) (return-from vm2-proto-ent (if (= (vm2-native-nearer cpu tag val o) 1) 0 e)))))
    (loop
      (when (= c 0) (return 0))
      (let ((p (cls-word c isa.avm2:+avm2-cls-proto+)))
        (declare (type u32 p))
        (when (/= p 0)
          (setq e (isa.avm2:avm2-obj-ent p (vm2-atom cpu)))
          (when (/= e 0) (return (if (= (vm2-native-nearer cpu tag val p) 1) 0 e)))))
      (setq c (cls-word c isa.avm2:+avm2-cls-sup+)))))

(defun vm2-native-nearer (cpu tag val proto)
  "1 if PROTO, where the loaded name was found, is the prototype of Object, and a class of (TAG, VAL)
   below Object has a native method with that name"
  (declare (type isa.avm2:avm2 cpu) (type u8 tag) (type u64 val) (type u32 proto))
  (let ((a (vm2-atom cpu)) (m 0))
    (declare (type u32 a m))
    (when (or (= *hle-object-class* 0) (/= proto (cls-word *hle-object-class* isa.avm2:+avm2-cls-proto+)))
      (return-from vm2-native-nearer 0))
    (setq m (hle-avm2-member cpu tag val a) isa.avm2:*mn-atom* a)
    (b2i (and (/= m 0) (= (cls-word m isa.avm2:+ve-kind+) isa.avm2:+vk-method+)
              (/= (cls-word m isa.avm2:+ve-own+) *hle-object-class*)
              ;; the toString of EventDispatcher calls the one on the prototype of Object [RUFFLE]
              (or (/= a (lit "toString"))
                  (/= (cls-word (cls-word m isa.avm2:+ve-own+) isa.avm2:+avm2-cls-name+)
                      (lit "flash.events::EventDispatcher")))))))

(defun vm2-value-class (cpu tag val)
  "the class record of any value, primitives and plain objects too, or 0"
  (declare (type isa.avm2:avm2 cpu) (type u8 tag) (type u64 val))
  (let ((c (isa.avm2:avm2-val-class cpu tag val)))
    (declare (type u32 c))
    (cond ((/= c 0) c)
          ((= tag isa.avm2:+t-obj+) (vm2-builtin cpu (lit "Object")))
          ((= tag isa.avm2:+t-str+) (vm2-builtin cpu (lit "String")))
          ((= tag isa.avm2:+t-bool+) (vm2-builtin cpu (lit "Boolean")))
          ((or (= tag isa.avm2:+t-num+) (= tag isa.avm2:+t-int+) (= tag isa.avm2:+t-uint+))
           (vm2-builtin cpu (lit "Number")))
          ((= tag isa.avm2:+t-fn+) (vm2-builtin cpu (lit "Function")))
          ((= tag isa.avm2:+t-cls+) (vm2-builtin cpu (lit "Class")))
          ((= tag isa.avm2:+t-ns+) (vm2-builtin cpu (lit "Namespace")))
          (t 0))))

(defun vm2-class-proto (cpu rec)
  "the prototype object of class REC, made if needed -> its address, or 0"
  (declare (type isa.avm2:avm2 cpu) (type u32 rec))
  (let ((p (cls-word rec isa.avm2:+avm2-cls-proto+)))
    (declare (type u32 p))
    (when (= p 0)
      (setq p (isa.avm2:avm2-make-obj cpu 0 0))
      (when (/= p 0)
        (isa.avm2:avm2-obj-set cpu p (lit "constructor") isa.avm2:+t-cls+ (wrap 64 rec))
        (let ((e (isa.avm2:avm2-obj-ent p (lit "constructor"))))
          (declare (type u32 e))
          (when (/= e 0)
            (with-isa (isa.avm2:avm2)
              (set-mem 32 (+ e isa.avm2:+avm2-ent-tag+)
                       (logior isa.avm2:+ent-hidden+ isa.avm2:+t-cls+)))))
        (when (and (= (cls-word rec isa.avm2:+avm2-cls-inst+) 0)
                   (= (avm2-class-has-super cpu rec (lit "Error")) 1))
          (isa.avm2:avm2-obj-set cpu p (lit "name") isa.avm2:+t-str+ (wrap 64 (vm2-class-title cpu rec))))
        (mem-write 32 (+ rec isa.avm2:+avm2-cls-proto+) p)))
    p))

;;; ---- calls -------------------------------------------------------------------------

(declaim (notinline vm2-coerce))

(defun vm2-coerce-args (cpu unit midx nargs)
  "give the NARGS arguments on the stack the parameter types of method MIDX of UNIT, unless their
   number is wrong -> 1, or 0 after a throw"
  (declare (type isa.avm2:avm2 cpu) (type u32 unit midx nargs))
  (let* ((m (+ (mem-read 32 (+ unit abc-ix-methods)) (* midx abc-m-size)))
         (np (mem-read 32 (+ m abc-m-nparams))) (p (mem-read 32 (+ m abc-m-params)))
         (at (wrap 16 (- (isa.avm2:avm2-sp cpu) nargs))))
    (declare (type u32 m np p) (type u16 at))
    (when (or (< (+ nargs (mem-read 32 (+ m abc-m-nopts))) np)
              (and (> nargs np) (= (logand (mem-read 32 (+ m abc-m-flags)) 5) 0)))
      (return-from vm2-coerce-args 1))
    (dotimes (i (min nargs np) 1)
      (let ((mn (abc-u30-at p #xFFFFFFFF)) (k (wrap 16 (+ at i))))
        (declare (type u32 mn) (type u16 k))
        (setq p *abc-pos*)
        (when (/= mn 0)
          (when (/= (vm2-coerce cpu (tag-at k) (val-at k) (isa.avm2:avm2-mn-type cpu unit mn)) 1)
            (return 0))
          (setf (tag-at k) isa.avm2:*avm2-res-tag* (val-at k) isa.avm2:*avm2-res-val*))))))

(defun vm2-enter (cpu unit midx cls chain nargs)
  "AVM2-ENTER-FRAME with arguments of the declared types -> its code, or 4 after a throw"
  (declare (type isa.avm2:avm2 cpu) (type u32 unit midx cls chain nargs))
  (if (and (> nargs 0) (= (vm2-coerce-args cpu unit midx nargs) 0))
      4
      (isa.avm2:avm2-enter-frame cpu unit midx cls chain nargs)))

(defun vm2-entered (cpu r midx-name drop)
  "finish the entry code R of VM2-ENTER; DROP is 1 for a call without a result"
  (declare (type isa.avm2:avm2 cpu) (type u32 r midx-name drop))
  (case r
    (4 3)
    (1 (setf (link-at isa.avm2:+link-drop+) (wrap 64 drop)) 2)
    (2 (vm2-throw cpu (lit "ArgumentError") 1063
                  (vm2-cat cpu (lit "Argument count mismatch on ")
                           (vm2-cat cpu (if (= midx-name 0) (lit "MethodInfo") midx-name)
                                    (lit "().")))))
    (3 (vm2-throw-code cpu 1023))
    (otherwise (vm2-throw cpu (lit "VerifyError") 1079
                          (lit "Native methods are not allowed in loaded code.")))))

(defun vm2-method-chain (own tag)
  "the scope chain of a method that the class OWN declares, for a receiver with the value tag TAG"
  (declare (type u32 own) (type u8 tag))
  (cls-word own (if (= tag isa.avm2:+t-cls+) isa.avm2:+avm2-cls-schain+ isa.avm2:+avm2-cls-chain+)))

(defun vm2-call-trait (cpu e setter nargs drop)
  "call the method, getter or (SETTER is 1) setter of the trait entry E; the receiver and
   NARGS arguments are on the stack -> as a handler"
  (declare (type isa.avm2:avm2 cpu) (type u32 e setter nargs drop))
  (let ((m (cls-word e (if (= setter 1) isa.avm2:+ve-set+ isa.avm2:+ve-get+)))
        (own (cls-word e (if (= setter 1) isa.avm2:+ve-sown+ isa.avm2:+ve-own+))))
    (declare (type u32 m own))
    ;; a property with a setter alone cannot be read
    (when (= m 0)
      (let ((a (cls-word e isa.avm2:+ve-atom+))
            (on (vm2-type-name cpu (tag-at (- (isa.avm2:avm2-sp cpu) nargs 1))
                               (val-at (- (isa.avm2:avm2-sp cpu) nargs 1)))))
        (declare (type u32 a on))
        (return-from vm2-call-trait
          (throw-ref 1077 "Illegal read of write-only property " a " on " on "."))))
    (vm2-entered cpu
                 (vm2-enter cpu (cls-word own isa.avm2:+avm2-cls-unit+) (- m 1) own
                            (vm2-method-chain own (tag-at (- (isa.avm2:avm2-sp cpu) nargs 1))) nargs)
                 (cls-word e isa.avm2:+ve-atom+) drop)))

(defun vm2-native (cpu rtag rval ea len nargs drop)
  "call the native method named LEN bytes at EA -> as a handler, or 4 if there is none"
  (declare (type isa.avm2:avm2 cpu) (type u8 rtag) (type u64 rval) (type u32 ea len nargs drop))
  (let ((h (hle-avm2-call cpu rtag rval ea len nargs (- 1 drop))))
    (declare (type u32 h))
    (vm2-native-done cpu h)))

(defun vm2-native-done (cpu h)
  "the handler result of a native's return code H, or 4"
  (declare (type isa.avm2:avm2 cpu) (type u32 h))
  (cond ((= *vm2-err* 1) (setq *vm2-err* 0) (isa.avm2:avm2-deliver cpu) 3)
        ((/= *rt-stop* +rt-ok+) 0)
        ((= h 0) 4)
        (t h)))

(defun vm2-apply (cpu tag val nargs drop)
  "call the value (TAG, VAL) with the receiver and NARGS arguments on the stack -> as a handler"
  (declare (type isa.avm2:avm2 cpu) (type u8 tag) (type u64 val) (type u32 nargs drop))
  (let* ((ridx (wrap 16 (- (isa.avm2:avm2-sp cpu) nargs 1))) (f (wrap 32 val)))
    (declare (type u16 ridx) (type u32 f))
    (cond
      ((= tag isa.avm2:+t-cls+) (vm2-cast cpu f nargs drop))
      ((or (/= tag isa.avm2:+t-fn+) (= f 0)) (vm2-throw-code cpu 1006))
      ((< f 65536)
       (let ((h (vm2-native-done cpu (hle-avm2-call-id cpu f (tag-at ridx) (val-at ridx) nargs (- 1 drop)))))
         (declare (type u32 h))
         (if (= h 4) (vm2-throw-code cpu 1006) h)))
      (t
       (let ((rt (cls-word f isa.avm2:+avm2-fn-rtag+)) (nat (cls-word f isa.avm2:+avm2-fn-native+))
             (chain (cls-word f isa.avm2:+avm2-fn-chain+)))
         (declare (type u32 rt nat chain))
         (cond
           ((/= rt 0)
            (setf (tag-at ridx) (wrap 8 (- rt 1))
                  (val-at ridx) (mem-read 64 (+ f isa.avm2:+avm2-fn-rval+))))
           ;; the receiver of a plain function call is the global object
           ((<= (tag-at ridx) isa.avm2:+t-null+)
            (when (= (isa.avm2:avm2-chain-get chain 0) 1)
              (setf (tag-at ridx) isa.avm2:*avm2-res-tag* (val-at ridx) isa.avm2:*avm2-res-val*))))
         (if (/= nat 0)
             (vm2-apply-native cpu nat (cls-word f isa.avm2:+avm2-fn-cls+) ridx nargs drop)
             (vm2-entered cpu
                          (vm2-enter cpu (cls-word f isa.avm2:+avm2-fn-unit+)
                                     (cls-word f isa.avm2:+avm2-fn-method+)
                                     (cls-word f isa.avm2:+avm2-fn-cls+) chain nargs)
                          0 drop)))))))

(defun vm2-apply-native (cpu nat cls ridx nargs drop)
  "call the native method NAT, an atom, on the receiver at RIDX; CLS is the class if it was read from
   its prototype, or 0 -> as a handler"
  (declare (type isa.avm2:avm2 cpu) (type u32 nat cls nargs drop) (type u16 ridx))
  (let ((tag (tag-at ridx)) (val (val-at ridx)) (h 4))
    (declare (type u8 tag) (type u64 val) (type u32 h))
    ;; the toString of Object names the class, whatever the class of the receiver has
    (when (and (/= cls 0) (= cls *hle-object-class*) (= nat (lit "toString")))
      (return-from vm2-apply-native
        (vm2-result cpu ridx isa.avm2:+t-str+
                    (wrap 64 (vm2-cat cpu (if (= tag isa.avm2:+t-cls+) (lit "[class ") (lit "[object "))
                                      (vm2-cat cpu (vm2-class-title cpu (if (= tag isa.avm2:+t-cls+)
                                                                            (wrap 32 val)
                                                                            (vm2-value-class cpu tag val)))
                                               (lit "]"))))
                    drop)))
    (setq h (if (= (vm2-xml-p tag val) 1)
                (vm2-xml-method cpu tag val nat ridx nargs drop)
                (progn
                  (setq *hle-name-atom* nat)
                  (vm2-native cpu tag val (+ nat isa.avm2:+avm2-str-data+) (hle-str-len nat) nargs drop))))
    ;; the toString and valueOf of a primitive's class take that primitive alone
    (when (and (= h 4) (= tag isa.avm2:+t-obj+) (/= cls 0) (or (= nat (lit "toString")) (= nat (lit "valueOf")))
               (/= (wrap 32 val) (cls-word cls isa.avm2:+avm2-cls-proto+)))
      (let ((name (cls-word cls isa.avm2:+avm2-cls-name+)))
        (declare (type u32 name))
        (when (or (= name (lit "Number")) (= name (lit "Boolean")) (= name (lit "String")) (= name (lit "int"))
                  (= name (lit "uint")))
          (return-from vm2-apply-native
            (throw-type 1004 "Method " name ".prototype." nat " was invoked on an incompatible object.")))))
    (when (= h 4) (setq h (vm2-object-method cpu tag val nat ridx nargs drop)))
    (if (= h 4) (vm2-throw-code cpu 1006) h)))

(defun vm2-result (cpu ridx tag val drop)
  "drop the operands from RIDX up and push (TAG, VAL) unless DROP is 1 -> 1"
  (declare (type isa.avm2:avm2 cpu) (type u16 ridx) (type u8 tag) (type u64 val) (type u32 drop))
  (setf (isa.avm2:avm2-sp cpu) ridx)
  (when (= drop 0) (avm2-push-rt cpu tag val))
  1)

(defun vm2-coerce (cpu tag val ty)
  "coerce (TAG, VAL) to the type TY into *AVM2-RES-...*, calling its valueOf or toString
   -> 1, or 3 after a throw"
  (declare (type isa.avm2:avm2 cpu) (type u8 tag) (type u64 val) (type u32 ty))
  (let ((r (isa.avm2:avm2-coerce-val cpu tag val ty)))
    (declare (type u32 r))
    (when (= r 0)
      (when (= (vm2-prim cpu tag val (if (= ty isa.avm2:+ty-str+) 1 0)) 0)
        (return-from vm2-coerce (vm2-native-done cpu 3)))
      (setq r (isa.avm2:avm2-coerce-val cpu isa.avm2:*avm2-res-tag* isa.avm2:*avm2-res-val* ty)))
    (if (= r 2)
        (let ((from (vm2-type-name cpu tag val)))
          (declare (type u32 from))
          (throw-type 1034 "Type Coercion failed: cannot convert " from " to "
                      (if (> ty 255) (vm2-dotted cpu (cls-word ty isa.avm2:+avm2-cls-name+)) (lit "Function"))
                      "."))
        1)))

(defun vm2-cast (cpu rec nargs drop)
  "call the class REC as a function: a conversion -> as a handler"
  (declare (type isa.avm2:avm2 cpu) (type u32 rec nargs drop))
  (let* ((ridx (wrap 16 (- (isa.avm2:avm2-sp cpu) nargs 1)))
         (ty (isa.avm2:avm2-rec-type cpu rec))
         (tg (if (> nargs 0) (tag-at (+ ridx 1)) isa.avm2:+t-undef+))
         (vl (if (> nargs 0) (val-at (+ ridx 1)) 0)))
    (declare (type u16 ridx) (type u32 ty) (type u8 tg) (type u64 vl))
    (cond
      ((and (= ty isa.avm2:+ty-str+) (= nargs 0)) (vm2-result cpu ridx isa.avm2:+t-str+ (wrap 64 (lit "")) drop))
      ((= ty isa.avm2:+ty-str+)
       (let ((s (hle-avm2-val-to-str cpu tg vl)))
         (declare (type u32 s))
         (if (or (= s 0) (= *vm2-err* 1))
             (vm2-native-done cpu 3)
             (vm2-result cpu ridx isa.avm2:+t-str+ (wrap 64 s) drop))))
      ((and (= nargs 0) (<= isa.avm2:+ty-int+ ty isa.avm2:+ty-num+))
       (vm2-result cpu ridx (if (= ty isa.avm2:+ty-uint+) isa.avm2:+t-uint+ isa.avm2:+t-int+) 0 drop))
      ((= ty isa.avm2:+ty-obj+)
       (if (<= tg isa.avm2:+t-null+)
           (vm2-result cpu ridx isa.avm2:+t-obj+ (wrap 64 (isa.avm2:avm2-make-obj cpu 0 0)) drop)
           (vm2-result cpu ridx tg vl drop)))
      ((or (< ty 256) (/= (cls-word rec isa.avm2:+avm2-cls-inst+) 0))
       (when (/= nargs 1)
         (return-from vm2-cast
           (vm2-throw cpu (lit "ArgumentError") 1112
                      (lit "Argument count mismatch on class coercion.  Expected 1."))))
       (let ((r (vm2-coerce cpu tg vl ty)))
         (declare (type u32 r))
         (if (= r 1) (vm2-result cpu ridx isa.avm2:*avm2-res-tag* isa.avm2:*avm2-res-val* drop) r)))
      ;; a Vector class converts an array
      ((/= (cls-word rec isa.avm2:+avm2-cls-param+) 0) (vm2-to-vector cpu rec ridx tg vl drop))
      ;; a value that is an instance already stays; the other builtin classes construct
      ((and (= nargs 1) (= (isa.avm2:avm2-is-type cpu tg vl ty) 1)) (vm2-result cpu ridx tg vl drop))
      ((/= (hle-xml-one cpu rec tg vl) 0)
       (vm2-result cpu ridx isa.avm2:+t-obj+ (wrap 64 (hle-xml-one cpu rec tg vl)) drop))
      ((or (= (cls-word rec isa.avm2:+avm2-cls-family+) *hle-array-class*)
           (= rec *hle-qname-class*) (= rec *hle-namespace-class*)
           (= rec *hle-array-class*) (= rec *hle-xml-class*) (= rec *hle-xmllist-class*)
           (= rec *hle-regexp-class*) (= (avm2-class-has-super cpu rec (lit "Error")) 1))
       (let ((r (vm2-construct cpu rec nargs)))
         (declare (type u32 r))
         (when (and (= r 1) (= drop 1))
           (setf (isa.avm2:avm2-sp cpu) ridx))
         r))
      ((= rec *hle-date-class*)
       (let ((r (vm2-construct cpu rec 0)))
         (declare (type u32 r))
         (when (= r 1)
           (vm2-result cpu ridx isa.avm2:+t-str+
                       (wrap 64 (hle-avm2-val-to-str cpu isa.avm2:+t-obj+ (val-at (- (isa.avm2:avm2-sp cpu) 1))))
                       drop))
         r))
      ((= nargs 0)
       (vm2-throw cpu (lit "ArgumentError") 1112
                  (lit "Argument count mismatch on class coercion.  Expected 1, got 0.")))
      (t
       (let ((r (vm2-coerce cpu tg vl ty)))
         (declare (type u32 r))
         (if (= r 1) (vm2-result cpu ridx isa.avm2:*avm2-res-tag* isa.avm2:*avm2-res-val* drop) r))))))

;;; ---- synchronous calls ---------------------------------------------------------------

(defmacro with-saved-frame ((cpu) &body body)
  "run BODY, whose value is a number, and then restore every register of CPU but the heap's"
  (let* ((slots '(lp sp sc sb fl depth pc npc cb cend abc mth cls chain exc xarg halt))
         (vars (loop for s in slots collect (gensym (string s))))
         (r (gensym "R")))
    (flet ((acc (s) (list (intern (format nil "AVM2-~A" s) :isa.avm2) cpu)))
      `(let (,@(loop for s in slots for v in vars collect (list v (acc s))) (,r 0))
         (declare (type u32 ,r ,@vars))
         (setq ,r (progn ,@body))
         (setf ,@(loop for s in slots for v in vars
                       append (list (acc s) (case s
                                              ((lp sp sc sb fl depth) `(wrap 16 ,v))
                                              ((exc halt) `(wrap 8 ,v))
                                              (t v)))))
         ,r))))

(defun vm2-idle (cpu)
  "make the machine a finished frame, below which nothing runs. Its code is empty, so a
   frame that returns to it halts the machine."
  (declare (type isa.avm2:avm2 cpu))
  (setf (isa.avm2:avm2-depth cpu) 0
        (isa.avm2:avm2-pc cpu) 0
        (isa.avm2:avm2-npc cpu) 0
        (isa.avm2:avm2-cb cpu) 0
        (isa.avm2:avm2-cend cpu) 0
        (isa.avm2:avm2-mth cpu) 0
        (isa.avm2:avm2-cls cpu) 0
        (isa.avm2:avm2-chain cpu) 0
        (isa.avm2:avm2-exc cpu) 0
        (isa.avm2:avm2-xarg cpu) 0
        (isa.avm2:avm2-halt cpu) isa.avm2:+halt-return+)
  1)

(defun vm2-reset (cpu)
  "an idle machine with empty stacks"
  (declare (type isa.avm2:avm2 cpu))
  (setf (isa.avm2:avm2-lp cpu) 0
        (isa.avm2:avm2-fl cpu) 16
        (isa.avm2:avm2-sp cpu) (+ 16 isa.avm2:+link-slots+)
        (isa.avm2:avm2-sc cpu) 0
        (isa.avm2:avm2-sb cpu) 0
        (link-at isa.avm2:+link-dxns+) 0)
  (vm2-idle cpu))

(defun vm2-finish (cpu)
  "run until the frames above the idle one end -> 1, or 0 with *VM2-ERR* set or the machine stopped"
  (declare (type isa.avm2:avm2 cpu))
  (let ((left 50000000))
    (declare (type u32 left))
    (loop
      (when (/= *rt-stop* +rt-ok+) (return 0))
      (rt-gc-point cpu)
      (let ((h (isa.avm2:avm2-halt cpu)))
        (declare (type u8 h))
        (cond
          ((= h isa.avm2:+halt-return+) (return 1))
          ((= h isa.avm2:+halt-uncaught+) (setq *vm2-err* 1) (return 0))
          ((= left 0)
           (stop +rt-budget+ (isa.avm2:avm2-pc cpu))
           (when (>= *fmt-verbose* 1)
             (host-write-string "flash: budget pc=") (host-write-hex (isa.avm2:avm2-pc cpu) 8)
             (host-write-string " op=") (host-write-hex (mem-read 8 (isa.avm2:avm2-pc cpu)) 2)
             (host-write-string " fl=") (host-write-hex (isa.avm2:avm2-fl cpu) 4)
             (host-write-string " sp=") (host-write-hex (isa.avm2:avm2-sp cpu) 4)
             (host-newline))
           (return 0))
          (t
           (let ((n (isa.avm2:avm2-run cpu (min left 100000))))
             (declare (type u32 n))
             (setq left (if (> left n) (- left n) 0))
             (when (/= (isa.avm2:avm2-exc cpu) 0)
               (rt-handle-avm2 cpu)))))))))

;;; what a synchronous operation does with the operands on the stack
(defconstant +sy-apply+ 0)              ; call the function value (FT, FV)
(defconstant +sy-get+ 1)                ; read the loaded name of the receiver
(defconstant +sy-trait+ 2)              ; call the trait entry FV
(defconstant +sy-init+ 3)               ; run the script class FV
(defconstant +sy-set+ 4)                ; set the loaded name of the receiver
(defconstant +sy-construct+ 5)          ; construct the class FV
(defconstant +sy-iinit+ 6)              ; run the constructor of the class FV on the receiver

(defun vm2-sync (cpu op ft fv nargs)
  "do the operation OP on the receiver and NARGS arguments on the stack, drop them, and wait
   for its end -> 1 with the result in *AVM2-RES-...*, or 0 with *VM2-ERR* set"
  (declare (type isa.avm2:avm2 cpu) (type u32 op nargs) (type u8 ft) (type u64 fv))
  (let* ((sp (isa.avm2:avm2-sp cpu)) (ridx (wrap 16 (- sp nargs 1))) (ok 0) (rt 0) (rv 0) (held 0))
    (declare (type u16 sp ridx) (type u32 ok held) (type u8 rt) (type u64 rv))
    (when (or (= *vm2-err* 1) (/= *rt-stop* +rt-ok+))
      (setf (isa.avm2:avm2-sp cpu) ridx)
      (return-from vm2-sync 0))
    (when (>= *vm2-sync* 48)
      (setf (isa.avm2:avm2-sp cpu) ridx)
      (let ((o (vm2-make-error cpu (lit "StackOverflowError")
                               (lit "Error #1023: Stack overflow occurred.") 1023)))
        (declare (type u32 o))
        (setf (isa.avm2:avm2-xtag cpu) isa.avm2:+t-obj+ (isa.avm2:avm2-xval cpu) (wrap 64 o))
        (setq *vm2-err* 1)
        (return-from vm2-sync 0)))
    ;; the caller can hold blocks in its variables, where the collector does not see them
    (setq *vm2-sync* (+ *vm2-sync* 1) held (gch-enter))
    (setq ok
          (with-saved-frame (cpu)
            (vm2-idle cpu)
            ;; the idle frame's result goes above the operands, not over the caller's local 0
            (setf (isa.avm2:avm2-lp cpu) (wrap 16 (+ sp 2))
                  (isa.avm2:avm2-sb cpu) (isa.avm2:avm2-sc cpu))
            (let ((r (case op
                       (0 (vm2-apply cpu ft fv nargs 0))
                       (1 (let ((g (vm2-prop-get cpu ridx)))
                            (declare (type u32 g))
                            (when (= g 1)
                              (vm2-result cpu ridx isa.avm2:*avm2-res-tag* isa.avm2:*avm2-res-val* 0))
                            g))
                       (2 (vm2-call-trait cpu (wrap 32 fv) 0 nargs 0))
                       (3 (vm2-start-script cpu (wrap 32 fv)))
                       (4 (vm2-prop-set cpu ridx 0))
                       (6 (vm2-enter-iinit cpu (wrap 32 fv) nargs 0))
                       (otherwise (vm2-construct cpu (wrap 32 fv) nargs)))))
              (declare (type u32 r))
              (cond
                ((/= *rt-stop* +rt-ok+) 0)
                ((= r 3) (setq *vm2-err* 1) 0)
                ((and (= r 2) (= (vm2-finish cpu) 0)) 0)
                (t
                 (when (= (isa.avm2:avm2-sp cpu) (wrap 16 (+ ridx 1)))
                   (setq rt (tag-at ridx) rv (val-at ridx)))
                 1)))))
    (gch-leave held)
    (setq *vm2-sync* (- *vm2-sync* 1))
    (setf (isa.avm2:avm2-sp cpu) ridx)
    (res rt rv)
    ok))

(defun vm2-method-of (cpu tag val ea len)
  "find what the public name LEN bytes at EA calls on (TAG, VAL): a trait or a property, not
   a native -> 1 with a function in *AVM2-RES-...*, or 0"
  (declare (type isa.avm2:avm2 cpu) (type u8 tag) (type u64 val) (type u32 ea len))
  (when (= (isa.avm2:avm2-mn-bytes cpu ea len) 0) (return-from vm2-method-of 0))
  (let* ((vt (isa.avm2:avm2-table-of cpu tag val))
         (e (isa.avm2:avm2-vt-find cpu vt 1)))
    (declare (type u32 vt e))
    (cond
      ((and (/= e 0) (= (cls-word e isa.avm2:+ve-kind+) isa.avm2:+vk-method+))
       (vm2-bind cpu e tag val))
      ((/= e 0) 0)
      (t
       (let ((x (vm2-own-ent cpu tag val)))
         (declare (type u32 x))
         (when (= x 0) (setq x (vm2-proto-ent cpu tag val)))
         (if (= x 0)
             0
             (progn (vm2-ent-read x) (b2i (= isa.avm2:*avm2-res-tag* isa.avm2:+t-fn+)))))))))

(defun vm2-bind (cpu e tag val)
  "a function that calls the method entry E on (TAG, VAL), into *AVM2-RES-...* -> 1"
  (declare (type isa.avm2:avm2 cpu) (type u32 e) (type u8 tag) (type u64 val))
  (let* ((own (cls-word e isa.avm2:+ve-own+)) (o (isa.avm2:avm2-holder cpu tag val))
         (x (isa.avm2:avm2-obj-ent o e)) (f 0))
    (declare (type u32 own o x f))
    ;; an object has one function for each of its methods, so two reads of it are the same function
    (when (/= x 0) (return-from vm2-bind (vm2-ent-read x)))
    (setq f (isa.avm2:avm2-make-fn cpu (cls-word own isa.avm2:+avm2-cls-unit+)
                                   (- (cls-word e isa.avm2:+ve-get+) 1)
                                   (vm2-method-chain own tag) own (+ tag 1) val))
    (when (and (/= o 0) (/= f 0))
      (isa.avm2:avm2-ent-put cpu o e (logior isa.avm2:+t-fn+ isa.avm2:+ent-hidden+) (wrap 64 f)))
    (res isa.avm2:+t-fn+ (wrap 64 f))))

(defun vm2-prim (cpu tag val hint)
  "the primitive value of (TAG, VAL), with HINT 1 for a string, into *AVM2-RES-...*
   (ECMA-262 8.6.2.6) -> 1, or 0 with *VM2-ERR* set"
  (declare (type isa.avm2:avm2 cpu) (type u8 tag) (type u64 val) (type u32 hint))
  (when (= (isa.avm2:avm2-obj-tag tag) 0) (return-from vm2-prim (res tag val)))
  (when (and (= tag isa.avm2:+t-obj+) (/= *hle-date-class* 0) (= hint 0)
             (= (vm2-family (wrap 32 val)) *hle-date-class*))
    (setq hint 2))
  (dotimes (k 2)
    (let* ((str (b2i (/= (b2i (= hint 0)) (- 1 k))))
           (nm (if (= str 1) (lit "toString") (lit "valueOf"))))
      (declare (type u32 str nm))
      (if (= (vm2-method-of cpu tag val (+ nm isa.avm2:+avm2-str-data+) (hle-str-len nm)) 1)
          (let ((ft isa.avm2:*avm2-res-tag*) (fv isa.avm2:*avm2-res-val*))
            (declare (type u8 ft) (type u64 fv))
            (avm2-push-rt cpu tag val)
            (when (= (vm2-sync cpu +sy-apply+ ft fv 0) 0) (return-from vm2-prim 0))
            (when (= (isa.avm2:avm2-obj-tag isa.avm2:*avm2-res-tag*) 0) (return-from vm2-prim 1)))
          (if (= str 1)
              (let ((s (vm2-obj-str cpu tag val)))
                (declare (type u32 s))
                (return-from vm2-prim (if (= *vm2-err* 1) 0 (res isa.avm2:+t-str+ (wrap 64 s)))))
              (when (= (hle-avm2-value-of cpu tag val) 1) (return-from vm2-prim 1))))))
  (let ((o (vm2-make-error cpu (lit "TypeError") (lit "Error #1050: Cannot convert object to primitive.") 1050)))
    (declare (type u32 o))
    (setf (isa.avm2:avm2-xtag cpu) isa.avm2:+t-obj+ (isa.avm2:avm2-xval cpu) (wrap 64 o))
    (setq *vm2-err* 1)
    0))

(defun vm2-class-title (cpu rec)
  "the unqualified name of class REC"
  (declare (type isa.avm2:avm2 cpu) (type u32 rec))
  (let* ((s (if (= rec 0) 0 (cls-word rec isa.avm2:+avm2-cls-name+)))
         (n (hle-str-len s)) (d (+ s isa.avm2:+avm2-str-data+)) (at 0))
    (declare (type u32 s n d at))
    (when (= s 0) (return-from vm2-class-title (lit "Object")))
    (when (> n 2)
      (dotimes (i (- n 2))
        (when (and (= (mem-read 8 (+ d i)) 58) (= (mem-read 8 (+ d i 1)) 58))
          (setq at (+ i 2))
          (return))))
    (if (= at 0) s (isa.avm2:avm2-atom-bytes cpu (+ d at) (- n at)))))

(defun vm2-obj-str (cpu tag val)
  "what the builtin toString of the object (TAG, VAL) gives -> a string record, or 0"
  (declare (type isa.avm2:avm2 cpu) (type u8 tag) (type u64 val))
  (cond
    ((= tag isa.avm2:+t-fn+) (lit "function Function() {}"))
    ((= tag isa.avm2:+t-cls+)
     (vm2-cat cpu (lit "[class ") (vm2-cat cpu (vm2-class-title cpu (wrap 32 val)) (lit "]"))))
    ((= (isa.avm2:avm2-obj-tag tag) 0) (isa.avm2:avm2-prim-str cpu tag val))
    ((= (isa.avm2:avm2-obj-indexed (wrap 32 val)) 1) (vm2-join cpu (wrap 32 val) (lit ",")))
    (t
     (let ((s (hle-avm2-obj-str cpu (wrap 32 val))))
       (declare (type u32 s))
       (if (/= s 0)
           s
           (vm2-cat cpu (lit "[object ")
                    (vm2-cat cpu (vm2-class-title cpu (avm2-obj-cls (wrap 32 val))) (lit "]"))))))))

(defun vm2-join (cpu o sep)
  "the elements of the indexed object O as strings, with SEP between -> a string record"
  (declare (type isa.avm2:avm2 cpu) (type u32 o sep))
  (let ((n (avm2-arr-len o)) (s (lit "")))
    (declare (type u32 n s))
    ;; an array that holds itself would never end
    (when (>= *vm2-sync* 40) (return-from vm2-join s))
    (setq *vm2-sync* (+ *vm2-sync* 1))
    (dotimes (i n)
      (when (> i 0) (setq s (vm2-cat cpu s sep)))
      (isa.avm2:avm2-elem-get cpu o i)
      (when (> isa.avm2:*avm2-res-tag* isa.avm2:+t-null+)
        (setq s (vm2-cat cpu s (hle-avm2-val-to-str cpu isa.avm2:*avm2-res-tag* isa.avm2:*avm2-res-val*))))
      (when (= *vm2-err* 1) (return)))
    (setq *vm2-sync* (- *vm2-sync* 1))
    s))

(defun hle-avm2-val-to-str (cpu tag val)
  "ToString of the value (TAG, VAL) -> a string record, or 0 with *VM2-ERR* set"
  (declare (type isa.avm2:avm2 cpu) (type u8 tag) (type u64 val))
  (if (= (isa.avm2:avm2-obj-tag tag) 0)
      (isa.avm2:avm2-prim-str cpu tag val)
      (if (= (vm2-prim cpu tag val 1) 1)
          (isa.avm2:avm2-prim-str cpu isa.avm2:*avm2-res-tag* isa.avm2:*avm2-res-val*)
          0)))

(defun vm2-read (cpu tag val key)
  "read the public property KEY, a string record, of (TAG, VAL): a variable, a getter, a
   dynamic or a native property -> 1 with *AVM2-RES-...*, or 0 after a throw"
  (declare (type isa.avm2:avm2 cpu) (type u8 tag) (type u64 val) (type u32 key))
  (isa.avm2:avm2-mn-static cpu 0 0)
  (when (= (vm2-name-value cpu isa.avm2:+t-str+ (wrap 64 key)) 0) (return-from vm2-read 0))
  (avm2-push-rt cpu tag val)
  (vm2-sync cpu +sy-get+ 0 0 0))

(defun vm2-write (cpu tag val key vtag vval)
  "set the public property KEY, a string record, of (TAG, VAL) -> 1, or 0 after a throw"
  (declare (type isa.avm2:avm2 cpu) (type u8 tag vtag) (type u64 val vval) (type u32 key))
  (isa.avm2:avm2-mn-static cpu 0 0)
  (when (= (vm2-name-value cpu isa.avm2:+t-str+ (wrap 64 key)) 0) (return-from vm2-write 0))
  (avm2-push-rt cpu tag val)
  (avm2-push-rt cpu vtag vval)
  (vm2-sync cpu +sy-set+ 0 0 1))

;;; ---- property read, write, delete ------------------------------------------------------

(defun vm2-sealed-p (cpu tag val)
  "1 if (TAG, VAL) has no dynamic properties"
  (declare (type isa.avm2:avm2 cpu) (type u8 tag) (type u64 val))
  (if (/= tag isa.avm2:+t-obj+)
      0
      (let ((c (isa.avm2:avm2-val-class cpu tag val)))
        (declare (type u32 c))
        (b2i (and (/= c 0)
                  (/= (logand (cls-word c isa.avm2:+avm2-cls-flags+) isa.avm2:+cf-sealed+) 0))))))

(defun vm2-name-text (cpu)
  "the loaded name in an error text"
  (declare (type isa.avm2:avm2 cpu))
  (let ((a (vm2-atom cpu)))
    (declare (type u32 a))
    (if (= a 0) (lit "*") a)))

(defun vm2-prop-get (cpu ridx)
  "read the loaded name of the receiver at RIDX, the top operand -> 1 with the value in
   *AVM2-RES-...*, 2 if a getter runs, which leaves its result at RIDX, or 3"
  (declare (type isa.avm2:avm2 cpu) (type u16 ridx))
  (let* ((tag (tag-at ridx)) (val (val-at ridx))
         (e (isa.avm2:avm2-vt-find cpu (isa.avm2:avm2-table-of cpu tag val) 1)))
    (declare (type u8 tag) (type u64 val) (type u32 e))
    (cond
      ((/= e 0)
       (let ((k (cls-word e isa.avm2:+ve-kind+)))
         (declare (type u32 k))
         (cond
           ((<= k isa.avm2:+vk-const+)
            (isa.avm2:avm2-obj-slot (isa.avm2:avm2-holder cpu tag val) (cls-word e isa.avm2:+ve-slot+))
            1)
           ((= k isa.avm2:+vk-method+) (vm2-bind cpu e tag val))
           ((/= (cls-word e isa.avm2:+ve-get+) 0) (vm2-call-trait cpu e 0 0 0))
           ;; an accessor that only sets here can have a native getter in a builtin superclass
           ((/= (vm2-value-family cpu tag val) 0) (vm2-prop-rest cpu ridx tag val))
           (t (let ((nm (vm2-name-text cpu)) (on (vm2-type-name cpu tag val)))
                (declare (type u32 nm on))
                (throw-ref 1077 "Illegal read of write-only property " nm " on " on "."))))))
      ((= tag isa.avm2:+t-null+) (vm2-throw-code cpu 1009))
      ((= tag isa.avm2:+t-undef+) (vm2-throw-code cpu 1010))
      (t (vm2-prop-rest cpu ridx tag val)))))

(defun vm2-value-family (cpu tag val)
  "the builtin class whose natives (TAG, VAL) answers, or 0"
  (declare (type isa.avm2:avm2 cpu) (type u8 tag) (type u64 val))
  (cond ((= tag isa.avm2:+t-cls+) (isa.avm2:avm2-class-family (wrap 32 val)))
        ((or (= tag isa.avm2:+t-obj+) (= tag isa.avm2:+t-arr+))
         (isa.avm2:avm2-class-family (isa.avm2:avm2-val-class cpu tag val)))
        (t 0)))

(defun vm2-prop-rest (cpu ridx tag val)
  "read the loaded name of (TAG, VAL), which has no trait for it -> as VM2-PROP-GET"
  (declare (type isa.avm2:avm2 cpu) (type u16 ridx) (type u8 tag) (type u64 val))
  (let ((o (isa.avm2:avm2-holder cpu tag val)) (x 0) (idx isa.avm2:*mn-idx*))
    (declare (type u32 o x idx))
    (when (= (vm2-xml-name-p tag val) 1)
      (return-from vm2-prop-rest (if (= (hle-xml-get cpu tag val) 1) 1 (vm2-native-done cpu 3))))
    (when (and (= (isa.avm2:avm2-obj-indexed o) 1) (/= idx #xFFFFFFFF))
      (when (and (>= idx (avm2-arr-len o)) (= (vm2-vector-p o) 1))
        (return-from vm2-prop-rest (vm2-index-error cpu o idx)))
      (isa.avm2:avm2-elem-get cpu o idx)
      (return-from vm2-prop-rest 1))
    (when (and (/= idx #xFFFFFFFF) (= (vm2-bytes-p tag val) 1))
      (return-from vm2-prop-rest (hle-ba-index-get cpu o idx)))
    (setq x (vm2-own-ent cpu tag val))
    (when (/= x 0) (return-from vm2-prop-rest (vm2-ent-read x)))
    (when (= (vm2-obj-key-p) 1) (return-from vm2-prop-rest (res isa.avm2:+t-undef+ 0)))
    (when (and (= (isa.avm2:avm2-obj-indexed o) 1) (= isa.avm2:*mn-atom* (lit "length")))
      (return-from vm2-prop-rest (res isa.avm2:+t-uint+ (wrap 64 (avm2-arr-len o)))))
    ;; a class or a function has a prototype object
    (when (= isa.avm2:*mn-atom* (lit "prototype"))
      (cond
        ((= tag isa.avm2:+t-cls+)
         (return-from vm2-prop-rest (res isa.avm2:+t-obj+ (wrap 64 (vm2-class-proto cpu (wrap 32 val))))))
        ((and (= tag isa.avm2:+t-fn+) (/= o 0))
         (let ((p (isa.avm2:avm2-make-obj cpu 0 0)))
           (declare (type u32 p))
           (isa.avm2:avm2-ent-put cpu o (lit "prototype") (logior isa.avm2:+t-obj+ isa.avm2:+ent-hidden+) (wrap 64 p))
           (return-from vm2-prop-rest (res isa.avm2:+t-obj+ (wrap 64 p)))))))
    ;; the builtin classes and functions are properties of the global object
    (when (and (/= o 0) (= o (isa.avm2:avm2-globals cpu)))
      (let ((c (isa.avm2:avm2-dom-class cpu)))
        (declare (type u32 c))
        (when (/= c 0) (return-from vm2-prop-rest (res isa.avm2:+t-cls+ (wrap 64 c))))))
    (setq x (vm2-proto-ent cpu tag val))
    (when (/= x 0) (return-from vm2-prop-rest (vm2-ent-read x)))
    (when (and (= isa.avm2:*mn-atom* (lit "constructor")) (/= (vm2-value-class cpu tag val) 0))
      (return-from vm2-prop-rest
        (res isa.avm2:+t-cls+ (wrap 64 (vm2-value-class cpu tag val)))))
    (let* ((a (vm2-atom cpu)) (m (hle-avm2-member cpu tag val a)))
      (declare (type u32 a m))
      (cond
        ((= a 0) (return-from vm2-prop-rest (res isa.avm2:+t-undef+ 0)))
        ;; a method read as a value is a function bound to the object
        ((and (/= m 0) (= (cls-word m isa.avm2:+ve-kind+) isa.avm2:+vk-method+))
         (let* ((x (isa.avm2:avm2-obj-ent o m)) (f 0))
           (declare (type u32 x f))
           (when (/= x 0) (return-from vm2-prop-rest (vm2-ent-read x)))
           ;; a method on a prototype takes its receiver from the call
           (setq f (if (= (vm2-proto-class cpu tag val) 0)
                       (isa.avm2:avm2-make-fn cpu 0 0 0 0 (+ tag 1) val)
                       (isa.avm2:avm2-make-fn cpu 0 0 0 (vm2-proto-class cpu tag val) 0 0)))
           (when (/= f 0)
             (mem-write 32 (+ f isa.avm2:+avm2-fn-native+) a)
             (when (/= o 0)
               (isa.avm2:avm2-ent-put cpu o m (logior isa.avm2:+t-fn+ isa.avm2:+ent-hidden+) (wrap 64 f))))
           (return-from vm2-prop-rest (res isa.avm2:+t-fn+ (wrap 64 f)))))
        ((and (/= m 0) (= (cls-word m isa.avm2:+ve-get+) 0))
         (let ((on (vm2-type-name cpu tag val)))
           (declare (type u32 on))
           (return-from vm2-prop-rest
             (throw-ref 1077 "Illegal read of write-only property " a " on " on "."))))
        ((/= m 0)
         (setf (isa.avm2:avm2-sp cpu) (wrap 16 (+ ridx 1)))
         (setq *hle-name-atom* a)
         (let ((h (hle-avm2-get cpu tag val (if (= a 0) 0 (+ a isa.avm2:+avm2-str-data+)) (hle-str-len a))))
           (declare (type u32 h))
           (setf (isa.avm2:avm2-sp cpu) (wrap 16 (+ ridx 1)))
           (when (= *vm2-err* 1) (return-from vm2-prop-rest (vm2-native-done cpu 3)))
           (when (/= h 0) (return-from vm2-prop-rest (res (tag-at ridx) (val-at ridx)))))
         (when (/= m 0)
           (when (= (cls-word m isa.avm2:+ve-kind+) isa.avm2:+vk-accessor+)
             (setq isa.avm2:*mn-atom* a)
             (vm2-missing cpu tag val))
           (isa.avm2:avm2-type-default cpu (cls-word m isa.avm2:+ve-type+))
           (return-from vm2-prop-rest 1))))
      (if (= (vm2-sealed-p cpu tag val) 1)
          (let ((on (vm2-type-name cpu tag val)))
            (declare (type u32 on))
            (throw-ref 1069 "Property " a " not found on " on " and there is no default value."))
          (res isa.avm2:+t-undef+ 0)))))

(defun vm2-xml-p (tag val)
  "1 if (TAG, VAL) is an XML or XMLList object, whose names are its children"
  (declare (type u8 tag) (type u64 val))
  (if (or (/= tag isa.avm2:+t-obj+) (= *hle-xml-class* 0))
      0
      (let ((f (vm2-family (wrap 32 val))))
        (declare (type u32 f))
        (b2i (and (/= f 0) (or (= f *hle-xml-class*) (= f *hle-xmllist-class*)))))))

(defun vm2-xml-name-p (tag val)
  "1 if (TAG, VAL) is an XML or XMLList and the loaded name is one of its children; a name of the
   namespace AS3 alone is a method"
  (declare (type u8 tag) (type u64 val))
  (let ((cpu *rt-avm2*))
    (declare (type isa.avm2:avm2 cpu))
    (b2i (and (= (vm2-xml-p tag val) 1)
              (not (and (= isa.avm2:*mn-set* 0) (= isa.avm2:*mn-attr* 0)
                        (= isa.avm2:*mn-ns* (lit "http://adobe.com/AS3/2006/builtin"))))))))

(defun vm2-bytes-p (tag val)
  "1 if (TAG, VAL) is a ByteArray, whose index names are its bytes"
  (declare (type u8 tag) (type u64 val))
  (b2i (and (= tag isa.avm2:+t-obj+) (/= *hle-bytearray-class* 0) (/= (wrap 32 val) 0)
            (= (vm2-family (wrap 32 val)) *hle-bytearray-class*))))

(defun vm2-vector-p (o)
  "1 if O is a Vector"
  (declare (type u32 o))
  (b2i (and (/= *hle-vector-class* 0) (= (vm2-family o) *hle-vector-class*))))

(defun vm2-index-error (cpu o idx)
  (declare (type isa.avm2:avm2 cpu) (type u32 o idx))
  (let ((a (isa.avm2:avm2-index-str cpu idx)) (b (isa.avm2:avm2-index-str cpu (avm2-arr-len o))))
    (declare (type u32 a b))
    (throw-range 1125 "The index " a " is out of range " b ".")))

(defun vm2-prop-set (cpu ridx init)
  "set the loaded name of the receiver at RIDX to the value above it, the top operand; INIT is
   1 for initproperty -> 1 (both operands dropped), 2 or 3"
  (declare (type isa.avm2:avm2 cpu) (type u16 ridx) (type u32 init))
  (let* ((tag (tag-at ridx)) (val (val-at ridx))
         (vtag (tag-at (+ ridx 1))) (vval (val-at (+ ridx 1)))
         (vt (isa.avm2:avm2-table-of cpu tag val))
         (e (isa.avm2:avm2-vt-find cpu vt 1))
         (o (isa.avm2:avm2-holder cpu tag val)))
    (declare (type u8 tag vtag) (type u64 val vval) (type u32 vt e o))
    (when (/= e 0)
      (let ((k (cls-word e isa.avm2:+ve-kind+)) (slot (cls-word e isa.avm2:+ve-slot+)))
        (declare (type u32 k slot))
        (cond
          ((or (= k isa.avm2:+vk-slot+) (and (= k isa.avm2:+vk-const+) (= init 1)))
           (let ((r (vm2-coerce cpu vtag vval (isa.avm2:avm2-slot-type cpu vt slot))))
             (declare (type u32 r))
             (when (/= r 1) (return-from vm2-prop-set r))
             (isa.avm2:avm2-obj-set-slot cpu o slot isa.avm2:*avm2-res-tag* isa.avm2:*avm2-res-val*)
             (setf (isa.avm2:avm2-sp cpu) ridx)
             (return-from vm2-prop-set 1)))
          ((and (= k isa.avm2:+vk-accessor+) (/= (cls-word e isa.avm2:+ve-set+) 0))
           (return-from vm2-prop-set (vm2-call-trait cpu e 1 1 1)))
          ;; a getter alone can stand over a native setter of a builtin superclass
          ((and (= k isa.avm2:+vk-accessor+) (/= (vm2-value-family cpu tag val) 0)) nil)
          (t
           (let ((nm (vm2-name-text cpu)) (on (vm2-type-name cpu tag val)))
             (declare (type u32 nm on))
             (return-from vm2-prop-set
               (if (= k isa.avm2:+vk-method+)
                   (throw-ref 1037 "Cannot assign to a method " nm " on " on ".")
                   (throw-ref 1074 "Illegal write to read-only property " nm " on " on "."))))))))
    (cond
      ((= tag isa.avm2:+t-null+) (return-from vm2-prop-set (vm2-throw-code cpu 1009)))
      ((= tag isa.avm2:+t-undef+) (return-from vm2-prop-set (vm2-throw-code cpu 1010)))
      ((= o 0) (setf (isa.avm2:avm2-sp cpu) ridx) (return-from vm2-prop-set 1)))
    (when (= (isa.avm2:avm2-obj-indexed o) 1)
      (let ((idx isa.avm2:*mn-idx*))
        (declare (type u32 idx))
        (cond
          ((/= idx #xFFFFFFFF)
           (let ((r (vm2-elem-put cpu o idx vtag vval)))
             (declare (type u32 r))
             (when (= r 1) (setf (isa.avm2:avm2-sp cpu) ridx))
             (return-from vm2-prop-set r)))
          ((= isa.avm2:*mn-atom* (lit "length"))
           (let ((n (isa.avm2:avm2-to-u32 vtag vval)))
             (declare (type u32 n))
             (if (= (vm2-vector-p o) 1)
                 (vm2-vector-resize cpu o n)
                 (isa.avm2:avm2-set-length cpu o n))
             (setf (isa.avm2:avm2-sp cpu) ridx)
             (return-from vm2-prop-set 1))))))
    (when (and (/= isa.avm2:*mn-idx* #xFFFFFFFF) (= (vm2-bytes-p tag val) 1))
      (setf (isa.avm2:avm2-sp cpu) ridx)
      (return-from vm2-prop-set
        (if (= (hle-ba-index-set cpu o isa.avm2:*mn-idx* (isa.avm2:avm2-to-u32 vtag vval)) 1)
            1
            (vm2-native-done cpu 3))))
    (cond
      ((= (vm2-obj-key-p) 1)
       (isa.avm2:avm2-ent-put cpu o (wrap 32 isa.avm2:*mn-kval*)
                              (logior vtag (ash (wrap 32 isa.avm2:*mn-ktag*) 16)) vval)
       (setf (isa.avm2:avm2-sp cpu) ridx)
       1)
      (t (vm2-set-native cpu ridx)))))

(defun vm2-proto-class (cpu tag val)
  "the core class whose prototype object is (TAG, VAL), or 0"
  (declare (type isa.avm2:avm2 cpu) (type u8 tag) (type u64 val))
  (if (or (/= tag isa.avm2:+t-obj+) (= val 0))
      0
      (let ((e (isa.avm2:avm2-obj-ent (wrap 32 val) (lit "constructor"))))
        (declare (type u32 e))
        (if (or (= e 0) (= (vm2-ent-read e) 0) (/= isa.avm2:*avm2-res-tag* isa.avm2:+t-cls+))
            0
            (let ((c (wrap 32 isa.avm2:*avm2-res-val*)))
              (declare (type u32 c))
              (if (and (= (cls-word c isa.avm2:+avm2-cls-proto+) (wrap 32 val))
                       ;; toJSON is on the prototype of the other classes too
                       (or (= (vm2-core-class-p c) 1) (= isa.avm2:*mn-atom* (lit "toJSON"))))
                  c
                  0))))))

(defun vm2-proto-method-p (cpu own a)
  "1 if the loaded name A does not reach the method A of the builtin class OWN, as the method is
   in the AS3 namespace or on the prototype alone [RUFFLE]"
  (declare (type isa.avm2:avm2 cpu) (type u32 own a))
  (cond ((= (vm2-core-class-p own) 0) 0)
        ((= (isa.avm2:avm2-mn-has-ns cpu (lit "http://adobe.com/AS3/2006/builtin")) 0) 1)
        (t (b2i (and (= (cls-word own isa.avm2:+avm2-cls-name+) (lit "Object"))
                     (/= a (lit "hasOwnProperty")) (/= a (lit "isPrototypeOf"))
                     (/= a (lit "propertyIsEnumerable")))))))

(defun vm2-core-class-p (rec)
  "1 if REC is a builtin class of the top package, which is one of the language itself"
  (declare (type u32 rec))
  (if (or (= rec 0) (/= (cls-word rec isa.avm2:+avm2-cls-inst+) 0))
      0
      (let ((s (cls-word rec isa.avm2:+avm2-cls-name+)))
        (declare (type u32 s))
        (dotimes (i (hle-str-len s) 1)
          (when (<= (mem-read 8 (+ s isa.avm2:+avm2-str-data+ i)) 58)  ; a dot or a colon
            (return 0))))))

(defun vm2-set-native (cpu ridx)
  "set the loaded name of the receiver at RIDX past its own traits: a native property or a
   dynamic one -> as VM2-PROP-SET"
  (declare (type isa.avm2:avm2 cpu) (type u16 ridx))
  (let* ((tag (tag-at ridx)) (val (val-at ridx)) (vtag (tag-at (+ ridx 1))) (vval (val-at (+ ridx 1)))
         (a (vm2-atom cpu)) (o (isa.avm2:avm2-holder cpu tag val)) (m 0))
    (declare (type u8 tag vtag) (type u64 val vval) (type u32 a o m))
    (cond
      ((= (vm2-xml-name-p tag val) 1)
       (when (= (hle-xml-set cpu tag val vtag vval) 0)
         (return-from vm2-set-native (vm2-native-done cpu 3))))
      ((or (= o 0) (= a 0)) nil)
      ((and (= tag isa.avm2:+t-cls+) (= a (lit "prototype")))
       (when (= vtag isa.avm2:+t-obj+)
         (mem-write 32 (+ (wrap 32 val) isa.avm2:+avm2-cls-proto+) (wrap 32 vval))))
      ((or (= (vm2-dict-p o) 1) (= tag isa.avm2:+t-fn+))
       (isa.avm2:avm2-ent-put cpu o a vtag vval))
      (t
       (setq m (hle-avm2-member cpu tag val a))
       (when (and (= m 0) (= (vm2-sealed-p cpu tag val) 1) (= (vm2-own-ent cpu tag val) 0))
         (let ((on (vm2-type-name cpu tag val)))
           (declare (type u32 on))
           (return-from vm2-set-native (throw-ref 1056 "Cannot create property " a " on " on "."))))
       ;; the methods of the core classes stand on their prototypes, so a dynamic object can have
       ;; a property of that name
       (when (and (/= m 0) (= (cls-word m isa.avm2:+ve-kind+) isa.avm2:+vk-method+)
                  (= (vm2-sealed-p cpu tag val) 0)
                  (or (/= (vm2-proto-class cpu tag val) 0)
                      (= (vm2-proto-method-p cpu (cls-word m isa.avm2:+ve-own+) a) 1)))
         (setq m 0))
       (when (/= m 0)
         (when (= (cls-word m isa.avm2:+ve-set+) 0)
           (let ((on (vm2-type-name cpu tag val)))
             (declare (type u32 on))
             (return-from vm2-set-native
               (if (= (cls-word m isa.avm2:+ve-kind+) isa.avm2:+vk-method+)
                   (throw-ref 1037 "Cannot assign to a method " a " on " on ".")
                   (throw-ref 1074 "Illegal write to read-only property " a " on " on ".")))))
         (let ((r (vm2-coerce cpu vtag vval (cls-word m isa.avm2:+ve-type+))))
           (declare (type u32 r))
           (when (/= r 1) (return-from vm2-set-native r))
           (setq vtag isa.avm2:*avm2-res-tag* vval isa.avm2:*avm2-res-val*)))
       ;; the natives see the value after the store; for-in does not visit a native property
       (isa.avm2:avm2-ent-put cpu o a (if (= m 0) vtag (logior vtag isa.avm2:+ent-hidden+)) vval)
       (setq *hle-name-atom* a)
       (hle-avm2-set cpu tag val (+ a isa.avm2:+avm2-str-data+) (hle-str-len a) vtag vval)
       (when (= *vm2-err* 1) (return-from vm2-set-native (vm2-native-done cpu 3)))))
    (setf (isa.avm2:avm2-sp cpu) ridx)
    1))

(defun vm2-elem-put (cpu o idx vtag vval)
  "set element IDX of the Array or Vector O -> 1, or 3"
  (declare (type isa.avm2:avm2 cpu) (type u32 o idx) (type u8 vtag) (type u64 vval))
  (let ((p (cls-word-or-0 (avm2-obj-cls o) isa.avm2:+avm2-cls-param+)) (n (avm2-arr-len o)))
    (declare (type u32 p n))
    (when (/= p 0)
      (when (or (> idx n)
                (and (= idx n)
                     (/= (logand (with-isa (isa.avm2:avm2) (mem 32 (+ o isa.avm2:+avm2-obj-flags+)))
                                 isa.avm2:+of-fixed+)
                         0)))
        (return-from vm2-elem-put (vm2-index-error cpu o idx)))
      (let ((r (vm2-coerce cpu vtag vval p)))
        (declare (type u32 r))
        (when (/= r 1) (return-from vm2-elem-put r))
        (setq vtag isa.avm2:*avm2-res-tag* vval isa.avm2:*avm2-res-val*)))
    (if (= (isa.avm2:avm2-elem-set cpu o idx vtag vval) 1) 1 (stop +rt-no-heap+ 0))))

(defun cls-word-or-0 (rec off)
  (declare (type u32 rec off))
  (if (= rec 0) 0 (mem-read 32 (+ rec off))))

(defun vm2-vector-resize (cpu o n)
  "set the length of the Vector O; the new elements get the default value of its type -> 1, or 0"
  (declare (type isa.avm2:avm2 cpu) (type u32 o n))
  (let ((p (cls-word-or-0 (avm2-obj-cls o) isa.avm2:+avm2-cls-param+)) (i (avm2-arr-len o)))
    (declare (type u32 p i))
    (when (= (isa.avm2:avm2-elem-room cpu o n) 0) (return-from vm2-vector-resize (stop +rt-no-heap+ 0)))
    (isa.avm2:avm2-set-length cpu o n)
    (isa.avm2:avm2-type-default cpu (if (= p 0) isa.avm2:+ty-any+ p))
    (when (= p isa.avm2:+ty-num+) (setq isa.avm2:*avm2-res-val* 0))
    (loop while (< i n) do
      (isa.avm2:avm2-elem-set cpu o i isa.avm2:*avm2-res-tag* isa.avm2:*avm2-res-val*)
      (setq i (+ i 1)))
    1))

(defun vm2-has (cpu tag val own)
  "1 if (TAG, VAL) has the loaded name; OWN is 1 to leave the prototypes out"
  (declare (type isa.avm2:avm2 cpu) (type u8 tag) (type u64 val) (type u32 own))
  (let ((o (isa.avm2:avm2-holder cpu tag val)))
    (declare (type u32 o))
    (cond
      ((/= (isa.avm2:avm2-vt-find cpu (isa.avm2:avm2-table-of cpu tag val) 1) 0) 1)
      ((= (vm2-xml-p tag val) 1)
       (if (and (= own 0) (= isa.avm2:*mn-attr* 0) (/= (vm2-atom cpu) 0)
                (or (/= (vm2-proto-ent cpu tag val) 0)
                              (/= (hle-avm2-member cpu tag val (vm2-atom cpu)) 0)))
           1
           (hle-xml-has cpu tag val own)))
      ((and (= (isa.avm2:avm2-obj-indexed o) 1) (/= isa.avm2:*mn-idx* #xFFFFFFFF))
       (isa.avm2:avm2-elem-get cpu o isa.avm2:*mn-idx*))
      ((/= (vm2-own-ent cpu tag val) 0) 1)
      ((and (= own 0) (/= (vm2-proto-ent cpu tag val) 0)) 1)
      ((= (vm2-obj-key-p) 1) 0)
      ((= (vm2-atom cpu) 0) 0)
      (t (b2i (/= (hle-avm2-member cpu tag val isa.avm2:*mn-atom*) 0))))))

(defun vm2-delete (cpu tag val)
  "delete the loaded name of (TAG, VAL) -> 1, or 0 for a trait"
  (declare (type isa.avm2:avm2 cpu) (type u8 tag) (type u64 val))
  (let ((o (isa.avm2:avm2-holder cpu tag val)))
    (declare (type u32 o))
    (cond
      ((/= (isa.avm2:avm2-vt-find cpu (isa.avm2:avm2-table-of cpu tag val) 1) 0) 0)
      ((= o 0) 1)
      ((= (vm2-xml-p tag val) 1) (hle-xml-delete cpu tag val) 1)
      ((= (vm2-obj-key-p) 1) (isa.avm2:avm2-ent-del o (wrap 32 isa.avm2:*mn-kval*)) 1)
      (t (let ((a (vm2-atom cpu)))
           (declare (type u32 a))
           (when (/= a 0)
             (isa.avm2:avm2-obj-del cpu o (+ a isa.avm2:+avm2-str-data+) (hle-str-len a)))
           1)))))

;;; ---- construction ------------------------------------------------------------------------

(defun avm2-make-instance (cpu rec)
  "make an instance of class REC with its variables -> its EA, or 0"
  (declare (type isa.avm2:avm2 cpu) (type u32 rec))
  (if (= rec 0) 0 (isa.avm2:avm2-make-obj cpu rec 0)))

(defun vm2-construct (cpu rec nargs)
  "construct class REC with the NARGS top operands; the place below them takes the instance
   -> as a handler"
  (declare (type isa.avm2:avm2 cpu) (type u32 rec nargs))
  (let* ((ridx (wrap 16 (- (isa.avm2:avm2-sp cpu) nargs 1)))
         (ty (isa.avm2:avm2-rec-type cpu rec)))
    (declare (type u16 ridx) (type u32 ty))
    (when (/= (logand (cls-word rec isa.avm2:+avm2-cls-flags+) isa.avm2:+cf-interface+) 0)
      (let ((name (cls-word rec isa.avm2:+avm2-cls-name+)))
        (declare (type u32 name))
        (return-from vm2-construct
          (vm2-throw cpu (lit "VerifyError") 1001 (vm2-cat cpu (vm2-cat cpu (lit "The method ") name)
                                                           (lit "() is not implemented."))))))
    (when (or (<= isa.avm2:+ty-int+ ty isa.avm2:+ty-obj+))
      (return-from vm2-construct
        (if (and (= ty isa.avm2:+ty-bool+) (= nargs 0))
            (vm2-result cpu ridx isa.avm2:+t-bool+ 0 0)
            (vm2-cast cpu rec nargs 0))))
    (let ((o (avm2-make-instance cpu rec)))
      (declare (type u32 o))
      (when (= o 0) (return-from vm2-construct (stop +rt-no-heap+ 0)))
      (setf (tag-at ridx) isa.avm2:+t-obj+
            (val-at ridx) (wrap 64 o))
      (if (= (cls-word rec isa.avm2:+avm2-cls-inst+) 0)
          (vm2-construct-native cpu rec o ridx nargs 0)
          (let ((r (vm2-enter-iinit cpu rec nargs 0)))
            (declare (type u32 r))
            ;; its frame returns the instance, not the method's value
            (when (= r 2) (setf (link-at isa.avm2:+link-ctor+) (wrap 64 o)))
            r)))))

(defun vm2-construct-native (cpu rec o ridx nargs drop)
  "run the native constructor of the builtin class REC on O -> as a handler"
  (declare (type isa.avm2:avm2 cpu) (type u32 rec o nargs drop) (type u16 ridx))
  (when (and (= (vm2-vector-p o) 1) (/= (cls-word (avm2-obj-cls o) isa.avm2:+avm2-cls-param+) 0))
    (when (> nargs 0)
      (vm2-vector-resize cpu o (isa.avm2:avm2-to-u32 (tag-at (+ ridx 1)) (val-at (+ ridx 1)))))
    (when (and (> nargs 1) (= (isa.avm2:avm2-to-bool (tag-at (+ ridx 2)) (val-at (+ ridx 2))) 1))
      (with-isa (isa.avm2:avm2)
        (set-mem 32 (+ o isa.avm2:+avm2-obj-flags+)
                 (logior (mem 32 (+ o isa.avm2:+avm2-obj-flags+)) isa.avm2:+of-fixed+))))
    (return-from vm2-construct-native (vm2-result cpu ridx isa.avm2:+t-obj+ (wrap 64 o) drop)))
  (hle-avm2-construct cpu (isa.avm2:avm2-class-family rec) o ridx nargs)
  (when (and (= *vm2-err* 0) (= *rt-stop* +rt-ok+))
    ;; a class of a symbol gets its character here, before the rest of its constructor runs
    (hle-avm2-symbol-attach cpu o)
    (when (/= (cls-word (avm2-obj-cls o) isa.avm2:+avm2-cls-inst+) 0) (hle-avm2-construct-kids cpu o)))
  (when (or (= *vm2-err* 1) (/= *rt-stop* +rt-ok+)) (return-from vm2-construct-native (vm2-native-done cpu 3)))
  (vm2-result cpu ridx isa.avm2:+t-obj+ (wrap 64 o) drop))

(defun vm2-put-public (cpu o name tag val)
  "give the public variable or dynamic property NAME of O the value (TAG, VAL), as the timeline
   does for a named child -> 1, or 0"
  (declare (type isa.avm2:avm2 cpu) (type u32 o name) (type u8 tag) (type u64 val))
  (let* ((a (isa.avm2:avm2-atom cpu name)) (vt (isa.avm2:avm2-table-of cpu isa.avm2:+t-obj+ (wrap 64 o)))
         (e (isa.avm2:avm2-vt-exact vt a (lit ""))))
    (declare (type u32 a vt e))
    (if (and (/= e 0) (= (cls-word e isa.avm2:+ve-kind+) isa.avm2:+vk-slot+))
        (isa.avm2:avm2-obj-set-slot cpu o (cls-word e isa.avm2:+ve-slot+) tag val)
        (isa.avm2:avm2-obj-set cpu o name tag val))))

(defun vm2-enter-iinit (cpu rec nargs drop)
  "enter the constructor of class REC, which is not builtin -> as a handler"
  (declare (type isa.avm2:avm2 cpu) (type u32 rec nargs drop))
  (vm2-entered cpu
               (vm2-enter cpu (cls-word rec isa.avm2:+avm2-cls-unit+)
                          (cls-word rec isa.avm2:+avm2-cls-iinit+) rec
                          (cls-word rec isa.avm2:+avm2-cls-chain+) nargs)
               (cls-word rec isa.avm2:+avm2-cls-name+) drop))

(defun vm2-to-vector (cpu rec ridx tg vl drop)
  "Vector.<T>(x): a new Vector with the elements of the Array or Vector (TG, VL)"
  (declare (type isa.avm2:avm2 cpu) (type u32 rec drop) (type u16 ridx) (type u8 tg) (type u64 vl))
  (let ((src (isa.avm2:avm2-holder cpu tg vl)) (o (avm2-make-instance cpu rec)))
    (declare (type u32 src o))
    (when (= o 0) (return-from vm2-to-vector (stop +rt-no-heap+ 0)))
    (when (= (avm2-obj-cls src) rec) (return-from vm2-to-vector (vm2-result cpu ridx tg vl drop)))
    (dotimes (i (avm2-arr-len src))
      (isa.avm2:avm2-elem-get cpu src i)
      (let ((r (vm2-elem-put cpu o i isa.avm2:*avm2-res-tag* isa.avm2:*avm2-res-val*)))
        (declare (type u32 r))
        (when (/= r 1) (return-from vm2-to-vector r))))
    (vm2-result cpu ridx isa.avm2:+t-obj+ (wrap 64 o) drop)))

(defun vm2-vector-class (cpu param)
  "the class Vector.<PARAM>, where PARAM is a type -> its record, or 0"
  (declare (type isa.avm2:avm2 cpu) (type u32 param))
  (let ((c (if (= *hle-vector-class* 0) 0 (cls-word *hle-vector-class* isa.avm2:+avm2-cls-next+))))
    (declare (type u32 c))
    (loop
      (when (= c 0) (return))
      (when (= (cls-word c isa.avm2:+avm2-cls-param+) param) (return-from vm2-vector-class c))
      (setq c (cls-word c isa.avm2:+avm2-cls-next+)))
    (when (= *hle-vector-class* 0) (return-from vm2-vector-class 0))
    (setq c (vm2-new-builtin cpu 0 *hle-vector-class* *hle-vector-class* isa.avm2:+cf-indexed+))
    (when (/= c 0)
      (mem-write 32 (+ c isa.avm2:+avm2-cls-param+) param)
      (mem-write 32 (+ c isa.avm2:+avm2-cls-next+) (cls-word *hle-vector-class* isa.avm2:+avm2-cls-next+))
      (mem-write 32 (+ *hle-vector-class* isa.avm2:+avm2-cls-next+) c)
      (mem-write 32 (+ c isa.avm2:+avm2-cls-name+)
                 (isa.avm2:avm2-atom cpu
                   (vm2-cat cpu (lit "__AS3__.vec::Vector.<")
                            (vm2-cat cpu (vm2-ty-name cpu param) (lit ">"))))))
    c))

(defun vm2-ty-name (cpu ty)
  "the qualified name of the type TY"
  (declare (type isa.avm2:avm2 cpu) (type u32 ty))
  (case ty
    (3 (lit "int")) (4 (lit "uint")) (5 (lit "Number")) (6 (lit "Boolean")) (7 (lit "String"))
    (8 (lit "Object")) (10 (lit "Function")) (11 (lit "Class"))
    (otherwise (if (< ty 256) (lit "*") (cls-word ty isa.avm2:+avm2-cls-name+)))))

(defun vm2-dom-copy (cpu dom)
  "a new domain with the definitions of the domain DOM -> its address, or 0"
  (declare (type isa.avm2:avm2 cpu) (type u32 dom))
  (let* ((n (cls-word dom isa.avm2:+vt-n+)) (new (isa.avm2:avm2-vt-new cpu (* 2 (+ n 8)))))
    (declare (type u32 n new))
    (when (= new 0) (return-from vm2-dom-copy 0))
    (dotimes (i n new)
      (let* ((s (+ (cls-word dom isa.avm2:+vt-ents+) (* i isa.avm2:+ve-size+)))
             (d (isa.avm2:avm2-vt-add cpu new (cls-word s isa.avm2:+ve-atom+) (cls-word s isa.avm2:+ve-ns+))))
        (declare (type u32 s d))
        (when (= d 0) (return-from vm2-dom-copy 0))
        (mem-write 32 (+ d isa.avm2:+ve-slot+) (cls-word s isa.avm2:+ve-slot+))))))

(defun vm2-new-builtin (cpu name sup family flags)
  "a class record as VM2-FILL-BUILTIN makes it -> its address, or 0"
  (declare (type isa.avm2:avm2 cpu) (type u32 name sup family flags))
  (let ((rec (isa.avm2:avm2-alloc cpu isa.avm2:+avm2-cls-header+)))
    (declare (type u32 rec))
    (if (= rec 0) 0 (vm2-fill-builtin cpu rec name sup family flags))))

(defun vm2-fill-builtin (cpu rec name sup family flags)
  "make the empty record REC a class without code: NAME is its qualified name, SUP its
   superclass, FAMILY the record whose natives it answers (0 for itself) -> REC, or 0"
  (declare (type isa.avm2:avm2 cpu) (type u32 rec name sup family flags))
  (let ((obj (isa.avm2:avm2-make-obj cpu 0 0)))
    (declare (type u32 obj))
    (when (= obj 0) (return-from vm2-fill-builtin 0))
    (mem-write 32 (+ rec isa.avm2:+avm2-cls-name+) name)
    (mem-write 32 (+ rec isa.avm2:+avm2-cls-sup+) sup)
    (mem-write 32 (+ rec isa.avm2:+avm2-cls-family+) (if (= family 0) rec family))
    (mem-write 32 (+ rec isa.avm2:+avm2-cls-obj+) obj)
    (mem-write 32 (+ rec isa.avm2:+avm2-cls-flags+)
               (logior flags (if (= sup 0) 0 (logand (cls-word sup isa.avm2:+avm2-cls-flags+)
                                                     isa.avm2:+cf-indexed+))))
    rec))

;;; ---- finding a name --------------------------------------------------------------------------

(defun vm2-start-script (cpu rec)
  "enter the initialiser of the script class REC -> as a handler, or 1 if it ran before"
  (declare (type isa.avm2:avm2 cpu) (type u32 rec))
  (let ((flags (cls-word rec isa.avm2:+avm2-cls-flags+)))
    (declare (type u32 flags))
    (when (or (= (logand flags isa.avm2:+cf-script+) 0) (/= (logand flags isa.avm2:+cf-cinit+) 0))
      (return-from vm2-start-script 1))
    ;; a name that the initialiser itself needs sees the script as it is by then
    (mem-write 32 (+ rec isa.avm2:+avm2-cls-flags+) (logior flags isa.avm2:+cf-cinit+))
    (avm2-push-rt cpu isa.avm2:+t-obj+ (wrap 64 (cls-word rec isa.avm2:+avm2-cls-obj+)))
    (vm2-entered cpu
                 (vm2-enter cpu (cls-word rec isa.avm2:+avm2-cls-unit+)
                            (cls-word rec isa.avm2:+avm2-cls-iinit+) 0 0 0)
                 0 1)))

(defun vm2-scope-has (cpu tag val)
  "1 if the scope object (TAG, VAL) has the loaded name"
  (declare (type isa.avm2:avm2 cpu) (type u8 tag) (type u64 val))
  (cond
    ((/= (isa.avm2:avm2-vt-find cpu (isa.avm2:avm2-table-of cpu tag val) 1) 0) 1)
    ((= (vm2-xml-p tag val) 1)
     ;; a filter such as (name() == "a") calls the methods of the XML in scope
     (if (and (= isa.avm2:*mn-attr* 0) (/= (vm2-atom cpu) 0) (/= (hle-avm2-member cpu tag val (vm2-atom cpu)) 0))
         1
         (hle-xml-has cpu tag val 2)))
    ((/= (vm2-own-ent cpu tag val) 0) 1)
    (t (b2i (/= (hle-avm2-member cpu tag val (vm2-atom cpu)) 0)))))

(defun vm2-find (cpu strict)
  "find the scope that has the loaded name -> 1 with the object in *AVM2-RES-...*, 2 if a
   script initialiser runs first, after which the operation runs again, or 3"
  (declare (type isa.avm2:avm2 cpu) (type u32 strict))
  (let ((i (isa.avm2:avm2-sc cpu)) (sb (isa.avm2:avm2-sb cpu)) (chain (isa.avm2:avm2-chain cpu))
        (n 0) (g (isa.avm2:avm2-globals cpu)))
    (declare (type u16 i sb) (type u32 chain n g))
    (loop while (> i sb) do
      (setq i (wrap 16 (- i 1)))
      (let ((tg (aref (isa.avm2:avm2-stags cpu) i)) (vl (aref (isa.avm2:avm2-svals cpu) i)))
        (declare (type u8 tg) (type u64 vl))
        (when (= (vm2-scope-has cpu tg vl) 1) (return-from vm2-find (res tg vl)))))
    (setq n (if (= chain 0) 0 (mem-read 32 chain)))
    (loop while (> n 0) do
      (setq n (- n 1))
      (isa.avm2:avm2-chain-get chain n)
      (let ((tg isa.avm2:*avm2-res-tag*) (vl isa.avm2:*avm2-res-val*))
        (declare (type u8 tg) (type u64 vl))
        (when (= (vm2-scope-has cpu tg vl) 1) (return-from vm2-find (res tg vl)))))
    ;; the definitions of all scripts, then the builtin ones
    (let* ((dom (isa.avm2:avm2-domain cpu)) (d (isa.avm2:avm2-vt-find cpu dom 0))
           (rec (if (= d 0) 0 (cls-word d isa.avm2:+ve-slot+))))
      (declare (type u32 dom d rec))
      (when (/= rec 0)
        (if (= (logand (cls-word rec isa.avm2:+avm2-cls-flags+) isa.avm2:+cf-script+) 0)
            (return-from vm2-find (res isa.avm2:+t-obj+ (wrap 64 g)))
            (progn
              (when (= (logand (cls-word rec isa.avm2:+avm2-cls-flags+) isa.avm2:+cf-cinit+) 0)
                (setf (isa.avm2:avm2-npc cpu) (isa.avm2:avm2-pc cpu))
                (return-from vm2-find (vm2-start-script cpu rec)))
              (return-from vm2-find (res isa.avm2:+t-obj+ (wrap 64 (cls-word rec isa.avm2:+avm2-cls-obj+))))))))
    (cond
      ((/= (vm2-ent cpu g) 0) (res isa.avm2:+t-obj+ (wrap 64 g)))
      ((= strict 1)
       (let ((nm (vm2-name-text cpu)))
         (declare (type u32 nm))
         (throw-ref 1065 "Variable " nm " is not defined.")))
      (t (isa.avm2:avm2-global-scope cpu) 1))))

(defun vm2-load-class-name (cpu ea len)
  "load the class name LEN bytes at EA, as a.b::C, a.b.C or C -> 1, or 0"
  (declare (type isa.avm2:avm2 cpu) (type u32 ea len))
  (let ((at 0) (cut 0) (i 0))
    (declare (type u32 at cut i))
    (loop while (< i len) do
      (let ((c (mem-read 8 (+ ea i))))
        (declare (type u32 c))
        (when (= c 60) (return))        ; the parameter of a Vector
        (when (= c 46) (setq cut i at (+ i 1)))
        (when (and (= c 58) (< (+ i 1) len) (= (mem-read 8 (+ ea i 1)) 58))
          (setq cut i at (+ i 2) i (+ i 1))))
      (setq i (+ i 1)))
    (when (= (isa.avm2:avm2-mn-bytes cpu (+ ea at) (- len at)) 0) (return-from vm2-load-class-name 0))
    (when (> at 0)
      (setq isa.avm2:*mn-ns* (isa.avm2:avm2-atom-bytes cpu ea cut)))
    1))

(defun avm2-class-by-name (cpu ea len)
  "the class named by LEN bytes at EA, whose script is run if needed -> its record, or 0"
  (declare (type isa.avm2:avm2 cpu) (type u32 ea len))
  (when (or (= ea 0) (= (vm2-load-class-name cpu ea len) 0)) (return-from avm2-class-by-name 0))
  (let* ((d (isa.avm2:avm2-vt-find cpu (isa.avm2:avm2-domain cpu) 0))
         (rec (if (= d 0) 0 (cls-word d isa.avm2:+ve-slot+))))
    (declare (type u32 d rec))
    (when (= rec 0) (return-from avm2-class-by-name 0))
    (when (= (logand (cls-word rec isa.avm2:+avm2-cls-flags+)
                     (logior isa.avm2:+cf-script+ isa.avm2:+cf-cinit+))
             isa.avm2:+cf-script+)
      (avm2-push-rt cpu isa.avm2:+t-null+ 0)
      (when (= (vm2-sync cpu +sy-init+ 0 (wrap 64 rec) 0) 0) (return-from avm2-class-by-name 0))
      (when (= (vm2-load-class-name cpu ea len) 0) (return-from avm2-class-by-name 0)))
    (isa.avm2:avm2-dom-class cpu)))

(defun avm2-class-in (cpu dom ea len)
  "the class that LEN bytes at EA name in the domain DOM, or in the running one if DOM is 0
   -> its record, or 0"
  (declare (type isa.avm2:avm2 cpu) (type u32 dom ea len))
  (if (= dom 0)
      (avm2-class-by-name cpu ea len)
      (let ((unit (isa.avm2:avm2-abc cpu)) (old isa.avm2:*avm2-dom*) (rec 0))
        (declare (type u32 unit old rec))
        (setf (isa.avm2:avm2-abc cpu) 0)
        (setq isa.avm2:*avm2-dom* dom
              rec (avm2-class-by-name cpu ea len)
              isa.avm2:*avm2-dom* old)
        (setf (isa.avm2:avm2-abc cpu) unit)
        rec)))

(defun vm2-new-class (cpu cidx)
  "newclass: define class CIDX of the running unit over the superclass on the stack, and run
   its static initialiser -> as a handler"
  (declare (type isa.avm2:avm2 cpu) (type u32 cidx))
  (let* ((at (wrap 16 (- (isa.avm2:avm2-sp cpu) 1)))
         (sup (if (= (tag-at at) isa.avm2:+t-cls+) (wrap 32 (val-at at)) 0))
         (rec (isa.avm2:avm2-define-class cpu cidx sup (isa.avm2:avm2-chain-capture cpu))))
    (declare (type u16 at) (type u32 sup rec))
    (when (= rec 0) (return-from vm2-new-class (stop +rt-no-heap+ 0)))
    (setf (tag-at at) isa.avm2:+t-cls+
          (val-at at) (wrap 64 rec))
    ;; the static initialiser can use the class by its name
    (isa.avm2:avm2-global-scope cpu)
    (let* ((gt isa.avm2:*avm2-res-tag*) (gv isa.avm2:*avm2-res-val*)
           (vt (isa.avm2:avm2-table-of cpu gt gv)))
      (declare (type u8 gt) (type u64 gv) (type u32 vt))
      (isa.avm2:avm2-mn-static cpu (isa.avm2:avm2-abc cpu)
                               (mem-read 32 (+ (cls-word rec isa.avm2:+avm2-cls-inst+) abc-i-name)))
      (let ((e (isa.avm2:avm2-vt-find cpu vt 0)))
        (declare (type u32 e))
        (when (and (/= e 0) (<= (cls-word e isa.avm2:+ve-kind+) isa.avm2:+vk-const+))
          (isa.avm2:avm2-obj-set-slot cpu (wrap 32 gv) (cls-word e isa.avm2:+ve-slot+)
                                      isa.avm2:+t-cls+ (wrap 64 rec)))))
    (avm2-push-rt cpu isa.avm2:+t-cls+ (wrap 64 rec))
    (vm2-entered cpu
                 (vm2-enter cpu (isa.avm2:avm2-abc cpu)
                            (cls-word rec isa.avm2:+avm2-cls-cinit+) rec
                            (cls-word rec isa.avm2:+avm2-cls-schain+) 0)
                 0 1)))

;;; ---- the operations ----------------------------------------------------------------------------

(defun vm2-call-named (cpu nargs drop super)
  "call the loaded name of the receiver below the NARGS top operands; SUPER is the class
   whose traits it has, or 0 for the receiver's own -> as a handler"
  (declare (type isa.avm2:avm2 cpu) (type u32 nargs drop super))
  (let* ((ridx (wrap 16 (- (isa.avm2:avm2-sp cpu) nargs 1)))
         (tag (tag-at ridx)) (val (val-at ridx))
         (e (isa.avm2:avm2-vt-find cpu (if (= super 0)
                                           (isa.avm2:avm2-table-of cpu tag val)
                                           (cls-word super isa.avm2:+avm2-cls-vt+))
                                   1)))
    (declare (type u16 ridx) (type u8 tag) (type u64 val) (type u32 e))
    (when (/= e 0)
      (when (= (cls-word e isa.avm2:+ve-kind+) isa.avm2:+vk-method+)
        (return-from vm2-call-named (vm2-call-trait cpu e 0 nargs drop)))
      (if (<= (cls-word e isa.avm2:+ve-kind+) isa.avm2:+vk-const+)
          (isa.avm2:avm2-obj-slot (isa.avm2:avm2-holder cpu tag val) (cls-word e isa.avm2:+ve-slot+))
          (progn
            (avm2-push-rt cpu tag val)
            (when (= (vm2-sync cpu +sy-trait+ 0 (wrap 64 e) 0) 0)
              (return-from vm2-call-named (vm2-native-done cpu 3)))))
      (return-from vm2-call-named
        (vm2-apply cpu isa.avm2:*avm2-res-tag* isa.avm2:*avm2-res-val* nargs drop)))
    (when (= tag isa.avm2:+t-null+) (return-from vm2-call-named (vm2-throw-code cpu 1009)))
    (when (= tag isa.avm2:+t-undef+) (return-from vm2-call-named (vm2-throw-code cpu 1010)))
    (let ((o (isa.avm2:avm2-holder cpu tag val)) (a 0) (x 0) (m 0))
      (declare (type u32 o a x m))
      (when (= (vm2-xml-p tag val) 1)
        (return-from vm2-call-named (vm2-call-xml cpu tag val ridx nargs drop)))
      (progn
        (if (and (= (isa.avm2:avm2-obj-indexed o) 1) (/= isa.avm2:*mn-idx* #xFFFFFFFF))
            (progn
              (isa.avm2:avm2-elem-get cpu o isa.avm2:*mn-idx*)
              (return-from vm2-call-named
                (vm2-apply cpu isa.avm2:*avm2-res-tag* isa.avm2:*avm2-res-val* nargs drop)))
            (setq x (vm2-own-ent cpu tag val)))
        (when (= x 0) (setq x (vm2-proto-ent cpu tag val)))
        (when (/= x 0)
          (vm2-ent-read x)
          (when (or (= isa.avm2:*avm2-res-tag* isa.avm2:+t-fn+) (= isa.avm2:*avm2-res-tag* isa.avm2:+t-cls+))
            (return-from vm2-call-named
              (vm2-apply cpu isa.avm2:*avm2-res-tag* isa.avm2:*avm2-res-val* nargs drop)))))
      (when (and (/= o 0) (= o (isa.avm2:avm2-globals cpu)))
        (let ((c (isa.avm2:avm2-dom-class cpu)))
          (declare (type u32 c))
          (when (/= c 0) (return-from vm2-call-named (vm2-cast cpu c nargs drop)))))
      (setq a (vm2-atom cpu))
      (when (/= a 0)
        (let ((h (vm2-object-method cpu tag val a ridx nargs drop)))
          (declare (type u32 h))
          (when (/= h 4) (return-from vm2-call-named h))
          (setq m (hle-avm2-member cpu tag val a))
          (when (/= m 0)
            (setq *hle-name-atom* a)
            (setq h (vm2-native cpu tag val (+ a isa.avm2:+avm2-str-data+) (hle-str-len a) nargs drop))
            (when (/= h 4) (return-from vm2-call-named h)))
          ;; the name that a native could not answer, as loaded before it ran
          (setq isa.avm2:*mn-atom* a)))
      (cond
        ((/= x 0) (vm2-throw-code cpu 1006))
        ((/= m 0)
         (vm2-missing cpu tag val)
         (vm2-result cpu ridx isa.avm2:+t-undef+ 0 drop))
        ((= (vm2-sealed-p cpu tag val) 1)
         (let ((on (vm2-type-name cpu tag val)) (nm (vm2-name-text cpu)))
           (declare (type u32 on nm))
           (throw-ref 1069 "Property " nm " not found on " on " and there is no default value.")))
        (t (let ((nm (vm2-name-text cpu)))
             (declare (type u32 nm))
             (throw-type 1006 nm " is not a function.")))))))

(defun vm2-xml-method (cpu tag val a ridx nargs drop)
  "call the method A of the XML or XMLList (TAG, VAL) -> as a handler"
  (declare (type isa.avm2:avm2 cpu) (type u8 tag) (type u64 val) (type u16 ridx) (type u32 a nargs drop))
  (case (hle-xml-call cpu tag val a ridx nargs)
    (1 (vm2-result cpu ridx isa.avm2:*avm2-res-tag* isa.avm2:*avm2-res-val* drop))
    (0 (vm2-native-done cpu 3))
    (otherwise 4)))

(defun vm2-call-xml (cpu tag val ridx nargs drop)
  "call the loaded name of the XML or XMLList (TAG, VAL) at RIDX: a method, a function of a prototype,
   or a method of the String that simple content is (ECMA-357 11.2.2.1) -> as a handler"
  (declare (type isa.avm2:avm2 cpu) (type u8 tag) (type u64 val) (type u16 ridx) (type u32 nargs drop))
  (let* ((a (vm2-atom cpu)) (r (if (= a 0) 4 (vm2-xml-method cpu tag val a ridx nargs drop))) (x 0))
    (declare (type u32 a r x))
    (when (/= r 4) (return-from vm2-call-xml r))
    (when (/= a 0)
      (setq x (vm2-proto-ent cpu tag val))
      (when (/= x 0)
        (vm2-ent-read x)
        (return-from vm2-call-xml (vm2-apply cpu isa.avm2:*avm2-res-tag* isa.avm2:*avm2-res-val* nargs drop)))
      (setq r (vm2-object-method cpu tag val a ridx nargs drop))
      (when (/= r 4) (return-from vm2-call-xml r))
      (when (= (hle-xml-as-text cpu tag val) 1)
        (setf (tag-at ridx) isa.avm2:*avm2-res-tag* (val-at ridx) isa.avm2:*avm2-res-val*)
        (isa.avm2:avm2-mn-static cpu 0 0)
        (vm2-name-value cpu isa.avm2:+t-str+ (wrap 64 a))
        (return-from vm2-call-xml (vm2-call-named cpu nargs drop 0))))
    (throw-type 1006 "value is not a function.")))

(defun vm2-object-method (cpu tag val a ridx nargs drop)
  "the methods that every object has, by the atom A of the name -> as a handler, or 4"
  (declare (type isa.avm2:avm2 cpu) (type u8 tag) (type u64 val) (type u32 a nargs drop) (type u16 ridx))
  (cond
    ((or (= a (lit "hasOwnProperty")) (= a (lit "propertyIsEnumerable")))
     (let ((enum (b2i (= a (lit "propertyIsEnumerable")))) (r 0))
       (declare (type u32 enum r))
       (isa.avm2:avm2-mn-static cpu 0 0)
       (when (= (vm2-name-arg cpu (if (> nargs 0) (tag-at (+ ridx 1)) isa.avm2:+t-undef+)
                              (if (> nargs 0) (val-at (+ ridx 1)) 0))
                0)
         (return-from vm2-object-method (vm2-native-done cpu 3)))
       (if (= enum 0)
           (setq r (vm2-has cpu tag val 1))
           (let* ((o (isa.avm2:avm2-holder cpu tag val)) (x (vm2-own-ent cpu tag val)))
             (declare (type u32 o x))
             (setq r (if (/= x 0)
                         (with-isa (isa.avm2:avm2)
                           (b2i (= (logand (mem 32 (+ x isa.avm2:+avm2-ent-tag+)) isa.avm2:+ent-hidden+) 0)))
                         (if (and (or (= (isa.avm2:avm2-obj-indexed o) 1) (= (vm2-xml-p tag val) 1))
                                  (/= isa.avm2:*mn-idx* #xFFFFFFFF))
                             (isa.avm2:avm2-elem-get cpu o isa.avm2:*mn-idx*)
                             0)))))
       (vm2-result cpu ridx isa.avm2:+t-bool+ (wrap 64 r) drop)))
    ((= a (lit "setPropertyIsEnumerable"))
     (isa.avm2:avm2-mn-static cpu 0 0)
     (when (and (> nargs 0) (= (vm2-name-value cpu (tag-at (+ ridx 1)) (val-at (+ ridx 1))) 1))
       (let ((x (vm2-own-ent cpu tag val)))
         (declare (type u32 x))
         (when (/= x 0)
           (with-isa (isa.avm2:avm2)
             (set-mem 32 (+ x isa.avm2:+avm2-ent-tag+)
                      (logior (logand (mem 32 (+ x isa.avm2:+avm2-ent-tag+)) #xFFFFFEFF)
                              (if (and (> nargs 1)
                                       (= (isa.avm2:avm2-to-bool (tag-at (+ ridx 2)) (val-at (+ ridx 2))) 0))
                                  isa.avm2:+ent-hidden+
                                  0)))))))
     (vm2-result cpu ridx isa.avm2:+t-undef+ 0 drop))
    ((and (= a (lit "isPrototypeOf")) (= tag isa.avm2:+t-obj+))
     (let ((r 0) (o (if (> nargs 0) (isa.avm2:avm2-holder cpu (tag-at (+ ridx 1)) (val-at (+ ridx 1))) 0)))
       (declare (type u32 r o))
       (when (/= o 0)
         (let ((c (avm2-obj-cls o)))
           (declare (type u32 c))
           (loop
             (when (= c 0) (return))
             (when (= (cls-word c isa.avm2:+avm2-cls-proto+) (wrap 32 val)) (setq r 1) (return))
             (setq c (cls-word c isa.avm2:+avm2-cls-sup+))))
         (loop
           (setq o (with-isa (isa.avm2:avm2) (mem 32 (+ o isa.avm2:+avm2-obj-proto+))))
           (when (= o 0) (return))
           (when (= o (wrap 32 val)) (setq r 1) (return))))
       (vm2-result cpu ridx isa.avm2:+t-bool+ (wrap 64 r) drop)))
    ((and (= tag isa.avm2:+t-fn+) (or (= a (lit "call")) (= a (lit "apply"))))
     ;; the arguments move down over the function
     (if (= a (lit "call"))
         (progn
           (if (= nargs 0)
               (setf (tag-at ridx) isa.avm2:+t-null+ (val-at ridx) 0)
               (progn
                 (dotimes (i nargs)
                   (setf (tag-at (+ ridx i)) (tag-at (+ ridx i 1)) (val-at (+ ridx i)) (val-at (+ ridx i 1))))
                 (setf (isa.avm2:avm2-sp cpu) (wrap 16 (+ ridx nargs)))))
           (vm2-apply cpu tag val (if (= nargs 0) 0 (- nargs 1)) drop))
         (let* ((ao (if (> nargs 1) (isa.avm2:avm2-holder cpu (tag-at (+ ridx 2)) (val-at (+ ridx 2))) 0))
                (n (min (avm2-arr-len ao) 1024)))
           (declare (type u32 ao n))
           (setf (tag-at ridx) (if (> nargs 0) (tag-at (+ ridx 1)) isa.avm2:+t-null+)
                 (val-at ridx) (if (> nargs 0) (val-at (+ ridx 1)) 0)
                 (isa.avm2:avm2-sp cpu) (wrap 16 (+ ridx 1)))
           (dotimes (i n)
             (isa.avm2:avm2-elem-get cpu ao i)
             (avm2-push-rt cpu isa.avm2:*avm2-res-tag* isa.avm2:*avm2-res-val*))
           (vm2-apply cpu tag val n drop))))
    ((and (= tag isa.avm2:+t-ns+) (or (= a (lit "toString")) (= a (lit "valueOf"))))
     (vm2-result cpu ridx isa.avm2:+t-str+ (wrap 64 (logand (wrap 32 val) #xFFFFFFF8)) drop))
    ((and (= a (lit "valueOf")) (= (isa.avm2:avm2-obj-tag tag) 1) (= (vm2-xml-p tag val) 0))
     (if (= (hle-avm2-value-of cpu tag val) 1)
         (vm2-result cpu ridx isa.avm2:*avm2-res-tag* isa.avm2:*avm2-res-val* drop)
         (vm2-result cpu ridx tag val drop)))
    ((and (or (= a (lit "toString")) (= a (lit "toLocaleString"))) (= (isa.avm2:avm2-obj-tag tag) 1)
          ;; the two texts of a Date differ
          (or (= a (lit "toString")) (= *hle-date-class* 0)
              (/= (vm2-value-family cpu tag val) *hle-date-class*)))
     (let ((s (vm2-obj-str cpu tag val)))
       (declare (type u32 s))
       (if (= *vm2-err* 1)
           (vm2-native-done cpu 3)
           (vm2-result cpu ridx isa.avm2:+t-str+ (wrap 64 s) drop))))
    (t 4)))

(defun vm2-super (cpu)
  "the superclass of the class that owns the running method, or 0"
  (declare (type isa.avm2:avm2 cpu))
  (let ((c (isa.avm2:avm2-cls cpu)))
    (declare (type u32 c))
    (if (= c 0) 0 (cls-word c isa.avm2:+avm2-cls-sup+))))

(defun vm2-operation (cpu)
  "do the operation at PC -> as a handler; 1 when it ended"
  (declare (type isa.avm2:avm2 cpu))
  (let* ((pc (isa.avm2:avm2-pc cpu))
         (op (mem-read 8 pc))
         (a (if (or (= op #xB4) (= op #xB1)) 0 (abc-u30-at (+ pc 1) (+ pc 6))))
         (p2 *abc-pos*)
         (sp (isa.avm2:avm2-sp cpu)))
    (declare (type u32 pc op a p2) (type u16 sp))
    (case op
      ;; findpropstrict, findproperty, finddef, getlex
      ((#x5D #x5E #x5F #x60)
       (let ((ks (tag-at (- sp 1))) (kv (val-at (- sp 1))) (k2 (tag-at (- sp 2))) (v2 (val-at (- sp 2))) (r 0))
         (declare (type u8 ks k2) (type u64 kv v2) (type u32 r))
         (when (= (vm2-load-name cpu a 0) #xFFFF) (return-from vm2-operation (vm2-native-done cpu 3)))
         (setq r (vm2-find cpu (b2i (/= op #x5E))))
         (cond
           ((and (= r 2) (/= sp (wrap 16 (link-at isa.avm2:+link-sp+))))
            ;; the name's run-time parts go back for the second run
            (let ((lp (isa.avm2:avm2-lp cpu)) (n (- sp (wrap 16 (link-at isa.avm2:+link-sp+)))))
              (declare (type u16 lp) (type u32 n) (ignorable lp))
              (setf (link-at isa.avm2:+link-sp+) (wrap 64 sp))
              (vm2-relocate cpu sp n ks kv k2 v2)
              2))
           ((/= r 1) r)
           (t
            (avm2-push-rt cpu isa.avm2:*avm2-res-tag* isa.avm2:*avm2-res-val*)
            (if (= op #x60)
                (let* ((at (wrap 16 (- (isa.avm2:avm2-sp cpu) 1))) (g (vm2-prop-get cpu at)))
                  (declare (type u16 at) (type u32 g))
                  (if (= g 1) (vm2-result cpu at isa.avm2:*avm2-res-tag* isa.avm2:*avm2-res-val* 0) g))
                1)))))
      (#x66                             ; getproperty
       (let ((at (vm2-load-name cpu a 0)) (g 0))
         (declare (type u16 at) (type u32 g))
         (when (= at #xFFFF) (return-from vm2-operation (vm2-native-done cpu 3)))
         (setq g (vm2-prop-get cpu at))
         (if (= g 1) (vm2-result cpu at isa.avm2:*avm2-res-tag* isa.avm2:*avm2-res-val* 0) g)))
      ((#x61 #x68)                      ; setproperty, initproperty
       (let ((at (vm2-load-name cpu a 1)))
         (declare (type u16 at))
         (if (= at #xFFFF)
             (vm2-native-done cpu 3)
             (vm2-prop-set cpu at (b2i (= op #x68))))))
      ((#x46 #x4F #x4C)                 ; callproperty, callpropvoid, callproplex
       (let ((nargs (abc-u30-at p2 (+ p2 5))))
         (declare (type u32 nargs))
         (if (= (vm2-load-name cpu a nargs) #xFFFF)
             (vm2-native-done cpu 3)
             (vm2-call-named cpu nargs (b2i (= op #x4F)) 0))))
      ((#x45 #x4E)                      ; callsuper, callsupervoid
       (let ((nargs (abc-u30-at p2 (+ p2 5))))
         (declare (type u32 nargs))
         (if (= (vm2-load-name cpu a nargs) #xFFFF)
             (vm2-native-done cpu 3)
             (vm2-call-super cpu nargs (b2i (= op #x4E))))))
      (#x04                             ; getsuper
       (let* ((at (vm2-load-name cpu a 0)) (sup (vm2-super cpu)) (e 0) (r 0))
         (declare (type u16 at) (type u32 sup e r))
         (when (= at #xFFFF) (return-from vm2-operation (vm2-native-done cpu 3)))
         (setq e (if (= sup 0) 0 (isa.avm2:avm2-vt-find cpu (cls-word sup isa.avm2:+avm2-cls-vt+) 1)))
         (setq r (cond ((= e 0) (vm2-prop-rest cpu at (tag-at at) (val-at at)))
                       ((<= (cls-word e isa.avm2:+ve-kind+) isa.avm2:+vk-const+)
                        (isa.avm2:avm2-obj-slot (isa.avm2:avm2-holder cpu (tag-at at) (val-at at))
                                                (cls-word e isa.avm2:+ve-slot+))
                        1)
                       ((= (cls-word e isa.avm2:+ve-kind+) isa.avm2:+vk-method+)
                        (vm2-bind cpu e (tag-at at) (val-at at)))
                       ((= (cls-word e isa.avm2:+ve-get+) 0) (vm2-prop-rest cpu at (tag-at at) (val-at at)))
                       (t (vm2-call-trait cpu e 0 0 0))))
         (if (= r 1) (vm2-result cpu at isa.avm2:*avm2-res-tag* isa.avm2:*avm2-res-val* 0) r)))
      (#x05                             ; setsuper
       (let* ((at (vm2-load-name cpu a 1)) (sup (vm2-super cpu)) (e 0))
         (declare (type u16 at) (type u32 sup e))
         (when (= at #xFFFF) (return-from vm2-operation (vm2-native-done cpu 3)))
         (setq e (if (= sup 0) 0 (isa.avm2:avm2-vt-find cpu (cls-word sup isa.avm2:+avm2-cls-vt+) 1)))
         (cond
           ((and (/= e 0) (/= (cls-word e isa.avm2:+ve-set+) 0)) (vm2-call-trait cpu e 1 1 1))
           ((and (/= e 0) (<= (cls-word e isa.avm2:+ve-kind+) isa.avm2:+vk-const+)) (vm2-prop-set cpu at 0))
           (t (vm2-set-native cpu at)))))
      (#x4A                             ; constructprop
       (let* ((nargs (abc-u30-at p2 (+ p2 5))) (at (vm2-load-name cpu a nargs)) (g 0))
         (declare (type u32 nargs g) (type u16 at))
         (when (= at #xFFFF) (return-from vm2-operation (vm2-native-done cpu 3)))
         ;; the property is read on a copy of the receiver above the arguments
         (avm2-push-rt cpu (tag-at at) (val-at at))
         (setq g (vm2-sync cpu +sy-get+ 0 0 0))
         (if (= g 0)
             (vm2-native-done cpu 3)
             (vm2-construct-value cpu isa.avm2:*avm2-res-tag* isa.avm2:*avm2-res-val* nargs))))
      (#x42                             ; construct
       (vm2-construct-value cpu (tag-at (- sp a 1)) (val-at (- sp a 1)) a))
      (#x41                             ; call: the function is below the receiver
       (let* ((at (wrap 16 (- sp a 2))) (ft (tag-at at)) (fv (val-at at)))
         (declare (type u16 at) (type u8 ft) (type u64 fv))
         (dotimes (i (+ a 1))
           (setf (tag-at (+ at i)) (tag-at (+ at i 1)) (val-at (+ at i)) (val-at (+ at i 1))))
         (setf (isa.avm2:avm2-sp cpu) (wrap 16 (- sp 1)))
         (vm2-apply cpu ft fv a 0)))
      (#x43                             ; callmethod: a method by its dispatch id
       (let* ((nargs (abc-u30-at p2 (+ p2 5))) (at (wrap 16 (- sp nargs 1)))
              (vt (isa.avm2:avm2-table-of cpu (tag-at at) (val-at at))) (r 0))
         (declare (type u32 nargs vt r) (type u16 at))
         (when (/= vt 0)
           (dotimes (i (cls-word vt isa.avm2:+vt-n+))
             (let ((e (+ (cls-word vt isa.avm2:+vt-ents+) (* i isa.avm2:+ve-size+))))
               (declare (type u32 e))
               (when (and (= (cls-word e isa.avm2:+ve-kind+) isa.avm2:+vk-method+)
                          (= (cls-word e isa.avm2:+ve-slot+) a))
                 (setq r e)
                 (return)))))
         (if (= r 0) (stop +rt-no-method+ a) (vm2-call-trait cpu r 0 nargs 0))))
      (#x44                             ; callstatic: a method of the running unit
       (let ((nargs (abc-u30-at p2 (+ p2 5))))
         (declare (type u32 nargs))
         (if (<= (tag-at (- sp nargs 1)) isa.avm2:+t-null+)
             (vm2-throw-code cpu 1009)
             (vm2-entered cpu (vm2-enter cpu (isa.avm2:avm2-abc cpu) a (isa.avm2:avm2-cls cpu)
                                         (isa.avm2:avm2-chain cpu) nargs)
                          0 0))))
      (#x49                             ; constructsuper
       (let* ((at (wrap 16 (- sp a 1))) (o (wrap 32 (val-at at))) (sup (vm2-super cpu)))
         (declare (type u16 at) (type u32 o sup))
         (cond ((<= (tag-at at) isa.avm2:+t-null+) (vm2-throw-code cpu 1009))
               ((or (= sup 0) (/= (tag-at at) isa.avm2:+t-obj+)) (setf (isa.avm2:avm2-sp cpu) at) 1)
               ((= (cls-word sup isa.avm2:+avm2-cls-inst+) 0) (vm2-construct-native cpu sup o at a 1))
               (t (vm2-enter-iinit cpu sup a 1)))))
      (#x58 (vm2-new-class cpu a))
      (#x53                             ; applytype
       (let* ((at (wrap 16 (- sp a 1))) (tg (tag-at (+ at 1))) (vl (val-at (+ at 1)))
              (c (vm2-vector-class cpu (if (= tg isa.avm2:+t-cls+)
                                           (isa.avm2:avm2-rec-type cpu (wrap 32 vl))
                                           isa.avm2:+ty-any+))))
         (declare (type u16 at) (type u8 tg) (type u64 vl) (type u32 c))
         (if (= c 0) (stop +rt-no-class+ 0) (vm2-result cpu at isa.avm2:+t-cls+ (wrap 64 c) 0))))
      (#x6A                             ; deleteproperty
       ;; the operand itself cannot be a list (ECMA-357 11.3.1)
       (when (and (= (isa.avm2:avm2-mn-lazy-p (isa.avm2:avm2-abc cpu) a) 1)
                  (= (vm2-xml-p (tag-at (- sp 1)) (val-at (- sp 1))) 1)
                  (= (vm2-family (wrap 32 (val-at (- sp 1)))) *hle-xmllist-class*))
         (return-from vm2-operation
           (throw-type 1119 "Delete operator is not supported with operand of type XMLList.")))
       (let ((at (vm2-load-name cpu a 0)))
         (declare (type u16 at))
         (cond ((= at #xFFFF) (vm2-native-done cpu 3))
               ((<= (tag-at at) isa.avm2:+t-null+)
                (vm2-throw-code cpu (if (= (tag-at at) isa.avm2:+t-null+) 1009 1010)))
               (t (vm2-result cpu at isa.avm2:+t-bool+ (wrap 64 (vm2-delete cpu (tag-at at) (val-at at))) 0)))))
      (#xB4                             ; in: the name, then the object
       (let ((tg (tag-at (- sp 1))) (vl (val-at (- sp 1))) (kt (tag-at (- sp 2))) (kv (val-at (- sp 2))))
         (declare (type u8 tg kt) (type u64 vl kv))
         (isa.avm2:avm2-mn-static cpu 0 0)
         (if (and (= tg isa.avm2:+t-obj+) (= (isa.avm2:avm2-obj-tag kt) 1) (= (vm2-dict-p (wrap 32 vl)) 1))
             (setq isa.avm2:*mn-ktag* kt isa.avm2:*mn-kval* kv)
             (when (= (vm2-name-arg cpu kt kv) 0) (return-from vm2-operation (vm2-native-done cpu 3))))
         (if (<= tg isa.avm2:+t-null+)
             (vm2-throw-code cpu (if (= tg isa.avm2:+t-null+) 1009 1010))
             (vm2-result cpu (wrap 16 (- sp 2)) isa.avm2:+t-bool+ (wrap 64 (vm2-has cpu tg vl 0)) 0))))
      (#x59                             ; getdescendants
       (let ((at (vm2-load-name cpu a 0)))
         (declare (type u16 at))
         (when (= at #xFFFF) (return-from vm2-operation (vm2-native-done cpu 3)))
         (if (= (hle-xml-below cpu (tag-at at) (val-at at)) 1)
             (vm2-result cpu at isa.avm2:*avm2-res-tag* isa.avm2:*avm2-res-val* 0)
             (let ((on (vm2-type-name cpu (tag-at at) (val-at at))))
               (declare (type u32 on))
               (throw-type 1016 "Descendants operator (..) not supported on type " on ".")))))
      (#x78                             ; checkfilter on another value than an XML
       (let ((tg (tag-at (- sp 1))) (vl (val-at (- sp 1))))
         (declare (type u8 tg) (type u64 vl))
         (cond ((= tg isa.avm2:+t-null+) (vm2-throw-code cpu 1009))
               ((= tg isa.avm2:+t-undef+) (vm2-throw-code cpu 1010))
               (t (let ((on (vm2-type-name cpu tg vl)))
                    (declare (type u32 on))
                    (throw-type 1123 "Filter operator not supported on type " on "."))))))
      (#x06                             ; dxns: the default XML namespace of this method
       (setf (link-at isa.avm2:+link-dxns+) (wrap 64 (isa.avm2:avm2-abc-atom cpu (isa.avm2:avm2-abc cpu) a)))
       1)
      (#x07                             ; dxnslate
       (let* ((tg (tag-at (- sp 1))) (vl (val-at (- sp 1))) (u (hle-avm2-ns-uri cpu tg vl)))
         (declare (type u8 tg) (type u64 vl) (type u32 u))
         (when (= u 0) (setq u (hle-avm2-val-to-str cpu tg vl)))
         (when (= *vm2-err* 1) (return-from vm2-operation (vm2-native-done cpu 3)))
         (setf (link-at isa.avm2:+link-dxns+) (wrap 64 (isa.avm2:avm2-atom cpu u))
               (isa.avm2:avm2-sp cpu) (wrap 16 (- sp 1)))
         1))
      ((#x71 #x72)                      ; esc_xelem, esc_xattr
       (let ((s (hle-avm2-xml-escape cpu (tag-at (- sp 1)) (val-at (- sp 1)) (b2i (= op #x72)))))
         (declare (type u32 s))
         (if (= *vm2-err* 1)
             (vm2-native-done cpu 3)
             (vm2-result cpu (wrap 16 (- sp 1)) isa.avm2:+t-str+ (wrap 64 s) 0))))
      (#xF3 1)                          ; timestamp
      (otherwise (stop +rt-no-api+ op)))))

(defun vm2-relocate (cpu sp n ks kv k2 v2)
  "put back the N name parts below SP that VM2-LOAD-NAME removed. The entered frame lies on
   them, so it moves up by N first."
  (declare (type isa.avm2:avm2 cpu) (type u16 sp) (type u32 n) (type u8 ks k2) (type u64 kv v2))
  (let* ((lp (isa.avm2:avm2-lp cpu)) (top (isa.avm2:avm2-sp cpu)) (i (- top lp)))
    (declare (type u16 lp top) (type u32 i))
    (loop while (> i 0) do
      (setq i (- i 1))
      (setf (tag-at (+ lp n i)) (tag-at (+ lp i)) (val-at (+ lp n i)) (val-at (+ lp i))))
    (setf (isa.avm2:avm2-lp cpu) (wrap 16 (+ lp n))
          (isa.avm2:avm2-fl cpu) (wrap 16 (+ (isa.avm2:avm2-fl cpu) n))
          (isa.avm2:avm2-sp cpu) (wrap 16 (+ top n)))
    (setf (tag-at (- sp 1)) ks (val-at (- sp 1)) kv)
    (when (= n 2) (setf (tag-at (- sp 2)) k2 (val-at (- sp 2)) v2))
    1))

(defun vm2-call-super (cpu nargs drop)
  "call the loaded name as the superclass of the running method's class has it"
  (declare (type isa.avm2:avm2 cpu) (type u32 nargs drop))
  (let* ((ridx (wrap 16 (- (isa.avm2:avm2-sp cpu) nargs 1))) (sup (vm2-super cpu))
         (tag (tag-at ridx)) (val (val-at ridx))
         (e (if (= sup 0) 0 (isa.avm2:avm2-vt-find cpu (cls-word sup isa.avm2:+avm2-cls-vt+) 1)))
         (a (vm2-atom cpu)))
    (declare (type u16 ridx) (type u32 sup e a) (type u8 tag) (type u64 val))
    (cond
      ((<= tag isa.avm2:+t-null+) (vm2-throw-code cpu (if (= tag isa.avm2:+t-null+) 1009 1010)))
      ((/= e 0) (vm2-call-named cpu nargs drop sup))
      ((= a 0) (vm2-throw-code cpu 1006))
      (t
       (let ((h (vm2-object-method cpu tag val a ridx nargs drop)))
         (declare (type u32 h))
         (when (/= h 4) (return-from vm2-call-super h))
         (setq *hle-name-atom* a)
         (setq h (vm2-native cpu tag val (+ a isa.avm2:+avm2-str-data+) (hle-str-len a) nargs drop))
         (when (/= h 4) (return-from vm2-call-super h))
         (setq isa.avm2:*mn-atom* a)
         (vm2-missing cpu tag val)
         (vm2-result cpu ridx isa.avm2:+t-undef+ 0 drop))))))

(defun vm2-construct-value (cpu tag val nargs)
  "new (TAG, VAL) with the NARGS top operands -> as a handler"
  (declare (type isa.avm2:avm2 cpu) (type u8 tag) (type u64 val) (type u32 nargs))
  (cond
    ((and (= tag isa.avm2:+t-cls+) (/= val 0)) (vm2-construct cpu (wrap 32 val) nargs))
    ((and (= tag isa.avm2:+t-fn+) (>= val 65536) (= (cls-word (wrap 32 val) isa.avm2:+avm2-fn-rtag+) 0))
     ;; a function makes a plain object whose prototype is the function's
     (let ((ridx (wrap 16 (- (isa.avm2:avm2-sp cpu) nargs 1))) (o (isa.avm2:avm2-make-obj cpu 0 0)))
       (declare (type u16 ridx) (type u32 o))
       (when (= o 0) (return-from vm2-construct-value (stop +rt-no-heap+ 0)))
       (when (= (vm2-read cpu tag val (lit "prototype")) 0)
         (return-from vm2-construct-value (vm2-native-done cpu 3)))
       (when (= isa.avm2:*avm2-res-tag* isa.avm2:+t-obj+)
         (with-isa (isa.avm2:avm2)
           (set-mem 32 (+ o isa.avm2:+avm2-obj-proto+) (wrap 32 isa.avm2:*avm2-res-val*))))
       (setf (tag-at ridx) isa.avm2:+t-obj+ (val-at ridx) (wrap 64 o))
       (let ((r (vm2-apply cpu tag val nargs 0)))
         (declare (type u32 r))
         (when (= r 2) (setf (link-at isa.avm2:+link-ctor+) (wrap 64 o)))
         r)))
    ((= tag isa.avm2:+t-null+) (vm2-throw-code cpu 1009))
    ((= tag isa.avm2:+t-undef+) (vm2-throw-code cpu 1010))
    (t (vm2-throw-code cpu 1007))))

(defun vm2-xml-operands (cpu)
  "do the operator at PC on the two top operands if E4X defines it for them: a comparison goes on with
   two numbers that compare as they do, and a sum of two XML values is a list -> 1, or 0"
  (declare (type isa.avm2:avm2 cpu))
  (let* ((sp (isa.avm2:avm2-sp cpu)) (op (mem-read 8 (isa.avm2:avm2-pc cpu))) (at (wrap 16 (- sp 2)))
         (ta (tag-at at)) (va (val-at at)) (tb (tag-at (- sp 1))) (vb (val-at (- sp 1))))
    (declare (type u16 sp at) (type u32 op) (type u8 ta tb) (type u64 va vb))
    (case op
      ((#xAB #x13 #x14)                 ; equals, ifeq, ifne
       (let ((r (hle-xml-eq cpu ta va tb vb)))
         (declare (type u32 r))
         (when (= *vm2-err* 1) (return-from vm2-xml-operands 1))
         (when (= r 2) (return-from vm2-xml-operands 0))
         (setf (tag-at at) isa.avm2:+t-int+ (val-at at) 1
               (tag-at (+ at 1)) isa.avm2:+t-int+ (val-at (+ at 1)) (wrap 64 r)
               (isa.avm2:avm2-exc cpu) 0
               (isa.avm2:avm2-xarg cpu) 0)
         1))
      (#xA0                             ; add
       (when (= (hle-xml-add cpu ta va tb vb) 0) (return-from vm2-xml-operands 0))
       (vm2-result cpu at isa.avm2:*avm2-res-tag* isa.avm2:*avm2-res-val* 0)
       (avm2-advance cpu)
       1)
      (otherwise 0))))

(defun rt-handle-avm2 (cpu)
  "answer the pending exception of CPU -> 1, or 0 if the machine stopped"
  (declare (type isa.avm2:avm2 cpu))
  (let ((x (isa.avm2:avm2-exc cpu)) (a (isa.avm2:avm2-xarg cpu)) (r 0))
    (declare (type u8 x) (type u32 a r))
    (cond
      ((= x 0) 1)
      ((or (= x isa.avm2:+exc-unresolved+) (and (= x isa.avm2:+exc-native+) (> a 3)))
       (setq r (vm2-operation cpu))
       (cond ((= r 1) (avm2-advance cpu))
             ((or (= r 2) (= r 3)) 1)
             (t (when (= *rt-stop* +rt-ok+) (stop +rt-no-api+ (mem-read 8 (isa.avm2:avm2-pc cpu)))) 0)))
      ((and (= x isa.avm2:+exc-native+) (= a 2) (/= (vm2-xml-operands cpu) 0))
       (if (= *vm2-err* 1) (vm2-native-done cpu 3) 1))
      ((= x isa.avm2:+exc-native+)
       ;; the operands become primitive, and the operation runs again
       (dotimes (i (if (= a 2) 2 1))
         (let ((at (wrap 16 (- (isa.avm2:avm2-sp cpu) (if (= a 2) 2 1) (- i)))))
           (declare (type u16 at))
           (when (= (vm2-prim cpu (tag-at at) (val-at at) (b2i (= a 3))) 0)
             (return-from rt-handle-avm2 (vm2-native-done cpu 3)))
           (setf (tag-at at) isa.avm2:*avm2-res-tag* (val-at at) isa.avm2:*avm2-res-val*)))
       (setf (isa.avm2:avm2-exc cpu) 0 (isa.avm2:avm2-xarg cpu) 0)
       1)
      ((and (= x isa.avm2:+exc-type-error+) (= a 1034))
       (let ((from (vm2-type-name cpu (tag-at (- (isa.avm2:avm2-sp cpu) 1))
                                  (val-at (- (isa.avm2:avm2-sp cpu) 1))))
             (to (vm2-coerce-target cpu)))
         (declare (type u32 from to))
         (throw-type 1034 "Type Coercion failed: cannot convert " from " to " to ".")
         1))
      ((or (= x isa.avm2:+exc-type-error+) (= x isa.avm2:+exc-range-error+))
       (vm2-throw-code cpu a)
       1)
      ((= x isa.avm2:+exc-refused+) (stop (if (= a 1) +rt-no-heap+ +rt-refused+) a))
      ((= x isa.avm2:+exc-illegal+) (stop +rt-illegal+ (isa.avm2:avm2-pc cpu)))
      (t (stop +rt-pending+ x)))))

(defun vm2-coerce-target (cpu)
  "the name of the type that the operation at PC coerces to, for an error text"
  (declare (type isa.avm2:avm2 cpu))
  (let ((ty 1) (pc (isa.avm2:avm2-pc cpu)))
    (declare (type u32 ty pc))
    (when (= (mem-read 8 pc) #x80)
      (setq ty (isa.avm2:avm2-mn-type cpu (isa.avm2:avm2-abc cpu) (abc-u30-at (+ pc 1) (+ pc 6)))))
    (let ((s (vm2-ty-name cpu ty)))
      (declare (type u32 s))
      (vm2-dotted cpu s))))

;;; ---- entry from the timeline and the natives ---------------------------------------------------

(defun avm2-fnval-enter (cpu fval nargs)
  "enter the function value FVAL from an idle machine or a native, with the receiver and NARGS
   arguments on the stack -> 1 if a frame runs, or 0"
  (declare (type isa.avm2:avm2 cpu) (type u64 fval) (type u32 nargs))
  (let ((at (wrap 16 (- (isa.avm2:avm2-sp cpu) nargs 1)))
        (idle (b2i (/= (isa.avm2:avm2-halt cpu) isa.avm2:+halt-run+))) (r 0))
    (declare (type u16 at) (type u32 idle r))
    (when (= idle 1) (vm2-idle cpu))
    (setq r (vm2-apply cpu isa.avm2:+t-fn+ fval nargs idle))
    (if (= r 2)
        1
        (progn (when (/= r 3) (setf (isa.avm2:avm2-sp cpu) at)) 0))))

(defun avm2-start-iinit (cpu rec o ones)
  "run the constructor of REC on O from an idle machine, with ONES arguments that are each 1
   -> 1 if a frame runs, or 0"
  (declare (type isa.avm2:avm2 cpu) (type u32 rec o) (type u16 ones))
  (when (or (= rec 0) (= o 0)) (return-from avm2-start-iinit 0))
  (vm2-reset cpu)
  (avm2-push-rt cpu isa.avm2:+t-obj+ (wrap 64 o))
  (if (= (cls-word rec isa.avm2:+avm2-cls-inst+) 0)
      (progn
        (vm2-construct-native cpu rec o (wrap 16 (- (isa.avm2:avm2-sp cpu) 1)) 0 1)
        0)
      (progn
        (dotimes (i ones) (avm2-push-rt cpu isa.avm2:+t-int+ 1))
        (b2i (= (vm2-enter-iinit cpu rec ones 1) 2)))))

(defun avm2-register-all (cpu)
  "enter the definitions of every unit that is not in a domain yet"
  (declare (type isa.avm2:avm2 cpu))
  (dotimes (u *rt-abc-count* 1)
    (let ((aix (aref *rt-abcs* u)))
      (declare (type u32 aix))
      (when (= (mem-read 32 (+ aix abc-ix-dom)) 0)
        (mem-write 32 (+ aix abc-ix-dom) isa.avm2:*avm2-dom*)
        (when (= (isa.avm2:avm2-unit-intfs cpu aix) 0) (return-from avm2-register-all (stop +rt-no-heap+ 0)))
        (dotimes (k (mem-read 32 (+ aix abc-ix-nscript)))
          (let ((rec (isa.avm2:avm2-define-script cpu aix k)))
            (declare (type u32 rec))
            (when (= rec 0) (return-from avm2-register-all (stop +rt-no-heap+ 0)))
            (mem-write 32 (+ (mem-read 32 (+ aix abc-ix-scripts)) (* k abc-scr-size) abc-sc-run) rec)))))))

(defun avm2-start-script (cpu unit script)
  "run script SCRIPT of ABC unit UNIT from an idle machine -> 1 if a frame runs, or 0"
  (declare (type isa.avm2:avm2 cpu) (type u32 unit script))
  (when (>= unit *rt-abc-count*) (return-from avm2-start-script 0))
  (let ((aix (aref *rt-abcs* unit)))
    (declare (type u32 aix))
    (when (>= script (mem-read 32 (+ aix abc-ix-nscript))) (return-from avm2-start-script 0))
    (vm2-reset cpu)
    (b2i (= (vm2-start-script cpu (mem-read 32 (+ (mem-read 32 (+ aix abc-ix-scripts))
                                                  (* script abc-scr-size) abc-sc-run)))
            2))))

(defun avm2-bind-document (cpu)
  "construct the document class that SymbolClass maps to character 0 -> 1, or 0"
  (declare (type isa.avm2:avm2 cpu))
  (let ((rec (rt-sym-class-rec cpu 0 0)))
    (declare (type u32 rec))
    (cond ((/= *rt-stop* +rt-ok+) 0)
          ((= *vm2-err* 1) (setq *vm2-err* 0) (vm2-report-uncaught cpu) 0)
          ((= rec 0)
           ;; no symbol for character 0 is a plain timeline; a missing class stops
           (if (= *rt-sym-name-ea* 0)
               (progn (hle-avm2-bind-plain-root cpu) 0)
               (progn (set-stop-name *rt-sym-name-ea* *rt-sym-name-len*)
                      (stop +rt-no-class+ 0))))
          ;; the class of the main timeline is a Sprite
          ((and (/= *hle-display-class* 0)
                (= (avm2-class-has-super cpu rec (lit "flash.display::Sprite")) 0))
           (let ((nm (vm2-class-title cpu rec)))
             (declare (type u32 nm))
             (vm2-reset cpu)
             (throw-type 2023 "Class " nm "$ must inherit from Sprite to link to the root.")
             (vm2-report-uncaught cpu)
             0))
          (t
           (let ((o (avm2-make-instance cpu rec)))
             (declare (type u32 o))
             (if (= o 0)
                 (stop +rt-no-heap+ 0)
                 (progn
                   (setf (aref *mv-obj* 0) o)
                   (hle-avm2-bind-root cpu o)
                   (avm2-start-iinit cpu rec o 0))))))))

(defun vm2-name-uncaught (cpu)
  "name the error that no handler took"
  (declare (type isa.avm2:avm2 cpu))
  (setq *vm2-err* 0)
  (let ((s (hle-avm2-val-to-str cpu (isa.avm2:avm2-xtag cpu) (isa.avm2:avm2-xval cpu))))
    (declare (type u32 s))
    (setq *vm2-err* 0)
    (host-write-string "flash: uncaught ")
    (when (/= s 0) (host-write-bytes (+ s isa.avm2:+avm2-str-data+) (hle-str-len s)))
    (host-newline))
  nil)

(defun vm2-report-uncaught (cpu)
  "name the error that no handler took; the player goes on with the next event"
  (declare (type isa.avm2:avm2 cpu))
  (vm2-name-uncaught cpu)
  (vm2-reset cpu))
