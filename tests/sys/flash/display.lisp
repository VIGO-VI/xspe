;;;; display.lisp - the SWF display list, timeline and shape rasterizer (src/sys/flash).
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :sys.flash)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun tsw-u16 (v) (list (logand v #xFF) (logand (ash v -8) #xFF)))
  (defun tsw-u32 (v) (append (tsw-u16 (logand v #xFFFF)) (tsw-u16 (ash v -16))))
  (defun tsw-tag (code payload)
    (let ((n (length payload)))
      (if (< n #x3F)
          (append (tsw-u16 (logior (ash code 6) n)) payload)
          (append (tsw-u16 (logior (ash code 6) #x3F)) (tsw-u32 n) payload))))
  ;; bits are a list, MSB first; fields are packed as the SWF packs them
  (defun tsw-bits (bits n v)
    (append bits (loop for i from (- n 1) downto 0 collect (ldb (byte 1 i) v))))
  (defun tsw-bytes (bits)
    (let* ((pad (mod (- 8 (mod (length bits) 8)) 8))
           (all (append bits (make-list pad :initial-element 0))))
      (loop for i from 0 below (length all) by 8
            collect (loop for j from 0 below 8
                          for b in (subseq all i (+ i 8))
                          sum (ash b (- 7 j))))))
  (defun tsw-rect (xmin xmax ymin ymax)
    (let ((vals (list xmin xmax ymin ymax))
          (nbits 1))
      (loop while (loop for v in vals
                        thereis (or (< v (- (ash 1 (- nbits 1))))
                                    (> v (1- (ash 1 (- nbits 1))))))
            do (incf nbits))
      (let ((bits (tsw-bits '() 5 nbits)))
        (dolist (v vals)
          (setq bits (tsw-bits bits nbits (logand v (1- (ash 1 nbits))))))
        (tsw-bytes bits))))
  ;; an identity MATRIX written with a 17-bit scale of 1.0: a 5-bit field with
  ;; its top bit set, which a signed bit read would turn negative
  (defun tsw-matrix-identity ()
    (let ((bits '()))
      (setq bits (tsw-bits bits 1 1))     ; has scale
      (setq bits (tsw-bits bits 5 18))    ; 18 scale bits
      (setq bits (tsw-bits bits 18 65536))
      (setq bits (tsw-bits bits 18 65536))
      (setq bits (tsw-bits bits 1 0))     ; no rotate
      (setq bits (tsw-bits bits 5 0))     ; no translate
      (tsw-bytes bits)))
  ;; the same matrix, moved by (100, 100) twips: 5 pixels
  (defun tsw-matrix-translate (tx ty)
    (let ((bits '()))
      (setq bits (tsw-bits bits 1 1))
      (setq bits (tsw-bits bits 5 18))
      (setq bits (tsw-bits bits 18 65536))
      (setq bits (tsw-bits bits 18 65536))
      (setq bits (tsw-bits bits 1 0))     ; no rotate
      (setq bits (tsw-bits bits 5 12))    ; 12 translate bits
      (setq bits (tsw-bits bits 12 (logand tx (1- (ash 1 12)))))
      (setq bits (tsw-bits bits 12 (logand ty (1- (ash 1 12)))))
      (tsw-bytes bits)))
  ;; a MATRIX with scale (A, D) in SB bits and translate (TX, TY) in TB bits
  (defun tsw-matrix-full (a d tx ty sb tb)
    (let ((bits '()))
      (setq bits (tsw-bits bits 1 1))     ; has scale
      (setq bits (tsw-bits bits 5 sb))
      (setq bits (tsw-bits bits sb a))
      (setq bits (tsw-bits bits sb d))
      (setq bits (tsw-bits bits 1 0))     ; no rotate
      (setq bits (tsw-bits bits 5 tb))
      (when (> tb 0)
        (setq bits (tsw-bits bits tb (logand tx (1- (ash 1 tb)))))
        (setq bits (tsw-bits bits tb (logand ty (1- (ash 1 tb))))))
      (tsw-bytes bits)))
  ;; the same matrix as a uniform scale of SC (16.16): 22 bits hold 20.0
  (defun tsw-matrix-scale (sc)
    (tsw-matrix-full sc sc 0 0 22 0))
  ;; a SZ-twip square at (MX, MY), filled by fill 2 (the shape has two fills)
  (defun tsw-square-records (mx my sz)
    (let* ((mb 12)
           (eb 12)
           (bits '()))
      (setq bits (tsw-bits bits 1 0))      ; type flag: a style change
      (setq bits (tsw-bits bits 1 0))      ; not new styles
      (setq bits (tsw-bits bits 1 0))      ; line style
      (setq bits (tsw-bits bits 1 1))      ; fill 1
      (setq bits (tsw-bits bits 1 0))      ; fill 0
      (setq bits (tsw-bits bits 1 1))      ; move to
      (setq bits (tsw-bits bits 5 mb))     ; move bits
      (setq bits (tsw-bits bits mb (logand mx (1- (ash 1 mb)))))
      (setq bits (tsw-bits bits mb (logand my (1- (ash 1 mb)))))
      (setq bits (tsw-bits bits 2 2))      ; fill 1 index
      (dolist (d (list (list sz 0) (list 0 sz) (list (- sz) 0) (list 0 (- sz))))
        (setq bits (tsw-bits bits 1 1))    ; edge
        (setq bits (tsw-bits bits 1 1))    ; straight
        (setq bits (tsw-bits bits 4 (- eb 2)))
        (setq bits (tsw-bits bits 1 1))    ; general line
        (setq bits (tsw-bits bits eb (logand (first d) (1- (ash 1 eb)))))
        (setq bits (tsw-bits bits eb (logand (second d) (1- (ash 1 eb))))))
      (setq bits (tsw-bits bits 6 0))      ; end record
      (tsw-bytes bits)))
  ;; a button: an up and a hit record of shape 1, and a press and a release
  ;; action that trace
  (defun tsw-button-tag (id)
    (let* ((press (isa.avm1:avm1-assemble
                    '((isa.avm1::action-push (:str "press")) (isa.avm1::action-trace))))
           (release (isa.avm1:avm1-assemble
                      '((isa.avm1::action-push (:str "release")) (isa.avm1::action-trace))))
           (over (isa.avm1:avm1-assemble
                   '((isa.avm1::action-push (:str "over")) (isa.avm1::action-trace))))
           (out (isa.avm1:avm1-assemble
                  '((isa.avm1::action-push (:str "out")) (isa.avm1::action-trace))))
           (recs (append (list 1) (tsw-u16 3) (tsw-u16 1) (tsw-matrix-identity) (list 0)
                         (list 8) (tsw-u16 1) (tsw-u16 2) (tsw-matrix-identity) (list 0)
                         (list 0)))
           (acts (append (tsw-u16 (+ 4 (length over))) (tsw-u16 #x4000) over
                         (tsw-u16 (+ 4 (length press))) (tsw-u16 #x0200) press
                         (tsw-u16 (+ 4 (length release))) (tsw-u16 #x0100) release
                         (tsw-u16 0) (tsw-u16 #x8000) out)))
      (tsw-tag 34 (append (tsw-u16 id) (list 0) (tsw-u16 (+ 5 (length recs))) recs acts))))
  ;; a solid red square of 50 x 50 pixels at (25, 25) pixels
  (defun tsw-shape-records ()
    (let ((bits '()))
      ;; style change: move to (500, 500) twips, fill 1 is 1
      (setq bits (tsw-bits bits 1 0))      ; type flag: a style change
      (setq bits (tsw-bits bits 1 0))      ; new styles
      (setq bits (tsw-bits bits 1 0))      ; line style
      (setq bits (tsw-bits bits 1 1))      ; fill 1
      (setq bits (tsw-bits bits 1 0))      ; fill 0
      (setq bits (tsw-bits bits 1 1))      ; move to
      (setq bits (tsw-bits bits 5 10))     ; move bits
      (setq bits (tsw-bits bits 10 500))
      (setq bits (tsw-bits bits 10 500))
      (setq bits (tsw-bits bits 1 1))      ; fill 1 index
      (dolist (d '((1000 0) (0 1000) (-1000 0) (0 -1000)))
        (setq bits (tsw-bits bits 1 1))    ; edge
        (setq bits (tsw-bits bits 1 1))    ; straight
        (setq bits (tsw-bits bits 4 9))    ; 11 bits
        (setq bits (tsw-bits bits 1 1))    ; general line
        (setq bits (tsw-bits bits 11 (logand (first d) (1- (ash 1 11)))))
        (setq bits (tsw-bits bits 11 (logand (second d) (1- (ash 1 11))))))
      (setq bits (tsw-bits bits 6 0))      ; end record
      (tsw-bytes bits)))
  ;; a glyph: a 512-unit square in a 1024-unit em
  (defun tsw-font-records ()
    (let ((bits '()))
      (setq bits (tsw-bits bits 1 0))      ; type: style change
      (setq bits (tsw-bits bits 1 0))      ; new styles
      (setq bits (tsw-bits bits 1 0))      ; line style
      (setq bits (tsw-bits bits 1 1))      ; fill 1
      (setq bits (tsw-bits bits 1 0))      ; fill 0
      (setq bits (tsw-bits bits 1 1))      ; move to
      (setq bits (tsw-bits bits 5 1))      ; move bits
      (setq bits (tsw-bits bits 1 0))
      (setq bits (tsw-bits bits 1 0))
      (setq bits (tsw-bits bits 1 1))      ; fill 1 index
      (dolist (d '((512 0) (0 512) (-512 0) (0 -512)))
        (setq bits (tsw-bits bits 1 1))    ; edge
        (setq bits (tsw-bits bits 1 1))    ; straight
        (setq bits (tsw-bits bits 4 9))    ; 11 bits
        (setq bits (tsw-bits bits 1 1))    ; general line
        (setq bits (tsw-bits bits 11 (logand (first d) (1- (ash 1 11)))))
        (setq bits (tsw-bits bits 11 (logand (second d) (1- (ash 1 11))))))
      (setq bits (tsw-bits bits 6 0))      ; end record
      (tsw-bytes bits)))
  ;; frame 1 places shape 1 at depth 1 and sprite 2 at depth 2, frame 2 removes both
  (defparameter *display-swf-bytes*
    (let* ((shape (tsw-tag 2 (append (tsw-u16 1) (tsw-rect 500 1500 500 1500) ; id, bounds
                                     (list 1 0 255 0 0)    ; one solid red fill
                                     (list 0)              ; no line styles
                                     (list #x10)           ; 1 fill bit, 0 line bits
                                     (tsw-shape-records))))
           (place1 (tsw-tag 26 (append (list 6 1 0 1 0) (tsw-matrix-identity))))
           ;; shape 4: a solid fill and a bitmap fill of bitmap 3, 20 twips a texel
           (bmshape (tsw-tag 2 (append (tsw-u16 4) (list 0)   ; id, empty bounds
                                      (list 2 0 255 0 0)     ; fill 1: solid red
                                      (append (list #x40) (tsw-u16 3)
                                              (tsw-matrix-scale 1310720))
                                      (list 0)              ; no line styles
                                      (list #x20)           ; 2 fill bits, 0 line bits
                                      (tsw-square-records 0 0 40))))
           (place5 (tsw-tag 26 (append (list 6 5 0 4 0) (tsw-matrix-identity))))
           ;; shape 5: a linear red to blue gradient, one unit over 50 twips
           (gshape (tsw-tag 2 (append (tsw-u16 7) (list 0)   ; id, empty bounds
                                      (list 2 0 255 0 0)     ; fill 1: solid red
                                      (append (list #x10)
                                              (tsw-matrix-full 1310 1310 0 0 12 0)
                                              (list 2)           ; two stops, pad
                                              (list 0 255 0 0)   ; ratio 0: red
                                              (list 255 0 0 255)); ratio 255: blue
                                      (list 0)              ; no line styles
                                      (list #x20)           ; 2 fill bits, 0 line bits
                                      (tsw-square-records 0 0 40))))
           (place6 (tsw-tag 26 (append (list 6 6 0 7 0) (tsw-matrix-translate 100 0))))
           ;; shape 9 masks shape 10: a red 200-twip square at (1600, 1600), and
           ;; a green 400-twip square that only shows inside it
           (mshape (tsw-tag 2 (append (tsw-u16 9) (list 0)
                                     (list 2 0 255 0 0) (list 0 255 0 0)
                                     (list 0) (list #x20)
                                     (tsw-square-records 1600 1600 200))))
           (cshape (tsw-tag 2 (append (tsw-u16 10) (list 0)
                                     (list 2 0 0 255 0) (list 0 0 255 0)
                                     (list 0) (list #x20)
                                     (tsw-square-records 1600 1600 400))))
           ;; a sprite that holds the mask shape 9
           (ssprite (tsw-tag 39 (append (tsw-u16 14) (tsw-u16 1)
                                        (tsw-tag 26 (list 2 1 0 9 0))
                                        (tsw-tag 1 nil)
                                        (tsw-tag 0 nil))))
           (place7 (tsw-tag 26 (append (list #x46 7 0 14 0) (tsw-matrix-identity)
                                      (tsw-u16 8))))
           (place8 (tsw-tag 26 (append (list 6 8 0 10 0) (tsw-matrix-identity))))
           (btn (tsw-button-tag 11))
           (place9 (tsw-tag 26 (append (list 6 9 0 11 0) (tsw-matrix-identity))))
           ;; the same button character again, out of the pointer's reach
           (place10 (tsw-tag 26 (append (list 6 10 0 11 0) (tsw-matrix-translate 2000 0))))
           ;; a 2 x 2 32-bit bitmap: red, green, blue, white in zlib form of
           ;; B G R X bytes (python3: zlib.compress(bytes(...)))
           (bmp (tsw-tag 20 (append (tsw-u16 3) (list 5) (tsw-u16 2) (tsw-u16 2)
                                   '(120 218 99 248 207 0 4 80 226 255 255 255
                                     0 35 236 5 251))))
           (place3 (tsw-tag 26 (append (list 6 3 0 3 0) (tsw-matrix-translate 100 100))))
           ;; a font of one glyph (character 5) and a text of it (character 6)
           (font (let* ((glyph (append (list #x10) (tsw-font-records)))
                        (goff 13)
                        (ctoff (+ goff (length glyph))))
                   (tsw-tag 48 (append (tsw-u16 5) (list 0 0 0) (tsw-u16 1)
                                      (tsw-u16 goff) (tsw-u32 ctoff) glyph (list 0)))))
           (txt (let* ((gbytes (tsw-bytes (tsw-bits (tsw-bits '() 8 0) 12 1024)))
                       (record (append (list #x0C) (tsw-u16 5) (list 0 0 255)
                                       (tsw-u16 1024) (list 1))))
                   (tsw-tag 11 (append (tsw-u16 6) (list 0) (list 0)
                                      (list 8 12) record gbytes (list 0)))))
           (place4 (tsw-tag 26 (append (list 6 4 0 6 0) (tsw-matrix-translate 500 500))))
           (sprite (tsw-tag 39 (append (tsw-u16 2) (tsw-u16 1)
                                      (tsw-tag 26 (list 2 1 0 1 0))
                                      (tsw-tag 1 nil)
                                      (tsw-tag 0 nil))))
           (place2 (tsw-tag 26 (list 2 2 0 2 0)))
           ;; a 44 kHz mono 16-bit sound of four samples, started in frame 1
           (snd (tsw-tag 14 (append (tsw-u16 13) (list #x0E) (tsw-u32 4)
                                   (tsw-u16 1000) (tsw-u16 -1000)
                                   (tsw-u16 2000) (tsw-u16 -2000))))
           (startsnd (tsw-tag 15 (append (tsw-u16 13) (list 0))))
           ;; frame 1 asks Key.isDown(65) while key 65 is held
           (act (tsw-tag 12 (isa.avm1:avm1-assemble
                              '((isa.avm1::action-push (:i32 65))
                                (isa.avm1::action-push (:i32 1))
                                (isa.avm1::action-push (:str "Key"))
                                (isa.avm1::action-get-variable)
                                (isa.avm1::action-push (:str "isDown"))
                                (isa.avm1::action-call-method)
                                (isa.avm1::action-trace)
                                ;; Key.onKeyDown = function () { trace("key down") }
                                (isa.avm1::action-push (:str "Key"))
                                (isa.avm1::action-get-variable)
                                (isa.avm1::action-push (:str "onKeyDown"))
                                (isa.avm1::action-define-function ""
                                  ()
                                  ((isa.avm1::action-push (:str "key down"))
                                   (isa.avm1::action-trace)))
                                (isa.avm1::action-set-member)
                                ;; Key.addListener(Key)
                                (isa.avm1::action-push (:str "Key"))
                                (isa.avm1::action-get-variable)
                                (isa.avm1::action-push (:i32 1))
                                (isa.avm1::action-push (:str "Key"))
                                (isa.avm1::action-get-variable)
                                (isa.avm1::action-push (:str "addListener"))
                                (isa.avm1::action-call-method)))))
           (show (tsw-tag 1 nil))
           (remove1 (tsw-tag 28 (tsw-u16 1)))
           (remove2 (tsw-tag 28 (tsw-u16 2)))
           (remove3 (tsw-tag 28 (tsw-u16 3)))
           (remove4 (tsw-tag 28 (tsw-u16 4)))
           (remove5 (tsw-tag 28 (tsw-u16 5)))
           (remove6 (tsw-tag 28 (tsw-u16 6)))
           (remove7 (tsw-tag 28 (tsw-u16 7)))
           (remove8 (tsw-tag 28 (tsw-u16 8)))
           (remove9 (tsw-tag 28 (tsw-u16 9)))
           (remove10 (tsw-tag 28 (tsw-u16 10)))
           (tags (append snd startsnd act
                         shape place1 sprite place2 bmp place3 font txt place4 bmshape place5
                         gshape place6 mshape ssprite place7 cshape place8 btn place9 place10
                         show remove1 remove2 remove3 remove4 remove5 remove6 remove7 remove8
                         remove9 remove10 show (tsw-tag 0 nil)))
           (body (append (tsw-rect 0 2000 0 2000) (tsw-u16 (ash 24 8)) (tsw-u16 2) tags))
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
      (host-write-string " mat ")
      (host-write-udec (aref *dl* (+ base (* i +dl-size+) +dl-mat+ 0)))
      (host-write-string " ") (host-write-udec (aref *dl* (+ base (* i +dl-size+) +dl-mat+ 3)))
      (host-write-string " ") (host-write-udec (aref *dl* (+ base (* i +dl-size+) +dl-mat+ 4)))
      (host-write-string " ") (host-write-udec (aref *dl* (+ base (* i +dl-size+) +dl-mat+ 5)))
      (host-newline))))

(defun fb-count (color)
  (let ((n 0))
    (dotimes (i (* *fb-w* *fb-h*))
      (when (= (mem-read 32 (+ *fb-ea* (* i 4))) color)
        (setq n (+ n 1))))
    n))

(defun dump-picture ()
  (host-write-string "picture ") (host-write-udec *fb-w*)
  (host-write-string "x") (host-write-udec *fb-h*)
  (host-write-string " hash ") (host-write-hex (fb-hash) 16)
  (host-write-string " at 25,25 ")
  (host-write-hex (mem-read 32 (+ *fb-ea* (* 4 (+ (* 25 *fb-w*) 25)))) 8)
  (host-write-string " at 0,0 ")
  (host-write-hex (mem-read 32 *fb-ea*) 8)
  (host-write-string " red ") (host-write-udec (fb-count #xFFFF0000))
  (host-write-string " blue ") (host-write-udec (fb-count #xFF0000FF))
  (host-write-string " at 30,30 ")
  (host-write-hex (mem-read 32 (+ *fb-ea* (* 4 (+ (* 30 *fb-w*) 30)))) 8)
  (host-write-string " bfill ")
  (host-write-hex (mem-read 32 (+ *fb-ea* 0)) 8)
  (host-write-hex (mem-read 32 (+ *fb-ea* 4)) 8)
  (host-write-hex (mem-read 32 (+ *fb-ea* (* 4 *fb-w*))) 8)
  (host-write-hex (mem-read 32 (+ *fb-ea* (* 4 (+ *fb-w* 1)))) 8)
  (host-write-string " mask ")
  (host-write-hex (mem-read 32 (+ *fb-ea* (* 4 (+ (* 80 *fb-w*) 80)))) 8)
  (host-write-hex (mem-read 32 (+ *fb-ea* (* 4 (+ (* 95 *fb-w*) 95)))) 8)
  (host-write-string " gfill ")
  (host-write-hex (mem-read 32 (+ *fb-ea* (* 4 (* 0 *fb-w*)))) 8)
  (host-write-hex (mem-read 32 (+ *fb-ea* (* 4 (+ (* 0 *fb-w*) 5)))) 8)
  (host-write-hex (mem-read 32 (+ *fb-ea* (* 4 (+ (* 0 *fb-w*) 6)))) 8)
  (host-write-hex (mem-read 32 (+ *fb-ea* (* 4 (+ (* 1 *fb-w*) 5)))) 8)
  (host-write-string " bmp ")
  (host-write-hex (mem-read 32 (+ *fb-ea* (* 4 (+ (* 5 *fb-w*) 5)))) 8)
  (host-write-hex (mem-read 32 (+ *fb-ea* (* 4 (+ (* 5 *fb-w*) 6)))) 8)
  (host-write-hex (mem-read 32 (+ *fb-ea* (* 4 (+ (* 6 *fb-w*) 5)))) 8)
  (host-write-hex (mem-read 32 (+ *fb-ea* (* 4 (+ (* 6 *fb-w*) 6)))) 8)
  (host-newline))

(define-entry main "main" ()
  (put-table +rt-swf+ *display-swf* 0 +display-swf-size+)
  (when (= (rt-load +display-swf-size+) 1)
    (rt-start)
    (host-write-string "stage ") (host-write-udec *flash-stage-w*)
    (host-write-string "x") (host-write-udec *flash-stage-h*)
    (host-write-string " chars ") (host-write-udec *ch-count*)
    (host-newline)
    (flash-key-down 65)
    (movie-run)
    (flash-key-up 65)
    (flash-key-down 65)
    (sound-mix 8)
    (host-write-string "sound")
    (dotimes (i 8)
      (host-write-string " ") (host-write-dec (aref *snd-out* i)))
    (host-newline)
    (dump-dl 0)
    (dump-dl 1)
    (movie-render)
    (dump-picture)
    (flash-pointer-move 30 30)
    (flash-pointer-down)
    (flash-pointer-up)
    (movie-run)
    (dump-dl 0)
    (dump-dl 1)
    (movie-render)
    (dump-picture)))

#-ctil (main)
