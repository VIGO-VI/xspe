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
             (:same `(,@(ft-x a) ,@(ft-x (first r)) (strictequals)))
             (:add `(,@(ft-x a) ,@(ft-x (first r)) (add))))))))
  (defun ft-do (x)
    "the code of the statement X"
    (case (first x)
      (:show `((findpropstrict ,(ft-s "trace")) ,@(loop for y in (rest x) append (ft-x y))
               (callpropvoid ,(ft-s "trace") ,(length (rest x)))))
      (:let `(,@(ft-x (third x)) (setlocal ,(second x))))
      (:put `(,@(ft-x (second x)) ,@(ft-x (third x)) ,@(ft-x (fourth x)) (setproperty ,(ft-s :late))))
      (:set `(,@(ft-x (second x)) ,@(ft-x (fourth x)) (setproperty ,(ft-s (third x)))))
      (t (append (ft-x x) '((pop))))))
  (defun ft-movie (statements symbols classes tags &key (frames 1) run end (params 0))
    "a movie whose document runs STATEMENTS; CLASSES are (name super) and each has an empty body.
     The methods run and end of the document have the statements RUN and END, and PARAMS parameters."
    (setq *ft-strings* nil)
    (mapc #'ft-s '("trace" "Main" "MovieClip" "run" "end"))
    (let ((code `((getlocal_0) (pushscope) (getlocal_0) (constructsuper 0)
                  ,@(loop for s in statements append (ft-do s)) (returnvoid)))
          (more (loop for l in (list run end) collect (loop for s in l append (ft-do s)))))
      (dolist (c classes) (ft-s (first c)) (ft-s (second c)))
      (isa.avm2:avm2-swf-bytes
        (api-abc-bytes
          :strings (substitute "" :late *ft-strings*) :namespaces '((22 1))
          :multinames (loop for i from 1 to (length *ft-strings*) collect (if (eq (nth (- i 1) *ft-strings*) :late) '(27 0) (list 7 1 i)))
          :methods (list* '(:nparams 0 :locals 1 :maxstack 1 :code ((returnvoid)))
                          (list :nparams 0 :locals 8 :maxstack 12 :code code)
                          (append
                            (loop repeat (length classes)
                                  collect '(:nparams 0 :locals 1 :maxstack 2
                                            :code ((getlocal_0) (pushscope) (getlocal_0) (constructsuper 0) (returnvoid))))
                            (loop for code in more
                                  collect (list :nparams params :locals 4 :maxstack 8
                                                :code `((getlocal_0) (pushscope) ,@code (returnvoid))))))
          :classes (cons (list :name (ft-s "Main") :super (ft-s "MovieClip") :init 1
                               :itraits (list (list :method (ft-s "run") (+ 2 (length classes)))
                                              (list :method (ft-s "end") (+ 3 (length classes)))))
                         (loop for c in classes for i from 2
                               collect (list :name (ft-s (first c)) :super (ft-s (second c)) :init i)))
          :scripts (list (list :init 0 :straits (cons (list :class (ft-s "Main") 0)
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
        (:call :this "gotoAndStop" 4) ,(ft-names) (:let 1 (:get :this "b"))
        ;; a jump back keeps an object that the frame has, and ends the later one
        (:call :this "gotoAndStop" 3) ,(ft-names) (:show (:same (:get :this "b") (:var 1)))
        (:call :this "prevFrame") ,(ft-names) (:show (:same (:get :this "b") (:var 1)))
        (:call :this "gotoAndStop" 1) ,(ft-names)
        (:call :this "nextFrame") ,(ft-names) (:show (:same (:get :this "b") (:var 1)))
        (:call :this "gotoAndStop" 1)
        (:call :this "addFrameScript" 0 (:get :this "run") 3 (:get :this "end")))
      '((0 "Main")) nil
      (list (tt-square 10 200 0 0 255)
            (tt-tag 39 (append (tt-u16 11) (tt-u16 1) (tt-place 1 10 nil 0 0) (tt-tag 1 nil) (tt-u16 0)))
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

(defconstant +ft-load-size+ (length *ft-load-bytes*))
(defconstant +ft-goto-size+ (length *ft-goto-bytes*))
(defconstant +ft-api-size+ (length *ft-api-bytes*))
(defconstant +ft-date-size+ (length *ft-date-bytes*))
(tt-tables (*ft-api-swf* *ft-api-bytes*) (*ft-date-swf* *ft-date-bytes*)
           (*ft-goto-swf* *ft-goto-bytes*) (*ft-load-swf* *ft-load-bytes*))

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
  (ft-run +ft-load-size+))
