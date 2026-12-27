;;;; heap.lisp - a script that makes more garbage than the heap has room, and what must outlive it.
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :sys.flash)

(eval-when (:compile-toplevel :load-toplevel :execute)
  ;; 40 pictures of 16 MB: more than the whole heap (+RT-HEAP+ to +RT-HEAP-END+)
  (defparameter *hp-garbage* (loop repeat 40 collect '(:let 2 (:new "BitmapData" 2000 2000 :null 77))))
  (defparameter *hp-bytes*
    (ft-movie
      `(;; one object in a register, and others that only a property, an array or a name reaches
        (:let 1 (:new "ByteArray")) (:call (:var 1) "writeUTFBytes" "register") (:set (:var 1) "position" 0)
        (:let 3 (:new "Object")) (:set (:var 3) "deep" (:array 5 (:array "in" "array")))
        (:set :this "kept" (:var 3)) (:let 3 :null)
        (:call :this "addChild" (:new "Sprite"))
        (:set (:call :this "getChildAt" 0) "name" (:call "chi" "concat" "ld"))
        ;; garbage of the script itself
        ,@*hp-garbage*
        (:show (:call (:var 2) "getPixel" 1999 1999))
        (:show (:call (:var 1) "readUTFBytes" 8) (:get :this "kept" "deep")
               (:get (:call :this "getChildAt" 0) "name"))
        ;; garbage of a listener, while the native that calls it holds the event
        (:call :this "addEventListener" "x" (:get :this "run"))
        (:call :this "dispatchEvent" (:new "Event" (:call "" "concat" "x")))
        (:show (:get :this "kept" "deep") (:get :this "numChildren")))
      '((0 "Main")) nil nil :params 1
      :run `(,@*hp-garbage* (:show (:call (:var 2) "getPixel" 1999 1999)) (:show (:get (:var 1) "type") (:get :this "kept" "deep"))))))

(defconstant +hp-size+ (length *hp-bytes*))
(tt-tables (*hp-swf* *hp-bytes*))

(define-entry main "main" ()
  (put-table +rt-swf+ *hp-swf* 0 +hp-size+)
  (when (= (rt-load +hp-size+) 1)
    (when (= (rt-start) 1) (dotimes (i 8) (rt-slice 1000000)))
    (rt-report)
    (host-write-string "collected ") (host-write-udec (if (> lib:*gch-runs* 0) 1 0)) (host-newline)))
