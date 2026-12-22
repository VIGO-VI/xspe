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
  (rt-report))

#-ctil (main)
