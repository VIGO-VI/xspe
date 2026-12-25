;;;; prog.lisp - synthetic AVM1 SWF executed through sys.flash (HLE and LLE).
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :sys.flash)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defparameter *avm1-swf-data*
    (isa.avm1:avm1-swf-bytes
      (isa.avm1:avm1-assemble
        '((isa.avm1::action-push (:str "avm1 ok"))
          (isa.avm1::action-trace)
          (isa.avm1::action-push (:i32 6) (:i32 7))
          (isa.avm1::action-add2)
          (isa.avm1::action-trace)
          (isa.avm1::action-push (:i32 99) (:i32 1) (:str "trace"))
          (isa.avm1::action-call-function)
          (isa.avm1::action-pop)
          ;; _root._x = 50, then read it by member and by getProperty
          (isa.avm1::action-push (:str "_root")) (isa.avm1::action-get-variable)
          (isa.avm1::action-push (:str "_x") (:i32 50)) (isa.avm1::action-set-member)
          (isa.avm1::action-push (:str "_root")) (isa.avm1::action-get-variable)
          (isa.avm1::action-push (:str "_x")) (isa.avm1::action-get-member)
          (isa.avm1::action-trace)
          (isa.avm1::action-push (:str "_root")) (isa.avm1::action-get-variable)
          (isa.avm1::action-push (:i32 0)) (isa.avm1::action-get-property)
          (isa.avm1::action-trace)
          (isa.avm1::action-end))))))

;; host globals: this, Stage, System.security, Object and unescape
(eval-when (:compile-toplevel :load-toplevel :execute)
  (defparameter *avm1-glob-swf-data*
    (isa.avm1:avm1-swf-bytes
      (isa.avm1:avm1-assemble
        '((isa.avm1::action-push (:i32 0))
          (isa.avm1::action-push (:str "this"))
          (isa.avm1::action-get-variable)
          (isa.avm1::action-push (:str "stop"))
          (isa.avm1::action-call-method)
          (isa.avm1::action-pop)
          (isa.avm1::action-push (:str "Stage"))
          (isa.avm1::action-get-variable)
          (isa.avm1::action-push (:str "scaleMode") (:str "noScale"))
          (isa.avm1::action-set-member)
          (isa.avm1::action-push (:str "Stage"))
          (isa.avm1::action-get-variable)
          (isa.avm1::action-push (:str "scaleMode"))
          (isa.avm1::action-get-member)
          (isa.avm1::action-trace)
          ;; System.security.allowDomain("*") is a no-op call
          (isa.avm1::action-push (:str "*") (:i32 1) (:str "System"))
          (isa.avm1::action-get-variable)
          (isa.avm1::action-push (:str "security"))
          (isa.avm1::action-get-member)
          (isa.avm1::action-push (:str "allowDomain"))
          (isa.avm1::action-call-method)
          (isa.avm1::action-pop)
          ;; unescape("%41%20") is "A "
          (isa.avm1::action-push (:str "%41%20") (:i32 1) (:str "unescape"))
          (isa.avm1::action-call-function)
          (isa.avm1::action-trace)
          ;; new Object()
          (isa.avm1::action-push (:i32 0) (:str "Object"))
          (isa.avm1::action-new-object)
          (isa.avm1::action-trace)
          (isa.avm1::action-end))))))
;; Math methods on the host Math object
(eval-when (:compile-toplevel :load-toplevel :execute)
  (defparameter *avm1-math-swf-data*
    (isa.avm1:avm1-swf-bytes
      (isa.avm1:avm1-assemble
        '((isa.avm1::action-push (:f64 2.7d0) (:i32 1) (:str "Math"))
          (isa.avm1::action-get-variable)
          (isa.avm1::action-push (:str "floor"))
          (isa.avm1::action-call-method)
          (isa.avm1::action-trace)
          (isa.avm1::action-push (:f64 2.1d0) (:i32 1) (:str "Math"))
          (isa.avm1::action-get-variable)
          (isa.avm1::action-push (:str "ceil"))
          (isa.avm1::action-call-method)
          (isa.avm1::action-trace)
          (isa.avm1::action-push (:i32 -5) (:i32 1) (:str "Math"))
          (isa.avm1::action-get-variable)
          (isa.avm1::action-push (:str "abs"))
          (isa.avm1::action-call-method)
          (isa.avm1::action-trace)
          ;; Math.max(2, 7)
          (isa.avm1::action-push (:i32 2) (:i32 7) (:i32 2) (:str "Math"))
          (isa.avm1::action-get-variable)
          (isa.avm1::action-push (:str "max"))
          (isa.avm1::action-call-method)
          (isa.avm1::action-trace)
          (isa.avm1::action-end))))))
