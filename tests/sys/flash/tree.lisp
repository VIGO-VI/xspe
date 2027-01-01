;;;; tree.lisp - the AVM2 display tree, curved shapes, scaled lines and static text (src/sys/flash).
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :sys.flash)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun tt-u16 (v) (list (logand v 255) (logand (ash v -8) 255)))
  (defun tt-tag (code body)
    (append (tt-u16 (logior (ash code 6) 63)) (tt-u16 (length body)) (tt-u16 (ash (length body) -16)) body))
  (defun tt-pack (&rest fields)
    "the (WIDTH VALUE) FIELDS as bytes, MSB first"
    (let* ((bits (loop for (n v) in fields
                       append (loop for i from (- n 1) downto 0 collect (ldb (byte 1 i) v))))
           (all (append bits (make-list (mod (- (length bits)) 8) :initial-element 0))))
      (loop for r on all by (lambda (l) (nthcdr 8 l))
            collect (loop for b in r for j from 7 downto 0 sum (ash b j)))))
  (defun tt-place (depth char name x y)
    "a PlaceObject2 tag: CHAR at (X, Y) twips"
    (tt-tag 26 (append (list (if name #x26 #x06) depth 0) (tt-u16 char)
                       (tt-pack '(1 0) '(1 0) '(5 14) (list 14 x) (list 14 y))
                       (when name (append (map 'list #'char-code name) '(0))))))
  (defun tt-square (id size r g b)
    "a DefineShape tag: a square of SIZE twips"
    (tt-tag 2 (append (tt-u16 id) (tt-pack '(5 16) '(16 0) (list 16 size) '(16 0) (list 16 size))
                      (list 1 0 r g b 0)
                      (apply #'tt-pack '(4 1) '(4 0) '(1 0) '(5 #x05) '(5 1) '(1 0) '(1 0) '(1 1)
                             (append (loop for (dx dy) in (list (list size 0) (list 0 size)
                                                                (list (- size) 0) (list 0 (- size)))
                                           append (list '(2 3) '(4 14) '(1 1) (list 16 dx) (list 16 dy)))
                                     '((6 0)))))))
  ;; three straight sides of 1000 twips and a curve that bows out by 250: a control point 500 to
  ;; the left, then an anchor 500 below and to the right of that control point
  (defparameter *tt-curve*
    (tt-tag 2 (append (tt-u16 1) (tt-pack '(5 16) '(16 500) '(16 2000) '(16 0) '(16 1000))
                      '(1 0 255 0 0 0)
                      (tt-pack '(4 1) '(4 0) '(1 0) '(5 #x05) '(5 12) '(12 1000) '(12 0) '(1 1)
                               '(2 3) '(4 10) '(1 1) '(12 1000) '(12 0)
                               '(2 3) '(4 10) '(1 1) '(12 0) '(12 1000)
                               '(2 3) '(4 10) '(1 1) '(12 -1000) '(12 0)
                               '(2 2) '(4 10) '(12 -500) '(12 -500) '(12 500) '(12 -500)
                               '(6 0)))))
  ;; a line 200 twips wide, 1000 long, in a sprite that is shown at a tenth of its size
  (defparameter *tt-line*
    (tt-tag 2 (append (tt-u16 2) (tt-pack '(5 16) '(16 0) '(16 10000) '(16 0) '(16 200))
                      '(0 1) (tt-u16 2000) '(0 0 255)
                      (tt-pack '(4 0) '(4 1) '(1 0) '(5 #x09) '(5 1) '(1 0) '(1 0) '(1 1)
                               '(2 3) '(4 14) '(1 1) '(16 10000) '(16 0) '(6 0)))))
  ;; a DefineFont3 whose one glyph is a square of half the em: 512 units of 20 parts
  (defparameter *tt-font*
    (let ((glyph (tt-pack '(4 1) '(4 0) '(1 0) '(5 #x05) '(5 1) '(1 0) '(1 0) '(1 1)
                          '(2 3) '(4 14) '(1 1) '(16 10240) '(16 0) '(2 3) '(4 14) '(1 1) '(16 0) '(16 10240)
                          '(2 3) '(4 14) '(1 1) '(16 -10240) '(16 0) '(2 3) '(4 14) '(1 1) '(16 0) '(16 -10240)
                          '(6 0))))
      (tt-tag 75 (append (tt-u16 3) '(4 0 0) (tt-u16 1) (tt-u16 4) (tt-u16 (+ 4 (length glyph)))
                         glyph (tt-u16 65)))))
  ;; two records, each with an X and a Y of its own: the pen goes there and does not add
  (defparameter *tt-text*
    (tt-tag 11 (append (tt-u16 4) '(0 0) '(8 8)
                       '(#x8F) (tt-u16 3) '(0 255 0) (tt-u16 200) (tt-u16 400) (tt-u16 1000) '(1 0 0)
                       '(#x83) (tt-u16 1600) (tt-u16 200) '(1 0 0) '(0))))
  (defun tt-swf (frames &rest tags)
    "an AVM1 movie of 100 x 100 pixels"
    (let ((body (append (tt-pack '(5 16) '(16 0) '(16 2000) '(16 0) '(16 2000)) '(0 25) (tt-u16 frames)
                        (loop for x in tags append x) (tt-tag 1 nil) (tt-u16 0))))
      (append '(70 87 83 8) (tt-u16 (+ 8 (length body))) '(0 0) body)))

  (defparameter *tt-curve-bytes* (tt-swf 1 *tt-curve* (tt-place 1 1 nil 0 0)))
  (defparameter *tt-line-bytes*
    (tt-swf 1 *tt-line*
            (tt-tag 26 (append '(6 1 0) (tt-u16 2)
                               (tt-pack '(1 1) '(5 17) '(17 6554) '(17 6554) '(1 0) '(5 12) '(12 400) '(12 1000))))))
  ;; a bitmap of 3 x 2 indices: the palette comes first, and the index 7 is past its three colours.
  ;; python3: zlib.compress(palette + rows, 9)
  (defun tt-indexed (tag id zlib)
    (tt-tag tag (append (tt-u16 id) '(3) (tt-u16 3) (tt-u16 2) '(2) zlib)))
  (defparameter *tt-index-rgb* '(120 218 251 207 192 192 240 31 140 25 153 24 152 216 25 24 0 39 26 3 10))
  (defparameter *tt-index-bytes*
    (tt-swf 1
            (tt-indexed 20 5 *tt-index-rgb*)
            ;; R G B A, the colour premultiplied
            (tt-indexed 36 6 '(120 218 251 207 192 240 159 193 129 161 1 72 253 103 96 100 98 96 98 103 96 0 0 66 76 4 201))
            (tt-place 1 5 nil 0 0)))
  ;; 8 x 8 pixels of grey 200, made with cjpeg -grayscale -optimize -quality 100: the tables, and the image
  (defparameter *tt-jpeg-tables*
    `(255 216 255 219 0 67 0 ,@(loop repeat 64 collect 1) 255 196 0 20 0 1 ,@(loop repeat 15 collect 0) 10
      255 196 0 20 16 1 ,@(loop repeat 15 collect 0) 0 255 217))
  (defparameter *tt-jpeg-image*
    '(255 216 255 192 0 11 8 0 8 0 8 1 1 17 0 255 218 0 8 1 1 0 0 63 0 72 15 255 217))
  (defparameter *tt-jpeg-whole* (append (butlast *tt-jpeg-tables* 2) (cddr *tt-jpeg-image*)))
  (defparameter *tt-jpeg-bytes*
    (tt-swf 1
            (tt-tag 8 *tt-jpeg-tables*)
            (tt-tag 6 (append (tt-u16 7) *tt-jpeg-image*))
            ;; python3: zlib.compress(32 * [255] + 16 * [100] + 16 * [0], 9) is the alpha
            (tt-tag 35 (append (tt-u16 8) (tt-u16 (length *tt-jpeg-whole*)) '(0 0) *tt-jpeg-whole*
                               '(120 218 251 255 31 63 72 65 3 12 104 0 0 163 170 38 33)))
            (tt-place 1 7 nil 0 0) (tt-place 2 8 nil 400 0)))
  (defparameter *tt-clone-bytes*
    ;; a clip turned by a half circle, from pixel 20 to 30, and a script that copies it to pixel 60 to 70
    (tt-swf 1 (tt-square 10 200 0 0 255)
            (tt-tag 39 (append (tt-u16 11) (tt-u16 1) (tt-place 1 10 nil 0 0) (tt-tag 1 nil) (tt-u16 0)))
            (tt-tag 26 (append (list #x26 1 0) (tt-u16 11)
                               (tt-pack '(1 1) '(5 18) '(18 -65536) '(18 -65536) '(1 0) '(5 12) '(12 600) '(12 200))
                               '(99 0)))
            (tt-tag 12 (isa.avm1:avm1-assemble
                         '((isa.avm1::action-push (:i32 5) (:str "d") (:i32 2) (:str "c"))
                           (isa.avm1::action-get-variable)
                           (isa.avm1::action-push (:str "duplicateMovieClip"))
                           (isa.avm1::action-call-method) (isa.avm1::action-pop)
                           (isa.avm1::action-push (:str "d"))
                           (isa.avm1::action-get-variable)
                           (isa.avm1::action-push (:str "_x") (:i32 70))
                           (isa.avm1::action-set-member))))))
  (defparameter *tt-text-bytes* (tt-swf 1 *tt-font* *tt-text* (tt-place 1 4 nil 0 0)))

  ;; ---- a document whose timeline has a named clip, button and text, and a library sprite ------
  (defparameter *tt-names*
    '("trace" "Main" "MovieClip" "Hero" "clip" "btn" "txt" "text" "numChildren" "getChildAt" "removeChild"
      "addChild" "x" "width" "graphics" "moveTo" "lineTo" "lineStyle" "next" "addEventListener" "seen"
      "parent" "getChildIndex" "contains" "htmlText" "Sprite" "endFill"))
  (defparameter *tt-strings* (append *tt-names* '("addedToStage" "<p>a<b>b</b></p>")))
  (defun tt-s (s) (+ 1 (position s *tt-strings* :test #'equal)))
  (defun tt-show (&rest code) `((findpropstrict ,(tt-s "trace")) ,@code (callpropvoid ,(tt-s "trace") 1)))
  (defun tt-get (&rest path) `((getlocal_0) ,@(loop for p in path collect (list 'getproperty (tt-s p)))))
  (defparameter *tt-main*
    `((getlocal_0) (pushscope) (getlocal_0) (constructsuper 0)
      ;; the objects of the timeline, in depth order
      ,@(tt-show '(getlocal_0) (list 'getproperty (tt-s "numChildren")))
      ,@(tt-show '(getlocal_0) '(pushbyte 0) (list 'callproperty (tt-s "getChildAt") 1))
      ,@(apply #'tt-show (tt-get "btn"))
      ,@(apply #'tt-show (tt-get "txt" "text"))
      ,@(apply #'tt-show (tt-get "clip" "width"))
      ;; a clip whose name is that of a list link leaves the list whole
      ,@(apply #'tt-show (tt-get "next" "x"))
      ;; markup makes the plain text
      ,@(tt-get "txt") (pushstring ,(tt-s "<p>a<b>b</b></p>")) (setproperty ,(tt-s "htmlText"))
      ,@(apply #'tt-show (tt-get "txt" "text"))
      ;; a line has no fill, and the width ends
      ,@(tt-get "clip" "graphics") (pushbyte 1) (callpropvoid ,(tt-s "lineStyle") 1)
      ,@(tt-get "clip" "graphics") (pushbyte 3) (pushbyte 3) (callpropvoid ,(tt-s "moveTo") 2)
      ,@(tt-get "clip" "graphics") (pushbyte 5) (pushbyte 5) (callpropvoid ,(tt-s "lineTo") 2)
      ,@(apply #'tt-show (tt-get "clip" "width"))
      ;; a width sets the scale
      ,@(tt-get "clip") (pushbyte 40) (setproperty ,(tt-s "width"))
      ,@(apply #'tt-show (tt-get "clip" "width"))
      ;; a removed clip is no child, and its name stays
      (getlocal_0) ,@(tt-get "clip") (callpropvoid ,(tt-s "removeChild") 1)
      ,@(apply #'tt-show (tt-get "clip" "parent"))
      ,@(tt-show '(getlocal_0) (list 'getproperty (tt-s "numChildren")))
      ;; a library sprite of a script, and its event
      (findpropstrict ,(tt-s "Hero")) (constructprop ,(tt-s "Hero") 0) (setlocal_1)
      (getlocal_1) (pushbyte 60) (setproperty ,(tt-s "x"))
      (getlocal_1) (pushstring ,(tt-s "addedToStage")) (getlocal_0) (getproperty ,(tt-s "seen"))
      (callpropvoid ,(tt-s "addEventListener") 2)
      (getlocal_0) (getlocal_1) (callpropvoid ,(tt-s "addChild") 1)
      ,@(tt-show '(getlocal_1) (list 'getproperty (tt-s "width")))
      ,@(tt-show '(getlocal_0) '(getlocal_1) (list 'callproperty (tt-s "getChildIndex") 1))
      (returnvoid)))
  (defparameter *tt-tree-bytes*
    (isa.avm2:avm2-swf-bytes
      (api-abc-bytes
        :strings *tt-strings* :namespaces '((22 1))
        :multinames (loop for i from 1 to (length *tt-names*) collect (list 7 1 i))
        :methods (list '(:nparams 0 :locals 1 :maxstack 1 :code ((returnvoid)))
                       (list :nparams 0 :locals 3 :maxstack 6 :code *tt-main*)
                       '(:nparams 0 :locals 1 :maxstack 2
                         :code ((getlocal_0) (pushscope) (getlocal_0) (constructsuper 0) (returnvoid)))
                       (list :nparams 1 :locals 2 :maxstack 3
                             :code `((getlocal_0) (pushscope) ,@(tt-show (list 'pushstring (tt-s "addedToStage")))
                                     (returnvoid))))
        :classes (list (list :name (tt-s "Main") :super (tt-s "MovieClip") :init 1
                             :itraits (list (list :method (tt-s "seen") 3)))
                       (list :name (tt-s "Hero") :super (tt-s "Sprite") :init 2))
        :scripts (list '(:init 0 :straits ((:class 2 0) (:class 4 1)))))
      :symbols '((0 "Main") (12 "Hero"))
      :extra-tags
      (list (tt-square 10 200 0 0 255) (tt-square 11 400 0 255 0)
            ;; the clip and the library sprite
            (tt-tag 39 (append (tt-u16 12) (tt-u16 1) (tt-place 1 11 nil 0 0) (tt-tag 1 nil) (tt-u16 0)))
            (tt-tag 39 (append (tt-u16 13) (tt-u16 1) (tt-place 1 10 nil 0 0) (tt-tag 1 nil) (tt-u16 0)))
            ;; a button with one record for all its states
            (tt-tag 34 (append (tt-u16 14) '(0) (tt-u16 0) '(15) (tt-u16 10) (tt-u16 1) '(0 0) '(0)))
            ;; a text field with the initial text hi
            (tt-tag 37 (append (tt-u16 15) (tt-pack '(5 16) '(16 0) '(16 800) '(16 0) '(16 400))
                               '(#x80 #x00) '(0) '(104 105 0)))
            (tt-place 1 10 nil 0 0) (tt-place 2 13 "clip" 400 0) (tt-place 3 14 "btn" 800 0)
            (tt-place 4 15 "txt" 0 1200) (tt-place 5 13 "next" 1200 400))))
  ;; a DefineMorphShape: (0,0)-(400,400) red at ratio 0 to (0,0)-(800,800) blue at ratio 65535,
  ;; placed at three depths with ratio 0, 32768 and 65535
  (defun tt-morph-edges (w h end-p)
    (apply #'tt-pack
           (if end-p '(4 0) '(4 1)) '(4 0)
           '(1 0) (if end-p '(5 #x01) '(5 #x05)) '(5 1) '(1 0) '(1 0)
           (append (unless end-p '((1 1)))
                   (loop for (dx dy) in (list (list w 0) (list 0 h) (list (- w) 0) (list 0 (- h)))
                         append (list '(2 3) '(4 14) '(1 1) (list 16 dx) (list 16 dy)))
                   '((6 0)))))
  (defun tt-place-ratio (depth char x y ratio)
    (tt-tag 26 (append (list #x16 depth 0) (tt-u16 char)
                       (tt-pack '(1 0) '(1 0) '(5 14) (list 14 x) (list 14 y))
                       (tt-u16 ratio))))
  (defparameter *tt-morph-bytes*
    (let* ((se (tt-morph-edges 400 400 nil))
           (ee (tt-morph-edges 800 800 t))
           (body (append (list 1 0 255 0 0 255 0 0 255 255 0) se))
           (off (length body))
           (payload (append (tt-u16 1)
                            (tt-pack '(5 16) '(16 0) '(16 400) '(16 0) '(16 400))
                            (tt-pack '(5 16) '(16 0) '(16 800) '(16 0) '(16 800))
                            (list (logand off 255) (logand (ash off -8) 255)
                                  (logand (ash off -16) 255) (logand (ash off -24) 255))
                            body ee)))
      (tt-swf 1
              (tt-tag 46 payload)
              (tt-place-ratio 1 1 0 0 0)
              (tt-place-ratio 2 1 600 0 32768)
              (tt-place-ratio 3 1 1200 0 65535))))
  ;; a DefineSprite (39) containing a DoAction (12) tag with ActionStop (0x07) and End (0x00)
  (defparameter *tt-sprite-action-bytes*
    (tt-swf 1
            (tt-tag 39 (append (tt-u16 1) (tt-u16 1)
                               (tt-tag 12 '(#x07 #x00))
                               (tt-tag 1 nil)
                               (tt-u16 0)))
            (tt-place 1 1 nil 0 0)))
  ;; a DefineVideoStream (60) with codec 4 (VP6) and two VideoFrame (61) tags
  (defparameter *tt-video-bytes*
    (tt-swf 1
            (tt-tag 60 (append (tt-u16 1) (tt-u16 2) (tt-u16 32) (tt-u16 24) '(0 4)))
            (tt-tag 61 (append (tt-u16 1) (tt-u16 0) '(1 2 3 4)))
            (tt-tag 61 (append (tt-u16 1) (tt-u16 1) '(5 6 7 8)))
            (tt-place 1 1 nil 0 0)))
  (defmacro tt-tables (&rest names)
    `(progn ,@(loop for (var bytes) in names
                    collect `(defparameter ,var
                               (make-array (length ,bytes) :element-type '(unsigned-byte 8)
                                           :initial-contents ,bytes))))))

(defconstant +tt-curve-size+ (length *tt-curve-bytes*))
(defconstant +tt-line-size+ (length *tt-line-bytes*))
(defconstant +tt-clone-size+ (length *tt-clone-bytes*))
(defconstant +tt-index-size+ (length *tt-index-bytes*))
(defconstant +tt-jpeg-size+ (length *tt-jpeg-bytes*))
(defconstant +tt-text-size+ (length *tt-text-bytes*))
(defconstant +tt-morph-size+ (length *tt-morph-bytes*))
(defconstant +tt-sprite-action-size+ (length *tt-sprite-action-bytes*))
(defconstant +tt-video-size+ (length *tt-video-bytes*))
(defconstant +tt-tree-size+ (length *tt-tree-bytes*))
(tt-tables (*tt-index-swf* *tt-index-bytes*) (*tt-jpeg-swf* *tt-jpeg-bytes*) (*tt-clone-swf* *tt-clone-bytes*) (*tt-curve-swf* *tt-curve-bytes*) (*tt-line-swf* *tt-line-bytes*)
           (*tt-text-swf* *tt-text-bytes*) (*tt-morph-swf* *tt-morph-bytes*) (*tt-sprite-action-swf* *tt-sprite-action-bytes*) (*tt-video-swf* *tt-video-bytes*) (*tt-tree-swf* *tt-tree-bytes*))

(defun tt-px (x y)
  (declare (type u32 x y))
  (host-write-string " ") (host-write-hex (mem-read 32 (+ *fb-ea* (* 4 (+ (* y *fb-w*) x)))) 8))

(defun tt-count (color)
  (declare (type u32 color))
  (let ((n 0))
    (declare (type u32 n))
    (dotimes (i (* *fb-w* *fb-h*))
      (when (= (mem-read 32 (+ *fb-ea* (* i 4))) color) (setq n (+ n 1))))
    (host-write-string " ") (host-write-udec n)))

(defun tt-pic (id)
  "the six pixels of the indexed bitmap ID"
  (declare (type u32 id))
  (let ((pic (bitmap-decode (dict-find id))))
    (declare (type u32 pic))
    (host-write-string "indexed")
    (when (/= pic 0)
      (dotimes (i 6) (host-write-string " ") (host-write-hex (mem-read 32 (+ pic (* 4 i))) 8)))
    (host-newline)))

(defun tree-main ()
  (put-table +rt-swf+ *tt-index-swf* 0 +tt-index-size+)
  (when (= (rt-load +tt-index-size+) 1)
    (rt-start) (rt-slice 1000)
    (tt-pic 5) (tt-pic 6))
;; a JPEG whose tables are a tag of their own, and one with an alpha channel
  (put-table +rt-swf+ *tt-jpeg-swf* 0 +tt-jpeg-size+)
  (when (= (rt-load +tt-jpeg-size+) 1)
    (rt-start) (rt-slice 1000)
    (let ((pic (bitmap-decode (dict-find 8))))
      (declare (type u32 pic))
      (host-write-string "alpha")
      (when (/= pic 0)
        (dotimes (i 4) (host-write-string " ") (host-write-hex (mem-read 32 (+ pic (* 64 i))) 8)))
      (host-newline))
    (when (= (fb-alloc 100 100) 1)
      (movie-render)
      (host-write-string "jpeg") (tt-px 3 3) (tt-px 23 3) (tt-px 23 7) (host-newline)))
  ;; the curve bows out to pixel 37.5 at its middle row, and its last row is as wide as its first
  (put-table +rt-swf+ *tt-curve-swf* 0 +tt-curve-size+)
  (when (= (rt-load +tt-curve-size+) 1)
    (rt-start) (rt-slice 1000)
    (when (= (fb-alloc 110 60) 1)
      (movie-render)
      (host-write-string "curve") (tt-px 39 25) (tt-px 36 25) (tt-px 48 1) (tt-px 48 48) (tt-count #xFFFF0000)
      (host-newline)))
  ;; 2000 twips at a tenth are 10 pixels
  (put-table +rt-swf+ *tt-line-swf* 0 +tt-line-size+)
  (when (= (rt-load +tt-line-size+) 1)
    (rt-start) (rt-slice 1000)
    (when (= (fb-alloc 100 100) 1)
      (movie-render)
      (host-write-string "line") (tt-px 40 46) (tt-px 40 53) (tt-px 40 43) (tt-px 40 56) (host-newline)))
  ;; a glyph of 25 pixels at (10, 20), and one at (80, 10)
  (put-table +rt-swf+ *tt-text-swf* 0 +tt-text-size+)
  (when (= (rt-load +tt-text-size+) 1)
    (rt-start) (rt-slice 1000)
    (when (= (fb-alloc 110 60) 1)
      (movie-render)
      (host-write-string "text") (tt-px 11 21) (tt-px 34 44) (tt-px 36 44) (tt-px 81 11) (tt-count #xFF00FF00)
      (host-newline)))
  ;; the copy of a clip with negative scales has them too
  (put-table +rt-swf+ *tt-clone-swf* 0 +tt-clone-size+)
  (when (= (rt-load +tt-clone-size+) 1)
    (rt-start) (rt-slice 1000)
    (when (= (fb-alloc 100 100) 1)
      (movie-render)
      (host-write-string "clone") (tt-px 25 5) (tt-px 35 5) (tt-px 65 5) (tt-px 75 5) (host-newline)))
  (put-table +rt-swf+ *tt-tree-swf* 0 +tt-tree-size+)
  (when (= (rt-load +tt-tree-size+) 1)
    (when (= (rt-start) 1) (rt-slice 1000000))
    (rt-report)
    (when (= (fb-alloc 100 100) 1)
      (hle-avm2-render)
      ;; the shape, the place of the removed clip, the button, and the library sprite
      (host-write-string "tree") (tt-px 5 5) (tt-px 25 5) (tt-px 45 5) (tt-px 65 15) (tt-px 65 25) (host-newline)))
  ;; DefineMorphShape at ratio 0 (20x20 red at x=0), 32768 (30x30 purple at x=30), 65535 (40x40 blue at x=60)
  (put-table +rt-swf+ *tt-morph-swf* 0 +tt-morph-size+)
  (when (= (rt-load +tt-morph-size+) 1)
    (rt-start) (rt-slice 1000)
    (when (= (fb-alloc 100 100) 1)
      (movie-render)
      (host-write-string "morph") (tt-px 5 5) (tt-px 25 5) (tt-px 35 5) (tt-px 55 25) (tt-px 65 5) (tt-px 95 35)
      (host-newline)))
  ;; DefineSprite containing a DoAction must be counted in swf-ix-avm1-cnt
  (put-table +rt-swf+ *tt-sprite-action-swf* 0 +tt-sprite-action-size+)
  (when (= (rt-load +tt-sprite-action-size+) 1)
    (host-write-string "sprite-avm1 ")
    (host-write-udec (mem-read 32 (+ +rt-swfix+ swf-ix-avm1-cnt)))
    (host-write-string " ")
    (host-write-udec (hle-swf-avm1-swf-p +rt-swfix+))
    (host-newline))
  ;; DefineVideoStream (60) + VideoFrame (61): indexed and named once on draw
  (put-table +rt-swf+ *tt-video-swf* 0 +tt-video-size+)
  (when (= (rt-load +tt-video-size+) 1)
    (rt-start) (rt-slice 1000)
    (let ((s (dict-find 1)))
      (declare (type u32 s))
      (host-write-string "video ")
      (host-write-udec (video-codec s))
      (host-write-string " ")
      (host-write-udec (video-frame-count s))
      (host-newline))
    (when (= (fb-alloc 100 100) 1)
      (movie-render)
      (movie-render))))
