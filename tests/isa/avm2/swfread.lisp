;;;; swfread.lisp - SWF container parser tests (src/lib/swf.lisp).
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :isa.avm2)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defparameter *test-swf-bytes*
    (avm2-swf-bytes
      (avm2-abc-bytes
        :strings '("hello")
        :methods (list '(:code ((returnvoid))))))))

(defconstant +swf-size+ (length *test-swf-bytes*))
(defmacro def-swf-arr ()
  `(progn
     (declaim (type (simple-array (unsigned-byte 8) (,+swf-size+)) *test-swf*))
     (defparameter *test-swf*
       (make-array ,+swf-size+ :element-type '(unsigned-byte 8) :initial-contents ',*test-swf-bytes*))))
(def-swf-arr)

;; A ZWS SWF of 35 bytes: 'ZWS', version 13, FileLength 17, CompressedLength 23,
;; LZMAProperties 5D 00 10 00 00 (lc=3, lp=0, pb=2, dictionary 4096), then a raw
;; LZMA1 stream. The body is 9 bytes: RECT 0, 12 fps, 1 frame, ShowFrame, End.
;; The stream is real xz output:
;;   xz --format=raw --lzma1=lc=3,lp=0,pb=2,dict=4096
(defconstant +zws-size+ 35)
(defmacro def-zws-arr ()
  `(progn
     (declaim (type (simple-array (unsigned-byte 8) (,+zws-size+)) *zws-swf*))
     (defparameter *zws-swf*
       (make-array ,+zws-size+ :element-type '(unsigned-byte 8)
                   :initial-contents '(90 87 83 13 17 0 0 0 23 0 0 0 93 0 16 0 0
                                       0 0 96 46 129 207 18 253 175 223 253
                                       199 255 255 226 51 128 0)))))
(def-zws-arr)

(defconstant +ea+ #x100000)
(defconstant +dst+ #x200000)
(defconstant +ix+ #x300000)

(defun try-swf (what sz room)
  (declare (type (unsigned-byte 32) sz room))
  (host-write-string what)
  (host-write-dec (swf-parse +ea+ sz +dst+ #x10000 +ix+ room))
  (host-newline)
  nil)

(defun main ()
  (put-table +ea+ *test-swf* 0 +swf-size+)
  (try-swf "parse: " +swf-size+ #x10000)
  (host-write-string "ver=") (host-write-udec (mem-read 32 (+ +ix+ swf-ix-ver)))
  (host-write-string " fps=") (host-write-udec (ash (mem-read 32 (+ +ix+ swf-ix-fps)) -8))
  (host-write-string " frames=") (host-write-udec (mem-read 32 (+ +ix+ swf-ix-frames)))
  (host-write-string " attrs=") (host-write-hex (mem-read 32 (+ +ix+ swf-ix-attrs)) 2)
  (host-write-string " abc-cnt=") (host-write-udec (mem-read 32 (+ +ix+ swf-ix-abc-cnt)))
  (host-write-string " tags=") (host-write-udec (mem-read 32 (+ +ix+ swf-ix-ntags)))
  (host-newline)
  (try-swf "short: " 4 #x10000)
  (try-swf "no room: " +swf-size+ 16)
  (put-table +ea+ *zws-swf* 0 +zws-size+)
  (try-swf "zws: " +zws-size+ #x10000)
  (host-write-string "zws-comp=") (host-write-udec (mem-read 32 (+ +ix+ swf-ix-comp)))
  (host-write-string " zws-blen=") (host-write-udec (mem-read 32 (+ +ix+ swf-ix-blen)))
  (host-write-string " zws-frames=") (host-write-udec (mem-read 32 (+ +ix+ swf-ix-frames)))
  (host-write-string " zws-tags=") (host-write-udec (mem-read 32 (+ +ix+ swf-ix-ntags)))
  (host-newline)
  (mem-write 8 +ea+ 66) ; 'B' -> bad magic
  (try-swf "bad: " +zws-size+ #x10000)
  0)
