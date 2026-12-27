;;;; prog.lisp - synthetic AVM2 SWF executed through sys.flash (HLE and LLE).
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :sys.flash)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defparameter *avm2-swf-data*
    (isa.avm2:avm2-swf-bytes
      (isa.avm2:avm2-abc-bytes
        :strings '("" "trace" "Math" "sqrt" "abs" "avm2 ok" "Sprite" "stop" "C" "m" "m ran" "ctor" "s" "g" "p" "got"
                    "EventDispatcher" "addEventListener" "dispatchEvent" "type" "x" "l" "listened" "DisplayObject" "InteractiveObject" "DisplayObjectContainer" "D" "k" "inherited" "Event" "hasEventListener" "removeEventListener")
        :namespaces '((22 1))
        :multinames '((7 1 2) (7 1 3) (7 1 4) (7 1 5) (7 1 7) (7 1 8) (7 1 9) (7 1 10) (7 1 13) (7 1 14) (7 1 15)
                        (7 1 17) (7 1 18) (7 1 19) (7 1 20) (7 1 21) (7 1 22) (7 1 23) (7 1 24) (7 1 25) (7 1 26) (7 1 27) (7 1 28) (7 1 30) (7 1 31) (7 1 32))
        :classes (list '(:name 7 :super 22 :init 2
                        :itraits ((:slot 9 1 0 0) (:method 8 1) (:getter 10 3) (:setter 11 4)
                                  (:method 17 5)))
                       ;; class D is C's super, with one method
                       '(:name 22 :super 0 :init 0
                        :itraits ((:method 23 6))))
        ;; the script itself has class C's trait, so its name is in scope
        :straits '((:class 7 0) (:class 22 1))
        :methods (list '(:nparams 0 :locals 4 :maxstack 8
                         :code ((findpropstrict 1)
                                (pushstring 6)
                                (callpropvoid 1 1)
                                (findpropstrict 1)
                                (getlex 2)
                                (pushbyte 9)
                                (callproperty 3 1)
                                (callpropvoid 1 1)
                                (findpropstrict 1)
                                (getlex 2)
                                (pushbyte -42)
                                (callproperty 4 1)
                                (callpropvoid 1 1)
                                ;; new Sprite(), then trace it
                                (findpropstrict 1)
                                (findpropstrict 5)
                                (constructprop 5 0)
                                (callpropvoid 1 1)
                                ;; new Sprite().stop(), traced
                                (findpropstrict 1)
                                (findpropstrict 5)
                                (constructprop 5 0)
                                (callproperty 6 0)
                                (callpropvoid 1 1)
                                ;; class C { function m() {} }; new C().m() traced
                                ;; the class name resolves before newclass runs
                                (findpropstrict 1)
                                (findpropstrict 7)
                                (callpropvoid 1 1)
                                (pushnull) (newclass 0)
                                (pop)
                                (findpropstrict 1)
                                (findpropstrict 7)
                                (constructprop 7 0)
                                (callpropvoid 1 1)
                                ;; new C().s is the slot that the constructor set
                                (findpropstrict 1)
                                (findpropstrict 7)
                                (constructprop 7 0)
                                (getproperty 9)
                                (callpropvoid 1 1)
                                (findpropstrict 1)
                                (findpropstrict 7)
                                (constructprop 7 0)
                                (callproperty 8 0)
                                (callpropvoid 1 1)
                                ;; a static property of the class object
                                (getlex 7)
                                (pushstring 12)
                                (setproperty 9)
                                (findpropstrict 1)
                                (getlex 7)
                                (getproperty 9)
                                (callpropvoid 1 1)
                                ;; new C().g runs the getter
                                (findpropstrict 1)
                                (findpropstrict 7)
                                (constructprop 7 0)
                                (getproperty 10)
                                (callpropvoid 1 1)
                                ;; new C().p = "ctor" runs the setter, which traces it
                                (findpropstrict 7)
                                (constructprop 7 0)
                                (pushstring 12)
                                (setproperty 11)
                                ;; EventDispatcher: a listener runs on dispatch
                                (findpropstrict 12)      ; EventDispatcher
                                (constructprop 12 0)     ; ed
                                (setlocal 1)
                                (findpropstrict 7) (constructprop 7 0) (getproperty 17) ; fn
                                (setlocal 3)
                                (getlocal 1)
                                (pushstring 21)          ; "x"
                                (getlocal 3)
                                (callpropvoid 13 2)      ; ed.addEventListener("x", fn)
                                ;; event = new C(); event.type = "x"
                                (findpropstrict 7) (constructprop 7 0)
                                (dup) (pushstring 21) (setproperty 15)
                                ;; ed.dispatchEvent(event)
                                (getlocal 1) (swap)
                                (callproperty 14 1)
                                (pop)
                                ;; Event(type) keeps its type, and the dispatch finds the listener
                                (findpropstrict 24) (pushstring 21) (constructprop 24 1) (setlocal 2)
                                (getlocal 1) (getlocal 2) (callproperty 14 1) (pop)
                                ;; hasEventListener is true, removeEventListener clears it
                                (findpropstrict 1) (getlocal 1) (pushstring 21) (callproperty 25 1) (callpropvoid 1 1)
                                (getlocal 1) (pushstring 21) (getlocal 3) (callpropvoid 26 2)
                                (findpropstrict 1) (getlocal 1) (pushstring 21) (callproperty 25 1) (callpropvoid 1 1)
                                ;; DisplayObject resolves, constructs, and keeps a property
                                (findpropstrict 19)
                                (constructprop 19 0)
                                (setlocal 1)
                                (getlocal 1) (pushbyte 7) (setproperty 16)
                                (findpropstrict 1)
                                (getlocal 1) (getproperty 16)
                                (callpropvoid 1 1)
                                (findpropstrict 20) (constructprop 20 0) (setlocal 1)
                                (getlocal 1) (pushbyte 8) (setproperty 16)
                                (findpropstrict 1) (getlocal 1) (getproperty 16) (callpropvoid 1 1)
                                (findpropstrict 21) (constructprop 21 0) (setlocal 1)
                                (getlocal 1) (pushbyte 9) (setproperty 16)
                                (findpropstrict 1) (getlocal 1) (getproperty 16) (callpropvoid 1 1)
                                ;; a method trait of the super class runs
                                (findpropstrict 7) (constructprop 7 0) (callpropvoid 23 0)
                                (returnvoid)))
                '(:nparams 0 :locals 2 :maxstack 4
                  :code ((pushstring 11) (returnvalue)))
                '(:nparams 0 :locals 2 :maxstack 2
                  :code ((getlocal 0) (pushstring 6) (initproperty 9) (returnvoid)))
                '(:nparams 0 :locals 2 :maxstack 2
                  :code ((pushstring 16) (returnvalue)))
                '(:nparams 1 :locals 3 :maxstack 4
                  :code ((findpropstrict 1) (getlocal 1) (callpropvoid 1 1) (returnvoid)))
                '(:nparams 0 :locals 2 :maxstack 4
                  :code ((findpropstrict 1) (pushstring 23) (callpropvoid 1 1) (returnvoid)))
                '(:nparams 0 :locals 2 :maxstack 4
                  :code ((findpropstrict 1) (pushstring 29) (callpropvoid 1 1) (returnvoid))))))))

