;;;; goto.lisp - ActionGotoFrame reads its frame number little-endian.
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :sys.flash)

;; Frame 1 jumps to frame 256, which clamps to the last frame (3). A big-endian
;; read of the operand gives 1 instead, so the movie would land on frame 2.
(eval-when (:compile-toplevel :load-toplevel :execute)
  (defparameter *goto-swf-data*
    (isa.avm1:avm1-swf-bytes
      (isa.avm1:avm1-assemble
        '((isa.avm1::action-goto-frame 256)
          (isa.avm1::action-play)))
      :frame-actions (list
                      (isa.avm1:avm1-assemble
                        '((isa.avm1::action-push (:str "frame 2"))
                          (isa.avm1::action-trace)
                          (isa.avm1::action-stop)))
                      (isa.avm1:avm1-assemble
                        '((isa.avm1::action-push (:str "frame 3"))
                          (isa.avm1::action-trace)
                          (isa.avm1::action-stop)))))))

(defconstant +goto-swf-size+ (length *goto-swf-data*))
(defmacro define-goto-swf ()
  `(progn
     (declaim (type (simple-array (unsigned-byte 8) (,+goto-swf-size+)) *goto-swf*))
     (defparameter *goto-swf*
       (make-array ,+goto-swf-size+ :element-type '(unsigned-byte 8) :initial-contents ',*goto-swf-data*))))
(define-goto-swf)

(define-entry main "main" ()
  (put-table +rt-swf+ *goto-swf* 0 +goto-swf-size+)
  (when (and (= (rt-load +goto-swf-size+) 1) (= (rt-start) 1))
    (rt-slice 100000))
  (rt-report))

#-ctil (main)