;; A missing method is named in the stop report
(eval-when (:compile-toplevel :load-toplevel :execute)
  (defparameter *avm1-miss-swf-data*
    (isa.avm1:avm1-swf-bytes
      (isa.avm1:avm1-assemble
        '((isa.avm1::action-push (:i32 0) (:str "Object"))
          (isa.avm1::action-get-variable)
          (isa.avm1::action-push (:str "missingThing"))
          (isa.avm1::action-call-method)
          (isa.avm1::action-end))))))
;; String and array methods, numeric keys and dotted variable paths
(eval-when (:compile-toplevel :load-toplevel :execute)
  (defparameter *avm1-str-swf-data*
    (isa.avm1:avm1-swf-bytes
      (isa.avm1:avm1-assemble
        '((isa.avm1::action-push (:str "world") (:i32 1) (:str "hello world") (:str "indexOf"))
          (isa.avm1::action-call-method)
          (isa.avm1::action-trace)
          (isa.avm1::action-push (:str "abc") (:str "length"))
          (isa.avm1::action-get-member)
          (isa.avm1::action-trace)
          (isa.avm1::action-push (:i32 0) (:str "hello") (:str "toUpperCase"))
          (isa.avm1::action-call-method)
          (isa.avm1::action-trace)
          ;; an array of 10, 20, 30 in register 1
          (isa.avm1::action-push (:i32 10) (:i32 20) (:i32 30) (:i32 3) (:str "Array"))
          (isa.avm1::action-new-object)
          (isa.avm1::action-store-register 1)
          (isa.avm1::action-pop)
          (isa.avm1::action-push (:reg 1) (:i32 1))
          (isa.avm1::action-get-member)
          (isa.avm1::action-trace)
          (isa.avm1::action-push (:reg 1) (:str "length"))
          (isa.avm1::action-get-member)
          (isa.avm1::action-trace)
          (isa.avm1::action-push (:i32 20) (:i32 1) (:reg 1) (:str "indexOf"))
          (isa.avm1::action-call-method)
          (isa.avm1::action-trace)
          (isa.avm1::action-push (:i32 40) (:i32 1) (:reg 1) (:str "push"))
          (isa.avm1::action-call-method)
          (isa.avm1::action-trace)
          (isa.avm1::action-push (:reg 1) (:i32 3))
          (isa.avm1::action-get-member)
          (isa.avm1::action-trace)
          ;; a dotted variable path resolves through _root
          (isa.avm1::action-push (:str "_root._url"))
          (isa.avm1::action-get-variable)
          (isa.avm1::action-trace)
          ;; SharedObject.getLocal("s").data.foo = 7
          (isa.avm1::action-push (:str "s") (:i32 1) (:str "SharedObject"))
          (isa.avm1::action-get-variable)
          (isa.avm1::action-push (:str "getLocal"))
          (isa.avm1::action-call-method)
          (isa.avm1::action-store-register 1)
          (isa.avm1::action-pop)
          (isa.avm1::action-push (:reg 1) (:str "data"))
          (isa.avm1::action-get-member)
          (isa.avm1::action-push (:str "foo") (:i32 7))
          (isa.avm1::action-set-member)
          (isa.avm1::action-push (:reg 1) (:str "data"))
          (isa.avm1::action-get-member)
          (isa.avm1::action-push (:str "foo"))
          (isa.avm1::action-get-member)
          (isa.avm1::action-trace)
          (isa.avm1::action-end))))))
