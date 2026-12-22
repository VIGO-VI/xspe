;;;; display.lisp - the SWF display list and timeline (src/sys/flash/movie.lisp).
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :sys.flash)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun tsw-u16 (v) (list (logand v #xFF) (logand (ash v -8) #xFF)))
  (defun tsw-u32 (v) (append (tsw-u16 (logand v #xFFFF)) (tsw-u16 (ash v -16))))
  (defun tsw-tag (code payload)
    (append (tsw-u16 (logior (ash code 6) (length payload))) payload))
  ;; frame 1 places shape 1 at depth 1 and sprite 2 at depth 2, frame 2 removes both
  (defparameter *display-swf-bytes*
    (let* ((shape (tsw-tag 2 (append (tsw-u16 1) (list 0 0))))
           (place1 (tsw-tag 26 (list 2 1 0 1 0)))
           (sprite (tsw-tag 39 (append (tsw-u16 2) (tsw-u16 1)
                                      (tsw-tag 26 (list 2 1 0 1 0))
                                      (tsw-tag 1 nil)
                                      (tsw-tag 0 nil))))
           (place2 (tsw-tag 26 (list 2 2 0 2 0)))
           (show (tsw-tag 1 nil))
           (remove1 (tsw-tag 28 (tsw-u16 1)))
           (remove2 (tsw-tag 28 (tsw-u16 2)))
           (tags (append shape place1 sprite place2 show remove1 remove2 show (tsw-tag 0 nil)))
           (body (append (list 0) (tsw-u16 0) (tsw-u16 2) tags))
           (flen (+ 8 (length body))))
      (append (list 70 87 83 9) (tsw-u32 flen) body))))

(defconstant +display-swf-size+ (length *display-swf-bytes*))

(defmacro def-display-arr ()
  `(progn
     (declaim (type (simple-array (unsigned-byte 8) (,+display-swf-size+)) *display-swf*))
     (defparameter *display-swf*
       (make-array ,+display-swf-size+ :element-type '(unsigned-byte 8)
                   :initial-contents ',*display-swf-bytes*))))
(def-display-arr)

(defun dump-dl (mid)
  (host-write-string "movie ") (host-write-udec mid)
  (host-write-string " frame ") (host-write-udec (aref *mv-frame* mid))
  (host-write-string " entries ") (host-write-udec (aref *mv-count* mid))
  (host-newline)
  (let ((n (aref *mv-count* mid))
        (base (dl-base mid)))
    (declare (type u16 n) (type u32 base))
    (dotimes (i n)
      (host-write-string "  depth ")
      (host-write-udec (aref *dl* (+ base (* i +dl-size+) +dl-depth+)))
      (host-write-string " char ")
      (host-write-udec (aref *dl* (+ base (* i +dl-size+) +dl-char+)))
      (host-write-string " child ")
      (host-write-udec (aref *dl* (+ base (* i +dl-size+) +dl-child+)))
      (host-newline))))

(define-entry main "main" ()
  (put-table +rt-swf+ *display-swf* 0 +display-swf-size+)
  (host-write-dec (swf-parse +rt-swf+ +display-swf-size+ +rt-body+ +rt-body-room+
                             +rt-swfix+ +rt-swfix-room+))
  (host-newline)
  (movie-reset)
  (host-write-string "chars ") (host-write-udec *ch-count*) (host-newline)
  (dump-dl 0)
  (movie-run)
  (dump-dl 0)
  (dump-dl 1)
  (movie-run)
  (dump-dl 0)
  (dump-dl 1))

#-ctil (main)
