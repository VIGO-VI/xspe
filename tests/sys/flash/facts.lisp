;;;; facts.lisp - what a script reads from the Flash API, one traced expression for each fact.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The expected values are those of [RUFFLE]; the comment of each group names the fact.

(in-package :sys.flash)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defvar *ft-strings* nil)
  (defun ft-s (s)
    "the index of the string S, and of the public name with that text"
    (or (let ((p (position s *ft-strings* :test #'equal))) (and p (+ p 1)))
        (progn (setq *ft-strings* (append *ft-strings* (list s))) (length *ft-strings*))))
  (defun ft-x (x)
    "the code that leaves the value of the expression X"
    (cond
      ((stringp x) `((pushstring ,(ft-s x))))
      ((integerp x) (if (< -129 x 128) `((pushbyte ,x)) `((pushshort ,x))))
      ((eq x :this) '((getlocal_0)))
      ((eq x :null) '((pushnull)))
      ((eq x :true) '((pushtrue)))
      ((eq x :false) '((pushfalse)))
      (t (destructuring-bind (op a &rest r) x
           (ecase op
             (:var `((getlocal ,a)))
             (:lex `((getlex ,(ft-s a))))
             (:get (append (ft-x a) (loop for p in r collect `(getproperty ,(ft-s p)))))
             (:new `((findpropstrict ,(ft-s a)) ,@(loop for y in r append (ft-x y))
                     (constructprop ,(ft-s a) ,(length r))))
             (:call `(,@(ft-x a) ,@(loop for y in (rest r) append (ft-x y))
                      (callproperty ,(ft-s (first r)) ,(length (rest r)))))
             (:fn `((findpropstrict ,(ft-s a)) ,@(loop for y in r append (ft-x y)) (callproperty ,(ft-s a) ,(length r))))
             (:is `(,@(ft-x a) (getlex ,(ft-s (first r))) (istypelate)))
             (:at `(,@(ft-x a) ,@(ft-x (first r)) (getproperty ,(ft-s :late))))
             (:array `(,@(loop for y in (cons a r) append (ft-x y)) (newarray ,(+ 1 (length r)))))
             ;; the name of the first dynamic property
             (:key `(,@(ft-x a) (pushbyte 1) (nextname)))
             (:object `(,@(loop for y in (cons a r) append (ft-x y)) (newobject ,(floor (+ 1 (length r)) 2))))
             ;; the value that the load A gives for a place in the domain memory
             (:load `(,@(ft-x (first r)) (,a)))
             ;; E4X: the descendants (:below X NAME), the attribute (:attr X NAME), and Y where the names
             ;; of X come first
             (:below `(,@(ft-x a) (getdescendants ,(ft-s (first r)))))
             (:attr `(,@(ft-x a) (getproperty ,(ft-s (list :attr (first r))))))
             ;; the name in another package
             (:other `(,@(ft-x a) (getproperty ,(ft-s (list :other (first r))))))
             (:with `(,@(ft-x a) (pushwith) ,@(ft-x (first r)) (popscope)))
             (:drop `(,@(ft-x a) (deleteproperty ,(ft-s (first r)))))
             (:equal `(,@(ft-x a) ,@(ft-x (first r)) (equals)))
             (:value `(,@(ft-x a) (pushbyte ,(first r)) (nextvalue)))
             (:same `(,@(ft-x a) ,@(ft-x (first r)) (strictequals)))
             (:add `(,@(ft-x a) ,@(ft-x (first r)) (add))))))))
  (defun ft-do (x)
    "the code of the statement X"
    (case (first x)
      (:show `((findpropstrict ,(ft-s "trace")) ,@(loop for y in (rest x) append (ft-x y))
               (callpropvoid ,(ft-s "trace") ,(length (rest x)))))
      (:let `(,@(ft-x (third x)) (setlocal ,(second x))))
      (:put `(,@(ft-x (second x)) ,@(ft-x (third x)) ,@(ft-x (fourth x)) (setproperty ,(ft-s :late))))
      ;; (:store OP VALUE PLACE) writes to the domain memory
      (:store `(,@(ft-x (third x)) ,@(ft-x (fourth x)) (,(second x))))
      (:set-attr `(,@(ft-x (second x)) ,@(ft-x (fourth x)) (setproperty ,(ft-s (list :attr (third x))))))
      (:set `(,@(ft-x (second x)) ,@(ft-x (fourth x)) (setproperty ,(ft-s (third x)))))
      (t (append (ft-x x) '((pop))))))
  (defun ft-movie (statements symbols classes tags &key (frames 1) run end (params 0) (doc "Main") traits metadata
                         interfaces of)
    "a movie whose document runs STATEMENTS; CLASSES are (name super [params]), and each
     constructor only gives its parameters to that of the superclass.
     The methods run and end of the document have the statements RUN and END, and PARAMS parameters.
     DOC names the document class. Its other TRAITS are (KIND NAME TYPE [STATEMENTS] :meta K) with the
     kinds :slot, :const, :getter and :static, a static method. A class whose super is :interface is
     an interface, and the document has those of the list INTERFACES. A trait of the kind :method has
     :PARAMS parameters, of the :TYPES, and returns the expression :GIVES. If OF is true, the traits are those of the
     first of CLASSES and not of the document."
    (setq *ft-strings* nil)
    (mapc #'ft-s '("trace" "MovieClip" "run" "end"))
    (ft-s doc)
    (let ((code `((getlocal_0) (pushscope) (getlocal_0) (constructsuper 0)
                  ,@(loop for s in statements append (ft-do s)) (returnvoid)))
          (more (loop for l in (list run end) collect (loop for s in l append (ft-do s)))))
      (dolist (c classes) (ft-s (first c)) (unless (eq (second c) :interface) (ft-s (second c))))
      (dolist (m metadata) (ft-s (first m)) (dolist (x (rest m)) (ft-s (first x)) (ft-s (second x))))
      (setq traits
            (loop with at = (+ 4 (length classes)) and slot = 0
                  for (kind name type . more) in traits
                  collect (let* ((fn (member kind '(:getter :static :method))) (meta (second (member :meta more)))
                                 (tr (if fn
                                         (list (if (eq kind :static) :method kind) (ft-s name) at)
                                         (list kind (ft-s name) (incf slot) (ft-s type) 0))))
                            (when fn (incf at))
                            (list kind (if meta (list :meta (list (- meta 1)) tr) tr)
                                  (and fn (list :nparams (or (second (member :params more)) 0)
                                                :types (mapcar #'ft-s (second (member :types more))) :ret (ft-s type) :locals 4 :maxstack 8
                                                ;; a static method starts without a scope, as Haxe writes it
                                                :code `(,@(if (eq kind :static) nil '((getlocal_0) (pushscope)))
                                                        ,@(loop for s in (first more) append (ft-do s))
                                                        ,@(ft-x (or (second (member :gives more)) 5)) (returnvalue))))))))
      (isa.avm2:avm2-swf-bytes
        (api-abc-bytes
          :strings (loop for s in *ft-strings* collect (cond ((eq s :late) "") ((consp s) (second s)) (t s))) :namespaces '((22 1) (22 2))
          :multinames (loop for i from 1 to (length *ft-strings*) collect (let ((s (nth (- i 1) *ft-strings*)))
                                                                          (cond ((eq s :late) '(27 0)) ((consp s) (if (eq (first s) :attr) (list 13 1 i) (list 7 2 i)))
                                                                                (t (list 7 1 i)))))
          :metadata (loop for m in metadata
                          collect (cons (ft-s (first m)) (loop for (k v) in (rest m) collect (list (ft-s k) (ft-s v)))))
          :methods (list* '(:nparams 0 :locals 1 :maxstack 1 :code ((returnvoid)))
                          (list :nparams 0 :locals 8 :maxstack 12 :code code)
                          (append
                            (loop for c in classes for n = (or (third c) 0)
                                  collect (list :nparams n :locals (+ n 1) :maxstack (+ n 2)
                                                :code `((getlocal_0) (pushscope) (getlocal_0)
                                                        ,@(loop for i from 1 to n collect (list 'getlocal i))
                                                        (constructsuper ,n) (returnvoid))))
                            (loop for code in more
                                  collect (list :nparams params :locals 4 :maxstack 8
                                                :code `((getlocal_0) (pushscope) ,@code (returnvoid))))
                            (loop for tr in traits when (third tr) collect (third tr))))
          :classes (cons (list :name (ft-s doc) :super (ft-s "MovieClip") :init 1
                               :interfaces (mapcar #'ft-s interfaces)
                               :ctraits (loop for tr in traits when (eq (first tr) :static) collect (second tr))
                               :itraits (list* (list :method (ft-s "run") (+ 2 (length classes)))
                                               (list :method (ft-s "end") (+ 3 (length classes)))
                                               (and (not of) (loop for tr in traits unless (eq (first tr) :static) collect (second tr)))))
                         (loop for c in classes for i from 2 for intf = (eq (second c) :interface)
                               collect (list :name (ft-s (first c)) :super (if intf 0 (ft-s (second c)))
                                             :flags (if intf 4 0) :init i
                                             :itraits (and of (= i 2) (mapcar #'second traits)))))
          :scripts (list (list :init 0 :straits (cons (list :class (ft-s doc) 0)
                                                      (loop for c in classes for i from 1
                                                            collect (list :class (ft-s (first c)) i))))))
        :symbols symbols :extra-tags tags :frames frames)))

  (defparameter *ft-api-bytes*
    (ft-movie
      `(;; a local movie has a file address, and no Loader
        (:show (:get :this "loaderInfo" "url")) (:show (:get :this "loaderInfo" "loader"))
        ;; the class of a symbol past the 256th has the bytes of its DefineBinaryData tag
        (:let 1 (:new "Blob")) (:show (:get (:var 1) "length") (:call (:var 1) "readUTFBytes" 3))
        ;; each event class keeps the arguments of its own constructor, and has its own defaults
        (:let 1 (:new "ErrorEvent" "oops")) (:show (:get (:var 1) "type") (:get (:var 1) "text") (:get (:var 1) "bubbles"))
        (:let 1 (:new "MouseEvent" "click" :true :true 3 4))
        (:show (:get (:var 1) "localX") (:get (:var 1) "localY") (:get (:var 1) "cancelable"))
        ;; two reads of one method are one function, so a listener that was added can be removed
        (:show (:same (:get :this "addChild") (:get :this "addChild"))
               (:same (:get :this "run") (:get :this "run")))
        (:call :this "addEventListener" "x" (:get :this "run")) (:show (:call :this "hasEventListener" "x"))
        (:call :this "removeEventListener" "x" (:get :this "run")) (:show (:call :this "hasEventListener" "x"))
        ;; an index names a byte, and a write past the end grows the array
        (:let 1 (:new "ByteArray")) (:put (:var 1) 3 257) (:show (:get (:var 1) "length") (:at (:var 1) 3) (:at (:var 1) 4))
        (:set (:var 1) "position" 30000) (:set (:var 1) "position" (:add (:get (:var 1) "position") 30000))
        (:set (:var 1) "position" (:add (:get (:var 1) "position") 30000))
        (:call (:var 1) "writeByte" 9) (:call (:var 1) "writeInt" -2)
        (:show (:get (:var 1) "length") (:get (:var 1) "bytesAvailable"))
        (:set (:var 1) "position" (:add (:get (:var 1) "position") -4)) (:show (:call (:var 1) "readInt"))
        (:set (:var 1) "position" (:add (:get (:var 1) "position") -4)) (:show (:call (:var 1) "readUnsignedInt"))
        ;; an Array keeps named elements, and a dynamic object can replace toString
        (:let 1 (:array 5 6)) (:put (:var 1) "design" (:array "q"))
        (:show (:get (:var 1) "length") (:at (:var 1) "design"))
        (:let 1 (:new "Object")) (:set (:var 1) "toString" (:get :this "run")) (:show (:var 1))
        ;; indexOf of a String element is a number, and parseInt has no limit
        (:show (:call (:array "a" "b") "indexOf" "z") (:call (:array "a" "b") "indexOf" "b"))
        (:show (:fn "parseInt" "123456789012345678901234567890"))
        ;; the bits of a hexadecimal number round one time
        (:show (:fn "parseInt" "0x1000000000000081"))
        (:show (:call "3" "indexOf" "." 0) (:call "12.5" "indexOf" "." 0) (:at (:call "12.5" "split" ".") 1))
        (:show (:call "7" "concat" "0" 1) (:get (:lex "Capabilities") "version"))
        ;; the pixels of one colour have a box
        (:let 1 (:new "BitmapData" 8 8 :true 0)) (:call (:var 1) "setPixel32" 3 2 -1)
        (:call (:var 1) "setPixel32" 5 4 -1)
        (:show (:call (:var 1) "getColorBoundsRect" -1 -1))
        (:show (:get (:get :this "run") "length"))
        (:show (:call "a-b-a" "search" "b") (:call "a-b-a" "replace" "a" "c") (:call "a-b-a" "match" "b")
               (:call "abc" "slice" -2) (:call "abcdef" "slice" 1 -1) (:call "abcdef" "substring" 4 2)
               (:call "abcdef" "substr" 2 3) (:call "abcdef" "substr" -2) (:call "abcdef" "substring" 5) (:call "abc" "localeCompare" "abd") (:call "aXb" "toLocaleUpperCase"))
        ;; the loads and stores of the domain memory use the bytes of its ByteArray, where they are now
        (:let 1 (:new "ByteArray")) (:set (:var 1) "endian" "littleEndian") (:set (:var 1) "length" 1024)
        (:let 2 (:get (:lex "ApplicationDomain") "currentDomain")) (:show (:get (:var 2) "domainMemory"))
        (:set (:var 2) "domainMemory" (:var 1)) (:show (:same (:get (:var 2) "domainMemory") (:var 1)))
        (:call (:var 1) "writeFloat" (:fn "parseFloat" "12.375"))
        (:call (:var 1) "writeDouble" (:fn "parseFloat" "-0.1")) (:call (:var 1) "writeShort" -2)
        (:show (:load lf32 0) (:load lf64 4) (:load li16 12) (:load li8 12) (:load li8 1023))
        (:store sf32 (:fn "parseFloat" "-2.5") 0) (:store sf64 (:fn "parseFloat" "0.3") 4) (:store si16 513 12)
        (:set (:var 1) "position" 0)
        (:show (:call (:var 1) "readFloat") (:call (:var 1) "readDouble") (:call (:var 1) "readShort"))
        (:set (:var 1) "length" 9000) (:store si32 77 8996) (:show (:load lf32 0) (:load li32 8996) (:at (:var 1) 8996))
        (:show (:get (:lex "Number") "POSITIVE_INFINITY") (:get (:lex "Number") "NEGATIVE_INFINITY")
               (:get (:lex "Number") "NaN"))
        ;; a negative offset of a ColorTransform stops at 0
        (:let 1 (:new "BitmapData" 2 2 :true -1))
        (:call (:var 1) "colorTransform" (:get (:var 1) "rect") (:new "ColorTransform" 1 1 1 1 -55 0 -300 0))
        (:show (:call (:var 1) "getPixel" 0 0))
        ;; bytes that a new length adds are 0, and a shorter array moves its position back
        (:let 1 (:new "ByteArray")) (:set (:var 1) "length" 14) (:set (:var 1) "position" 13)
        (:show (:call (:var 1) "readBoolean")) (:put (:var 1) 6 9) (:set (:var 1) "length" 4)
        (:show (:get (:var 1) "position")) (:set (:var 1) "length" 8) (:show (:at (:var 1) 6))
        ;; a method of a core class that a script reads from the prototype
        (:let 1 (:array 1 2))
        (:call (:get (:lex "Array") "prototype" "push") "apply" (:var 1) (:array 7 8)) (:show (:var 1))
        ;; and one that a script gives the prototype
        (:let 2 (:get (:lex "Array") "prototype" "join")) (:set (:get (:lex "Array") "prototype") "join" (:get :this "run"))
        (:show (:same (:get (:lex "Array") "prototype" "join") (:get :this "run")))
        (:set (:get (:lex "Array") "prototype") "join" (:var 2))
        ;; a name that spells an index is an int
        (:let 1 (:new "Object")) (:put (:var 1) "7" 1) (:show (:same (:key (:var 1)) 7))
        ;; two scenes, and the labels of the current one
        (:let 1 (:get :this "scenes")) (:show (:get (:var 1) "length"))
        (:show (:get :this "currentScene" "name") (:get :this "currentScene" "numFrames"))
        (:show (:get :this "currentLabels" "length"))
        ;; the setter of Stage alone leaves the getter of its superclass
        (:show (:get :this "stage" "tabEnabled"))
        ;; a Transform reads and writes the place and the colours
        (:let 1 (:new "Sprite")) (:set (:var 1) "x" 7) (:set (:var 1) "scaleX" 2)
        (:show (:get (:var 1) "transform" "matrix"))
        (:let 2 (:new "Matrix" 3 0 0 -4 5 6)) (:set (:get (:var 1) "transform") "matrix" (:var 2))
        (:show (:get (:var 1) "x") (:get (:var 1) "y") (:get (:var 1) "scaleX") (:get (:var 1) "scaleY"))
        ;; a mirror image keeps its matrix when a script moves it
        (:set (:var 1) "x" 8) (:show (:get (:var 1) "transform" "matrix"))
        (:let 2 (:new "Matrix" 1 0 1 1 0 0)) (:set (:get (:var 1) "transform") "matrix" (:var 2))
        (:set (:var 1) "scaleX" 2) (:show (:get (:var 1) "transform" "matrix"))
        ;; a colour transform
        (:let 2 (:new "ColorTransform" 1 1 1 0 9)) (:set (:get (:var 1) "transform") "colorTransform" (:var 2))
        (:show (:get (:var 1) "alpha") (:get (:var 1) "transform" "colorTransform" "redOffset"))
        ;; a subclass of Loader is a Loader, and removeChildren can end at child 0
        (:show (:get (:new "Fetch") "uncaughtErrorEvents"))
        (:let 1 (:new "Sprite")) (:call (:var 1) "addChild" (:new "Sprite")) (:call (:var 1) "addChild" (:new "Sprite"))
        (:call (:var 1) "removeChildren" 0 0) (:show (:get (:var 1) "numChildren"))
        ;; a clip is no Shape
        (:show (:is (:new "MovieClip") "Shape") (:is (:new "Sprite") "Shape") (:is (:new "Shape") "Shape")
               (:is :this "Shape"))
        ;; the nearest double of the text, which ends before what is no number
        (:show (:fn "parseFloat" " -1.25e2x") (:fn "parseFloat" "0.1") (:fn "parseFloat" ".5e") (:fn "parseFloat" "-Infinity")
               (:fn "parseFloat" "e5"))
        ;; numbers as text
        (:show (:call 255 "toString" 16) (:call -255 "toString" 2))
        (:show (:call (:fn "parseFloat" "2.345") "toFixed" 2) (:call 7 "toFixed" 1) (:call 1234 "toExponential" 2)
               (:call (:fn "parseFloat" "3.14159") "toPrecision" 3) (:call 12345 "toPrecision" 2))
        ;; a URLRequest keeps the list of headers that it starts with
        (:let 1 (:new "URLRequest")) (:call (:get (:var 1) "requestHeaders") "push" 1)
        (:show (:get (:var 1) "method") (:get (:var 1) "data") (:get (:var 1) "requestHeaders" "length"))
        (:show (:get :this "stage" "quality") (:get :this "stage" "stage3Ds" "length"))
        ;; pixels that scroll, a new box, and a colour transform
        (:let 1 (:new "BitmapData" 3 2 :true 0)) (:call (:var 1) "setPixel32" 0 0 -1)
        (:call (:var 1) "scroll" 1 1)
        (:show (:get (:var 1) "rect") (:call (:var 1) "getPixel32" 0 0) (:call (:var 1) "getPixel32" 1 1))
        (:call (:var 1) "colorTransform" (:get (:var 1) "rect") (:new "ColorTransform" 0 1 1 1 7))
        (:show (:call (:var 1) "getPixel32" 1 1) (:call (:var 1) "getPixel32" 2 1))
        ;; a shared object without data has no size, and only an object below the stage has a stage
        (:let 1 (:call (:lex "SharedObject") "getLocal" "facts")) (:show (:get (:var 1) "size"))
        (:let 1 (:new "Sprite")) (:show (:get (:var 1) "stage")) (:call :this "addChild" (:var 1))
        (:show (:get (:var 1) "stage")) (:call :this "removeChild" (:var 1)) (:show (:get (:var 1) "stage"))
        ;; AMF3 puts the named elements of an Array before the others
        (:let 1 (:new "ByteArray")) (:let 2 (:array 7 8)) (:put (:var 2) "k" 9) (:call (:var 1) "writeObject" (:var 2))
        (:show (:get (:var 1) "length") (:at (:var 1) 2) (:at (:var 1) 3) (:at (:var 1) 4) (:at (:var 1) 5)
               (:at (:var 1) 6) (:at (:var 1) 7))
        (:set (:var 1) "position" 0) (:let 2 (:call (:var 1) "readObject")) (:show (:var 2) (:at (:var 2) "k"))
        (:set (:var 1) "position" 1) (:show (:call (:var 1) "readBoolean"))
        (:let 1 (:new "ByteArray")) (:set (:var 1) "length" 20) (:set (:var 1) "position" 13)
        (:call (:var 1) "writeBoolean" :true) (:set (:var 1) "position" 13)
        (:show (:get (:var 1) "length") (:call (:var 1) "readBoolean") (:call (:var 1) "readBoolean"))
        ;; an array of nothing but named arrays keeps them, in an object as well
        (:let 1 (:new "ByteArray")) (:let 2 (:array 7)) (:set (:var 2) "length" 0) (:put (:var 2) "user" (:array 5))
        (:put (:var 2) "error" (:array 6 7)) (:let 3 (:new "Object")) (:put (:var 3) "queue" (:var 2))
        (:call (:var 1) "writeObject" (:var 3)) (:set (:var 1) "position" 0) (:let 2 (:get (:call (:var 1) "readObject") "queue"))
        (:show (:get (:var 2) "length") (:at (:var 2) "user") (:get (:var 2) "error"))
        (:let 1 (:new "ByteArray")) (:let 2 (:new "Array")) (:put (:var 2) "business" (:new "Array")) (:put (:var 2) "user" (:array 5))
        (:call (:var 1) "writeObject" (:var 2)) (:set (:var 1) "position" 0) (:let 2 (:call (:var 1) "readObject"))
        (:show (:get (:var 2) "length") (:is (:at (:var 2) "business") "Array") (:at (:var 2) "user"))
        ;; what a script read, it can write again
        (:let 3 (:new "ByteArray")) (:call (:var 3) "writeObject" (:var 2))
        (:show (:same (:get (:var 1) "length") (:get (:var 3) "length")) (:get (:var 3) "length"))
        ;; an object that Function makes is a Function
        (:show (:is (:new "Function") "Function"))
        ;; a QName as a property name
        (:let 1 (:new "QName" "name")) (:let 2 (:new "QName" "uri" "local")) (:let 3 (:new "QName" "uri2" (:var 2)))
        (:show (:var 1) (:get (:var 1) "uri") (:get (:var 1) "localName"))
        (:show (:var 2) (:get (:var 2) "uri") (:get (:var 2) "localName") (:var 3) (:new "QName" :null "x") (:new "QName" "*"))
        (:let 3 (:new "Object")) (:put (:var 3) (:var 1) 5) (:show (:get (:var 3) "name") (:at (:var 3) (:var 1)))
        ;; a read past the end is an error
        (:call (:new "ByteArray") "readInt"))
      (append (loop for i from 100 below 400 collect (list i (format nil "Unused~D" i))) '((90 "Blob") (0 "Main")))
      '(("Blob" "ByteArray") ("Fetch" "Loader"))
      (list (tt-tag 86 (append '(2) '(0) (map 'list #'char-code "one") '(0) '(1) (map 'list #'char-code "two") '(0) '(0)))
            (tt-tag 43 (append (map 'list #'char-code "here") '(0)))
            (tt-tag 87 (append (tt-u16 90) '(0 0 0 0) (map 'list #'char-code "abcde"))))))

  (defparameter *ft-date-bytes*
    (ft-movie
      `(;; fields, a year below 100, a month that carries, and the texts
        (:let 1 (:new "Date" 2024 1 29 13 4 5 6))
        (:show (:var 1)) (:show (:call (:var 1) "toUTCString")) (:show (:call (:var 1) "toLocaleString"))
        (:show (:call (:var 1) "toDateString")) (:show (:call (:var 1) "toTimeString"))
        (:show (:get (:var 1) "day") (:get (:var 1) "monthUTC") (:call (:var 1) "getMilliseconds"))
        (:show (:get (:new "Date" 99 13 1) "fullYear") (:get (:new "Date" 99 13 1) "month"))
        ;; the setters, whose further arguments are the smaller fields
        (:call (:var 1) "setFullYear" 2023 0 31) (:show (:call (:var 1) "getTime"))
        (:set (:var 1) "month" 1) (:show (:get (:var 1) "month") (:get (:var 1) "date"))
        (:call (:var 1) "setUTCHours" 25) (:show (:get (:var 1) "date") (:get (:var 1) "hours"))
        ;; the parser and UTC
        (:show (:call (:lex "Date") "parse" "Wed Apr 12 15:30:17 GMT-0700 2006"))
        (:show (:call (:lex "Date") "parse" "12/31/1999 23:59:59")) (:show (:call (:lex "Date") "parse" "soon"))
        (:show (:call (:lex "Date") "UTC" 1970 0 2)) (:show (:new "Date" "never")))
      '((0 "Main")) nil nil)))

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun ft-names () '(:show (:get :this "a") (:get :this "b") (:get :this "c") (:get :this "d")
                       (:get :this "numChildren") (:get :this "currentFrame")))
  (defparameter *ft-goto-bytes*
    ;; frame 1 has a, 2 has b in its place and c, 3 loses c, and 4 has d
    (ft-movie
      `(,(ft-names)
        ;; a jump forward makes what the frames between it placed, but not c, which ended there
        (:let 2 (:get :this "a"))
        (:call :this "gotoAndStop" 4) ,(ft-names) (:let 1 (:get :this "b"))
        ;; the clip that left keeps its own children
        (:show (:get (:var 2) "parent") (:get (:var 2) "numChildren") (:get (:var 2) "k"))
        ;; a jump back keeps an object that the frame has, and ends the later one
        (:call :this "gotoAndStop" 3) ,(ft-names) (:show (:same (:get :this "b") (:var 1)))
        (:call :this "prevFrame") ,(ft-names) (:show (:same (:get :this "b") (:var 1)))
        (:call :this "gotoAndStop" 1) ,(ft-names)
        (:call :this "nextFrame") ,(ft-names) (:show (:same (:get :this "b") (:var 1)))
        (:call :this "gotoAndStop" 3) (:call :this "gotoAndStop" 0) (:show (:get :this "currentFrame"))
        (:call :this "addFrameScript" 0 (:get :this "run") 3 (:get :this "end")))
      '((0 "Main")) nil
      (list (tt-square 10 200 0 0 255)
            (tt-tag 39 (append (tt-u16 11) (tt-u16 1) (tt-place 1 10 "k" 0 0) (tt-tag 1 nil) (tt-u16 0)))
            (tt-place 1 11 "a" 0 0) (tt-tag 1 nil)
            (tt-tag 28 (tt-u16 1)) (tt-place 1 11 "b" 100 0) (tt-place 2 11 "c" 200 0) (tt-tag 1 nil)
            (tt-tag 28 (tt-u16 2)) (tt-tag 1 nil)
            (tt-place 3 11 "d" 300 0))
      :frames 4
      ;; a jump that a frame script asks of its own clip waits for the end of the script
      :run `((:call :this "gotoAndStop" 4) ,(ft-names)) :end (list (ft-names)))))

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defparameter *ft-load-bytes*
    ;; the document hears the end of its own load, with all the bytes
    (ft-movie '((:call (:get :this "loaderInfo") "addEventListener" "progress" (:get :this "run"))
                (:call :this "addEventListener" "enterFrame" (:get :this "run"))
                (:call (:get :this "loaderInfo") "addEventListener" "init" (:get :this "run"))
                (:call (:get :this "loaderInfo") "addEventListener" "complete" (:get :this "run")))
              '((0 "Main")) nil nil :params 1
              :run '((:show (:get (:var 1) "type"))
                     (:show (:same (:get (:get :this "loaderInfo") "bytesLoaded")
                                   (:get (:get :this "loaderInfo") "bytesTotal")))))))

(eval-when (:compile-toplevel :load-toplevel :execute)
  ;; a symbol that is a bitmap of 3 x 2 pixels: a class of BitmapData, one of Bitmap, and one that
  ;; the timeline places
  (defparameter *ft-bits-bytes*
    (ft-movie
      `((:let 1 (:new "Pic" 9 9)) (:show (:get (:var 1) "width") (:get (:var 1) "height"))
        (:show (:call (:var 1) "getPixel" 0 0) (:call (:var 1) "getPixel" 2 1))
        ;; each object has pixels of its own
        (:call (:var 1) "setPixel" 0 0 5)
        (:show (:call (:var 1) "getPixel" 0 0) (:call (:new "Pic" 0 0) "getPixel" 0 0))
        (:let 1 (:new "Shot")) (:show (:get (:var 1) "width") (:get (:var 1) "bitmapData" "height"))
        (:show (:call (:get (:var 1) "bitmapData") "getPixel" 0 0))
        (:show (:get :this "numChildren") (:call :this "getChildAt" 0))
        ;; a clip that a script made: its second frame has one more child
        (:let 1 (:new "Two")) (:set :this "kept" (:var 1)) (:show (:get (:var 1) "numChildren"))
        (:call :this "addEventListener" "enterFrame" (:get :this "run")))
      '((7 "Two") (5 "Pic") (6 "Shot") (0 "Main"))
      '(("Pic" "BitmapData" 2) ("Shot" "Bitmap") ("Two" "MovieClip"))
      (list (tt-indexed 20 5 *tt-index-rgb*) (tt-indexed 20 6 *tt-index-rgb*) (tt-place 1 5 nil 0 0)
            (tt-tag 39 (append (tt-u16 7) (tt-u16 2) (tt-place 1 5 nil 0 0) (tt-tag 1 nil)
                               (tt-place 2 5 nil 0 0) (tt-tag 1 nil) (tt-u16 0))))
      :frames 3 :params 1 :run '((:show "frame" (:get :this "kept" "numChildren")))))
  (defparameter *ft-child-bytes*
    ;; a movie with a named clip, a class of its own and a symbol of its own whose number the
    ;; parent uses too. The document names its root and its loader.
    (ft-movie '((:show "child runs" (:is (:get :this "box") "MovieClip") (:get (:new "Asset") "length"))
                (:show (:same (:get :this "root") :this) (:get :this "loaderInfo" "width")))
              '((90 "Asset") (0 "Inner")) '(("Asset" "ByteArray") ("OnlyChild" "Object"))
              (list (tt-square 10 200 0 0 255)
                    (tt-tag 39 (append (tt-u16 11) (tt-u16 1) (tt-place 1 10 nil 0 0) (tt-tag 1 nil) (tt-u16 0)))
                    (tt-tag 87 (append (tt-u16 90) '(0 0 0 0) (map 'list #'char-code "xyz")))
                    (tt-place 1 11 "box" 0 0))
              :doc "Inner"))
  (defparameter *ft-parent-bytes*
    ;; the content of a Loader is null until the load ends. Then it is the document of the
    ;; loaded movie, whose definitions are in a domain below that of the parent
    (ft-movie `((:let 1 (:new "Loader"))
                (:call :this "addChild" (:var 1)) (:set :this "name" "top")
                (:call (:get (:var 1) "contentLoaderInfo") "addEventListener" "complete" (:get :this "run"))
                (:call (:var 1) "loadBytes" (:new "Swf")) (:show (:get (:var 1) "content"))
                ;; with the domain of the caller, the definitions of the loaded movie go there
                (:let 1 (:new "Loader"))
                (:let 2 (:new "LoaderContext" :null (:get (:lex "ApplicationDomain") "currentDomain")))
                (:show (:get (:var 2) "applicationDomain") (:get (:var 2) "checkPolicyFile"))
                (:call (:get (:var 1) "contentLoaderInfo") "addEventListener" "init" (:get :this "end"))
                (:call (:var 1) "loadBytes" (:new "Swf") (:var 2)))
              '((90 "Swf") (0 "Main")) '(("Swf" "ByteArray") ("OnlyParent" "Object"))
              (list (tt-tag 87 (append (tt-u16 90) '(0 0 0 0) *ft-child-bytes*)))
              :params 1
              :run '((:let 2 (:get (:var 1) "target")) (:let 3 (:get (:var 2) "applicationDomain"))
                     (:show "loaded" (:is (:get (:var 2) "content") "MovieClip")
                            (:is (:get (:var 2) "content" "box") "MovieClip")
                            (:same (:get (:var 2) "content" "parent") (:get (:var 2) "loader"))
                            (:same (:get (:var 2) "content" "stage") (:get :this "stage"))
                            (:same (:get :this "root") :this))
                     (:show (:get (:var 2) "content" "width") (:get (:var 2) "swfVersion")
                            (:call (:var 3) "hasDefinition" "OnlyChild") (:call (:var 3) "hasDefinition" "OnlyParent")
                            (:call (:get (:lex "ApplicationDomain") "currentDomain") "hasDefinition" "NoSuch")
                            (:call (:var 3) "getDefinition" "Asset")))
              :end '((:show (:get (:get (:var 1) "target") "applicationDomain" "parentDomain"))
                     (:show "shared" (:call (:get (:lex "ApplicationDomain") "currentDomain") "hasDefinition" "OnlyChild"))
                     (:show (:fn "getDefinitionByName" "OnlyChild"))))))

;; The listeners of a frame event: an object off the stage is called too, the priority gives the order,
;; and a listener that another object's listener removes is not called.
(eval-when (:compile-toplevel :load-toplevel :execute)
  (defparameter *ft-listen-bytes*
    (ft-movie
      '((:let 1 (:new "Sprite")) (:set (:var 1) "name" "a") (:set :this "a" (:var 1))
        (:let 2 (:new "Sprite")) (:set (:var 2) "name" "b") (:set :this "b" (:var 2)) (:call :this "addChild" (:var 2))
        (:let 3 (:new "Sprite")) (:set (:var 3) "name" "c") (:set :this "c" (:var 3))
        (:call (:var 1) "addEventListener" "enterFrame" (:get :this "end"))
        (:call (:var 1) "addEventListener" "enterFrame" (:get :this "run") :null 5)
        (:call (:var 2) "addEventListener" "enterFrame" (:get :this "run"))
        (:call (:var 3) "addEventListener" "enterFrame" (:get :this "run")))
      '((0 "Main")) '(("Sprite2" "Sprite")) nil
      :frames 3 :params 1
      :run '((:show "run" (:get (:var 1) "currentTarget" "name"))
             (:call (:get :this "b") "removeEventListener" "enterFrame" (:get :this "run")))
      :end '((:show "end" (:get (:var 1) "currentTarget" "name"))))))

;; the frame script of a clip runs before the script of a clip in it
(eval-when (:compile-toplevel :load-toplevel :execute)
  (defparameter *ft-order-bytes*
    (ft-movie
      '((:call (:call :this "getChildAt" 0) "addFrameScript" 0 (:get :this "end"))
        (:call :this "addFrameScript" 0 (:get :this "run")))
      '((7 "Kid") (0 "Main")) '(("Kid" "MovieClip"))
      (list (tt-tag 39 (append (tt-u16 7) (tt-u16 1) (tt-tag 1 nil) (tt-u16 0)))
            (tt-place 1 7 nil 0 0))
      :frames 2 :run '((:show "outer")) :end '((:show "inner")))))

;; XML as a tree, E4X, and the XML that describes a class
(eval-when (:compile-toplevel :load-toplevel :execute)
  (defparameter *ft-xml-bytes*
    (ft-movie
      `((:let 1 (:new "XML" "<a id='1'><b n='x'>one</b><c/><b n='y'>two<d><b>in</b></d></b></a>"))
        (:show (:attr (:var 1) "id") (:get (:var 1) "b" "n") (:call (:get (:var 1) "b") "length")
               (:call (:below (:var 1) "b") "length") (:call (:attr (:get (:var 1) "b") "n") "toXMLString"))
        (:show (:at (:get (:var 1) "b") 1)) (:show (:call (:get (:var 1) "c") "toXMLString")) (:show (:get (:var 1) "nothing" "at" "all"))
        ;; writing: a value, a new child, an attribute, a list and a deletion
        (:set (:var 1) "c" "three") (:set (:var 1) "e" (:new "XML" "<z/>")) (:set-attr (:var 1) "id" 7)
        (:drop (:get (:var 1) "b") "0") (:show (:var 1))
        (:drop (:var 1) "b") (:call (:var 1) "appendChild" "end") (:show (:call (:var 1) "toXMLString"))
        (:show (:call (:get (:var 1) "e") "parent")) (:show (:value (:call (:var 1) "children") 1))
        ;; the parts of a tree are the same object each time, and equal trees are equal
        (:show (:same (:at (:call (:var 1) "children") 0) (:at (:call (:var 1) "children") 0))
               (:equal (:new "XML" "<q><r/></q>") (:new "XML" "<q> <r></r> </q>"))
               (:equal (:new "XML" "<q/>") (:new "XML" "<r/>")) (:equal (:get (:var 1) "c") "three"))
        ;; the methods of an XML that a filter has in scope come before the functions of the movie
        (:show (:with (:var 1) (:fn "name")) (:with (:var 1) (:lex "c")))
        ;; a namespace, and markup in text
        (:let 2 (:new "XML" "<x:a xmlns:x='u'><x:b/>1 &lt; 2</x:a>"))
        (:show (:get (:call (:var 2) "name") "uri") (:call (:var 2) "localName") (:call (:var 2) "children"))
        (:show (:call (:get (:var 2) "b") "length") (:call (:call (:var 2) "child" (:new "QName" "u" "b")) "length"))
        ;; an Error of a script has its text, a name and a number, also from a class of the movie
        (:show (:new "Error" "bad" 7) (:get (:new "Error" "bad" 7) "errorID") (:new "RangeError" "far") (:new "Error"))
        (:show (:new "Oops" "own") (:get (:new "Oops" "own") "name") (:get (:lex "RangeError") "prototype" "name"))
        ;; a static method does not see the class but on its own scope stack, so a name there is the global
        (:show (:call (:lex "Main") "parseInt"))
        (:let 1 (:fn "describeType" (:lex "Main"))) (:let 2 (:fn "describeType" :this))
        (:show (:call (:call (:var 1) "attributes") "toXMLString")) (:show (:call (:get (:var 1) "method") "toXMLString"))
        (:show (:call (:call (:var 2) "attributes") "toXMLString"))
        (:show (:same (:call (:call (:get (:var 1) "factory") "children") "toXMLString") (:call (:call (:var 2) "children") "toXMLString")))
        (:show (:get (:var 2) "implementsInterface")) (:show (:get (:var 2) "variable")) (:show (:call (:get (:var 2) "constant") "toXMLString"))
        (:show (:call (:at (:get (:var 2) "accessor") 0) "toXMLString")) (:show (:call (:at (:get (:var 2) "accessor") 1) "toXMLString")) (:show (:at (:get (:var 2) "method") 0))
        (:show (:fn "describeType" 3))
        (:show (:call (:fn "describeType" :null) "toXMLString")) (:show (:fn "describeType" (:lex "Named")))
        (:let 1 (:fn "describeTypeJSON" :this ,(logior #x100 8)))
        (:show (:get (:var 1) "name") (:get (:var 1) "traits" "bases") (:get (:var 1) "traits" "variables" "length"))
        (:let 1 (:at (:get (:var 1) "traits" "variables") 0))
        (:show (:get (:var 1) "name") (:get (:var 1) "type") (:get (:var 1) "access"))
        ;; markup that does not end
        (:new "XML" "<a><b></a>"))
      '((0 "Main")) '(("Oops" "Error" 1) ("Named" :interface)) nil
      :params 1 :interfaces '("Named") :metadata '(("Inject" ("name" "door") ("" "bare")))
      :traits '((:slot "size" "int" :meta 1) (:const "LIMIT" "String") (:getter "area" "Number" nil)
                (:static "parseInt" "int" ((:show "static" (:fn "parseInt" "12")))))))
  (defparameter *ft-json-bytes*
    (ft-movie
      `(;; the types, an escape, a pair of surrogates, spaces and a key that comes two times
        (:let 1 (:call (:lex "JSON") "parse" " {\"n\": -1.5e2, \"s\":\"a\\n\\u0041\\ud83d\\ude00\", \"l\":[1,true,null,[]], \"n\":7} "))
        (:show (:get (:var 1) "n") (:get (:var 1) "s") (:get (:var 1) "l" "length") (:at (:get (:var 1) "l") 1))
        (:show (:call (:lex "JSON") "stringify" (:var 1)))
        ;; the variables of a class come before its getters and its dynamic properties, without a member
        ;; that is private to the player, transient, a function or undefined
        (:let 2 (:new "Plain")) (:set (:var 2) "dyn" (:array 1 "q\"")) (:set (:var 2) "gone" (:get (:var 2) "nothing"))
        (:show (:call (:lex "JSON") "stringify" (:var 2)))
        ;; a text with lines, at most 10 spaces a level, and nothing inside an empty one
        (:show (:call (:lex "JSON") "stringify" (:object "a" (:array 1 (:new "Array")) "b" (:object "c" :null)) :null 2))
        (:show (:get (:call (:lex "JSON") "stringify" (:array 1) :null 50) "length"))
        ;; the replacer names the members, also inside, and one time each
        (:show (:call (:lex "JSON") "stringify" (:object "a" 1 "b" (:object "a" 2 "c" 3)) (:array "b" "a" "b")))
        ;; the reviver and the replacer see each name and value, the inner ones first or last
        (:show (:call (:lex "JSON") "parse" "[1,{\"k\":2}]" (:get (:var 2) "each")))
        (:show (:call (:lex "JSON") "stringify" (:array 1 (:object "k" 2)) (:get (:var 2) "each")))
        ;; classes that have a text of their own
        (:show (:call (:lex "JSON") "stringify" (:array (:new "ByteArray") (:new "Dictionary") (:new "XML" "<a/>"))))
        ;; a length below 0 of substr counts from the end
        (:show (:call "loader" "substr" 0 -2) (:call "loader" "substr" 1 -2) (:call "loader" "substr" 3 -3)
               (:call "loader" "substr" 0 -9) (:call "loader" "substr" -4 2))
        ;; a function that a script puts on the prototype of Object is behind the methods of the nearer classes
        ;; but EventDispatcher, whose own calls it
        (:set (:get (:lex "Object") "prototype") "toString" (:get :this "run"))
        (:show (:call :this "toString") (:call 5 "toString") (:call (:array 1 2) "toString") (:call (:new "Error" "far") "toString"))
        (:let 1 (:array 1)) (:put (:var 1) 0 (:var 1))
        (:call (:lex "JSON") "stringify" (:var 1)))
      '((0 "Main")) '(("Plain" "Object")) nil :of t :metadata '(("Transient"))
      :traits '((:getter "area" "int" nil) (:slot "size" "int") (:const "LIMIT" "String")
                (:slot "temp" "int" :meta 1) (:method "each" "*" ((:show (:var 1) (:var 2))) :params 2 :gives (:var 2)))))
  ;; the 3D classes; the comments give the values, worked out by hand
  (defparameter *ft-geom-bytes*
    (ft-movie
      `(;; 1,5,2 and 11,-2,23, then the length of (3 4 12), 13, whose unit vector has the length 1
        (:let 1 (:new "Vector3D" 1 2 3)) (:let 2 (:new "Vector3D" 4 -3 5))
        (:show (:call (:call (:var 1) "add" (:var 2)) "toString") (:call (:var 1) "dotProduct" (:var 2)))
        (:show (:call (:call (:var 1) "crossProduct" (:var 2)) "toString"))
        (:let 1 (:new "Vector3D" 3 4 12)) (:show (:get (:var 1) "length") (:call (:var 1) "normalize"))
        (:show (:get (:var 1) "length"))
        ;; a move after a scale: (2 4 8) + (10 20 30), the determinant 2 * 4 * 8
        (:let 1 (:new "Matrix3D")) (:call (:var 1) "appendScale" 2 4 8) (:call (:var 1) "appendTranslation" 10 20 30)
        (:let 2 (:new "Vector3D" 1 1 1))
        (:show (:call (:call (:var 1) "transformVector" (:var 2)) "toString") (:get (:var 1) "determinant"))
        (:show (:call (:call (:var 1) "deltaTransformVector" (:var 2)) "toString"))
        (:show (:call (:get (:var 1) "rawData") "toString"))
        ;; the inverse brings it back
        (:let 3 (:call (:var 1) "transformVector" (:var 2)))
        (:show (:call (:var 1) "invert") (:call (:call (:var 1) "transformVector" (:var 3)) "toString"))
        ;; a move before a scale is scaled: 2 * (1 + 5)
        (:let 1 (:new "Matrix3D")) (:call (:var 1) "appendScale" 2 2 2) (:call (:var 1) "prependTranslation" 5 0 0)
        (:show (:call (:call (:var 1) "transformVector" (:var 2)) "toString"))
        ;; a scale of 0 is refused
        (:call (:var 1) "appendScale" 0 1 1))
      '((0 "Main")) nil nil))
  ;; a document class that is no Sprite is an error of the link
  (defparameter *ft-plain-bytes* (ft-movie '((:show "not here")) '((0 "Bare")) '(("Bare" "Object")) nil)))

;; a dispatch calls its listeners before it returns
(eval-when (:compile-toplevel :load-toplevel :execute)
  (defparameter *ft-send-bytes*
    (ft-movie
      '((:let 1 (:new "EventDispatcher"))
        (:call (:var 1) "addEventListener" "go" (:get :this "run")) (:call (:var 1) "addEventListener" "go" (:get :this "end"))
        (:call :this "addEventListener" "deep" (:get :this "end"))
        ;; a listener that dispatches another event waits for it, and a cancelled event gives false
        (:let 2 (:new "Event" "go" :null :true)) (:show (:call (:var 1) "dispatchEvent" (:var 2)))
        (:show (:same (:get :this "kept") (:var 2)) (:same (:get :this "kept" "target") (:var 1)))
        ;; an event that was sent already goes out as a clone
        (:call (:var 1) "dispatchEvent" (:var 2)) (:show (:same (:get :this "kept") (:var 2)))
        ;; a listener of a parent is one that an event of the child reaches
        (:let 3 (:new "Sprite")) (:call :this "addChild" (:var 3))
        (:show (:call (:var 3) "willTrigger" "deep") (:call (:var 3) "hasEventListener" "deep"))
        ;; a dispatcher that stands for another object
        (:let 4 (:new "EventDispatcher" (:var 3))) (:call (:var 4) "addEventListener" "t" (:get :this "run"))
        (:call (:var 4) "dispatchEvent" (:new "Event" "t")) (:show (:same (:get :this "kept" "target") (:var 3)))
        ;; an error in a listener ends that listener and no other
        (:call (:var 3) "addEventListener" "x" (:get :this "bad")) (:call (:var 3) "addEventListener" "x" (:get :this "end"))
        (:call (:var 3) "dispatchEvent" (:new "Event" "x")) (:show "after")
        ;; a load that fails leaves empty data
        (:let 5 (:new "URLLoader")) (:set :this "loader" (:var 5))
        (:call (:var 5) "addEventListener" "ioError" (:get :this "lost"))
        (:call (:var 5) "load" (:new "URLRequest" "no-such-file.txt")))
      '((0 "Main")) nil nil :params 1 :frames 3
      :traits '((:method "bad" "Object" ((:show "bad") (:get :null "x")) :params 1)
                (:method "lost" "Object" ((:show "lost" (:same (:get :this "loader" "data") ""))) :params 1))
      :run '((:show "run" (:get (:var 1) "type")) (:set :this "kept" (:var 1))
             (:call :this "dispatchEvent" (:new "Event" "deep")) (:call (:var 1) "preventDefault") (:show "run ends"))
      :end '((:show "end" (:get (:var 1) "type"))))))

;; the arguments of a call, and the size of a picture
(eval-when (:compile-toplevel :load-toplevel :execute)
  (defparameter *ft-args-bytes*
    (ft-movie
      '(;; an argument gets the type of its parameter: undefined is null for an Object, and text is a number
        (:show (:call :this "any" (:get :this "nothing")) (:call :this "obj" (:get :this "nothing")))
        (:show (:add (:call :this "int" "7") 1))
        ;; an index that is not given is 0
        (:show (:call "abc" "substr") (:call "abc" "substring") (:call "abc" "slice"))
        (:show (:call "abc" "charAt") (:call "abc" "charCodeAt"))
        ;; a picture has a limit for its side and for its pixels
        (:let 1 (:new "BitmapData" 2800 2)) (:show (:get (:var 1) "width") (:get (:var 1) "height"))
        (:call :this "addEventListener" "size" (:get :this "run")) (:call :this "dispatchEvent" (:new "Event" "size"))
        (:call :this "obj2" "text"))
      '((0 "Main")) nil nil :params 1
      :traits '((:method "any" "Object" nil :params 1 :gives (:same (:var 1) :null))
                (:method "obj" "Object" nil :params 1 :types ("Object") :gives (:same (:var 1) :null))
                (:method "int" "Object" nil :params 1 :types ("int") :gives (:var 1))
                (:method "obj2" "Object" ((:show "not reached")) :params 1 :types ("Sprite")))
      :run '((:new "BitmapData" 9000 1) (:show "not reached")))))

;; the class of a character, the box of a clip, and many clips
(eval-when (:compile-toplevel :load-toplevel :execute)
  (defparameter *ft-clips-bytes*
    (ft-movie
      '(;; the last name of a character is its class on the timeline, and an export name is no class
        (:show (:is (:call :this "getChildAt" 0) "Second") (:is (:call :this "getChildAt" 0) "First"))
        (:show (:is (:call :this "getChildAt" 1) "Hero") (:is (:call :this "getChildAt" 1) "MovieClip"))
        ;; the box of a clip in whole twips, also after it left the timeline
        (:let 1 (:call :this "getChildAt" 1)) (:set (:var 1) "scaleX" (:fn "parseFloat" "0.333"))
        (:show (:get (:call (:var 1) "getBounds" :this) "width") (:get (:call (:var 1) "getBounds" (:var 1)) "width"))
        (:call :this "removeChild" (:var 1))
        (:show (:get (:call (:var 1) "getBounds" (:var 1)) "width"))
        ;; hitTestObject uses the timeline character bounds of placed clips
        (:show (:call (:call :this "getChildAt" 0) "hitTestObject" (:call :this "getChildAt" 1)))
        ;; the last of 30 clips with 20 clips each is there
        (:show (:is (:call (:call :this "getChildAt" 30) "getChildAt" 19) "MovieClip")
               (:get (:call (:call :this "getChildAt" 30) "getChildAt" 19) "numChildren")))
      '((11 "First") (11 "Second") (0 "Main"))
      '(("First" "MovieClip") ("Second" "MovieClip") ("Hero" "MovieClip"))
      (append
        (list (tt-square 10 200 0 0 255))
        (loop for id in '(11 12 13)
              collect (tt-tag 39 (append (tt-u16 id) (tt-u16 1) (tt-place 1 10 nil 0 0) (tt-tag 1 nil) (tt-u16 0))))
        (list (tt-tag 56 (append (tt-u16 1) (tt-u16 12) (map 'list #'char-code "Hero") '(0)))
              (tt-tag 39 (append (tt-u16 14) (tt-u16 1) (loop for d from 1 to 20 append (tt-place d 13 nil 0 0))
                                 (tt-tag 1 nil) (tt-u16 0)))
              (tt-place 1 11 nil 0 0) (tt-place 2 12 nil 0 0))
        (loop for d from 3 to 32 collect (tt-place d 14 nil 0 0))))))

(defconstant +ft-xml-size+ (length *ft-xml-bytes*))
(defconstant +ft-json-size+ (length *ft-json-bytes*))

;; what ByteArray, RegExp, Vector and BitmapData give to a script that draws
(eval-when (:compile-toplevel :load-toplevel :execute)
  (defparameter *ft-help-bytes*
    (ft-movie
      `(;; the main timeline is on the stage after its constructor
        (:call :this "addEventListener" "added" (:get :this "run"))
        (:call :this "addEventListener" "addedToStage" (:get :this "run"))
        ;; a global RegExp without a match gives an empty Array, and another one null
        (:show (:get (:call "abc" "match" (:new "RegExp" "x" "g")) "length") (:call "abc" "match" (:new "RegExp" "x")))
        ;; a string of a ByteArray has no mark of the byte order
        (:let 1 (:new "ByteArray"))
        ,@(loop for b in '(#xEF #xBB #xBF 65 66) collect `(:call (:var 1) "writeByte" ,b))
        (:set (:var 1) "position" 0)
        (:show (:get (:call (:var 1) "toString") "length") (:get (:call (:var 1) "readUTFBytes" 5) "length"))
        ;; the pixels of a part, highest byte first, and with another part in their place
        (:let 1 (:new "BitmapData" 2 2 :true 0)) (:call (:var 1) "setPixel32" 1 0 -2)
        (:let 2 (:call (:var 1) "getPixels" (:new "Rectangle" 1 0 5 2)))
        (:show (:get (:var 2) "length") (:at (:var 2) 0) (:at (:var 2) 3) (:at (:var 2) 4))
        (:set (:var 2) "position" 0) (:call (:var 1) "setPixels" (:new "Rectangle" 0 0 1 2) (:var 2))
        (:show (:call (:var 1) "getPixel32" 0 0) (:call (:var 1) "getPixel32" 0 1))
        (:let 2 (:call (:var 1) "getVector" (:get (:var 1) "rect")))
        (:show (:get (:var 2) "length") (:get (:var 2) "fixed") (:at (:var 2) 0) (:at (:var 2) 2))
        (:set (:var 2) "fixed" :true) (:show (:get (:var 2) "fixed"))
        ;; perlinNoise: deterministic fractal colour, grayscale turbulence, and stitch warning
        (:let 1 (:new "BitmapData" 4 4 :true 0))
        (:call (:var 1) "perlinNoise" 8 8 2 1 :false :true 7 :false)
        (:show (:call (:var 1) "getPixel32" 1 1) (:call (:var 1) "getPixel32" 3 2))
        (:call (:var 1) "perlinNoise" 8 8 2 1 :false :false 7 :true)
        (:show (:call (:var 1) "getPixel32" 1 1) (:call (:var 1) "getPixel32" 3 2))
        (:call (:var 1) "perlinNoise" 8 8 2 1 :false :true 15 :false)
        (:show (:call (:var 1) "getPixel32" 2 1))
        ;; stitched perlinNoise with non-integer tile frequency wraps lattice coordinates
        (:call (:var 1) "perlinNoise" 3 3 2 1 :true :true 7 :false)
        (:show (:call (:var 1) "getPixel32" 0 0) (:call (:var 1) "getPixel32" 3 3))
        ;; Matrix3D.pointAt rotates local forward axis toward target
        (:let 1 (:new "Matrix3D"))
        (:call (:var 1) "pointAt" (:new "Vector3D" 10 0 0) (:new "Vector3D" 0 0 1) (:new "Vector3D" 0 1 0))
        (:show (:call (:var 1) "transformVector" (:new "Vector3D" 0 0 1))
               (:call (:var 1) "transformVector" (:new "Vector3D" 0 1 0)))
        ;; isXMLName checks real Unicode XML 1.0 NCName ranges
        (:show (:fn "isXMLName" ,(concatenate 'string (string (code-char #xC3)) (string (code-char #xA9))))
               (:fn "isXMLName" ,(concatenate 'string (string (code-char #xC3)) (string (code-char #x97))))
               (:fn "isXMLName" ,(concatenate 'string "a" (string (code-char #xCC)) (string (code-char #x81))))
               (:fn "isXMLName" ,(concatenate 'string (string (code-char #xCC)) (string (code-char #x81)) "a")))
        ;; Error.getStackTrace formats name, message and live call frame
        (:show (:call (:new "Error" "boom") "getStackTrace"))
        ;; the main timeline has a projection, the middle of the stage, and another object has none
        (:let 1 (:new "Sprite")) (:show (:get (:var 1) "transform" "perspectiveProjection"))
        (:set (:get :this "transform" "perspectiveProjection") "fieldOfView" 90)
        (:let 2 (:get :this "transform" "perspectiveProjection"))
        (:show (:get (:var 2) "fieldOfView") (:get (:var 2) "projectionCenter"))
        (:set (:get (:var 1) "transform") "perspectiveProjection" (:var 2))
        (:show (:get (:var 1) "transform" "perspectiveProjection" "fieldOfView"))
        ;; a box that is wider than the numbers of the places
        (:call (:get (:var 1) "graphics") "beginFill" 0) (:call (:get (:var 1) "graphics") "drawRect" 0 0 30000 10)
        (:set (:var 1) "scaleX" 9) (:call :this "addChild" (:var 1))
        (:show (:call (:var 1) "hitTestObject" (:var 1)))
        ;; hitTestObject uses the display subtree bounds of containers
        (:let 2 (:new "Sprite")) (:let 3 (:new "Sprite"))
        (:call (:get (:var 3) "graphics") "beginFill" 0)
        (:call (:get (:var 3) "graphics") "drawRect" 0 0 100 10)
        (:call (:get (:var 3) "graphics") "endFill")
        (:call (:var 2) "addChild" (:var 3)) (:call :this "addChild" (:var 2))
        (:show (:call (:var 2) "hitTestObject" (:var 1)) (:call (:var 1) "hitTestObject" (:var 2)))
        (:set (:var 2) "x" -1000)
        (:show (:call (:var 2) "hitTestObject" (:var 1)))
        ;; script-created display objects read back their own display properties
        (:let 4 (:new "Sprite"))
        (:set (:var 4) "visible" :false)
        (:set (:var 4) "alpha" 0)
        (:set (:var 4) "x" 12)
        (:set (:var 4) "y" 34)
        (:set (:var 4) "scaleX" 2)
        (:set (:var 4) "rotation" 90)
        (:show (:get (:var 4) "visible") (:get (:var 4) "alpha")
               (:get (:var 4) "x") (:get (:var 4) "y")
               (:get (:var 4) "scaleX") (:get (:var 4) "rotation"))
        ;; a public method is not the one of that name in another package
        (:show (:other :this "run"))
        ;; a fixed Vector does not grow
        (:let 2 (:call (:new "BitmapData" 1 1) "getVector" (:new "Rectangle" 0 0 1 1)))
        (:set (:var 2) "fixed" :true) (:call (:var 2) "push" 1))
      '((0 "Main")) nil nil :params 1 :run '((:show (:get (:var 1) "type"))))))

;; Stage3D: a textured triangle over the whole back buffer, read back
(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun ft-bytes (name bytes)
    "the statements that make the ByteArray NAME of the document"
    `((:set :this ,name (:new "ByteArray")) (:set (:get :this ,name) "endian" "littleEndian")
      ,@(loop for b in bytes collect `(:call (:get :this ,name) "writeByte" ,b))))
  (defun ft-floats (&rest texts)
    (loop for x in texts for v = (f32-bits x) append (loop for i below 4 collect (ldb (byte 8 (* 8 i)) v))))
  (defparameter *ft-draw-bytes*
    (ft-movie
      `((:let 1 (:new "TextField"))
        (:show (:get (:var 1) "maxScrollH") (:get (:var 1) "maxScrollV")
               (:get (:var 1) "selectionBeginIndex") (:get (:var 1) "selectionEndIndex")
               (:get (:var 1) "caretIndex"))
        (:let 1 (:new "StyleSheet"))
        (:let 2 (:new "Object"))
        (:call (:var 1) "setStyle" "p" (:var 2))
        (:show (:same (:call (:var 1) "getStyle" "p") (:var 2))
               (:same (:call (:var 1) "getStyle" "missing") :null))
        (:call (:var 1) "parseCSS" "/* c */ H1, .lead { color: #ff0000; font-size: 18px; text-align: center }")
        (:let 3 (:call (:var 1) "getStyle" "h1"))
        (:let 4 (:call (:var 1) "getStyle" ".LEAD"))
        (:show (:get (:var 3) "color") (:get (:var 3) "fontSize")
               (:get (:var 4) "textAlign"))
        (:let 1 (:new "TextBlock"))
        (:let 2 (:call (:var 1) "createTextLine" :null 200))
        (:show (:get (:var 1) "textLineCreationResult")
               (:get (:var 2) "validity")
               (:get (:var 2) "specifiedWidth")
               (:same (:call (:var 1) "createTextLine" (:var 2) 200) :null))
        (:let 1 (:new "ElementFormat" :null 16 255))
        (:show (:get (:var 1) "fontSize") (:get (:var 1) "color")
               (:get (:var 1) "alpha") (:get (:var 1) "locked"))
        (:let 1 (:new "GlowFilter" (:fn "parseInt" "0xff0000")
                      (:fn "parseFloat" "0.5") 4 8 3 2 :true :false))
        (:let 2 (:call (:var 1) "clone"))
        (:show (:same (:var 1) (:var 2))
               (:get (:var 2) "color") (:get (:var 2) "alpha")
               (:get (:var 2) "blurX") (:get (:var 2) "blurY")
               (:get (:var 2) "strength") (:get (:var 2) "quality")
               (:get (:var 2) "inner") (:get (:var 2) "knockout"))
        (:let 1 (:get :this "stage" "stage3Ds"))
        (:show (:get (:var 1) "length") (:get (:var 1) "fixed") (:same (:at (:var 1) 0) (:at (:get :this "stage" "stage3Ds") 0)))
        ,@(ft-bytes "vp" (isa.agal:agal-assemble :vertex '((0 (:o 0) (:a 0)) (0 (:v 0) (:a 1)))))
        ,@(ft-bytes "fp" (isa.agal:agal-assemble :fragment '((#x28 (:t 0) (:v 0) (:s 0))
                                                             (3 (:o 0) (:t 0) (:c 0)))))
        ,@(ft-bytes "bad" (isa.agal:agal-assemble :fragment '((0 (:o 0) (:o 0)))))
        ;; (0 move, 3 multiply, #x28 read a texture); then x, y, z, u, v
        ,@(ft-bytes "corners" (ft-floats -1.0 -1.0 0.5 0.0 1.0  -1.0 3.0 0.5 0.0 -1.0  3.0 -1.0 0.5 2.0 1.0))
        ,@(ft-bytes "order" '(0 0 1 0 2 0))
        ,@(ft-bytes "tint" (ft-floats 1.0 0.5 1.0 1.0))
        (:let 1 (:at (:var 1) 0)) (:show (:get (:var 1) "context3D"))
        (:call (:var 1) "addEventListener" "context3DCreate" (:get :this "run"))
        (:call (:var 1) "addEventListener" "context3DCreate" (:get :this "end"))
        (:call (:var 1) "requestContext3D"))
      '((0 "Main")) nil nil :params 1
      :run `((:set :this "c" (:get (:var 1) "target" "context3D")) (:let 1 (:get :this "c"))
             (:call (:var 1) "configureBackBuffer" 32 32 0 :true) (:show (:get (:var 1) "backBufferWidth"))
             ;; red and green over blue and white
             (:set :this "b" (:new "BitmapData" 2 2 :true -1)) (:let 2 (:get :this "b"))
             (:call (:var 2) "setPixel" 0 0 (:fn "parseInt" "0xff0000")) (:call (:var 2) "setPixel" 1 0 (:fn "parseInt" "0xff00"))
             (:call (:var 2) "setPixel" 0 1 255)
             (:let 3 (:call (:var 1) "createTexture" 2 2 "bgra" :null)) (:call (:var 3) "uploadFromBitmapData" (:var 2))
             (:call (:var 1) "setTextureAt" 0 (:var 3))
             (:let 3 (:call (:var 1) "createVertexBuffer" 3 5))
             (:call (:var 3) "uploadFromByteArray" (:get :this "corners") 0 0 3)
             (:call (:var 1) "setVertexBufferAt" 0 (:var 3) 0 "float3")
             (:call (:var 1) "setVertexBufferAt" 1 (:var 3) 3 "float2")
             (:let 2 (:call (:var 1) "createIndexBuffer" 3))
             (:call (:var 2) "uploadFromByteArray" (:get :this "order") 0 0 3)
             (:let 3 (:call (:var 1) "createProgram")) (:call (:var 3) "upload" (:get :this "vp") (:get :this "fp"))
             (:call (:var 1) "setProgram" (:var 3))
             (:call (:var 1) "setProgramConstantsFromByteArray" "fragment" 0 1 (:get :this "tint") 0)
             (:set :this "b" (:new "BitmapData" 32 32 :true 0)) (:let 3 (:get :this "b"))
             ,@(let ((look '((:call (:var 1) "drawToBitmapData" (:var 3))
                             (:show (:call (:var 3) "getPixel32" 15 15) (:call (:var 3) "getPixel32" 16 15)
                                    (:call (:var 3) "getPixel32" 15 16) (:call (:var 3) "getPixel32" 31 31))))
                     (draw '((:call (:var 1) "drawTriangles" (:var 2)))))
                 `((:call (:var 1) "clear" 0 0 1 1) ,@look ,@draw ,@look
                   ;; not nearer, then the side that is not shown: nothing changes
                   (:call (:var 1) "setBlendFactors" "one" "one") (:call (:var 1) "setDepthTest" :true "less") ,@draw
                   (:call (:var 1) "setDepthTest" :true "equal") (:call (:var 1) "setCulling" "front") ,@draw ,@look
                   ;; added to itself in the upper right quarter
                   (:call (:var 1) "setCulling" "back") (:call (:var 1) "setScissorRectangle" (:new "Rectangle" 16 0 16 16))
                   ,@draw ,@look
                   ;; the stencil value 0 is not the reference 1, so nothing changes
                   (:call (:var 1) "setStencilReferenceValue" 1) (:call (:var 1) "setStencilActions" "frontAndBack" "equal")
                   (:call (:var 1) "setScissorRectangle" :null) ,@draw ,@look
                   (:call (:var 1) "present") (:call (:var 1) "drawToBitmapData" (:var 3)))))
      :end `((:let 1 (:call (:get :this "c") "createProgram"))
             (:call (:var 1) "upload" (:get :this "vp") (:get :this "bad"))))))
(defconstant +ft-draw-size+ (length *ft-draw-bytes*))
(defconstant +ft-help-size+ (length *ft-help-bytes*))
(defconstant +ft-geom-size+ (length *ft-geom-bytes*))
(defconstant +ft-plain-size+ (length *ft-plain-bytes*))
(defconstant +ft-parent-size+ (length *ft-parent-bytes*))
(defconstant +ft-bits-size+ (length *ft-bits-bytes*))
(defconstant +ft-listen-size+ (length *ft-listen-bytes*))
(defconstant +ft-order-size+ (length *ft-order-bytes*))
(defconstant +ft-load-size+ (length *ft-load-bytes*))
(defconstant +ft-goto-size+ (length *ft-goto-bytes*))
(defconstant +ft-api-size+ (length *ft-api-bytes*))
(defconstant +ft-date-size+ (length *ft-date-bytes*))
(defconstant +ft-send-size+ (length *ft-send-bytes*))
(defconstant +ft-args-size+ (length *ft-args-bytes*))
(defconstant +ft-clips-size+ (length *ft-clips-bytes*))
(tt-tables (*ft-api-swf* *ft-api-bytes*) (*ft-date-swf* *ft-date-bytes*)
           (*ft-goto-swf* *ft-goto-bytes*) (*ft-load-swf* *ft-load-bytes*)
           (*ft-parent-swf* *ft-parent-bytes*) (*ft-bits-swf* *ft-bits-bytes*)
           (*ft-xml-swf* *ft-xml-bytes*) (*ft-plain-swf* *ft-plain-bytes*) (*ft-json-swf* *ft-json-bytes*)
           (*ft-geom-swf* *ft-geom-bytes*) (*ft-help-swf* *ft-help-bytes*) (*ft-draw-swf* *ft-draw-bytes*)
           (*ft-listen-swf* *ft-listen-bytes*) (*ft-order-swf* *ft-order-bytes*)
           (*ft-send-swf* *ft-send-bytes*) (*ft-args-swf* *ft-args-bytes*) (*ft-clips-swf* *ft-clips-bytes*))

(defun ft-run (n)
  "run the movie of N bytes at +RT-SWF+"
  (declare (type u32 n))
  (when (= (rt-load n) 1)
    (when (= (rt-start) 1) (rt-slice 1000000) (rt-slice 1000000))
    (rt-report))
  nil)

(defun facts-main ()
  (put-table +rt-swf+ *ft-api-swf* 0 +ft-api-size+)
  (ft-run +ft-api-size+)
  (put-table +rt-swf+ *ft-date-swf* 0 +ft-date-size+)
  (ft-run +ft-date-size+)
  (put-table +rt-swf+ *ft-goto-swf* 0 +ft-goto-size+)
  (ft-run +ft-goto-size+)
  (put-table +rt-swf+ *ft-load-swf* 0 +ft-load-size+)
  (ft-run +ft-load-size+)
  (put-table +rt-swf+ *ft-parent-swf* 0 +ft-parent-size+)
  (ft-run +ft-parent-size+)
  (put-table +rt-swf+ *ft-bits-swf* 0 +ft-bits-size+)
  (ft-run +ft-bits-size+)
  (put-table +rt-swf+ *ft-listen-swf* 0 +ft-listen-size+)
  (ft-run +ft-listen-size+)
  (put-table +rt-swf+ *ft-order-swf* 0 +ft-order-size+)
  (ft-run +ft-order-size+)
  (put-table +rt-swf+ *ft-xml-swf* 0 +ft-xml-size+)
  (ft-run +ft-xml-size+)
  (put-table +rt-swf+ *ft-plain-swf* 0 +ft-plain-size+)
  (ft-run +ft-plain-size+)
  (put-table +rt-swf+ *ft-json-swf* 0 +ft-json-size+)
  (ft-run +ft-json-size+)
  (put-table +rt-swf+ *ft-geom-swf* 0 +ft-geom-size+)
  (ft-run +ft-geom-size+)
  (put-table +rt-swf+ *ft-help-swf* 0 +ft-help-size+)
  (ft-run +ft-help-size+)
  (put-table +rt-swf+ *ft-draw-swf* 0 +ft-draw-size+)
  (ft-run +ft-draw-size+)
  (put-table +rt-swf+ *ft-send-swf* 0 +ft-send-size+)
  (ft-run +ft-send-size+)
  (put-table +rt-swf+ *ft-args-swf* 0 +ft-args-size+)
  (ft-run +ft-args-size+)
  (put-table +rt-swf+ *ft-clips-swf* 0 +ft-clips-size+)
  (ft-run +ft-clips-size+))