;; A named sprite is a property of its parent clip
(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun an-u16 (v) (list (logand v #xFF) (logand (ash v -8) #xFF)))
  (defun an-u32 (v) (append (an-u16 (logand v #xFFFF)) (an-u16 (ash v -16))))
  (defun an-tag (code pay)
    (let ((n (length pay)))
      (if (< n #x3F)
          (append (an-u16 (logior (ash code 6) n)) pay)
          (append (an-u16 (logior (ash code 6) #x3F)) (an-u32 n) pay))))
  (defparameter *avm1-named-swf-data*
    (let* ((sprite (an-tag 39 (append (an-u16 2) (an-u16 1) (an-tag 1 nil) (an-tag 0 nil))))
           (place (an-tag 26 (append (list #x22) (an-u16 1) (an-u16 2)
                                     (list 107 105 100 0))))
           (acts (an-tag 12 (isa.avm1:avm1-assemble
                              '((isa.avm1::action-push (:str "kid"))
                                (isa.avm1::action-get-variable)
                                (isa.avm1::action-push (:str "_x"))
                                (isa.avm1::action-get-member)
                                (isa.avm1::action-trace)))))
           (body (append (list 0) (list 0 25) (an-u16 1) sprite place acts
                         (an-tag 1 nil) (an-tag 0 nil)))
           (flen (+ 8 (length body))))
      (append (list 70 87 83 8) (an-u32 flen) body))))
(defconstant +avm1-named-swf-size+ (length *avm1-named-swf-data*))
(defmacro define-avm1-named-swf ()
  `(progn
     (declaim (type (simple-array (unsigned-byte 8) (,+avm1-named-swf-size+)) *avm1-named-swf*))
     (defparameter *avm1-named-swf*
       (make-array ,+avm1-named-swf-size+ :element-type '(unsigned-byte 8)
                   :initial-contents ',*avm1-named-swf-data*))))
(define-avm1-named-swf)

(defconstant +avm1-str-swf-size+ (length *avm1-str-swf-data*))
(defmacro define-avm1-str-swf ()
  `(progn
     (declaim (type (simple-array (unsigned-byte 8) (,+avm1-str-swf-size+)) *avm1-str-swf*))
     (defparameter *avm1-str-swf*
       (make-array ,+avm1-str-swf-size+ :element-type '(unsigned-byte 8)
                   :initial-contents ',*avm1-str-swf-data*))))
(define-avm1-str-swf)

(defconstant +avm1-miss-swf-size+ (length *avm1-miss-swf-data*))
(defmacro define-avm1-miss-swf ()
  `(progn
     (declaim (type (simple-array (unsigned-byte 8) (,+avm1-miss-swf-size+)) *avm1-miss-swf*))
     (defparameter *avm1-miss-swf*
       (make-array ,+avm1-miss-swf-size+ :element-type '(unsigned-byte 8)
                   :initial-contents ',*avm1-miss-swf-data*))))
(define-avm1-miss-swf)

(defconstant +avm1-math-swf-size+ (length *avm1-math-swf-data*))
(defmacro define-avm1-math-swf ()
  `(progn
     (declaim (type (simple-array (unsigned-byte 8) (,+avm1-math-swf-size+)) *avm1-math-swf*))
     (defparameter *avm1-math-swf*
       (make-array ,+avm1-math-swf-size+ :element-type '(unsigned-byte 8)
                   :initial-contents ',*avm1-math-swf-data*))))
(define-avm1-math-swf)

(defconstant +avm1-glob-swf-size+ (length *avm1-glob-swf-data*))
(defmacro define-avm1-glob-swf ()
  `(progn
     (declaim (type (simple-array (unsigned-byte 8) (,+avm1-glob-swf-size+)) *avm1-glob-swf*))
     (defparameter *avm1-glob-swf*
       (make-array ,+avm1-glob-swf-size+ :element-type '(unsigned-byte 8)
                   :initial-contents ',*avm1-glob-swf-data*))))
(define-avm1-glob-swf)

(defconstant +avm1-swf-size+ (length *avm1-swf-data*))
(defmacro define-avm1-swf ()
  `(progn
     (declaim (type (simple-array (unsigned-byte 8) (,+avm1-swf-size+)) *avm1-swf*))
     (defparameter *avm1-swf*
       (make-array ,+avm1-swf-size+ :element-type '(unsigned-byte 8) :initial-contents ',*avm1-swf-data*))))
(define-avm1-swf)

(define-entry main "main" ()
  (put-table +rt-swf+ *avm1-swf* 0 +avm1-swf-size+)
  (when (and (= (rt-load +avm1-swf-size+) 1) (= (rt-start) 1))
    (rt-slice 100000))
  (rt-report)
  (put-table +rt-swf+ *avm1-glob-swf* 0 +avm1-glob-swf-size+)
  (when (and (= (rt-load +avm1-glob-swf-size+) 1) (= (rt-start) 1))
    (rt-slice 100000))
  (rt-report)
  (put-table +rt-swf+ *avm1-math-swf* 0 +avm1-math-swf-size+)
  (when (and (= (rt-load +avm1-math-swf-size+) 1) (= (rt-start) 1))
    (rt-slice 100000))
  (rt-report)
  (put-table +rt-swf+ *avm1-miss-swf* 0 +avm1-miss-swf-size+)
  (when (= (rt-load +avm1-miss-swf-size+) 1)
    (when (= (rt-start) 1) (rt-slice 100000))
    (rt-report))
  (put-table +rt-swf+ *avm1-str-swf* 0 +avm1-str-swf-size+)
  (when (and (= (rt-load +avm1-str-swf-size+) 1) (= (rt-start) 1))
    (rt-slice 100000))
  (rt-report)
  (put-table +rt-swf+ *avm1-named-swf* 0 +avm1-named-swf-size+)
  (when (and (= (rt-load +avm1-named-swf-size+) 1) (= (rt-start) 1))
    (rt-slice 100000))
  (rt-report))

#-ctil (main)