(defconstant +avm2-swf-size+ (length *avm2-swf-data*))
(defmacro define-avm2-swf ()
  `(progn
     (declaim (type (simple-array (unsigned-byte 8) (,+avm2-swf-size+)) *avm2-swf*))
     (defparameter *avm2-swf*
       (make-array ,+avm2-swf-size+ :element-type '(unsigned-byte 8) :initial-contents ',*avm2-swf-data*))))
(define-avm2-swf)

;; Two ABC units in one SWF: each unit's entry script traces its own word.
(defparameter *avm2-two-swf-data*
  (isa.avm2:avm2-swf-bytes
    ;; unit 0: trace "one", then define class A with method m (trace "meth")
    (isa.avm2:avm2-abc-bytes
      :strings '("" "trace" "one" "A" "m" "meth" "prop")
      :namespaces '((22 1))
      :multinames '((7 1 2) (7 1 4) (7 1 5) (7 1 7))
      :classes (list '(:name 2 :super 0 :init 1 :itraits ((:method 3 2))))
      ;; the first script uses a class defined by the second script of the same unit
      :scripts (list '(:init 3 :straits nil)
                     '(:init 0 :straits ((:class 2 0))))
      :methods (list '(:nparams 0 :locals 2 :maxstack 2
                       :code ((findpropstrict 1) (pushstring 3) (callpropvoid 1 1)
                              ;; a script's local 0 is the global object, even when a
                              ;; previous script wrote null into its own local 0
                              (getlocal_0) (pushstring 7) (initproperty 4)
                              (findpropstrict 1) (getlocal_0) (getproperty 4) (callpropvoid 1 1)
                              (pushnull) (newclass 0) (pop) (returnvoid)))
                     '(:nparams 0 :locals 2 :maxstack 2
                       :code ((returnvoid)))
                     '(:nparams 0 :locals 2 :maxstack 2
                       :code ((findpropstrict 1) (pushstring 6) (callpropvoid 1 1) (returnvoid)))
                     '(:nparams 0 :locals 3 :maxstack 3
                       :code ((pushnull) (setlocal_0)
                              (findpropstrict 2) (constructprop 2 0) (callpropvoid 3 0)
                              (returnvoid)))))
    ;; unit 1: new A(), call m on it, then trace "two"
    :extra-abcs (list
      (isa.avm2:avm2-abc-bytes
        :strings '("" "trace" "two" "A" "m")
        :namespaces '((22 1))
        :multinames '((7 1 2) (7 1 4) (7 1 5))
        :methods (list '(:nparams 0 :locals 2 :maxstack 2
                         :code ((findpropstrict 2) (constructprop 2 0) (callpropvoid 3 0)
                                (findpropstrict 1) (pushstring 3) (callpropvoid 1 1)
                                (returnvoid))))))))
(defconstant +avm2-two-size+ (length *avm2-two-swf-data*))
(defparameter *avm2-two-swf*
  (make-array +avm2-two-size+ :element-type '(unsigned-byte 8) :initial-contents *avm2-two-swf-data*))

;; A SymbolClass document class with a guest superclass: Derived extends Base
;; extends MovieClip. The class name in the SWF is package-qualified, and the
;; derived constructor calls constructsuper before setting its slot.
(defparameter *avm2-sym-swf-data*
  (isa.avm2:avm2-swf-bytes
    (isa.avm2:avm2-abc-bytes
      :strings '("" "trace" "Base" "Derived" "s" "base ctor" "derived ctor" "script ran" "slot ok" "MovieClip")
      :namespaces '((22 1))
      :multinames '((7 1 2) (7 1 3) (7 1 4) (7 1 5) (7 1 10))
      :classes (list '(:name 2 :super 5 :init 1 :itraits nil)
                     '(:name 3 :super 2 :init 2 :itraits ((:slot 4 1 0 0))))
      :scripts (list '(:init 0 :straits ((:class 2 0) (:class 3 1))))
      :methods (list
                 '(:nparams 0 :locals 2 :maxstack 2
                   :code ((findpropstrict 1) (pushstring 8) (callpropvoid 1 1)
                          (pushnull) (newclass 1) (pop)
                          (returnvoid)))
                 '(:nparams 0 :locals 2 :maxstack 4
                   :code ((getlocal_0) (pushscope)
                          (findpropstrict 1) (pushstring 6) (callpropvoid 1 1)
                          (returnvoid)))
                 '(:nparams 0 :locals 2 :maxstack 4
                   :code ((getlocal_0) (pushscope)
                          (getlocal_0) (constructsuper 0)
                          (findpropstrict 1) (pushstring 7) (callpropvoid 1 1)
                          (getlocal_0) (pushstring 9) (initproperty 4)
                          (findpropstrict 1) (getlocal_0) (getproperty 4) (callpropvoid 1 1)
                          (returnvoid)))))
    :symbols '((0 "pkg.Derived"))))
(defconstant +avm2-sym-size+ (length *avm2-sym-swf-data*))
(defparameter *avm2-sym-swf*
  (make-array +avm2-sym-size+ :element-type '(unsigned-byte 8) :initial-contents *avm2-sym-swf-data*))
;; A class with a static slot and a static initialiser: the cinit sets the
;; slot, and the script reads it through the class object after newclass.
(eval-when (:compile-toplevel :load-toplevel :execute)
  (defparameter *avm2-static-swf-data*
    (isa.avm2:avm2-swf-bytes
      (isa.avm2:avm2-abc-bytes
        :strings '("trace" "S" "v" "static ok" "cinit ran")
        :namespaces '((22 1))
        :multinames '((7 1 1) (7 1 2) (7 1 3))
        :classes (list '(:name 2 :super 0 :init 0 :cinit 1 :itraits nil
                         :ctraits ((:slot 3 1 0 0))))
        :straits '((:class 2 0))
        :methods (list
                   '(:nparams 0 :locals 2 :maxstack 6
                     :code ((pushnull) (newclass 0) (pop)
                            (findpropstrict 1)
                            (findpropstrict 2) (getproperty 2)
                            (getproperty 3)
                            (callpropvoid 1 1)
                            (returnvoid)))
                   '(:nparams 0 :locals 2 :maxstack 4
                     :code ((getlocal_0) (pushscope)
                            (findpropstrict 1) (pushstring 5) (callpropvoid 1 1)
                            (getlocal_0) (pushstring 4) (initproperty 3)
                            (returnvoid))))))))
(defconstant +avm2-static-size+ (length *avm2-static-swf-data*))
(defparameter *avm2-static-swf*
  (make-array +avm2-static-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm2-static-swf-data*))

;; A method body with an activation trait: newactivation makes the slot, a
;; scope lookup reads it back.
(eval-when (:compile-toplevel :load-toplevel :execute)
  (defparameter *avm2-act-swf-data*
    (isa.avm2:avm2-swf-bytes
      (isa.avm2:avm2-abc-bytes
        :strings '("trace" "x" "activation ok")
        :namespaces '((22 1))
        :multinames '((7 1 1) (7 1 2))
        :methods (list
                   '(:nparams 0 :locals 2 :maxstack 6
                     :traits ((:slot 2 1 0 0))
                     :code ((newactivation) (pushscope)
                            (findpropstrict 2) (pushstring 3) (setproperty 2)
                            (findpropstrict 1) (getlex 2) (callpropvoid 1 1)
                            (returnvoid))))))))
(defconstant +avm2-act-size+ (length *avm2-act-swf-data*))
(defparameter *avm2-act-swf*
  (make-array +avm2-act-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm2-act-swf-data*))

;; a common builtin class such as Bitmap is registered and constructs an object
(eval-when (:compile-toplevel :load-toplevel :execute)
  (defparameter *avm2-bitmap-swf-data*
    (isa.avm2:avm2-swf-bytes
      (isa.avm2:avm2-abc-bytes
        :strings '("trace" "Bitmap")
        :namespaces '((22 1))
        :multinames '((7 1 1) (7 1 2))
        :methods (list
                   '(:nparams 0 :locals 2 :maxstack 4
                     :code ((findpropstrict 1)
                            (findpropstrict 2) (constructprop 2 0)
                            (callpropvoid 1 1)
                            (returnvoid))))))))
(defconstant +avm2-bitmap-size+ (length *avm2-bitmap-swf-data*))
(defparameter *avm2-bitmap-swf*
  (make-array +avm2-bitmap-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm2-bitmap-swf-data*))

;; A closure captures an activation object whose scope is popped before the call.
(eval-when (:compile-toplevel :load-toplevel :execute)
  (defparameter *avm2-clos-swf-data*
    (isa.avm2:avm2-swf-bytes
      (isa.avm2:avm2-abc-bytes
        :strings '("trace" "y" "closure ok")
        :namespaces '((22 1))
        :multinames '((7 1 1) (7 1 2))
        :methods (list
                   '(:nparams 0 :locals 3 :maxstack 6
                     :traits ((:slot 2 1 0 0))
                     :code ((newactivation) (pushscope)
                            (findpropstrict 2) (pushstring 3) (setproperty 2)
                            (newfunction 1)
                            (popscope)
                            (pushnull) (call 0)
                            (setlocal 1)
                            (findpropstrict 1) (getlocal 1) (callpropvoid 1 1)
                            (returnvoid)))
                   '(:nparams 1 :locals 2 :maxstack 2
                     :code ((getlex 2) (returnvalue))))))))
(defconstant +avm2-clos-size+ (length *avm2-clos-swf-data*))
(defparameter *avm2-clos-swf*
  (make-array +avm2-clos-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm2-clos-swf-data*))

;; A static method reads a static slot through its class scope.
(eval-when (:compile-toplevel :load-toplevel :execute)
  (defparameter *avm2-statmeth-swf-data*
    (isa.avm2:avm2-swf-bytes
      (isa.avm2:avm2-abc-bytes
        :strings '("trace" "C" "v" "cinit ran" "static ok" "m")
        :namespaces '((22 1))
        :multinames '((7 1 1) (7 1 2) (7 1 3) (7 1 6))
        :classes (list '(:name 2 :super 0 :init 0 :cinit 1 :itraits nil
                         :ctraits ((:slot 3 1 0 0) (:method 4 2))))
        :straits '((:class 2 0))
        :methods (list
                   '(:nparams 0 :locals 2 :maxstack 6
                     :code ((pushnull) (newclass 0) (pop)
                            (findpropstrict 1)
                            (findpropstrict 2) (getproperty 2)
                            (callproperty 4 0)
                            (callpropvoid 1 1)
                            (returnvoid)))
                   '(:nparams 0 :locals 2 :maxstack 4
                     :code ((getlocal_0) (pushscope)
                            (getlocal_0) (pushstring 5) (initproperty 3)
                            (returnvoid)))
                   '(:nparams 0 :locals 2 :maxstack 4
                     :code ((getlocal_0) (pushscope)
                            (getlex 3)
                            (returnvalue))))))))
(defconstant +avm2-statmeth-size+ (length *avm2-statmeth-swf-data*))
(defparameter *avm2-statmeth-swf*
  (make-array +avm2-statmeth-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm2-statmeth-swf-data*))

;; Math.max and Math.abs on the builtin Math object
(eval-when (:compile-toplevel :load-toplevel :execute)
  (defparameter *avm2-math-swf-data*
    (isa.avm2:avm2-swf-bytes
      (isa.avm2:avm2-abc-bytes
        :strings '("trace" "Math" "max" "abs")
        :namespaces '((22 1))
        :multinames '((7 1 1) (7 1 2) (7 1 3) (7 1 4))
        :methods (list
                   '(:nparams 0 :locals 2 :maxstack 6
                     :code ((findpropstrict 1)
                            (getlex 2) (pushbyte 2) (pushbyte 7)
                            (callproperty 3 2)
                            (callpropvoid 1 1)
                            (findpropstrict 1)
                            (getlex 2) (pushbyte -5)
                            (callproperty 4 1)
                            (callpropvoid 1 1)
                            (returnvoid))))))))
(defconstant +avm2-math-size+ (length *avm2-math-swf-data*))
(defparameter *avm2-math-swf*
  (make-array +avm2-math-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm2-math-swf-data*))

;; Array construction, length and dynamic property access
(eval-when (:compile-toplevel :load-toplevel :execute)
  (defparameter *avm2-arr-swf-data*
    (isa.avm2:avm2-swf-bytes
      (isa.avm2:avm2-abc-bytes
        :strings '("trace" "Array" "length" "1" "2")
        :namespaces '((22 1))
        :multinames '((7 1 1) (7 1 2) (7 1 3) (27 0))
        :methods (list
                   '(:nparams 0 :locals 3 :maxstack 8
                     :code ((findpropstrict 1)
                            (findpropstrict 2) (pushbyte 10) (pushbyte 20) (pushbyte 30)
                            (constructprop 2 3)
                            (getproperty 3)
                            (callpropvoid 1 1)
                            (findpropstrict 2) (pushbyte 10) (pushbyte 20) (pushbyte 30)
                            (constructprop 2 3)
                            (setlocal 1)
                            (findpropstrict 1)
                            (getlocal 1) (pushstring 4) (getproperty 4)
                            (callpropvoid 1 1)
                            (getlocal 1) (pushstring 5) (pushbyte 99) (setproperty 4)
                            (findpropstrict 1)
                            (getlocal 1) (pushstring 5) (getproperty 4)
                            (callpropvoid 1 1)
                            (returnvoid))))))))
(defconstant +avm2-arr-size+ (length *avm2-arr-swf-data*))
(defparameter *avm2-arr-swf*
  (make-array +avm2-arr-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm2-arr-swf-data*))

;; String methods, Math.pow, getTimer, undefined and the hasnext2 loop
(eval-when (:compile-toplevel :load-toplevel :execute)
  (defparameter *avm2-hle-swf-data*
    (isa.avm2:avm2-swf-bytes
      (isa.avm2:avm2-abc-bytes
        :strings '("trace" "hello" "indexOf" "length" "ll" "Math" "pow"
                   "getTimer" "undefined" "Array")
        :namespaces '((22 1))
        :multinames '((7 1 1) (7 1 2) (7 1 3) (7 1 4) (7 1 5) (7 1 6)
                      (7 1 7) (7 1 8) (7 1 9) (7 1 10))
        :methods (list
                   '(:nparams 0 :locals 4 :maxstack 8
                     :code ((findpropstrict 1)
                            (pushstring 2) (pushstring 5)
                            (callproperty 3 1)
                            (callpropvoid 1 1)
                            (findpropstrict 1)
                            (pushstring 2) (getproperty 4)
                            (callpropvoid 1 1)
                            (findpropstrict 1)
                            (getlex 6) (pushbyte 2) (pushbyte 8)
                            (callproperty 7 2)
                            (callpropvoid 1 1)
                            (findpropstrict 1)
                            (findpropstrict 8)
                            (callproperty 8 0)
                            (callpropvoid 1 1)
                            (findpropstrict 1)
                            (getlex 9)
                            (callpropvoid 1 1)
                            (findpropstrict 10)
                            (pushbyte 10) (pushbyte 20)
                            (constructprop 10 2)
                            (setlocal 1)
                            (pushbyte 0) (setlocal 2)
                            loop
                            (hasnext2 1 2)
                            (iffalse done)
                            (findpropstrict 1)
                            (getlocal 1) (getlocal 2) (nextname)
                            (callpropvoid 1 1)
                            (jump loop)
                            done
                            (returnvoid))))))))
(defconstant +avm2-hle-size+ (length *avm2-hle-swf-data*))
(defparameter *avm2-hle-swf*
  (make-array +avm2-hle-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm2-hle-swf-data*))

;; Date, Array push/pop and String.split on builtin objects
(eval-when (:compile-toplevel :load-toplevel :execute)
  (defparameter *avm2-hle2-swf-data*
    (isa.avm2:avm2-swf-bytes
      (isa.avm2:avm2-abc-bytes
        :strings '("trace" "Date" "getTime" "Array" "push" "pop" "split" "a,b" "," "length")
        :namespaces '((22 1))
        :multinames '((7 1 1) (7 1 2) (7 1 3) (7 1 4) (7 1 5) (7 1 6)
                      (7 1 7) (7 1 8) (7 1 9) (7 1 10))
        :methods (list
                   '(:nparams 0 :locals 3 :maxstack 8
                     :code ((findpropstrict 1)
                            (findpropstrict 2)
                            (pushshort 1000)
                            (constructprop 2 1)
                            (callproperty 3 0)
                            (callpropvoid 1 1)
                            (findpropstrict 4)
                            (constructprop 4 0)
                            (setlocal 1)
                            (getlocal 1) (pushbyte 9)
                            (callproperty 5 1) (pop)
                            (findpropstrict 1)
                            (getlocal 1) (callproperty 6 0)
                            (callpropvoid 1 1)
                            (findpropstrict 1)
                            (pushstring 8) (pushstring 9)
                            (callproperty 7 1) (getproperty 10)
                            (callpropvoid 1 1)
                            (returnvoid))))))))
(defconstant +avm2-hle2-size+ (length *avm2-hle2-swf-data*))
(defparameter *avm2-hle2-swf*
  (make-array +avm2-hle2-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm2-hle2-swf-data*))

;; A class static slot holds a function, String wrapper and ByteArray round trip
(eval-when (:compile-toplevel :load-toplevel :execute)
  (defparameter *avm2-hle3-swf-data*
    (isa.avm2:avm2-swf-bytes
      (isa.avm2:avm2-abc-bytes
        :strings '("trace" "C" "f" "static fn" "String" "ab" "length"
                   "ByteArray" "writeUTFBytes" "toString" "hi")
        :namespaces '((22 1))
        :multinames '((7 1 1) (7 1 2) (7 1 3) (7 1 5) (7 1 7) (7 1 8)
                      (7 1 9) (7 1 10) (7 1 11))
        :classes (list '(:name 2 :super 0 :init 0 :cinit 1 :itraits nil
                         :ctraits ((:slot 3 1 0 0))))
        :straits '((:class 2 0))
        :methods (list
                   '(:nparams 0 :locals 3 :maxstack 8
                     :code ((pushnull) (newclass 0) (pop)
                            (getlex 2) (callpropvoid 3 0)
                            (findpropstrict 1)
                            (findpropstrict 4) (pushstring 6)
                            (constructprop 4 1)
                            (getproperty 5)
                            (callpropvoid 1 1)
                            (findpropstrict 1)
                            (findpropstrict 6) (constructprop 6 0)
                            (setlocal 1)
                            (getlocal 1) (pushstring 11) (callpropvoid 7 1)
                            (getlocal 1) (callproperty 8 0)
                            (callpropvoid 1 1)
                            (returnvoid)))
                   '(:nparams 0 :locals 2 :maxstack 4
                     :code ((getlocal_0) (pushscope)
                            (getlocal_0) (newfunction 2) (initproperty 3)
                            (returnvoid)))
                   '(:nparams 0 :locals 2 :maxstack 4
                     :code ((getlocal_0) (pushscope)
                            (findpropstrict 1)
                            (pushstring 4)
                            (callpropvoid 1 1)
                            (returnvoid))))))))
(defconstant +avm2-hle3-size+ (length *avm2-hle3-swf-data*))
(defparameter *avm2-hle3-swf*
  (make-array +avm2-hle3-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm2-hle3-swf-data*))

;; an inherited slot is set by the superclass constructor and read in a subclass
(eval-when (:compile-toplevel :load-toplevel :execute)
  (defparameter *avm2-inherit-swf-data*
    (isa.avm2:avm2-swf-bytes
      (isa.avm2:avm2-abc-bytes
        :strings '("trace" "A" "B" "x" "m" "set")
        :namespaces '((22 1))
        :multinames '((7 1 1) (7 1 2) (7 1 3) (7 1 4) (7 1 5))
        :classes (list '(:name 2 :super 0 :init 1
                         :itraits ((:slot 4 1 0 0)))
                       '(:name 3 :super 2 :init 2
                         :itraits ((:method 5 3))))
        :straits '((:class 2 0) (:class 3 1))
        :methods (list
                   '(:nparams 0 :locals 2 :maxstack 6
                     :code ((pushnull) (newclass 0) (pop)
                            (pushnull) (newclass 1) (pop)
                            (findpropstrict 1)
                            (findpropstrict 3) (constructprop 3 0)
                            (callproperty 5 0)
                            (callpropvoid 1 1)
                            (returnvoid)))
                   '(:nparams 0 :locals 2 :maxstack 4
                     :code ((getlocal_0) (pushscope)
                            (getlocal_0) (pushstring 6) (initproperty 4)
                            (returnvoid)))
                   '(:nparams 0 :locals 2 :maxstack 4
                     :code ((getlocal_0) (pushscope)
                            (getlocal_0) (constructsuper 0)
                            (returnvoid)))
                   '(:nparams 0 :locals 2 :maxstack 4
                     :code ((getlocal_0) (pushscope)
                            (getlex 4)
                            (returnvalue))))))))
(defconstant +avm2-inherit-size+ (length *avm2-inherit-swf-data*))
(defparameter *avm2-inherit-swf*
  (make-array +avm2-inherit-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm2-inherit-swf-data*))

;; AVM2 global functions, class casts, ExternalInterface and enumerateFonts
(eval-when (:compile-toplevel :load-toplevel :execute)
  (defparameter *avm2-hle4-swf-data*
    (isa.avm2:avm2-swf-bytes
      (isa.avm2:avm2-abc-bytes
        :strings '("trace" "parseInt" "42" "escape" "a b"
                   "getDefinitionByName" "Math" "max" "ExternalInterface"
                   "call" "x" "getQualifiedClassName" "Array" "length"
                   "Font" "enumerateFonts")
        :namespaces '((22 1))
        :multinames '((7 1 1) (7 1 2) (7 1 3) (7 1 4) (7 1 5) (7 1 6)
                      (7 1 7) (7 1 8) (7 1 9) (7 1 10) (7 1 11) (7 1 12)
                      (7 1 13) (7 1 14) (7 1 15) (7 1 16))
        :methods (list
                   '(:nparams 0 :locals 2 :maxstack 8
                     :code ((findpropstrict 1)
                            (findpropstrict 2) (pushstring 3)
                            (callproperty 2 1)
                            (callpropvoid 1 1)
                            (findpropstrict 1)
                            (findpropstrict 4) (pushstring 5)
                            (callproperty 4 1)
                            (callpropvoid 1 1)
                            (findpropstrict 1)
                            (findpropstrict 6) (pushstring 7)
                            (callproperty 6 1)
                            (pushbyte 2) (pushbyte 7)
                            (callproperty 8 2)
                            (callpropvoid 1 1)
                            (findpropstrict 1)
                            (findpropstrict 9) (pushstring 11)
                            (callproperty 10 1)
                            (callpropvoid 1 1)
                            (findpropstrict 1)
                            (findpropstrict 12)
                            (findpropstrict 13) (constructprop 13 0)
                            (callproperty 12 1)
                            (callpropvoid 1 1)
                            (findpropstrict 1)
                            (findpropstrict 15)
                            (callproperty 16 0)
                            (getproperty 14)
                            (callpropvoid 1 1)
                            (returnvoid))))))))
(defconstant +avm2-hle4-size+ (length *avm2-hle4-swf-data*))
(defparameter *avm2-hle4-swf*
  (make-array +avm2-hle4-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm2-hle4-swf-data*))

;; the AVM2 document is bound to the stage: name, parent and stage agree
(eval-when (:compile-toplevel :load-toplevel :execute)
  (defparameter *avm2-root-swf-data*
    (isa.avm2:avm2-swf-bytes
      (isa.avm2:avm2-abc-bytes
        :strings '("trace" "Doc" "MovieClip" "name" "root1" "currentFrame"
                   "totalFrames" "parent" "stage" "root" "ok" "bad")
        :namespaces '((22 1))
        :multinames '((7 1 1) (7 1 2) (7 1 3) (7 1 4) (7 1 5) (7 1 6)
                      (7 1 7) (7 1 8) (7 1 9) (7 1 10) (7 1 11) (7 1 12))
        :classes (list '(:name 2 :super 3 :init 1 :itraits nil))
        :scripts (list '(:init 0 :straits ((:class 2 0))))
        :methods (list
                   '(:nparams 0 :locals 2 :maxstack 4
                     :code ((pushnull) (newclass 0) (pop) (returnvoid)))
                   '(:nparams 0 :locals 2 :maxstack 4
                     :code ((getlocal_0) (pushscope)
                            (findpropstrict 1) (getlocal_0) (getproperty 4)
                            (callpropvoid 1 1)
                            (findpropstrict 1) (getlocal_0) (getproperty 6)
                            (callpropvoid 1 1)
                            (findpropstrict 1) (getlocal_0) (getproperty 7)
                            (callpropvoid 1 1)
                            (getlocal_0) (getproperty 8)
                            (getlocal_0) (getproperty 9)
                            (ifstricteq ok1)
                            (findpropstrict 1) (pushstring 12)
                            (callpropvoid 1 1)
                            (jump end1)
                            ok1
                            (findpropstrict 1) (pushstring 11)
                            (callpropvoid 1 1)
                            end1
                            (getlocal_0) (getproperty 10)
                            (getlocal_0)
                            (ifstricteq ok2)
                            (findpropstrict 1) (pushstring 12)
                            (callpropvoid 1 1)
                            (jump end2)
                            ok2
                            (findpropstrict 1) (pushstring 11)
                            (callpropvoid 1 1)
                            end2
                            (returnvoid)))))
        :symbols '((0 "Doc")))))
(defconstant +avm2-root-size+ (length *avm2-root-swf-data*))
(defparameter *avm2-root-swf*
  (make-array +avm2-root-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm2-root-swf-data*))

;; runtime multinames MultinameL and RTQNameL read and write dynamic properties
(eval-when (:compile-toplevel :load-toplevel :execute)
  (defparameter *avm2-dynmn-swf-data*
    (isa.avm2:avm2-swf-bytes
      (isa.avm2:avm2-abc-bytes
        :strings '("trace" "dyn" "dynval" "dyn2" "rtval")
        :namespaces '((22 1))
        :multinames '((7 1 1) (27 0) (17))
        :methods (list
                   '(:nparams 0 :locals 2 :maxstack 8
                     :code ((getlocal_0) (pushstring 2) (pushstring 3)
                            (setproperty 2)
                            (findpropstrict 1)
                            (getlocal_0) (pushstring 2) (getproperty 2)
                            (callpropvoid 1 1)
                            (getlocal_0) (pushstring 2) (pushstring 4)
                            (pushstring 5) (setproperty 3)
                            (findpropstrict 1)
                            (getlocal_0) (pushstring 2) (pushstring 4)
                            (getproperty 3)
                            (callpropvoid 1 1)
                            (returnvoid))))))))
(defconstant +avm2-dynmn-size+ (length *avm2-dynmn-swf-data*))
(defparameter *avm2-dynmn-swf*
  (make-array +avm2-dynmn-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm2-dynmn-swf-data*))

;; exception tables catch a throw in the same method and across a call frame,
;; and a method that falls off its code returns undefined
(eval-when (:compile-toplevel :load-toplevel :execute)
  (defparameter *avm2-exc-swf-data*
    (isa.avm2:avm2-swf-bytes
      (isa.avm2:avm2-abc-bytes
        :strings '("trace" "caught" "after" "fromfn" "afterfall")
        :namespaces '((22 1))
        :multinames '((7 1 1))
        :methods (list
                   '(:nparams 0 :locals 4 :maxstack 8
                     :exceptions ((try1 tryend1 handler1 0 0)
                                  (try2 tryend2 handler2 0 0))
                     :code (try1
                            (pushstring 2) (throw)
                            tryend1
                            handler1
                            (setlocal 1)
                            (findpropstrict 1) (getlocal 1) (callpropvoid 1 1)
                            (findpropstrict 1) (pushstring 3) (callpropvoid 1 1)
                            (newfunction 1) (pushnull)
                            try2
                            (call 0)
                            tryend2
                            handler2
                            (setlocal 2)
                            (findpropstrict 1) (getlocal 2) (callpropvoid 1 1)
                            (findpropstrict 1) (pushstring 3) (callpropvoid 1 1)
                            (newfunction 2) (pushnull) (call 0) (pop)
                            (findpropstrict 1) (pushstring 5) (callpropvoid 1 1)
                            (returnvoid)))
                   '(:nparams 0 :locals 2 :maxstack 2
                     :code ((pushstring 4) (throw)))
                   '(:nparams 0 :locals 2 :maxstack 2
                     :code ((pushbyte 1) (pop))))))))
(defconstant +avm2-exc-size+ (length *avm2-exc-swf-data*))
(defparameter *avm2-exc-swf*
  (make-array +avm2-exc-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm2-exc-swf-data*))

;; ByteArray read/write, endian, readBytes/writeBytes and compress/uncompress
(eval-when (:compile-toplevel :load-toplevel :execute)
  (defparameter *avm2-ba-swf-data*
    (isa.avm2:avm2-swf-bytes
      (isa.avm2:avm2-abc-bytes
        :strings '("trace" "ByteArray" "writeByte" "writeInt" "bytesAvailable"
                   "position" "readUnsignedByte" "readInt" "Endian"
                   "LITTLE_ENDIAN" "endian" "writeShort" "readShort"
                   "clear" "writeUTFBytes" "compress" "uncompress" "toString"
                   "readBytes" "writeBytes" "abc" "xy" "abcdef" "hello")
        :namespaces '((22 1))
        :multinames '((7 1 1) (7 1 2) (7 1 3) (7 1 4) (7 1 5) (7 1 6)
                      (7 1 7) (7 1 8) (7 1 9) (7 1 10) (7 1 11) (7 1 12)
                      (7 1 13) (7 1 14) (7 1 15) (7 1 16) (7 1 17)
                      (7 1 18) (7 1 19) (7 1 20) (7 1 21) (7 1 22)
                      (7 1 23) (7 1 24))
        :methods (list
                   '(:nparams 0 :locals 3 :maxstack 10
                     :code ((findpropstrict 2) (constructprop 2 0) (setlocal_1)
                            (getlocal_1) (pushbyte 1) (callpropvoid 3 1)
                            (getlocal_1) (pushbyte 2) (callpropvoid 3 1)
                            (getlocal_1) (pushbyte 3) (callpropvoid 3 1)
                            (getlocal_1) (pushbyte 0) (setproperty 6)
                            (findpropstrict 1) (getlocal_1) (getproperty 5)
                            (callpropvoid 1 1)
                            (findpropstrict 1) (getlocal_1) (callproperty 7 0)
                            (callpropvoid 1 1)
                            (getlocal_1) (callpropvoid 14 0)
                            (getlocal_1) (pushshort 16909060) (callpropvoid 4 1)
                            (getlocal_1) (pushbyte 0) (setproperty 6)
                            (findpropstrict 1) (getlocal_1) (callproperty 7 0)
                            (callpropvoid 1 1)
                            (getlocal_1) (pushbyte 0) (setproperty 6)
                            (findpropstrict 1) (getlocal_1) (callproperty 8 0)
                            (callpropvoid 1 1)
                            (getlocal_1) (findpropstrict 9) (getproperty 10)
                            (setproperty 11)
                            (getlocal_1) (callpropvoid 14 0)
                            (getlocal_1) (pushshort 258) (callpropvoid 12 1)
                            (getlocal_1) (pushbyte 0) (setproperty 6)
                            (findpropstrict 1) (getlocal_1) (callproperty 7 0)
                            (callpropvoid 1 1)
                            (getlocal_1) (pushbyte 0) (setproperty 6)
                            (findpropstrict 1) (getlocal_1) (callproperty 13 0)
                            (callpropvoid 1 1)
                            (getlocal_1) (callpropvoid 14 0)
                            (getlocal_1) (pushstring 24) (callpropvoid 15 1)
                            (getlocal_1) (callpropvoid 16 0)
                            (getlocal_1) (pushbyte 0) (setproperty 6)
                            (getlocal_1) (callpropvoid 17 0)
                            (findpropstrict 1) (getlocal_1) (callproperty 18 0)
                            (callpropvoid 1 1)
                            (getlocal_1) (callpropvoid 14 0)
                            (getlocal_1) (pushstring 23) (callpropvoid 15 1)
                            (findpropstrict 2) (constructprop 2 0) (setlocal_2)
                            (getlocal_1) (pushbyte 0) (setproperty 6)
                            (getlocal_1) (getlocal_2) (pushbyte 0) (pushbyte 3)
                            (callpropvoid 19 3)
                            (findpropstrict 1) (getlocal_2) (callproperty 18 0)
                            (callpropvoid 1 1)
                            (findpropstrict 1) (getlocal_1) (getproperty 5)
                            (callpropvoid 1 1)
                            (getlocal_1) (callpropvoid 14 0)
                            (getlocal_2) (pushbyte 0) (setproperty 6)
                            (getlocal_1) (getlocal_2) (pushbyte 0) (pushbyte 0)
                            (callpropvoid 20 3)
                            (findpropstrict 1) (getlocal_1) (callproperty 18 0)
                            (callpropvoid 1 1)
                            (returnvoid))))))))
(defconstant +avm2-ba-size+ (length *avm2-ba-swf-data*))
(defparameter *avm2-ba-swf*
  (make-array +avm2-ba-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm2-ba-swf-data*))

;; Timer fires TIMER once and then TIMER_COMPLETE for repeatCount 1
(eval-when (:compile-toplevel :load-toplevel :execute)
  (defparameter *avm2-timer-swf-data*
    (isa.avm2:avm2-swf-bytes
      (isa.avm2:avm2-abc-bytes
        :strings '("trace" "Timer" "timer" "addEventListener" "start"
                   "done" "timerComplete")
        :namespaces '((22 1))
        :multinames '((7 1 1) (7 1 2) (7 1 3) (7 1 4) (7 1 5) (7 1 6) (7 1 7))
        :methods (list
                   '(:nparams 0 :locals 2 :maxstack 8
                     :code ((findpropstrict 2) (pushbyte 10) (pushbyte 1)
                            (constructprop 2 2) (setlocal_1)
                            (getlocal_1) (pushstring 3) (newfunction 1)
                            (callpropvoid 4 2)
                            (getlocal_1) (pushstring 7) (newfunction 2)
                            (callpropvoid 4 2)
                            (getlocal_1) (callpropvoid 5 0)
                            (returnvoid)))
                   '(:nparams 0 :locals 2 :maxstack 4
                     :code ((getlocal_0) (pushscope)
                            (findpropstrict 1) (pushstring 3)
                            (callpropvoid 1 1)
                            (returnvoid)))
                   '(:nparams 0 :locals 2 :maxstack 4
                     :code ((getlocal_0) (pushscope)
                            (findpropstrict 1) (pushstring 6)
                            (callpropvoid 1 1)
                            (returnvoid))))))))
(defconstant +avm2-timer-size+ (length *avm2-timer-swf-data*))
(defparameter *avm2-timer-swf*
  (make-array +avm2-timer-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm2-timer-swf-data*))

;; setTimeout and setInterval run callbacks on the frame clock
(eval-when (:compile-toplevel :load-toplevel :execute)
  (defparameter *avm2-sched-swf-data*
    (isa.avm2:avm2-swf-bytes
      (isa.avm2:avm2-abc-bytes
        :strings '("trace" "setTimeout" "setInterval" "timeout" "interval")
        :namespaces '((22 1))
        :multinames '((7 1 1) (7 1 2) (7 1 3) (7 1 4) (7 1 5))
        :methods (list
                   '(:nparams 0 :locals 2 :maxstack 8
                     :code ((findpropstrict 2) (newfunction 1) (pushbyte 10)
                            (callpropvoid 2 2)
                            (findpropstrict 3) (newfunction 2) (pushbyte 10)
                            (callpropvoid 3 2)
                            (returnvoid)))
                   '(:nparams 0 :locals 2 :maxstack 4
                     :code ((getlocal_0) (pushscope)
                            (findpropstrict 1) (pushstring 4)
                            (callpropvoid 1 1)
                            (returnvoid)))
                   '(:nparams 0 :locals 2 :maxstack 4
                     :code ((getlocal_0) (pushscope)
                            (findpropstrict 1) (pushstring 5)
                            (callpropvoid 1 1)
                            (returnvoid))))))))
(defconstant +avm2-sched-size+ (length *avm2-sched-swf-data*))
(defparameter *avm2-sched-swf*
  (make-array +avm2-sched-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm2-sched-swf-data*))

;; TextField editing methods, computed text metrics and TextFormat
(eval-when (:compile-toplevel :load-toplevel :execute)
  (defparameter *avm2-tf-swf-data*
    (isa.avm2:avm2-swf-bytes
      (isa.avm2:avm2-abc-bytes
        :strings '("trace" "TextField" "text" "AB" "appendText" "C"
                   "insertText" "X" "replaceText" "Y" "length" "textWidth"
                   "numLines" "textHeight" "TextFormat" "font" "Arial"
                   "setTextFormat" "getTextFormat" "size" "color"
                   "defaultTextFormat")
        :namespaces '((22 1))
        :multinames '((7 1 1) (7 1 2) (7 1 3) (7 1 4) (7 1 5) (7 1 6)
                      (7 1 7) (7 1 8) (7 1 9) (7 1 10) (7 1 11) (7 1 12)
                      (7 1 13) (7 1 14) (7 1 15) (7 1 16) (7 1 17)
                      (7 1 18) (7 1 19) (7 1 20) (7 1 21) (7 1 22))
        :methods (list
                   '(:nparams 0 :locals 3 :maxstack 8
                     :code ((findpropstrict 2) (constructprop 2 0) (setlocal_1)
                            (getlocal_1) (pushstring 4) (setproperty 3)
                            (getlocal_1) (pushstring 6) (callpropvoid 5 1)
                            (getlocal_1) (pushstring 8) (pushbyte 1)
                            (callpropvoid 7 2)
                            (getlocal_1) (pushbyte 2) (pushbyte 3)
                            (pushstring 10) (callpropvoid 9 3)
                            (findpropstrict 1) (getlocal_1) (getproperty 3)
                            (callpropvoid 1 1)
                            (findpropstrict 1) (getlocal_1) (getproperty 11)
                            (callpropvoid 1 1)
                            (findpropstrict 1) (getlocal_1) (getproperty 12)
                            (callpropvoid 1 1)
                            (findpropstrict 1) (getlocal_1) (getproperty 13)
                            (callpropvoid 1 1)
                            (findpropstrict 1) (getlocal_1) (getproperty 14)
                            (callpropvoid 1 1)
                            (findpropstrict 15) (pushstring 17) (pushbyte 14)
                            (pushshort 255) (constructprop 15 3) (setlocal_2)
                            (getlocal_1) (getlocal_2) (callpropvoid 18 1)
                            (findpropstrict 1) (getlocal_1) (callproperty 19 0)
                            (getproperty 16) (callpropvoid 1 1)
                            (findpropstrict 1) (getlocal_1) (getproperty 12)
                            (callpropvoid 1 1)
                            (findpropstrict 1) (getlocal_1) (getproperty 14)
                            (callpropvoid 1 1)
                            (findpropstrict 1) (getlocal_1) (callproperty 19 0)
                            (getproperty 21) (callpropvoid 1 1)
                            (returnvoid))))))))
(defconstant +avm2-tf-size+ (length *avm2-tf-swf-data*))
(defparameter *avm2-tf-swf*
  (make-array +avm2-tf-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm2-tf-swf-data*))

;; Point, Rectangle and Matrix keep their constructor arguments
(eval-when (:compile-toplevel :load-toplevel :execute)
  (defparameter *avm2-geom-swf-data*
    (isa.avm2:avm2-swf-bytes
      (isa.avm2:avm2-abc-bytes
        :strings '("trace" "Point" "x" "y" "Rectangle" "width" "height"
                   "Matrix" "a" "b" "c" "d" "tx" "ty" "translate" "scale"
                   "transformPoint" "identity")
        :namespaces '((22 1))
        :multinames '((7 1 1) (7 1 2) (7 1 3) (7 1 4) (7 1 5) (7 1 6)
                      (7 1 7) (7 1 8) (7 1 9) (7 1 10) (7 1 11) (7 1 12)
                      (7 1 13) (7 1 14) (7 1 15) (7 1 16) (7 1 17) (7 1 18))
        :methods (list
                   '(:nparams 0 :locals 4 :maxstack 10
                     :code ((findpropstrict 2) (pushbyte 3) (pushbyte 4)
                            (constructprop 2 2) (setlocal_1)
                            (findpropstrict 1) (getlocal_1) (getproperty 3)
                            (callpropvoid 1 1)
                            (findpropstrict 1) (getlocal_1) (getproperty 4)
                            (callpropvoid 1 1)
                            (findpropstrict 5) (pushbyte 1) (pushbyte 2)
                            (pushbyte 30) (pushbyte 40) (constructprop 5 4)
                            (setlocal_2)
                            (findpropstrict 1) (getlocal_2) (getproperty 6)
                            (callpropvoid 1 1)
                            (findpropstrict 1) (getlocal_2) (getproperty 7)
                            (callpropvoid 1 1)
                            (findpropstrict 8) (pushbyte 2) (pushbyte 0)
                            (pushbyte 0) (pushbyte 2) (pushbyte 10)
                            (pushbyte 20) (constructprop 8 6) (setlocal_3)
                            (findpropstrict 1) (getlocal_3) (getproperty 9)
                            (callpropvoid 1 1)
                            (findpropstrict 1) (getlocal_3) (getproperty 12)
                            (callpropvoid 1 1)
                            (findpropstrict 1) (getlocal_3) (getproperty 13)
                            (callpropvoid 1 1)
                            (findpropstrict 1) (getlocal_3) (getproperty 14)
                            (callpropvoid 1 1)
                            (getlocal_3) (pushbyte 5) (pushbyte 7)
                            (callpropvoid 15 2)
                            (getlocal_3) (pushbyte 2) (pushbyte 3)
                            (callpropvoid 16 2)
                            (findpropstrict 2) (pushbyte 1) (pushbyte 2)
                            (constructprop 2 2) (setlocal_1)
                            (getlocal_3) (getlocal_1) (callproperty 17 1)
                            (setlocal_1)
                            (findpropstrict 1) (getlocal_1) (getproperty 3)
                            (callpropvoid 1 1)
                            (findpropstrict 1) (getlocal_1) (getproperty 4)
                            (callpropvoid 1 1)
                            (getlocal_3) (callpropvoid 18 0)
                            (findpropstrict 1) (getlocal_3) (getproperty 9)
                            (callpropvoid 1 1)
                            (findpropstrict 1) (getlocal_3) (getproperty 13)
                            (callpropvoid 1 1)
                            (returnvoid))))))))
(defconstant +avm2-geom-size+ (length *avm2-geom-swf-data*))
(defparameter *avm2-geom-swf*
  (make-array +avm2-geom-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm2-geom-swf-data*))

;; a ZWS SWF of 35 bytes: 'ZWS', version 13, FileLength 17, CompressedLength 23,
;; LZMAProperties 5D 00 10 00 00, and a raw LZMA1 stream from real xz:
;;   xz --format=raw --lzma1=lc=3,lp=0,pb=2,dict=4096
;; Its 9-byte body is RECT 0, 12 fps, 1 frame, ShowFrame, End: no AVM code.
(defparameter *zws-swf*
  (make-array 35 :element-type '(unsigned-byte 8)
              :initial-contents '(90 87 83 13 17 0 0 0 23 0 0 0 93 0 16 0 0
                                  0 0 96 46 129 207 18 253 175 223 253 199
                                  255 255 226 51 128 0)))

;; URLLoader, URLRequest, URLVariables and Loader bytes, events and data formats
(eval-when (:compile-toplevel :load-toplevel :execute)
  (defparameter *avm2-url-swf-data*
    (isa.avm2:avm2-swf-bytes
      (isa.avm2:avm2-abc-bytes
        :strings '("trace" "URLRequest" "url" "URLLoader" "dataFormat" "data"
                   "bytesLoaded" "bytesTotal" "addEventListener" "loadBytes"
                   "complete" "ByteArray" "writeByte" "binary" "length"
                   "readUnsignedByte" "load" "ioError" "Loader"
                   "contentLoaderInfo" "type" "data.txt" "hi"
                   "URLLoaderDataFormat" "BINARY" "loader" "ok" "bad"
                   "xspe_missing_file_for_test.txt" "content" "text"
                   "URLVariables" "a" "b" "a=1&b=hi+there")
        :namespaces '((22 1))
        :multinames (loop for i from 1 to 35 collect (list 7 1 i))
        :methods (list
                   '(:nparams 0 :locals 10 :maxstack 16
                     :code ((findpropstrict 2) (pushstring 22)
                            (constructprop 2 1) (setlocal_1)
                            (findpropstrict 1) (getlocal_1) (getproperty 3)
                            (callpropvoid 1 1)
                            (findpropstrict 12) (constructprop 12 0) (setlocal_2)
                            (getlocal_2) (pushbyte 104) (callpropvoid 13 1)
                            (getlocal_2) (pushbyte 105) (callpropvoid 13 1)
                            (findpropstrict 4) (constructprop 4 0) (setlocal_3)
                            (findpropstrict 1) (getlocal_3) (getproperty 5)
                            (callpropvoid 1 1)
                            (getlocal_3) (pushstring 11) (newfunction 1)
                            (callpropvoid 9 2)
                            (getlocal_3) (getlocal_2) (callpropvoid 10 1)
                            (findpropstrict 1) (getlocal_3) (getproperty 6)
                            (callpropvoid 1 1)
                            (findpropstrict 1) (getlocal_3) (getproperty 7)
                            (callpropvoid 1 1)
                            (findpropstrict 1) (getlocal_3) (getproperty 8)
                            (callpropvoid 1 1)
                            (findpropstrict 1) (getlex 24) (getproperty 25)
                            (callpropvoid 1 1)
                            (findpropstrict 4) (constructprop 4 0) (setlocal 4)
                            (getlocal 4) (pushstring 14) (setproperty 5)
                            (getlocal 4) (pushstring 11) (newfunction 1)
                            (callpropvoid 9 2)
                            (getlocal 4) (getlocal_2) (callpropvoid 10 1)
                            (findpropstrict 1) (getlocal 4) (getproperty 6)
                            (getproperty 15) (callpropvoid 1 1)
                            (findpropstrict 1) (getlocal 4) (getproperty 6)
                            (callproperty 16 0) (callpropvoid 1 1)
                            (findpropstrict 4) (constructprop 4 0) (setlocal 5)
                            (getlocal 5) (getlocal_2) (callpropvoid 10 1)
                            (getlocal 5) (pushstring 11) (newfunction 1)
                            (callpropvoid 9 2)
                            (findpropstrict 1) (getlocal 5) (getproperty 6)
                            (callpropvoid 1 1)
                            (findpropstrict 4) (constructprop 4 0) (setlocal 6)
                            (getlocal 6) (pushstring 18) (newfunction 1)
                            (callpropvoid 9 2)
                            (getlocal 6) (findpropstrict 2) (pushstring 29)
                            (constructprop 2 1) (callpropvoid 17 1)
                            (findpropstrict 32) (pushstring 35)
                            (constructprop 32 1) (setlocal 9)
                            (findpropstrict 1) (getlocal 9) (getproperty 33)
                            (callpropvoid 1 1)
                            (findpropstrict 1) (getlocal 9) (getproperty 34)
                            (callpropvoid 1 1)
                            (findpropstrict 19) (constructprop 19 0) (setlocal 7)
                            (getlocal 7) (getproperty 20) (setlocal 8)
                            (getlocal 8) (pushstring 11) (newfunction 1)
                            (callpropvoid 9 2)
                            (getlocal 7) (getlocal_2) (callpropvoid 10 1)
                            (findpropstrict 1) (getlocal 8) (getproperty 7)
                            (callpropvoid 1 1)
                            (findpropstrict 1) (getlocal 8) (getproperty 8)
                            (callpropvoid 1 1)
                            (findpropstrict 1) (getlocal 8) (getproperty 26)
                            (getlocal 7) (ifstricteq lok)
                            (pushstring 28) (jump lprint)
                            lok (pushstring 27)
                            lprint (callpropvoid 1 1)
                            (returnvoid)))
                   '(:nparams 1 :locals 3 :maxstack 4
                     :code ((getlocal_0) (pushscope)
                            (findpropstrict 1)
                            (getlocal_1) (getproperty 21)
                            (callpropvoid 1 1)
                            (returnvoid))))))))
(defconstant +avm2-url-size+ (length *avm2-url-swf-data*))
(defparameter *avm2-url-swf*
  (make-array +avm2-url-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm2-url-swf-data*))

;; XML and XMLList parsing, queries, attributes, copy and appendChild
(eval-when (:compile-toplevel :load-toplevel :execute)
  (defparameter *avm2-xml-swf-data*
    (isa.avm2:avm2-swf-bytes
      (isa.avm2:avm2-abc-bytes
        :strings '("trace" "XML" "XMLList" "root" "name" "item" "length" "id"
                   "text" "toString" "attribute" "missing" "attributes" "copy"
                   "tail" "appendChild" "children" "val " "miss:"
                   "<root><item id='a'>one</item><item id='b'>two</item><other>three</other></root>"
                   "other" "*" "<tail/>" "<a/><b/>")
        :namespaces '((22 1))
        :multinames '((7 1 1) (7 1 2) (7 1 3) (7 1 5) (7 1 6) (7 1 7)
                      (13 1 8) (7 1 9) (7 1 10) (7 1 11) (7 1 12) (7 1 13)
                      (7 1 14) (7 1 15) (7 1 16) (7 1 17) (7 1 21)
                      (13 1 22) (27 0))
        :methods (list
                   '(:nparams 0 :locals 5 :maxstack 16
                     :code ((findpropstrict 2) (pushstring 20)
                            (constructprop 2 1) (setlocal_1)
                            ;; trace(x.name()) -> root
                            (findpropstrict 1) (getlocal_1) (callproperty 4 0)
                            (callpropvoid 1 1)
                            ;; trace(x.item.length()) -> 2
                            (findpropstrict 1) (getlocal_1) (getproperty 5)
                            (callproperty 6 0) (callpropvoid 1 1)
                            ;; trace(x.item[0].name()) -> item
                            (findpropstrict 1) (getlocal_1) (getproperty 5)
                            (pushbyte 0) (getproperty 19) (callproperty 4 0)
                            (callpropvoid 1 1)
                            ;; trace(x.item[0].@id) and x.item[1].@id -> a b
                            (findpropstrict 1) (getlocal_1) (getproperty 5)
                            (pushbyte 0) (getproperty 19) (getproperty 7)
                            (callpropvoid 1 1)
                            (findpropstrict 1) (getlocal_1) (getproperty 5)
                            (pushbyte 1) (getproperty 19) (getproperty 7)
                            (callpropvoid 1 1)
                            ;; trace(x.item[0].text()) -> one
                            (findpropstrict 1) (getlocal_1) (getproperty 5)
                            (pushbyte 0) (getproperty 19) (callproperty 8 0)
                            (callpropvoid 1 1)
                            ;; trace(x.item.@*.length()) -> 2
                            (findpropstrict 1) (getlocal_1) (getproperty 5)
                            (getproperty 18) (callproperty 6 0)
                            (callpropvoid 1 1)
                            ;; trace(x.other.toString()) -> three
                            (findpropstrict 1) (getlocal_1) (getproperty 17)
                            (callproperty 9 0) (callpropvoid 1 1)
                            ;; trace(x.item[0].attribute("id")) -> a
                            (findpropstrict 1) (getlocal_1) (getproperty 5)
                            (pushbyte 0) (getproperty 19) (pushstring 8)
                            (callproperty 10 1) (callpropvoid 1 1)
                            ;; trace(x.item[0].attributes().length()) -> 1
                            (findpropstrict 1) (getlocal_1) (getproperty 5)
                            (pushbyte 0) (getproperty 19) (callproperty 12 0)
                            (callproperty 6 0) (callpropvoid 1 1)
                            ;; trace("miss:" + attribute("missing")) -> miss:
                            (findpropstrict 1) (pushstring 19) (getlocal_1)
                            (getproperty 5) (pushbyte 0) (getproperty 19)
                            (pushstring 12) (callproperty 10 1) (add)
                            (callpropvoid 1 1)
                            ;; y = x.copy(); trace(y.name()) -> root
                            (getlocal_1) (callproperty 13 0) (setlocal_2)
                            (findpropstrict 1) (getlocal_2) (callproperty 4 0)
                            (callpropvoid 1 1)
                            ;; c = new XML("<tail/>"); z = x.appendChild(c)
                            (findpropstrict 2) (pushstring 23)
                            (constructprop 2 1) (setlocal_3)
                            (getlocal_1) (getlocal_3) (callproperty 15 1)
                            (setlocal 4)
                            ;; trace(z.children().length()) -> 4
                            (findpropstrict 1) (getlocal 4) (callproperty 16 0)
                            (callproperty 6 0) (callpropvoid 1 1)
                            ;; trace(z.tail.name()) -> tail
                            (findpropstrict 1) (getlocal 4) (getproperty 14)
                            (callproperty 4 0) (callpropvoid 1 1)
                            ;; trace(x.children().length()) -> 3
                            (findpropstrict 1) (getlocal_1) (callproperty 16 0)
                            (callproperty 6 0) (callpropvoid 1 1)
                            ;; l = new XMLList("<a/><b/>"); trace(l.length()) -> 2
                            (findpropstrict 3) (pushstring 24)
                            (constructprop 3 1) (setlocal 2)
                            (findpropstrict 1) (getlocal_2) (callproperty 6 0)
                            (callpropvoid 1 1)
                            (returnvoid)))))
      )))
(defconstant +avm2-xml-size+ (length *avm2-xml-swf-data*))
(defparameter *avm2-xml-swf*
  (make-array +avm2-xml-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm2-xml-swf-data*))

;; A static method listener keeps its class scope, and nested method
;; activations keep their own getscopeobject slots.
(eval-when (:compile-toplevel :load-toplevel :execute)
  (defparameter *avm2-scope-swf-data*
    (isa.avm2:avm2-swf-bytes
      (isa.avm2:avm2-abc-bytes
        :strings '("trace" "S" "v" "onTimer" "inner" "x" "outer" "Timer"
                   "timer" "addEventListener" "start")
        :namespaces '((22 1))
        :multinames '((7 1 1) (7 1 2) (7 1 3) (7 1 4) (7 1 5) (7 1 6)
                      (7 1 8) (7 1 9) (7 1 10) (7 1 11))
        :classes (list '(:name 2 :super 0 :init 0 :cinit 3 :itraits nil
                         :ctraits ((:slot 3 1 0 0) (:method 4 1) (:method 5 2))))
        :straits '((:class 2 0))
        :methods (list
                   '(:nparams 0 :locals 3 :maxstack 10
                     :code ((pushnull) (newclass 0) (pop)
                            (findpropstrict 7) (pushbyte 10) (pushbyte 1)
                            (constructprop 7 2) (setlocal_1)
                            (getlocal_1) (pushstring 9) (getlex 2)
                            (getproperty 4) (callpropvoid 9 2)
                            (getlocal_1) (callpropvoid 10 0)
                            (returnvoid)))
                   '(:nparams 0 :locals 2 :maxstack 8
                     :code ((getlocal_0) (pushscope)
                            (newactivation) (pushscope)
                            (getscopeobject 1)
                            (pushstring 7) (setproperty 6)
                            (getlex 2) (callpropvoid 5 0)
                            (findpropstrict 1) (getscopeobject 1)
                            (getproperty 6) (callpropvoid 1 1)
                            (findpropstrict 1) (getlex 3)
                            (callpropvoid 1 1)
                            (returnvoid)))
                   '(:nparams 0 :locals 2 :maxstack 6
                     :code ((getlocal_0) (pushscope)
                            (newactivation) (pushscope)
                            (getscopeobject 1)
                            (pushstring 5) (setproperty 6)
                            (returnvoid)))
                   '(:nparams 0 :locals 2 :maxstack 4
                     :code ((getlocal_0) (pushscope)
                            (getlocal_0) (pushbyte 7) (initproperty 3)
                            (returnvoid))))))))
(defconstant +avm2-scope-size+ (length *avm2-scope-swf-data*))
(defparameter *avm2-scope-swf*
  (make-array +avm2-scope-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm2-scope-swf-data*))

;; RegExp construction, flags, test/exec, String match/search/replace/split
(eval-when (:compile-toplevel :load-toplevel :execute)
  (defparameter *avm2-re-swf-data*
    (isa.avm2:avm2-swf-bytes
      (isa.avm2:avm2-abc-bytes
        :strings '("trace" "RegExp" "\\d+" "a1b22c333" "length" "abc"
                   "regex ok" "regex bad" "source" "global" "ignoreCase"
                   "ABC" "xxabc" "a
b" "b" "a+" "baaacaa" "exec" "index"
                   "lastIndex" "input" "a" "X" "[$&]" "a,b,c" ","
                   "x, y,z" "\\s*,\\s*" "match" "search" "replace" "split"
                   "test" "toString" "gi" "/abc/gi" "g" "#" "i" "m" "x"
                   "z" "^b" "xxabcdabee" "(ab|cd)+e{2,3}$"
                   "\\[.*:[0-9]+\\]" "xx[foo:123]" "xx[foo:bar]"
                   "[a-c]+$" "xxabc" "xxabz"
                   "^(?=.*\\d)[a-z0-9]+$" "^(?!.*\\d)[a-z]+$"
                   "a(?=b)" "a(?!b)" "a(?=bc)bc" "a(?!b)c"
                   "abc123" "abcdef" "ab" "ac"
                   "(\\w+)@(\\w+)" "user@host" "$2@$1"
                   "(a)(b)?" "ac" "(\\w)\\1" "book"
                   "(a)?\\1b" "b" "([,;])" "a,b;c" "(?=(a))")
        :namespaces '((22 1))
        :multinames '((7 1 1) (7 1 2) (7 1 9) (7 1 10) (7 1 11) (7 1 33)
                      (7 1 5) (7 1 29) (7 1 30) (7 1 31) (7 1 32) (7 1 18)
                      (7 1 19) (7 1 20) (7 1 21) (7 1 34) (27 0))
        :methods (list
                   '(:nparams 0 :locals 9 :maxstack 16
                     :code ((findpropstrict 2) (pushstring 3)
                            (constructprop 2 1) (setlocal_1)
                            (findpropstrict 1) (getlocal_1) (pushstring 4)
                            (callproperty 6 1) (callpropvoid 1 1)
                            (findpropstrict 1) (getlocal_1) (pushstring 6)
                            (callproperty 6 1) (callpropvoid 1 1)
                            (findpropstrict 1) (getlocal_1) (getproperty 3)
                            (callpropvoid 1 1)
                            (findpropstrict 1) (getlocal_1) (getproperty 4)
                            (callpropvoid 1 1)
                            (findpropstrict 1) (getlocal_1) (callproperty 16 0)
                            (callpropvoid 1 1)
                            ;; global digits match
                            (findpropstrict 2) (pushstring 3) (pushstring 37)
                            (constructprop 2 2) (setlocal_2)
                            (findpropstrict 1) (pushstring 4) (getlocal_2)
                            (callproperty 8 1) (setlocal_3)
                            (findpropstrict 1) (getlocal_3) (getproperty 7)
                            (callpropvoid 1 1)
                            (findpropstrict 1) (getlocal_3) (pushbyte 0)
                            (getproperty 17) (callpropvoid 1 1)
                            (findpropstrict 1) (getlocal_3) (pushbyte 2)
                            (getproperty 17) (callpropvoid 1 1)
                            ;; search regex and string
                            (findpropstrict 1) (pushstring 4) (getlocal_2)
                            (callproperty 9 1) (callpropvoid 1 1)
                            (findpropstrict 1) (pushstring 4) (pushstring 15)
                            (callproperty 9 1) (callpropvoid 1 1)
                            ;; replace single and global
                            (findpropstrict 2) (pushstring 22)
                            (constructprop 2 1) (setlocal 4)
                            (findpropstrict 1) (pushstring 6) (getlocal 4)
                            (pushstring 23) (callproperty 10 2)
                            (callpropvoid 1 1)
                            (findpropstrict 1) (pushstring 6) (getlocal 4)
                            (pushstring 24) (callproperty 10 2)
                            (callpropvoid 1 1)
                            (findpropstrict 1) (pushstring 4) (getlocal_2)
                            (pushstring 38) (callproperty 10 2)
                            (callpropvoid 1 1)
                            ;; regex split and limit
                            (findpropstrict 2) (pushstring 28)
                            (constructprop 2 1) (setlocal 5)
                            (findpropstrict 1) (pushstring 27) (getlocal 5)
                            (callproperty 11 1) (setlocal 6)
                            (findpropstrict 1) (getlocal 6) (getproperty 7)
                            (callpropvoid 1 1)
                            (findpropstrict 1) (getlocal 6) (pushbyte 0)
                            (getproperty 17) (callpropvoid 1 1)
                            (findpropstrict 1) (getlocal 6) (pushbyte 2)
                            (getproperty 17) (callpropvoid 1 1)
                            (findpropstrict 2) (pushstring 26)
                            (constructprop 2 1) (setlocal 5)
                            (findpropstrict 1) (pushstring 25) (getlocal 5)
                            (pushbyte 2) (callproperty 11 2) (setlocal 6)
                            (findpropstrict 1) (getlocal 6) (getproperty 7)
                            (callpropvoid 1 1)
                            (findpropstrict 1) (getlocal 6) (pushbyte 1)
                            (getproperty 17) (callpropvoid 1 1)
                            ;; exec global a+
                            (findpropstrict 2) (pushstring 16) (pushstring 37)
                            (constructprop 2 2) (setlocal 7)
                            (getlocal 7) (pushstring 17) (callproperty 12 1)
                            (setlocal 8)
                            (findpropstrict 1) (getlocal 8) (pushbyte 0)
                            (getproperty 17) (callpropvoid 1 1)
                            (findpropstrict 1) (getlocal 8) (getproperty 13)
                            (callpropvoid 1 1)
                            (findpropstrict 1) (getlocal 7) (getproperty 14)
                            (callpropvoid 1 1)
                            (getlocal 7) (pushstring 17) (callproperty 12 1)
                            (setlocal 8)
                            (findpropstrict 1) (getlocal 8) (pushbyte 0)
                            (getproperty 17) (callpropvoid 1 1)
                            (findpropstrict 1) (getlocal 8) (getproperty 13)
                            (callpropvoid 1 1)
                            ;; ignoreCase
                            (findpropstrict 2) (pushstring 12) (pushstring 39)
                            (constructprop 2 2) (setlocal_1)
                            (findpropstrict 1) (getlocal_1) (pushstring 13)
                            (callproperty 6 1) (callpropvoid 1 1)
                            (findpropstrict 1) (getlocal_1) (getproperty 5)
                            (callpropvoid 1 1)
                            ;; multiline anchor
                            (findpropstrict 2) (pushstring 43) (pushstring 40)
                            (constructprop 2 2) (setlocal_1)
                            (findpropstrict 1) (getlocal_1) (pushstring 14)
                            (callproperty 6 1) (callpropvoid 1 1)
                            ;; flags and toString
                            (findpropstrict 2) (pushstring 6) (pushstring 35)
                            (constructprop 2 2) (setlocal_1)
                            (findpropstrict 1) (getlocal_1) (callproperty 16 0)
                            (callpropvoid 1 1)
                            (findpropstrict 1) (getlocal_1) (getproperty 4)
                            (callpropvoid 1 1)
                            (findpropstrict 1) (getlocal_1) (getproperty 5)
                            (callpropvoid 1 1)
                            ;; counted repetition and groups
                            (findpropstrict 2) (pushstring 45)
                            (constructprop 2 1) (setlocal_1)
                            (findpropstrict 1) (getlocal_1) (pushstring 44)
                            (callproperty 6 1) (callpropvoid 1 1)
                            ;; bracket class, dot, escaped brackets and ranges
                            (findpropstrict 2) (pushstring 46)
                            (constructprop 2 1) (setlocal_1)
                            (findpropstrict 1) (getlocal_1) (pushstring 47)
                            (callproperty 6 1) (callpropvoid 1 1)
                            (findpropstrict 1) (getlocal_1) (pushstring 48)
                            (callproperty 6 1) (callpropvoid 1 1)
                            (findpropstrict 2) (pushstring 49)
                            (constructprop 2 1) (setlocal_1)
                            (findpropstrict 1) (getlocal_1) (pushstring 50)
                            (callproperty 6 1) (callpropvoid 1 1)
                            (findpropstrict 1) (getlocal_1) (pushstring 51)
                            (callproperty 6 1) (callpropvoid 1 1)
                            ;; positive and negative lookahead
                            (findpropstrict 2) (pushstring 52)
                            (constructprop 2 1) (setlocal_1)
                            (findpropstrict 1) (getlocal_1) (pushstring 58)
                            (callproperty 6 1) (callpropvoid 1 1)
                            (findpropstrict 1) (getlocal_1) (pushstring 59)
                            (callproperty 6 1) (callpropvoid 1 1)
                            (findpropstrict 2) (pushstring 53)
                            (constructprop 2 1) (setlocal_1)
                            (findpropstrict 1) (getlocal_1) (pushstring 59)
                            (callproperty 6 1) (callpropvoid 1 1)
                            (findpropstrict 1) (getlocal_1) (pushstring 58)
                            (callproperty 6 1) (callpropvoid 1 1)
                            (findpropstrict 2) (pushstring 54)
                            (constructprop 2 1) (setlocal_1)
                            (findpropstrict 1) (getlocal_1) (pushstring 60)
                            (callproperty 6 1) (callpropvoid 1 1)
                            (findpropstrict 1) (getlocal_1) (pushstring 61)
                            (callproperty 6 1) (callpropvoid 1 1)
                            (findpropstrict 2) (pushstring 55)
                            (constructprop 2 1) (setlocal_1)
                            (findpropstrict 1) (getlocal_1) (pushstring 61)
                            (callproperty 6 1) (callpropvoid 1 1)
                            (findpropstrict 1) (getlocal_1) (pushstring 60)
                            (callproperty 6 1) (callpropvoid 1 1)
                            (findpropstrict 2) (pushstring 56)
                            (constructprop 2 1) (setlocal_1)
                            (findpropstrict 1) (getlocal_1) (pushstring 6)
                            (callproperty 6 1) (callpropvoid 1 1)
                            (findpropstrict 2) (pushstring 57)
                            (constructprop 2 1) (setlocal_1)
                            (findpropstrict 1) (getlocal_1) (pushstring 61)
                            (callproperty 6 1) (callpropvoid 1 1)
                            (findpropstrict 1) (getlocal_1) (pushstring 60)
                            (callproperty 6 1) (callpropvoid 1 1)
                            ;; capture groups in exec
                            (findpropstrict 2) (pushstring 62)
                            (constructprop 2 1) (setlocal_1)
                            (findpropstrict 1) (getlocal_1) (pushstring 63)
                            (callproperty 12 1) (setlocal 8)
                            (findpropstrict 1) (getlocal 8) (pushbyte 0)
                            (getproperty 17) (callpropvoid 1 1)
                            (findpropstrict 1) (getlocal 8) (pushbyte 1)
                            (getproperty 17) (callpropvoid 1 1)
                            (findpropstrict 1) (getlocal 8) (pushbyte 2)
                            (getproperty 17) (callpropvoid 1 1)
                            (findpropstrict 1) (getlocal 8) (getproperty 7)
                            (callpropvoid 1 1)
                            (findpropstrict 1) (getlocal 8) (getproperty 13)
                            (callpropvoid 1 1)
                            ;; unmatched optional group is undefined
                            (findpropstrict 2) (pushstring 65)
                            (constructprop 2 1) (setlocal_1)
                            (findpropstrict 1) (getlocal_1) (pushstring 66)
                            (callproperty 12 1) (setlocal 8)
                            (findpropstrict 1) (getlocal 8) (pushbyte 0)
                            (getproperty 17) (callpropvoid 1 1)
                            (findpropstrict 1) (getlocal 8) (pushbyte 1)
                            (getproperty 17) (callpropvoid 1 1)
                            (findpropstrict 1) (getlocal 8) (pushbyte 2)
                            (getproperty 17) (callpropvoid 1 1)
                            ;; backreference and unmatched backreference
                            (findpropstrict 2) (pushstring 67)
                            (constructprop 2 1) (setlocal_1)
                            (findpropstrict 1) (getlocal_1) (pushstring 68)
                            (callproperty 12 1) (setlocal 8)
                            (findpropstrict 1) (getlocal 8) (pushbyte 0)
                            (getproperty 17) (callpropvoid 1 1)
                            (findpropstrict 1) (getlocal 8) (pushbyte 1)
                            (getproperty 17) (callpropvoid 1 1)
                            (findpropstrict 1) (getlocal 8) (getproperty 13)
                            (callpropvoid 1 1)
                            (findpropstrict 2) (pushstring 69)
                            (constructprop 2 1) (setlocal_1)
                            (findpropstrict 1) (getlocal_1) (pushstring 70)
                            (callproperty 12 1) (setlocal 8)
                            (findpropstrict 1) (getlocal 8) (pushbyte 0)
                            (getproperty 17) (callpropvoid 1 1)
                            (findpropstrict 1) (getlocal 8) (pushbyte 1)
                            (getproperty 17) (callpropvoid 1 1)
                            ;; non-global match captures
                            (findpropstrict 2) (pushstring 62)
                            (constructprop 2 1) (setlocal_1)
                            (findpropstrict 1) (pushstring 63) (getlocal_1)
                            (callproperty 8 1) (setlocal 8)
                            (findpropstrict 1) (getlocal 8) (pushbyte 0)
                            (getproperty 17) (callpropvoid 1 1)
                            (findpropstrict 1) (getlocal 8) (pushbyte 1)
                            (getproperty 17) (callpropvoid 1 1)
                            (findpropstrict 1) (getlocal 8) (pushbyte 2)
                            (getproperty 17) (callpropvoid 1 1)
                            (findpropstrict 1) (getlocal 8) (getproperty 7)
                            (callpropvoid 1 1)
                            (findpropstrict 1) (getlocal 8) (getproperty 13)
                            (callpropvoid 1 1)
                            ;; replace with group references
                            (findpropstrict 2) (pushstring 62)
                            (constructprop 2 1) (setlocal_1)
                            (findpropstrict 1) (pushstring 63) (getlocal_1)
                            (pushstring 64) (callproperty 10 2)
                            (callpropvoid 1 1)
                            ;; split inserts captures
                            (findpropstrict 2) (pushstring 71)
                            (constructprop 2 1) (setlocal_1)
                            (findpropstrict 1) (pushstring 72) (getlocal_1)
                            (callproperty 11 1) (setlocal 8)
                            (findpropstrict 1) (getlocal 8) (getproperty 7)
                            (callpropvoid 1 1)
                            (findpropstrict 1) (getlocal 8) (pushbyte 0)
                            (getproperty 17) (callpropvoid 1 1)
                            (findpropstrict 1) (getlocal 8) (pushbyte 1)
                            (getproperty 17) (callpropvoid 1 1)
                            (findpropstrict 1) (getlocal 8) (pushbyte 2)
                            (getproperty 17) (callpropvoid 1 1)
                            (findpropstrict 1) (getlocal 8) (pushbyte 3)
                            (getproperty 17) (callpropvoid 1 1)
                            (findpropstrict 1) (getlocal 8) (pushbyte 4)
                            (getproperty 17) (callpropvoid 1 1)
                            ;; capture inside lookahead
                            (findpropstrict 2) (pushstring 73)
                            (constructprop 2 1) (setlocal_1)
                            (findpropstrict 1) (getlocal_1) (pushstring 22)
                            (callproperty 12 1) (setlocal 8)
                            (findpropstrict 1) (getlocal 8) (pushbyte 0)
                            (getproperty 17) (callpropvoid 1 1)
                            (findpropstrict 1) (getlocal 8) (pushbyte 1)
                            (getproperty 17) (callpropvoid 1 1)
                            (returnvoid))))))))
(defconstant +avm2-re-size+ (length *avm2-re-swf-data*))
(defparameter *avm2-re-swf*
  (make-array +avm2-re-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm2-re-swf-data*))

;; AVM2 timeline control, frame labels and frame scripts
(eval-when (:compile-toplevel :load-toplevel :execute)
  (let ((show (list 64 0)))
    (labels ((tag (code bytes)
               (let ((h (logior (ash code 6) (length bytes))))
                 (append (list (logand h 255) (logand (ash h -8) 255)) bytes)))
             (label (text)
               (tag 43 (append (loop for ch across text collect (char-code ch))
                               (list 0)))))
      (defparameter *avm2-timeline-swf-data*
      (isa.avm2:avm2-swf-bytes
        (isa.avm2:avm2-abc-bytes
          :strings '("trace" "Doc" "MovieClip" "addFrameScript" "stop"
                     "nextFrame" "prevFrame" "gotoAndStop" "gotoAndPlay"
                     "currentFrame" "totalFrames" "currentFrameLabel"
                     "one" "two" "three" "f1" "f2" "f3")
          :namespaces '((22 1))
          :multinames (loop for i from 1 to 18 collect (list 7 1 i))
          :classes (list '(:name 2 :super 3 :init 1 :itraits nil))
          :scripts (list '(:init 0 :straits ((:class 2 0))))
          :methods (list
                     '(:nparams 0 :locals 2 :maxstack 4
                       :code ((pushnull) (newclass 0) (pop) (returnvoid)))
                     '(:nparams 0 :locals 2 :maxstack 8
                       :code ((getlocal_0) (pushscope)
                              ;; trace(currentFrame)
                              (findpropstrict 1) (getlocal_0) (getproperty 10)
                              (callpropvoid 1 1)
                              ;; trace(totalFrames)
                              (findpropstrict 1) (getlocal_0) (getproperty 11)
                              (callpropvoid 1 1)
                              ;; trace(currentFrameLabel)
                              (findpropstrict 1) (getlocal_0) (getproperty 12)
                              (callpropvoid 1 1)
                              (getlocal_0) (callpropvoid 5 0)
                              ;; nextFrame -> 2 / two
                              (getlocal_0) (callpropvoid 6 0)
                              (findpropstrict 1) (getlocal_0) (getproperty 10)
                              (callpropvoid 1 1)
                              (findpropstrict 1) (getlocal_0) (getproperty 12)
                              (callpropvoid 1 1)
                              ;; prevFrame -> 1 / one
                              (getlocal_0) (callpropvoid 7 0)
                              (findpropstrict 1) (getlocal_0) (getproperty 10)
                              (callpropvoid 1 1)
                              (findpropstrict 1) (getlocal_0) (getproperty 12)
                              (callpropvoid 1 1)
                              ;; gotoAndStop(3) -> 3 / three
                              (getlocal_0) (pushbyte 3) (callpropvoid 8 1)
                              (findpropstrict 1) (getlocal_0) (getproperty 10)
                              (callpropvoid 1 1)
                              (findpropstrict 1) (getlocal_0) (getproperty 12)
                              (callpropvoid 1 1)
                              ;; gotoAndStop("two") -> 2 / two
                              (getlocal_0) (pushstring 14) (callpropvoid 8 1)
                              (findpropstrict 1) (getlocal_0) (getproperty 10)
                              (callpropvoid 1 1)
                              (findpropstrict 1) (getlocal_0) (getproperty 12)
                              (callpropvoid 1 1)
                              ;; frame scripts for frames 1, 2 and 3
                              (getlocal_0) (pushbyte 0) (newfunction 2)
                              (callpropvoid 4 2)
                              (getlocal_0) (pushbyte 1) (newfunction 3)
                              (callpropvoid 4 2)
                              (getlocal_0) (pushbyte 2) (newfunction 4)
                              (callpropvoid 4 2)
                              (returnvoid)))
                     '(:nparams 0 :locals 2 :maxstack 6
                       :code ((getlocal_0) (pushscope)
                              (findpropstrict 1) (pushstring 16)
                              (callpropvoid 1 1)
                              (getlocal_0) (callpropvoid 5 0)
                              (returnvoid)))
                     '(:nparams 0 :locals 2 :maxstack 6
                       :code ((getlocal_0) (pushscope)
                              (findpropstrict 1) (pushstring 17)
                              (callpropvoid 1 1)
                              (getlocal_0) (pushbyte 3) (callpropvoid 9 1)
                              (returnvoid)))
                     '(:nparams 0 :locals 2 :maxstack 6
                       :code ((getlocal_0) (pushscope)
                              (findpropstrict 1) (pushstring 18)
                              (callpropvoid 1 1)
                              (getlocal_0) (pushstring 13) (callpropvoid 9 1)
                              (returnvoid)))))
          :frames 3
          :symbols '((0 "Doc"))
          :extra-tags (list (append (label "one") show
                                    (label "two") show
                                    (label "three"))))))))
(defconstant +avm2-timeline-size+ (length *avm2-timeline-swf-data*))
(defparameter *avm2-timeline-swf*
  (make-array +avm2-timeline-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm2-timeline-swf-data*))

(define-entry main "main" ()
  (put-table +rt-swf+ *avm2-swf* 0 +avm2-swf-size+)
  (when (and (= (rt-load +avm2-swf-size+) 1) (= (rt-start) 1))
    (mv-goto 0 1 0)
    (rt-run 100000))
  (rt-report)
  (put-table +rt-swf+ *zws-swf* 0 35)
  (when (= (rt-load 35) 0)
    (rt-report))
  ;; two ABC units run in order
  (put-table +rt-swf+ *avm2-two-swf* 0 +avm2-two-size+)
  (when (= (rt-load +avm2-two-size+) 1)
    (when (= (rt-start) 1) (mv-goto 0 1 0) (rt-run 100000))
    (rt-report))
  ;; a SymbolClass document class runs its constructor after the scripts
  (put-table +rt-swf+ *avm2-sym-swf* 0 +avm2-sym-size+)
  (when (= (rt-load +avm2-sym-size+) 1)
    (when (= (rt-start) 1) (mv-goto 0 1 0) (rt-run 100000))
    (rt-report))
  ;; a class static initialiser runs once when the class is defined
  (put-table +rt-swf+ *avm2-static-swf* 0 +avm2-static-size+)
  (when (= (rt-load +avm2-static-size+) 1)
    (when (= (rt-start) 1) (mv-goto 0 1 0) (rt-run 100000))
    (rt-report))
  ;; an activation object carries the method body's slot traits
  (put-table +rt-swf+ *avm2-act-swf* 0 +avm2-act-size+)
  (when (= (rt-load +avm2-act-size+) 1)
    (when (= (rt-start) 1) (mv-goto 0 1 0) (rt-run 100000))
    (rt-report))
  ;; a builtin class is registered and constructs an object
  (put-table +rt-swf+ *avm2-bitmap-swf* 0 +avm2-bitmap-size+)
  (when (= (rt-load +avm2-bitmap-size+) 1)
    (when (= (rt-start) 1) (mv-goto 0 1 0) (rt-run 100000))
    (rt-report))
  ;; a closure keeps its captured activation scope after popscope
  (put-table +rt-swf+ *avm2-clos-swf* 0 +avm2-clos-size+)
  (when (= (rt-load +avm2-clos-size+) 1)
    (when (= (rt-start) 1) (mv-goto 0 1 0) (rt-run 100000))
    (rt-report))
  ;; a static method reads a static slot through its class scope
  (put-table +rt-swf+ *avm2-statmeth-swf* 0 +avm2-statmeth-size+)
  (when (= (rt-load +avm2-statmeth-size+) 1)
    (when (= (rt-start) 1) (mv-goto 0 1 0) (rt-run 100000))
    (rt-report))
  ;; Math.max and Math.abs on the builtin Math object
  (put-table +rt-swf+ *avm2-math-swf* 0 +avm2-math-size+)
  (when (= (rt-load +avm2-math-size+) 1)
    (when (= (rt-start) 1) (mv-goto 0 1 0) (rt-run 100000))
    (rt-report))
  ;; Array construction, length and dynamic property access
  (put-table +rt-swf+ *avm2-arr-swf* 0 +avm2-arr-size+)
  (when (= (rt-load +avm2-arr-size+) 1)
    (when (= (rt-start) 1) (mv-goto 0 1 0) (rt-run 100000))
    (rt-report))
  ;; String methods, Math.pow, getTimer, undefined and hasnext2
  (put-table +rt-swf+ *avm2-hle-swf* 0 +avm2-hle-size+)
  (when (= (rt-load +avm2-hle-size+) 1)
    (when (= (rt-start) 1) (mv-goto 0 1 0) (rt-run 100000))
    (rt-report))
  ;; Date, Array push/pop and String.split
  (put-table +rt-swf+ *avm2-hle2-swf* 0 +avm2-hle2-size+)
  (when (= (rt-load +avm2-hle2-size+) 1)
    (when (= (rt-start) 1) (mv-goto 0 1 0) (rt-run 100000))
    (rt-report))
  ;; a static slot function, a String object and a ByteArray
  (put-table +rt-swf+ *avm2-hle3-swf* 0 +avm2-hle3-size+)
  (when (= (rt-load +avm2-hle3-size+) 1)
    (when (= (rt-start) 1) (mv-goto 0 1 0) (rt-run 100000))
    (rt-report))
  ;; AVM2 global functions, class casts and enumerateFonts
  (put-table +rt-swf+ *avm2-hle4-swf* 0 +avm2-hle4-size+)
  (when (= (rt-load +avm2-hle4-size+) 1)
    (when (= (rt-start) 1) (mv-goto 0 1 0) (rt-run 100000))
    (rt-report))
  ;; an inherited slot set by a superclass constructor
  (put-table +rt-swf+ *avm2-inherit-swf* 0 +avm2-inherit-size+)
  (when (= (rt-load +avm2-inherit-size+) 1)
    (when (= (rt-start) 1) (mv-goto 0 1 0) (rt-run 100000))
    (rt-report))
  ;; the document object is attached to the stage
  (put-table +rt-swf+ *avm2-root-swf* 0 +avm2-root-size+)
  (when (= (rt-load +avm2-root-size+) 1)
    (when (= (rt-start) 1) (mv-goto 0 1 0) (rt-run 100000))
    (rt-report))
  ;; runtime multinames read and write dynamic properties
  (put-table +rt-swf+ *avm2-dynmn-swf* 0 +avm2-dynmn-size+)
  (when (= (rt-load +avm2-dynmn-size+) 1)
    (when (= (rt-start) 1) (mv-goto 0 1 0) (rt-run 100000))
    (rt-report))
  ;; exception tables and a method that falls off its code
  (put-table +rt-swf+ *avm2-exc-swf* 0 +avm2-exc-size+)
  (when (= (rt-load +avm2-exc-size+) 1)
    (when (= (rt-start) 1) (mv-goto 0 1 0) (rt-run 100000))
    (rt-report))
  ;; ByteArray methods, endian, byte copies and zlib compression
  (put-table +rt-swf+ *avm2-ba-swf* 0 +avm2-ba-size+)
  (when (= (rt-load +avm2-ba-size+) 1)
    (when (= (rt-start) 1) (mv-goto 0 1 0) (rt-run 100000))
    (rt-report))
  ;; Timer dispatches TIMER then TIMER_COMPLETE
  (put-table +rt-swf+ *avm2-timer-swf* 0 +avm2-timer-size+)
  (when (= (rt-load +avm2-timer-size+) 1)
    (when (= (rt-start) 1) (mv-goto 0 1 0) (rt-run 100000))
    (rt-report)
    (setq *timer-clock* (wrap 32 (+ *timer-clock* 20)))
    (rt-slice 100000)
    (rt-report))
  ;; setTimeout and setInterval callbacks
  (put-table +rt-swf+ *avm2-sched-swf* 0 +avm2-sched-size+)
  (when (= (rt-load +avm2-sched-size+) 1)
    (when (= (rt-start) 1) (mv-goto 0 1 0) (rt-run 100000))
    (rt-report)
    (setq *timer-clock* (wrap 32 (+ *timer-clock* 20)))
    (rt-slice 100000)
    (rt-report))
  ;; TextField editing methods and TextFormat metrics
  (put-table +rt-swf+ *avm2-tf-swf* 0 +avm2-tf-size+)
  (when (= (rt-load +avm2-tf-size+) 1)
    (when (= (rt-start) 1) (mv-goto 0 1 0) (rt-run 100000))
    (rt-report))
  ;; Point, Rectangle and Matrix constructors
  (put-table +rt-swf+ *avm2-geom-swf* 0 +avm2-geom-size+)
  (when (= (rt-load +avm2-geom-size+) 1)
    (when (= (rt-start) 1) (mv-goto 0 1 0) (rt-run 100000))
    (rt-report))
  ;; URLLoader, URLRequest, URLVariables and Loader
  (put-table +rt-swf+ *avm2-url-swf* 0 +avm2-url-size+)
  (when (= (rt-load +avm2-url-size+) 1)
    (when (= (rt-start) 1) (mv-goto 0 1 0) (rt-run 100000))
    (rt-report))
  ;; XML and XMLList
  (put-table +rt-swf+ *avm2-xml-swf* 0 +avm2-xml-size+)
  (when (= (rt-load +avm2-xml-size+) 1)
    (when (= (rt-start) 1) (mv-goto 0 1 0) (rt-run 100000))
    (rt-report))
  ;; static method listener scope and nested activations
  (put-table +rt-swf+ *avm2-scope-swf* 0 +avm2-scope-size+)
  (when (= (rt-load +avm2-scope-size+) 1)
    (when (= (rt-start) 1) (mv-goto 0 1 0) (rt-run 100000))
    (rt-report)
    (setq *timer-clock* (wrap 32 (+ *timer-clock* 20)))
    (rt-slice 100000)
    (rt-report))
  ;; RegExp and String regexp methods
  (put-table +rt-swf+ *avm2-re-swf* 0 +avm2-re-size+)
  (when (= (rt-load +avm2-re-size+) 1)
    (when (= (rt-start) 1) (mv-goto 0 1 0) (rt-run 100000))
    (rt-report))
  ;; AVM2 timeline control, frame labels and frame scripts
  (put-table +rt-swf+ *avm2-timeline-swf* 0 +avm2-timeline-size+)
  (when (= (rt-load +avm2-timeline-size+) 1)
    (when (= (rt-start) 1) (rt-run 100000))
    (rt-report)))

#-ctil (main)
