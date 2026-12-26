;;;; display.lisp - the SWF display list, timeline and shape rasterizer (src/sys/flash).
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :sys.flash)

;; ctil --eval tests have no build model: wire the media interface to the
;; pure-Lisp backend as a build with XSPE_MEDIA_HOST=lisp does, so the Flash
;; JPEG path decodes through the media layer's chosen back end.
(setf (symbol-function 'lib:host-media-open)
      (lambda (codec) (declare (type u32 codec)) (lib:media-lisp-open codec)))
(setf (symbol-function 'lib:host-media-input)
      (lambda (h ea n) (declare (type u32 h ea n)) (lib:media-lisp-input h ea n)))
(setf (symbol-function 'lib:host-media-decode)
      (lambda (h n) (declare (type u32 h n)) (lib:media-lisp-decode h n)))
(setf (symbol-function 'lib:host-media-width)
      (lambda (h) (declare (type u32 h)) (lib:media-lisp-width h)))
(setf (symbol-function 'lib:host-media-height)
      (lambda (h) (declare (type u32 h)) (lib:media-lisp-height h)))
(setf (symbol-function 'lib:host-media-image)
      (lambda (h ea pitch format)
        (declare (type u32 h ea pitch format))
        (lib:media-lisp-image h ea pitch format)))
(setf (symbol-function 'lib:host-media-close)
      (lambda (h) (declare (type u32 h)) (lib:media-lisp-close h)))

;; two MPEG-1 layer III frames of tests/media/data/tone.mp3 (48 kHz stereo,
;; 128 kbit/s, a 440 Hz tone), as bytes
(defparameter *tone-mp3*
  '(#xff #xfb #x94 #x64 #x00 #x00 #x01 #xee #x08 #x50 #xbd #x3c #x60 #x08 #x00 #x00 #x0d #x20 #xa0 #x00 #x01 #x16 #x81 #x39 #x18 #xb9 #xea #x00 #x00 #x00 #x00 #x34 #x83 #x00 #x00 #x00 #x00 #x25 #xdf #x6c #x97 #x04 #x8c #x43 #xcb #x9b #x10 #xdc #x02 #xe0 #x0b #x00 #x60 #x1f #x8a #xb8 #x6c #x6a #xf6 #x77 #xef #xc1 #xf0 #x40 #x10 #x04 #x01 #x0c #x1f #x0f #xe0 #x80 #x21 #xac #x1f #x3f #x94 #x39 #x29 #xef #xe8 #xf7 #xf4 #x7b #xfa #x3d #xff #xa8 #x30 #x0f #x9f #xac #x08 #x18 #xe0 #xff #x47 #xbc #x08 #x00 #x00 #x02 #x4c #x44 #x4b #x60 #xd5 #x9e #xe3 #x0c #x3f #x86 #x54 #xd5 #xef #x28 #xcc #x12 #x46 #x2c #xd3 #xa3 #x75 #x4e #x02 #x88 #x34 #xc1 #x94 #x30 #x0d #x74 #x03 #xed #x43 #x4d #x60 #x48 #x65 #x9e #x18 #x84 #x86 #x71 #x85 #xb8 #x61 #x06 #x00 #x86 #x42 #x40 #x2b #x2c #x03 #x30 #xfc #x0d #xe3 #x53 #x23 #xf8 #x1b #x27 #xa0 #x60 #x4c #x01 #x99 #x28 #x8a #xfc #x0c #xb9 #xc0 #x10 #x1c #x0c #x30 #x74 #x95 #xe0 #x61 #x85 #x83 #x79 #x81 #xb3 #x40 #x02 #x08 #x39 #x16 #x5b #x2b #x57 #x0b #x21 #x0b #x09 #x13 #x70 #x62 #xa0 #xc0 #x42 #x91 #xd9 #xaf #xf8 #x82 #xa1 #xab #x46 #x38 #x50 #x42 #x16 #x1c #x91 #x72 #xff #xfe #x2b #x52 #x1c #x2e #x61 #x73 #x13 #x23 #x9a #x39 #xa4 #xd2 #x1f #xfa #xaa #xc8 #xb1 #x16 #x28 #x91 #x52 #x2a #x64 #x45 #x8b #xc6 #x25 #xdf #xab #xb5 #xae #x8a #x96 #xb5 #x4b #xa6 #x45 #xe2 #xf2 #xcb #xa1 #x20 #xe8 #x94 #x6b #xff #xbd #xd1 #x83 #x0f #x7f #xff #xff #xff #xa5 #x00 #x00 #x95 #xb9 #x14 #x4c #x00 #x40 #x88 #xc1 #x3c #x1e #x8c #x17 #x40 #xec #xc2 #xa0 #x29 #xcc #x7b #x25 #x5c #xf2 #x6e #x7b #x8d #x07 #xc8 #x90 #xc6 #x0c #x44 #x0c #x19 #xc0 #x84 #xc0 #x34 #x0d #x4c #x19 #x01 #x5c #xc1 #x08 #x10 #x42 #x01 #xf5 #x12 #x4e #xbd #x0f #x8c #xd9 #x4b #x94 #x38 #x20 #x78 #x1f #x0b #x07 #xbe #x61 #x7d #x3b #xfb #x7a #x15 #xa6 #x85 #x55 #x62 #x8f #x78 #x18 #xc3 #x5b #xb3 #x77 #xf5 #x4f #xfb #xd9 #xeb #x32 #x50 #xfc #xcd #x64 #x63 #x58 #x1c #x4e #xc3 #x06 #x31 #x0c #x06 #x89 #x38 #xb3 #x88 #x54 #xff #xfb #x94 #x64 #x35 #x08 #xf2 #xb8 #x07 #x45 #x4f #x78 #x40 #x00 #x00 #x00 #x0d #x20 #xe0 #x00 #x01 #x0b #xfc #x21 #x0c #x0e #x7f #x62 #x40 #x00 #x00 #x34 #x80 #x00 #x00 #x04 #x31 #x26 #x80 #xfd #x30 #x58 #x40 #x2c #x38 #xa2 #x43 #x10 #x4a #x30 #x24 #xd3 #x13 #x4a #x32 #xe1 #xa5 #x2d #x95 #x55 #xa9 #xb0 #x2d #xe6 #x69 #x72 #x9a #xc6 #x82 #x03 #x59 #xdd #x08 #x42 #xc2 #xe9 #x45 #x66 #xa3 #x1a #x2d #xa0 #xb0 #xaa #x69 #x41 #x01 #x91 #x76 #xd6 #x1a #xe9 #x50 #x02 #x27 #x5b #x0f #x88 #x94 #xd2 #xac #x26 #xb6 #xad #x4b #x9c #xa6 #xe3 #xc2 #x0a #xda #xb5 #x50 #x60 #x0c #x06 #x40 #xe8 #x2c #x0e #x26 #x00 #x81 #xb0 #x60 #x82 #x3f #xe6 #x20 #x58 #x74 #x71 #xc5 #xf3 #x26 #x25 #x84 #x44 #x60 #xe2 #x1c #x27 #x63 #xa1 #xc6 #x58 #x74 #x45 #x80 #xc2 #x09 #xe2 #x26 #x1f #x38 #x76 #x75 #xfb #x3f #xaf #xbb #x76 #x50 #x6a #xc3 #x61 #xf3 #xbd #xd1 #x45 #x24 #x65 #x79 #x88 #xc6 #x89 #x97 #x2c #xb5 #x23 #xb1 #xce #x5a #xda #xa0 #xea #x2f #xa8 #x65 #x96 #xb8 #x95 #xe2 #xa1 #x86 #xae #xde #xdb #xa8 #x61 #x0e #xa5 #xe3 #x8c #xb2 #x18 #x06 #x20 #x0c #x18 #x0b #x00 #x02 #x86 #x02 #x7c #x34 #x14 #x21 #x87 #xbe #x01 #x59 #xc0 #x6e #x02 #x31 #x88 #x8e #x00 #xf9 #x82 #x9c #x01 #x91 #xc9 #xa7 #x99 #x6a #x89 #x82 #x24 #x0c #xa2 #x92 #x0b #xbe #x17 #x53 #xab #xd6 #x76 #xf1 #x75 #x87 #x24 #x90 #x44 #x0a #x00 #x33 #xd0 #xb9 #xa5 #x35 #xb6 #x51 #x8a #xcd #x6d #x61 #xdd #xca #x42 #x14 #x28 #xa8 #x3b #x7e #xe2 #x02 #x8a #x62 #x12 #x97 #x9a #x9a #x1b #xed #xab #x74 #x65 #xca #x14 #x5b #x59 #x4c #x41 #x4d #x45 #x34 #x2e #x30 #x55 #x55 #x55 #x55 #x55 #x55 #x55 #x55 #x55 #x55 #x55 #x55 #x55 #x55 #x55 #x55 #x55 #x55 #x55 #x55 #x55 #x55 #x55 #x55 #x55 #x55 #x55 #x55 #x55 #x55 #x55 #x55 #x55 #x55 #x55 #x55 #x55 #x00 #x5c #x01 #x81 #x70 #x23 #x98 #x12 #x83 #xb1 #x81 #x40 #x6d #x98 #x26 #x8f #xf1 #x88 #x46 #x1a #x9c #xa6 #x7c #x81 #x88 #xb1 #x0d #x98 #x0f #x86 #x81 #x99 #xb2 #x6c #xc2 #x87 #x91 #x03 #x86 #x0f #xc0 #x4c #x36 #x8c))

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
  ;; a MATRIX with scale, rotate-skew and translate fields in SB/RB/TB bits
  (defun tsw-matrix-rot (a b c d tx ty sb rb tb)
    (let ((bits '()))
      (setq bits (tsw-bits bits 1 1))
      (setq bits (tsw-bits bits 5 sb))
      (setq bits (tsw-bits bits sb (logand a (1- (ash 1 sb)))))
      (setq bits (tsw-bits bits sb (logand d (1- (ash 1 sb)))))
      (setq bits (tsw-bits bits 1 1))
      (setq bits (tsw-bits bits 5 rb))
      (setq bits (tsw-bits bits rb (logand b (1- (ash 1 rb)))))
      (setq bits (tsw-bits bits rb (logand c (1- (ash 1 rb)))))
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
  ;; two rectangles sharing fill style 1: an outer square at (500, 500) twips
  ;; and a reversed inner square moved to (1200, 1200) twips
  (defun tsw-hollow-records ()
    (let* ((bits '())
           (mb 12)
           (eb 12))
      (setq bits (tsw-bits bits 1 0))      ; type flag: a style change
      (setq bits (tsw-bits bits 1 0))      ; not new styles
      (setq bits (tsw-bits bits 1 0))      ; line style
      (setq bits (tsw-bits bits 1 1))      ; fill 1
      (setq bits (tsw-bits bits 1 0))      ; fill 0
      (setq bits (tsw-bits bits 1 1))      ; move to
      (setq bits (tsw-bits bits 5 mb))     ; move bits
      (setq bits (tsw-bits bits mb 500))
      (setq bits (tsw-bits bits mb 500))
      (setq bits (tsw-bits bits 1 1))      ; fill 1 index
      (dolist (d (list (list 1000 0) (list 0 1000) (list -1000 0) (list 0 -1000)))
        (setq bits (tsw-bits bits 1 1))    ; edge
        (setq bits (tsw-bits bits 1 1))    ; straight
        (setq bits (tsw-bits bits 4 (- eb 2)))
        (setq bits (tsw-bits bits 1 1))    ; general line
        (setq bits (tsw-bits bits eb (logand (first d) (1- (ash 1 eb)))))
        (setq bits (tsw-bits bits eb (logand (second d) (1- (ash 1 eb))))))
      (setq bits (tsw-bits bits 1 0))      ; type flag: a style change
      (setq bits (tsw-bits bits 1 0))      ; not new styles
      (setq bits (tsw-bits bits 1 0))      ; line style
      (setq bits (tsw-bits bits 1 0))      ; keep fill 1
      (setq bits (tsw-bits bits 1 0))      ; keep fill 0
      (setq bits (tsw-bits bits 1 1))      ; move to
      (setq bits (tsw-bits bits 5 mb))     ; move bits
      (setq bits (tsw-bits bits mb 1200))
      (setq bits (tsw-bits bits mb 1200))
      (dolist (d (list (list 0 -400) (list -400 0) (list 0 400) (list 400 0)))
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
                         (list 8) (tsw-u16 2) (tsw-u16 2) (tsw-matrix-identity) (list 0)
                         (list 0)))
           (acts (append (tsw-u16 (+ 4 (length over))) (tsw-u16 #x0001) over
                         (tsw-u16 (+ 4 (length press))) (tsw-u16 #x0004) press
                         (tsw-u16 (+ 4 (length release))) (tsw-u16 #x0008) release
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
                                        ;; a clip depth inside the mask sprite
                                        (tsw-tag 26 (append (list #x46 2 0 9 0)
                                                           (tsw-matrix-identity) (tsw-u16 3)))
                                        (tsw-tag 26 (list 2 3 0 10 0))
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
                        (goff 4)
                        (ctoff (+ goff (length glyph))))
                   (tsw-tag 48 (append (tsw-u16 5) (list 0 0 0) (tsw-u16 1)
                                      (tsw-u16 goff) (tsw-u16 ctoff) glyph (list 0)))))
           (txt (let* ((gbytes (tsw-bytes (tsw-bits (tsw-bits '() 8 0) 12 1024)))
                       (record (append (list #x0C) (tsw-u16 5) (list 0 0 255)
                                       (tsw-u16 1024) (list 1))))
                   (tsw-tag 11 (append (tsw-u16 6) (list 0) (list 0)
                                      (list 8 12) record gbytes (list 0)))))
           (place4 (tsw-tag 26 (append (list 6 4 0 6 0) (tsw-matrix-translate 500 500))))
           ;; a text with a negative matrix translate, placed off the stage,
           ;; so the parser reads signed values and no pixels change
           (txt2 (let* ((gbytes (tsw-bytes (tsw-bits (tsw-bits '() 8 0) 12 1024)))
                        (record (append (list #x0C) (tsw-u16 5) (list 0 0 255)
                                        (tsw-u16 1024) (list 1))))
                    (tsw-tag 11 (append (tsw-u16 12) (list 0)
                                       (tsw-matrix-translate -1000 -1000)
                                       (list 8 12) record gbytes (list 0)))))
           (place11 (tsw-tag 26 (append (list 6 12 0 12 0)
                                        (tsw-matrix-full 65536 65536 20000 20000 18 17))))
           (sprite (tsw-tag 39 (append (tsw-u16 2) (tsw-u16 1)
                                      (tsw-tag 26 (list 2 1 0 1 0))
                                      (tsw-tag 1 nil)
                                      (tsw-tag 0 nil))))
           (place2 (tsw-tag 26 (list 2 2 0 2 0)))
           ;; a 44 kHz mono 16-bit sound of four samples, started in frame 1
           (snd (tsw-tag 14 (append (tsw-u16 13) (list #x0E) (tsw-u32 4)
                                   (tsw-u16 1000) (tsw-u16 -1000)
                                   (tsw-u16 2000) (tsw-u16 -2000))))
           ;; the PCM sound plays twice
           (startsnd (tsw-tag 15 (append (tsw-u16 13) (list 4) (tsw-u16 2))))
           ;; an ADPCM sound: 44 kHz mono, six 4-bit samples
           (snda (tsw-tag 14 (append (tsw-u16 22) (list #x1E) (tsw-u32 6)
                                    '(128 250 10 23 248 3))))
           ;; a PCM sound enveloped from (0: left 1.0, right 0.5) to (5: 0, 1.0)
           (snd24 (tsw-tag 14 (append (tsw-u16 23) (list #x0E) (tsw-u32 6)
                                     (tsw-u16 1000) (tsw-u16 -1000) (tsw-u16 2000)
                                     (tsw-u16 -2000) (tsw-u16 1000) (tsw-u16 -1000))))
           (snde (tsw-tag 15 (append (tsw-u16 23) (list 8) (list 2)
                                    (tsw-u32 0) (tsw-u16 32768) (tsw-u16 16384)
                                    (tsw-u32 5) (tsw-u16 0) (tsw-u16 32768))))
           ;; an MP3 sound: two frames of the media test's tone, 48 kHz stereo
           (snd2 (tsw-tag 14 (append (tsw-u16 21) (list #x2E) (tsw-u32 0) (tsw-u16 0) *tone-mp3*)))
           (startsnd2 (tsw-tag 15 (append (tsw-u16 21) (list 0))))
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
           (tags (append snd startsnd snda act
                         shape place1 sprite place2 bmp place3 font txt place4 bmshape place5
                         gshape place6 mshape ssprite place7 cshape place8 btn place9 place10
                         txt2 place11
                         show snd24 snde snd2 startsnd2
                         remove1 remove2 remove3 remove4 remove5 remove6 remove7 remove8
                         remove9 remove10 show (tsw-tag 0 nil)))
           (body (append (tsw-rect 0 2000 0 2000) (tsw-u16 (ash 24 8)) (tsw-u16 2) tags))
           (flen (+ 8 (length body))))
      (append (list 70 87 83 9) (tsw-u32 flen) body))))

;; a DefineButton2 whose action record claims a length below its own header:
;; the malformed length must not wrap and trap when the button is parsed
(defparameter *badbtn-swf-bytes*
  (let* ((btn (tsw-tag 34 (append (tsw-u16 15) (list 0) (tsw-u16 5)
                                  (list 0)          ; end of button records
                                  (tsw-u16 2) (tsw-u16 1)))) ; bad action length
         (place (tsw-tag 26 (append (list 6 1 0 15 0)
                                    (tsw-matrix-translate 20000 0))))
         (tags (append btn place (tsw-tag 1 nil) (tsw-tag 0 nil)))
         (body (append (tsw-rect 0 2000 0 2000) (tsw-u16 (ash 24 8)) (tsw-u16 1) tags))
         (flen (+ 8 (length body))))
    (append (list 70 87 83 9) (tsw-u32 flen) body)))
(defconstant +badbtn-swf-size+ (length *badbtn-swf-bytes*))
(defmacro def-badbtn-arr ()
  `(progn
     (declaim (type (simple-array (unsigned-byte 8) (,+badbtn-swf-size+)) *badbtn-swf*))
     (defparameter *badbtn-swf*
       (make-array ,+badbtn-swf-size+ :element-type '(unsigned-byte 8)
                   :initial-contents ',*badbtn-swf-bytes*))))
(def-badbtn-arr)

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

;; An AVM2 SWF that draws a red 20 x 20 square through the Graphics API and adds
;; it to the stage. Strings are 1-based in the pool: 2 "trace", 3 "stage",
;; 4 "Sprite", 5 "graphics", 6 "beginFill", 7 "drawRect", 8 "endFill", 9 "addChild".
(defparameter *avm2-draw-swf-bytes*
  (isa.avm2:avm2-swf-bytes
    (isa.avm2:avm2-abc-bytes
      :strings '("" "trace" "stage" "Sprite" "graphics" "beginFill" "drawRect" "endFill" "addChild" "x" "y" "drawCircle")
      :namespaces '((22 1))
      :multinames '((7 1 2) (7 1 3) (7 1 4) (7 1 5) (7 1 6) (7 1 7) (7 1 8) (7 1 9) (7 1 10) (7 1 11) (7 1 12))
      :methods (list '(:nparams 0 :locals 4 :maxstack 6
                       :code ((getlex 2) (setlocal 1)
                              (findpropstrict 3) (constructprop 3 0) (setlocal 2)
                              (getlocal 2) (getproperty 4) (setlocal 3)
                              (getlocal 3) (pushshort 16711680) (callpropvoid 5 1)
                              (getlocal 3) (pushbyte 10) (pushbyte 10) (pushbyte 20) (pushbyte 20)
                              (callpropvoid 6 4)
                              (getlocal 3) (callpropvoid 7 0)
                              ;; a second shape in the same graphics object
                              (getlocal 3) (pushshort 65280) (callpropvoid 5 1)
                              (getlocal 3) (pushbyte 50) (pushbyte 50) (pushbyte 10) (pushbyte 10)
                              (callpropvoid 6 4)
                              ;; a circle in the same graphics object
                              (getlocal 3) (pushshort 65535) (callpropvoid 5 1)
                              (getlocal 3) (pushbyte 30) (pushbyte 55) (pushbyte 5) (callpropvoid 11 3)
                              (getlocal 1) (getlocal 2) (callpropvoid 8 1)
                              ;; a second square, blue, moved by x and y
                              (findpropstrict 3) (constructprop 3 0) (setlocal 2)
                              (getlocal 2) (getproperty 4) (setlocal 3)
                              (getlocal 3) (pushshort 255) (callpropvoid 5 1)
                              (getlocal 3) (pushbyte 0) (pushbyte 0) (pushbyte 10) (pushbyte 10)
                              (callpropvoid 6 4)
                              (getlocal 2) (pushbyte 40) (setproperty 9)
                              (getlocal 2) (pushbyte 40) (setproperty 10)
                              (getlocal 1) (getlocal 2) (callpropvoid 8 1)
                              (returnvoid)))))))
(defconstant +avm2-draw-size+ (length *avm2-draw-swf-bytes*))
(defparameter *avm2-draw-swf*
  (make-array +avm2-draw-size+ :element-type '(unsigned-byte 8) :initial-contents *avm2-draw-swf-bytes*))

;; An AVM2 SWF that strokes lines, fills a triangle path and a gradient rectangle.
;; Strings are 1-based: 1 stage, 2 Sprite, 3 graphics, 4 beginFill, 5 lineStyle,
;; 6 drawRect, 7 moveTo, 8 lineTo, 9 endFill, 10 addChild, 11 beginGradientFill,
;; 12 Array, 13 curveTo, 14 linear.
(defparameter *avm2-path-swf-bytes*
  (isa.avm2:avm2-swf-bytes
    (isa.avm2:avm2-abc-bytes
      :strings '("stage" "Sprite" "graphics" "beginFill" "lineStyle" "drawRect"
                 "moveTo" "lineTo" "endFill" "addChild" "beginGradientFill"
                 "Array" "curveTo" "linear")
      :namespaces '((22 1))
      :multinames '((7 1 1) (7 1 2) (7 1 3) (7 1 4) (7 1 5) (7 1 6) (7 1 7)
                    (7 1 8) (7 1 9) (7 1 10) (7 1 11) (7 1 12) (7 1 13) (7 1 14))
      :methods (list
                 '(:nparams 0 :locals 4 :maxstack 12
                   :code ((getlex 1) (setlocal 1)
                          (findpropstrict 2) (constructprop 2 0) (setlocal 2)
                          (getlocal 2) (getproperty 3) (setlocal 3)
                          ;; red rectangle with a green outline
                          (getlocal 3) (pushshort 16711680) (callpropvoid 4 1)
                          (getlocal 3) (pushbyte 1) (pushshort 65280)
                          (callpropvoid 5 2)
                          (getlocal 3) (pushbyte 10) (pushbyte 10)
                          (pushbyte 20) (pushbyte 20) (callpropvoid 6 4)
                          ;; blue triangle path with the green outline
                          (getlocal 3) (pushshort 255) (callpropvoid 4 1)
                          (getlocal 3) (pushbyte 40) (pushbyte 10)
                          (callpropvoid 7 2)
                          (getlocal 3) (pushbyte 60) (pushbyte 10)
                          (callpropvoid 8 2)
                          (getlocal 3) (pushbyte 50) (pushbyte 30)
                          (callpropvoid 8 2)
                          (getlocal 3) (callpropvoid 9 0)
                          ;; yellow quadratic curve
                          (getlocal 3) (pushbyte 1) (pushshort 16776960)
                          (callpropvoid 5 2)
                          (getlocal 3) (pushbyte 10) (pushbyte 50)
                          (callpropvoid 7 2)
                          (getlocal 3) (pushbyte 20) (pushbyte 40)
                          (pushbyte 30) (pushbyte 50) (callpropvoid 13 4)
                          ;; gradient rectangle, no outline
                          (getlocal 3) (pushbyte 0) (callpropvoid 5 1)
                          (getlocal 3) (pushstring 14)
                          (findpropstrict 12) (pushshort 16711680) (pushshort 255)
                          (constructprop 12 2)
                          (findpropstrict 12) (pushbyte 1) (pushbyte 1)
                          (constructprop 12 2)
                          (findpropstrict 12) (pushbyte 0) (pushbyte 255)
                          (constructprop 12 2)
                          (pushnull)
                          (callpropvoid 11 5)
                          (getlocal 3) (pushbyte 35) (pushbyte 40)
                          (pushbyte 20) (pushbyte 20) (callpropvoid 6 4)
                          (getlocal 1) (getlocal 2) (callpropvoid 10 1)
                          (returnvoid)))))))
(defconstant +avm2-path-size+ (length *avm2-path-swf-bytes*))
(defparameter *avm2-path-swf*
  (make-array +avm2-path-size+ :element-type '(unsigned-byte 8) :initial-contents *avm2-path-swf-bytes*))

;; An AVM2 SWF with a TextField at (10, 12) that appends "!" to "HELLO".
;; Strings are 1-based: 1 stage, 3 TextField, 4 text, 5 HELLO, 6 x, 7 y,
;; 8 textColor, 9 addChild, 10 appendText, 11 "!", 12 defaultTextFormat,
;; 13 TextFormat, 14 size.
(defparameter *avm2-text-swf-bytes*
  (isa.avm2:avm2-swf-bytes
    (isa.avm2:avm2-abc-bytes
      :strings '("stage" "Sprite" "TextField" "text" "HELLO" "x" "y"
                 "textColor" "addChild" "appendText" "!" "defaultTextFormat"
                 "TextFormat" "size" "color" "setTextFormat")
      :namespaces '((22 1))
      :multinames '((7 1 1) (7 1 2) (7 1 3) (7 1 4) (7 1 5) (7 1 6) (7 1 7)
                    (7 1 8) (7 1 9) (7 1 10) (7 1 11) (7 1 12) (7 1 13)
                    (7 1 14) (7 1 15) (7 1 16))
      :methods (list
                 '(:nparams 0 :locals 4 :maxstack 8
                   :code ((getlex 1) (setlocal_1)
                          (findpropstrict 3) (constructprop 3 0) (setlocal_2)
                          (getlocal_2) (pushstring 5) (setproperty 4)
                          (getlocal_2) (pushbyte 10) (setproperty 6)
                          (getlocal_2) (pushbyte 12) (setproperty 7)
                          (getlocal_2) (pushshort 16711680) (setproperty 8)
                          (findpropstrict 13) (constructprop 13 0) (setlocal_3)
                          (getlocal_3) (pushbyte 12) (setproperty 14)
                          (getlocal_2) (getlocal_3) (setproperty 12)
                          (getlocal_2) (pushstring 11) (callpropvoid 10 1)
                          (getlocal_1) (getlocal_2) (callpropvoid 9 1)
                          (returnvoid)))))))
(defconstant +avm2-text-size+ (length *avm2-text-swf-bytes*))
(defparameter *avm2-text-swf*
  (make-array +avm2-text-size+ :element-type '(unsigned-byte 8) :initial-contents *avm2-text-swf-bytes*))

;; An AVM2 SWF with a DefineFont2 named TestFont and a TextField using it.
;; Strings are 1-based: 1 stage, 2 TextField, 3 text, 4 "A", 5 x, 6 y,
;; 7 textColor, 8 addChild, 9 defaultTextFormat, 10 TextFormat, 11 font,
;; 12 TestFont, 13 size.
(defparameter *avm2-font-swf-bytes*
  (let* ((glyph (append (list #x10) (tsw-font-records)))
         (nlen 8)
         (q (+ 5 nlen))
         (goff 4)
         (ctoff (+ goff (length glyph)))
         (font (tsw-tag 48 (append (tsw-u16 8) (list 0 0 nlen)
                                   (loop for ch across "TestFont" collect (char-code ch))
                                   (tsw-u16 1) (tsw-u16 goff) (tsw-u16 ctoff)
                                   glyph (list 1 65)))))
    (isa.avm2:avm2-swf-bytes
      (isa.avm2:avm2-abc-bytes
        :strings '("stage" "TextField" "text" "A" "x" "y" "textColor"
                   "addChild" "defaultTextFormat" "TextFormat" "font"
                   "TestFont" "size")
        :namespaces '((22 1))
        :multinames '((7 1 1) (7 1 2) (7 1 3) (7 1 4) (7 1 5) (7 1 6) (7 1 7)
                      (7 1 8) (7 1 9) (7 1 10) (7 1 11) (7 1 12) (7 1 13))
        :methods (list
                   '(:nparams 0 :locals 4 :maxstack 8
                     :code ((getlex 1) (setlocal_1)
                            (findpropstrict 2) (constructprop 2 0) (setlocal_2)
                            (getlocal_2) (pushstring 4) (setproperty 3)
                            (getlocal_2) (pushbyte 10) (setproperty 5)
                            (getlocal_2) (pushbyte 12) (setproperty 6)
                            (getlocal_2) (pushshort 16711680) (setproperty 7)
                            (findpropstrict 10) (constructprop 10 0) (setlocal_3)
                            (getlocal_3) (pushstring 12) (setproperty 11)
                            (getlocal_3) (pushbyte 12) (setproperty 13)
                            (getlocal_2) (getlocal_3) (setproperty 9)
                            (getlocal_1) (getlocal_2) (callpropvoid 8 1)
                            (returnvoid)))))
      :extra-tags (list font))))
(defconstant +avm2-font-size+ (length *avm2-font-swf-bytes*))
(defparameter *avm2-font-swf*
  (make-array +avm2-font-size+ :element-type '(unsigned-byte 8) :initial-contents *avm2-font-swf-bytes*))

;; An AVM2 SWF with BitmapData fill, getPixel, setPixel, clone, copyPixels and
;; a Bitmap on the stage.  Strings are 1-based: 1 stage, 2 BitmapData, 3 Bitmap,
;; 4 fillRect, 5 Rectangle, 6 x, 7 y, 10 addChild, 11 getPixel, 12 setPixel,
;; 13 copyPixels, 14 clone, 15 Point, 16 trace.
(defparameter *avm2-bmp-swf-bytes*
  (isa.avm2:avm2-swf-bytes
    (isa.avm2:avm2-abc-bytes
      :strings '("stage" "BitmapData" "Bitmap" "fillRect" "Rectangle" "x" "y"
                 "width" "height" "addChild" "getPixel" "setPixel" "copyPixels"
                 "clone" "Point" "trace")
      :namespaces '((22 1))
      :multinames '((7 1 1) (7 1 2) (7 1 3) (7 1 4) (7 1 5) (7 1 6) (7 1 7)
                    (7 1 8) (7 1 9) (7 1 10) (7 1 11) (7 1 12) (7 1 13)
                    (7 1 14) (7 1 15) (7 1 16))
      :methods (list
                 '(:nparams 0 :locals 7 :maxstack 12
                   :code ((getlex 1) (setlocal_1)
                          (findpropstrict 2) (pushbyte 10) (pushbyte 10)
                          (pushfalse) (pushshort 255) (constructprop 2 4)
                          (setlocal_2)
                          (findpropstrict 5) (pushbyte 2) (pushbyte 2)
                          (pushbyte 4) (pushbyte 4) (constructprop 5 4)
                          (setlocal_3)
                          (getlocal_2) (getlocal_3) (pushshort 16711680)
                          (callpropvoid 4 2)
                          (findpropstrict 16) (getlocal_2) (pushbyte 2)
                          (pushbyte 2) (callproperty 11 2)
                          (callpropvoid 16 1)
                          (getlocal_2) (pushbyte 0) (pushbyte 0)
                          (pushshort 255) (callpropvoid 12 3)
                          (findpropstrict 16) (getlocal_2) (pushbyte 0)
                          (pushbyte 0) (callproperty 11 2)
                          (callpropvoid 16 1)
                          (getlocal_2) (callproperty 14 0) (setlocal 5)
                          (findpropstrict 16) (getlocal 5) (pushbyte 0)
                          (pushbyte 0) (callproperty 11 2)
                          (callpropvoid 16 1)
                          (findpropstrict 2) (pushbyte 10) (pushbyte 10)
                          (pushfalse) (pushbyte 0) (constructprop 2 4)
                          (setlocal 4)
                          (findpropstrict 15) (pushbyte 0) (pushbyte 0)
                          (constructprop 15 2) (setlocal 6)
                          (getlocal 4) (getlocal_2) (getlocal_3)
                          (getlocal 6) (callpropvoid 13 3)
                          (findpropstrict 16) (getlocal 4) (pushbyte 2)
                          (pushbyte 2) (callproperty 11 2)
                          (callpropvoid 16 1)
                          (findpropstrict 3) (getlocal_2)
                          (constructprop 3 1) (setlocal 4)
                          (getlocal 4) (pushbyte 5) (setproperty 6)
                          (getlocal 4) (pushbyte 6) (setproperty 7)
                          (getlocal_1) (getlocal 4) (callpropvoid 10 1)
                          (returnvoid)))))))
(defconstant +avm2-bmp-size+ (length *avm2-bmp-swf-bytes*))
(defparameter *avm2-bmp-swf*
  (make-array +avm2-bmp-size+ :element-type '(unsigned-byte 8) :initial-contents *avm2-bmp-swf-bytes*))

;; An AVM2 SWF that writes IMAGE bytes to a ByteArray and loads it in a Loader.
(defun tsw-loader-image-swf (image)
  (declare (type list image))
  (let ((code (append
                (list '(getlex 1) '(setlocal_1)
                      '(findpropstrict 2) '(constructprop 2 0) '(setlocal_2))
                (loop for b in image
                      append (list '(getlocal_2)
                                   (list 'pushshort b)
                                   (list 'callpropvoid 6 1)))
                (list '(findpropstrict 3) '(constructprop 3 0) '(setlocal_3)
                      '(getlocal_3) '(getlocal_2) '(callpropvoid 4 1)
                      '(getlocal_1) '(getlocal_3) '(callpropvoid 5 1)
                      '(returnvoid)))))
    (isa.avm2:avm2-swf-bytes
      (isa.avm2:avm2-abc-bytes
        :strings '("stage" "ByteArray" "Loader" "loadBytes" "addChild" "writeByte")
        :namespaces '((22 1))
        :multinames '((7 1 1) (7 1 2) (7 1 3) (7 1 4) (7 1 5) (7 1 6))
        :methods (list (list :nparams 0 :locals 4 :maxstack 8 :code code))))))
;; An AVM2 SWF that writes SWF bytes to a ByteArray, loads them in a Loader,
;; adds it to the stage and traces the nested content dimensions and child
;; counts.  Strings are 1-based: 1 trace, 2 stage, 3 ByteArray, 4 Loader,
;; 5 loadBytes, 6 addChild, 7 writeByte, 8 content, 9 width, 10 height,
;; 11 numChildren.
(defun tsw-loader-swf (image)
  (declare (type list image))
  (let* ((ctor (append
                 (list '(getlocal_0) '(pushscope)
                       '(getlocal_0) '(constructsuper 0)
                       '(getlocal_0) '(getproperty 2) '(setlocal_1)
                       '(findpropstrict 3) '(constructprop 3 0) '(setlocal_2))
                 (loop for b in image
                       append (list '(getlocal_2)
                                    (list 'pushshort b)
                                    '(callpropvoid 7 1)))
                 (list '(findpropstrict 4) '(constructprop 4 0) '(setlocal_3)
                       '(getlocal_3) '(getlocal_2) '(callpropvoid 5 1)
                       '(getlocal_1) '(getlocal_3) '(callpropvoid 6 1)
                       '(getlocal_3) '(getproperty 8)
                       '(pushstring 12)
                       '(getlocal_0) '(getproperty 13)
                       '(callpropvoid 14 2)
                       '(findpropstrict 1) '(getlocal_3) '(getproperty 8)
                       '(getproperty 9) '(callpropvoid 1 1)
                       '(findpropstrict 1) '(getlocal_3) '(getproperty 8)
                       '(getproperty 10) '(callpropvoid 1 1)
                       '(findpropstrict 1) '(getlocal_3) '(getproperty 11)
                       '(callpropvoid 1 1)
                       '(findpropstrict 1) '(getlocal_3) '(getproperty 8)
                       '(getproperty 11) '(callpropvoid 1 1)
                       '(returnvoid))))
         (methods (list
                    '(:nparams 0 :locals 2 :maxstack 2 :code ((returnvoid)))
                    (list :nparams 0 :locals 4 :maxstack 8 :code ctor)
                    '(:nparams 1 :locals 2 :maxstack 4
                      :code ((getlocal_0) (pushscope)
                             (findpropstrict 1) (getlocal_1) (getproperty 15)
                             (callpropvoid 1 1) (returnvoid))))))
    (isa.avm2:avm2-swf-bytes
      (isa.avm2:avm2-abc-bytes
        :strings '("trace" "stage" "ByteArray" "Loader" "loadBytes"
                   "addChild" "writeByte" "content" "width" "height"
                   "numChildren" "enterFrame" "onFrame" "addEventListener"
                   "type" "Main" "MovieClip")
        :namespaces '((22 1))
        :multinames (loop for i from 1 to 17 collect (list 7 1 i))
        :methods methods
        :classes (list '(:name 16 :super 17 :init 1
                         :itraits ((:method 13 2))))
        :scripts (list '(:init 0 :straits ((:class 16 0)))))
      :symbols '((0 "Main")))))

;; An AVM2 SWF that loads SWF bytes into a Loader on the stage and traces
;; the content dimensions.  Strings are 1-based: 1 stage, 2 ByteArray,
;; 3 Loader, 4 loadBytes, 5 addChild, 6 writeByte, 7 trace, 8 content,
;; 9 width, 10 height.
(defun tsw-loader-script-swf (image)
  (declare (type list image))
  (let ((code (append
                (list '(getlex 1) '(setlocal_1)
                      '(findpropstrict 2) '(constructprop 2 0) '(setlocal_2))
                (loop for b in image
                      append (list '(getlocal_2)
                                   (list 'pushshort b)
                                   '(callpropvoid 6 1)))
                (list '(findpropstrict 3) '(constructprop 3 0) '(setlocal_3)
                      '(getlocal_3) '(getlocal_2) '(callpropvoid 4 1)
                      '(getlocal_1) '(getlocal_3) '(callpropvoid 5 1)
                      '(findpropstrict 7) '(getlocal_3) '(getproperty 8)
                      '(getproperty 9) '(callpropvoid 7 1)
                      '(findpropstrict 7) '(getlocal_3) '(getproperty 8)
                      '(getproperty 10) '(callpropvoid 7 1)
                      '(returnvoid)))))
    (isa.avm2:avm2-swf-bytes
      (isa.avm2:avm2-abc-bytes
        :strings '("stage" "ByteArray" "Loader" "loadBytes" "addChild"
                   "writeByte" "trace" "content" "width" "height")
        :namespaces '((22 1))
        :multinames (loop for i from 1 to 10 collect (list 7 1 i))
        :methods (list (list :nparams 0 :locals 4 :maxstack 8 :code code))))))

;; An AVM2 SWF that loads a 10 x 10 red PNG into a Loader with loadBytes.
(defparameter *tsw-tiny-png-bytes*
  '(137 80 78 71 13 10 26 10 0 0 0 13 73 72 68 82 0 0 0 10 0 0 0 10
    8 6 0 0 0 141 50 207 189 0 0 0 20 73 68 65 84 120 156 99 248 207
    192 240 159 24 204 48 170 144 190 10 1 146 195 199 57 171 58 252
    177 0 0 0 0 73 69 78 68 174 66 96 130))
(defparameter *avm2-loader-image-swf-bytes*
  (tsw-loader-image-swf *tsw-tiny-png-bytes*))
(defconstant +avm2-loader-image-size+ (length *avm2-loader-image-swf-bytes*))
(defparameter *avm2-loader-image-swf*
  (make-array +avm2-loader-image-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm2-loader-image-swf-bytes*))
;; An AVM2 SWF that loads a 1 x 1 red JPEG into a Loader with loadBytes.
(defparameter *tsw-tiny-jpeg-bytes*
  '(255 216 255 224 0 16 74 70 73 70 0 1 1 0 0 72 0 72 0 0 255 225 0 76 69 120 105 102 0 0 77 77 0 42 0 0 0 8 0 1 135 105 0 4 0 0 0 1 0 0 0 26 0 0 0 0 0 3 160 1 0 3 0 0 0 1 0 1 0 0 160 2 0 4 0 0 0 1 0 0 0 1 160 3 0 4 0 0 0 1 0 0 0 1 0 0 0 0 255 237 0 56 80 104 111 116 111 115 104 111 112 32 51 46 48 0 56 66 73 77 4 4 0 0 0 0 0 0 56 66 73 77 4 37 0 0 0 0 0 16 212 29 140 217 143 0 178 4 233 128 9 152 236 248 66 126 255 192 0 17 8 0 1 0 1 3 1 17 0 2 17 1 3 17 1 255 196 0 31 0 0 1 5 1 1 1 1 1 1 0 0 0 0 0 0 0 0 1 2 3 4 5 6 7 8 9 10 11 255 196 0 181 16 0 2 1 3 3 2 4 3 5 5 4 4 0 0 1 125 1 2 3 0 4 17 5 18 33 49 65 6 19 81 97 7 34 113 20 50 129 145 161 8 35 66 177 193 21 82 209 240 36 51 98 114 130 9 10 22 23 24 25 26 37 38 39 40 41 42 52 53 54 55 56 57 58 67 68 69 70 71 72 73 74 83 84 85 86 87 88 89 90 99 100 101 102 103 104 105 106 115 116 117 118 119 120 121 122 131 132 133 134 135 136 137 138 146 147 148 149 150 151 152 153 154 162 163 164 165 166 167 168 169 170 178 179 180 181 182 183 184 185 186 194 195 196 197 198 199 200 201 202 210 211 212 213 214 215 216 217 218 225 226 227 228 229 230 231 232 233 234 241 242 243 244 245 246 247 248 249 250 255 196 0 31 1 0 3 1 1 1 1 1 1 1 1 1 0 0 0 0 0 0 1 2 3 4 5 6 7 8 9 10 11 255 196 0 181 17 0 2 1 2 4 4 3 4 7 5 4 4 0 1 2 119 0 1 2 3 17 4 5 33 49 6 18 65 81 7 97 113 19 34 50 129 8 20 66 145 161 177 193 9 35 51 82 240 21 98 114 209 10 22 36 52 225 37 241 23 24 25 26 38 39 40 41 42 53 54 55 56 57 58 67 68 69 70 71 72 73 74 83 84 85 86 87 88 89 90 99 100 101 102 103 104 105 106 115 116 117 118 119 120 121 122 130 131 132 133 134 135 136 137 138 146 147 148 149 150 151 152 153 154 162 163 164 165 166 167 168 169 170 178 179 180 181 182 183 184 185 186 194 195 196 197 198 199 200 201 202 210 211 212 213 214 215 216 217 218 226 227 228 229 230 231 232 233 234 242 243 244 245 246 247 248 249 250 255 219 0 67 0 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 255 219 0 67 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 255 221 0 4 0 1 255 218 0 12 3 1 0 2 17 3 17 0 63 0 252 95 175 242 156 255 0 191 131 255 217))
(defparameter *avm2-loader-jpeg-swf-bytes*
  (tsw-loader-image-swf *tsw-tiny-jpeg-bytes*))
(defconstant +avm2-loader-jpeg-size+ (length *avm2-loader-jpeg-swf-bytes*))
(defparameter *avm2-loader-jpeg-swf*
  (make-array +avm2-loader-jpeg-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm2-loader-jpeg-swf-bytes*))

;; A 64 x 64 nested SWF with two frames.  Frame 1 displays a red 50 x 50
;; square at 25,25 clipped to 1521 red pixels; frame 2 replaces it with blue.
(defparameter *hle-loader-swf-inner-bytes*
  (let* ((shape1 (tsw-tag 2 (append (tsw-u16 1) (tsw-rect 500 1500 500 1500)
                                    (list 1 0 255 0 0)
                                    (list 0)
                                    (list #x10)
                                    (tsw-shape-records))))
         (shape2 (tsw-tag 2 (append (tsw-u16 2) (tsw-rect 500 1500 500 1500)
                                    (list 1 0 0 0 255)
                                    (list 0)
                                    (list #x10)
                                    (tsw-shape-records))))
         (place1 (tsw-tag 26 (append (list 6 1 0 1 0)
                                     (tsw-matrix-identity))))
         (place2 (tsw-tag 26 (append (list 6 1 0 2 0)
                                     (tsw-matrix-identity))))
         (remove (tsw-tag 28 (tsw-u16 1)))
         (bg (tsw-tag 9 (list 0 0 0)))
         (show (tsw-tag 1 nil))
         (end (tsw-tag 0 nil))
         (tags (append bg shape1 shape2 place1 show remove place2 show end))
         (body (append (tsw-rect 0 1280 0 1280) (list 0 25) (tsw-u16 2) tags))
         (flen (+ 8 (length body))))
    (append (list 70 87 83 9) (tsw-u32 flen) body)))
;; A two-frame nested AVM1 SWF with the same shapes whose frame actions trace
;; and stop on frame 2.
(defparameter *hle-loader-avm1-inner-bytes*
  (let* ((shape1 (tsw-tag 2 (append (tsw-u16 1) (tsw-rect 500 1500 500 1500)
                                    (list 1 0 255 0 0)
                                    (list 0)
                                    (list #x10)
                                    (tsw-shape-records))))
         (shape2 (tsw-tag 2 (append (tsw-u16 2) (tsw-rect 500 1500 500 1500)
                                    (list 1 0 0 0 255)
                                    (list 0)
                                    (list #x10)
                                    (tsw-shape-records))))
         (place1 (tsw-tag 26 (append (list 6 1 0 1 0)
                                     (tsw-matrix-identity))))
         (place2 (tsw-tag 26 (append (list 6 1 0 2 0)
                                     (tsw-matrix-identity))))
         (remove (tsw-tag 28 (tsw-u16 1)))
         (bg (tsw-tag 9 (list 0 0 0)))
         (show (tsw-tag 1 nil))
         (end (tsw-tag 0 nil))
         (act1 (tsw-tag 12
                 (isa.avm1:avm1-assemble
                   '((isa.avm1::action-push (:str "nested avm1 f1"))
                     (isa.avm1::action-trace)))))
         (act2 (tsw-tag 12
                 (isa.avm1:avm1-assemble
                   '((isa.avm1::action-push (:str "nested avm1 f2"))
                     (isa.avm1::action-trace)
                     (isa.avm1::action-push (:i32 0) (:str "_root"))
                     (isa.avm1::action-get-variable)
                     (isa.avm1::action-push (:str "stop"))
                     (isa.avm1::action-call-method)
                     (isa.avm1::action-pop)))))
         (tags (append bg shape1 shape2 place1 act1 show remove place2 act2 show end))
         (body (append (tsw-rect 0 1280 0 1280) (list 0 25) (tsw-u16 2) tags))
         (flen (+ 8 (length body))))
    (append (list 70 87 83 9) (tsw-u32 flen) body)))
;; An AVM2 SWF that loads the nested SWF into a Loader with loadBytes.
(defparameter *avm2-loader-swf-bytes*
  (tsw-loader-swf *hle-loader-swf-inner-bytes*))
(defconstant +avm2-loader-swf-size+ (length *avm2-loader-swf-bytes*))
(defparameter *avm2-loader-swf*
  (make-array +avm2-loader-swf-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm2-loader-swf-bytes*))
(defparameter *avm2-loader-avm1-swf-bytes*
  (tsw-loader-script-swf *hle-loader-avm1-inner-bytes*))
(defconstant +avm2-loader-avm1-size+ (length *avm2-loader-avm1-swf-bytes*))
(defparameter *avm2-loader-avm1-swf*
  (make-array +avm2-loader-avm1-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm2-loader-avm1-swf-bytes*))

;; A two-frame nested SWF whose AVM2 document class Nested extends
;; MovieClip.  Its constructor traces, registers frame scripts for frames
;; 1 and 2 and an enterFrame listener.  Frame 2 traces and calls stop().
(defparameter *scripted-loader-swf-inner-bytes*
  (let* ((shape1 (tsw-tag 2 (append (tsw-u16 1) (tsw-rect 500 1500 500 1500)
                                    (list 1 0 255 0 0) (list 0)
                                    (list #x10) (tsw-shape-records))))
         (shape2 (tsw-tag 2 (append (tsw-u16 2) (tsw-rect 500 1500 500 1500)
                                    (list 1 0 0 0 255) (list 0)
                                    (list #x10) (tsw-shape-records))))
         (place1 (tsw-tag 26 (append (list 6 1 0 1 0) (tsw-matrix-identity))))
         (place2 (tsw-tag 26 (append (list 6 1 0 2 0) (tsw-matrix-identity))))
         (remove (tsw-tag 28 (tsw-u16 1)))
         (abc (isa.avm2:avm2-abc-bytes
                :strings '("trace" "Nested" "MovieClip" "onF1" "onF2"
                           "onEnter" "addFrameScript" "addEventListener"
                           "enterFrame" "nested ctor" "nested f1"
                           "nested f2" "nested ef" "stop")
                :namespaces '((22 1))
                :multinames (loop for i from 1 to 14 collect (list 7 1 i))
                :methods (list
                           '(:nparams 0 :locals 2 :maxstack 2
                             :code ((returnvoid)))
                           '(:nparams 0 :locals 2 :maxstack 8
                             :code ((getlocal_0) (pushscope)
                                    (getlocal_0) (constructsuper 0)
                                    (findpropstrict 1) (pushstring 10)
                                    (callpropvoid 1 1)
                                    (getlocal_0) (pushbyte 0) (getlocal_0)
                                    (getproperty 4) (callpropvoid 7 2)
                                    (getlocal_0) (pushbyte 1) (getlocal_0)
                                    (getproperty 5) (callpropvoid 7 2)
                                    (getlocal_0) (pushstring 9) (getlocal_0)
                                    (getproperty 6) (callpropvoid 8 2)
                                    (returnvoid)))
                           '(:nparams 0 :locals 2 :maxstack 4
                             :code ((getlocal_0) (pushscope)
                                    (findpropstrict 1) (pushstring 11)
                                    (callpropvoid 1 1) (returnvoid)))
                           '(:nparams 0 :locals 2 :maxstack 4
                             :code ((getlocal_0) (pushscope)
                                    (findpropstrict 1) (pushstring 12)
                                    (callpropvoid 1 1)
                                    (getlocal_0) (callpropvoid 14 0)
                                    (returnvoid)))
                           '(:nparams 1 :locals 2 :maxstack 4
                             :code ((getlocal_0) (pushscope)
                                    (findpropstrict 1) (pushstring 13)
                                    (callpropvoid 1 1) (returnvoid))))
                :classes (list '(:name 2 :super 3 :init 1
                                 :itraits ((:method 4 2) (:method 5 3)
                                           (:method 6 4))))
                :scripts (list '(:init 0 :straits ((:class 2 0))))))
         (abc-tag (tsw-tag 82 (append (tsw-u32 1) (list 0) abc)))
         (sym-tag (tsw-tag 76 (append (tsw-u16 1) (tsw-u16 0)
                                      (loop for ch across "Nested"
                                            collect (char-code ch)) (list 0))))
         (fa (tsw-tag 69 (tsw-u32 #x00000008)))
         (bg (tsw-tag 9 (list 0 0 0)))
         (show (tsw-tag 1 nil))
         (end (tsw-tag 0 nil))
         (tags (append fa bg shape1 shape2 abc-tag sym-tag place1 show
                       remove place2 show end))
         (body (append (tsw-rect 0 1280 0 1280) (list 0 25)
                       (tsw-u16 2) tags))
         (flen (+ 8 (length body))))
    (append (list 70 87 83 9) (tsw-u32 flen) body)))
(defparameter *avm2-loader-script-swf-bytes*
  (tsw-loader-script-swf *scripted-loader-swf-inner-bytes*))
(defconstant +avm2-loader-script-size+ (length *avm2-loader-script-swf-bytes*))
(defparameter *avm2-loader-script-swf*
  (make-array +avm2-loader-script-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm2-loader-script-swf-bytes*))

;; An AVM2 SWF with a black 100 x 100 stage: frame 1 places a DefineShape (a
;; red 50 x 50 square at 25,25) and runs a minimal script that returns.
(defparameter *avm2-timeline-swf-bytes*
  (let* ((shape (tsw-tag 2 (append (tsw-u16 1) (tsw-rect 500 1500 500 1500)
                                   (list 1 0 255 0 0)
                                   (list 0)
                                   (list #x10)
                                   (tsw-shape-records))))
         (place (tsw-tag 26 (append (list 6 1 0 1 0) (tsw-matrix-identity))))
         (abc (isa.avm2:avm2-abc-bytes
                :methods (list '(:nparams 0 :locals 2 :maxstack 2
                                 :code ((returnvoid))))))
         (abc-tag (tsw-tag 82 (append (tsw-u32 1) (list 0) abc)))
         (fa (tsw-tag 69 (tsw-u32 #x00000008)))
         (bg (tsw-tag 9 (list 0 0 0)))
         (show (tsw-tag 1 nil))
         (end (tsw-tag 0 nil))
         (tags (append fa bg shape place abc-tag show end))
         (body (append (tsw-rect 0 2000 0 2000) (list 0 25) (tsw-u16 1) tags))
         (flen (+ 8 (length body))))
    (append (list 70 87 83 9) (tsw-u32 flen) body)))
(defconstant +avm2-timeline-size+ (length *avm2-timeline-swf-bytes*))
(defparameter *avm2-timeline-swf*
  (make-array +avm2-timeline-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm2-timeline-swf-bytes*))

;; An AVM2 SWF whose document constructor registers two frame scripts in one
;; addFrameScript call: frame 0 traces frame-a and frame 1 traces frame-b.
(defparameter *avm2-fs-swf-bytes*
  (isa.avm2:avm2-swf-bytes
    (isa.avm2:avm2-abc-bytes
      :strings '("trace" "Main" "MovieClip" "onA" "onB" "addFrameScript"
                 "frame-a" "frame-b")
      :namespaces '((22 1))
      :multinames (loop for i from 1 to 8 collect (list 7 1 i))
      :methods (list
                 '(:nparams 0 :locals 2 :maxstack 2
                   :code ((returnvoid)))
                 '(:nparams 0 :locals 2 :maxstack 8
                   :code ((getlocal_0) (pushscope)
                          (getlocal_0) (constructsuper 0)
                          (getlocal_0) (pushbyte 0)
                          (getlocal_0) (getproperty 4)
                          (pushbyte 1)
                          (getlocal_0) (getproperty 5)
                          (callpropvoid 6 4)
                          (returnvoid)))
                 '(:nparams 0 :locals 2 :maxstack 4
                   :code ((getlocal_0) (pushscope)
                          (findpropstrict 1) (pushstring 7)
                          (callpropvoid 1 1) (returnvoid)))
                 '(:nparams 0 :locals 2 :maxstack 4
                   :code ((getlocal_0) (pushscope)
                          (findpropstrict 1) (pushstring 8)
                          (callpropvoid 1 1) (returnvoid))))
      :classes (list '(:name 2 :super 3 :init 1
                       :itraits ((:method 4 2) (:method 5 3))))
      :scripts (list '(:init 0 :straits ((:class 2 0)))))
    :symbols '((0 "Main"))
    :frames 2
    :extra-tags (list (tsw-tag 1 nil))))
(defconstant +avm2-fs-size+ (length *avm2-fs-swf-bytes*))
(defparameter *avm2-fs-swf*
  (make-array +avm2-fs-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm2-fs-swf-bytes*))

;; An AVM2 document that stops on frame 1, creates an empty child clip,
;; listens for enterFrame on that child and complete on the root loaderInfo,
;; then plays the root on the first child tick.
(defparameter *avm2-ef-swf-bytes*
  (isa.avm2:avm2-swf-bytes
    (isa.avm2:avm2-abc-bytes
      :strings '("trace" "Main" "MovieClip" "onTick" "onDone"
                 "createEmptyMovieClip" "addEventListener" "enterFrame"
                 "complete" "stop" "play" "tick" "done" "n" "mc"
                 "loaderInfo" "type")
      :namespaces '((22 1))
      :multinames (loop for i from 1 to 17 collect (list 7 1 i))
      :methods (list
                 '(:nparams 0 :locals 2 :maxstack 2
                   :code ((returnvoid)))
                 '(:nparams 0 :locals 2 :maxstack 8
                   :code ((getlocal_0) (pushscope)
                          (getlocal_0) (constructsuper 0)
                          (getlocal_0) (callpropvoid 10 0)
                          (getlocal_0) (pushstring 15) (pushbyte 1)
                          (callproperty 6 2) (setlocal_1)
                          (getlocal_1) (pushstring 8)
                          (getlocal_0) (getproperty 4)
                          (callpropvoid 7 2)
                          (getlocal_0) (getproperty 16) (pushstring 9)
                          (getlocal_0) (getproperty 5)
                          (callpropvoid 7 2)
                          (returnvoid)))
                 '(:nparams 1 :locals 2 :maxstack 6
                   :code ((getlocal_0) (pushscope)
                          (findpropstrict 1) (pushstring 12)
                          (getlocal_1) (getproperty 17)
                          (callpropvoid 1 2)
                          (getlocal_0) (getlocal_0) (getproperty 14)
                          (pushbyte 1) (add) (setproperty 14)
                          (getlocal_0) (callpropvoid 11 0)
                          (returnvoid)))
                 '(:nparams 1 :locals 2 :maxstack 4
                   :code ((getlocal_0) (pushscope)
                          (findpropstrict 1) (pushstring 13)
                          (callpropvoid 1 1) (returnvoid))))
      :classes (list '(:name 2 :super 3 :init 1
                       :itraits ((:method 4 2) (:method 5 3))))
      :scripts (list '(:init 0 :straits ((:class 2 0)))))
    :symbols '((0 "Main"))
    :frames 2
    :extra-tags (list (tsw-tag 1 nil))))
(defconstant +avm2-ef-size+ (length *avm2-ef-swf-bytes*))
(defparameter *avm2-ef-swf*
  (make-array +avm2-ef-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm2-ef-swf-bytes*))

;; An AVM2 SWF with the document class Main and a placed DefineSprite mapped
;; to the class Clip by SymbolClass.  The sprite holds a red 50 x 50 square.
;; Main reads the placed clip name and its parent name and sets clip.made = 42;
;; the Clip constructor then traces its own name and the mark Main set.
(defparameter *avm2-clip-swf-bytes*
  (let* ((shape (tsw-tag 2 (append (tsw-u16 1) (tsw-rect 500 1500 500 1500)
                                   (list 1 0 255 0 0)
                                   (list 0)
                                   (list #x10)
                                   (tsw-shape-records))))
         (place-inner (tsw-tag 26 (append (list 6 1 0 1 0) (tsw-matrix-identity))))
         (show (tsw-tag 1 nil))
         (end (tsw-tag 0 nil))
         (sprite (tsw-tag 39 (append (tsw-u16 2) (tsw-u16 1)
                                     place-inner show end)))
         (place-root (tsw-tag 26 (append (list 38 1 0 2 0)
                                         (tsw-matrix-identity)
                                         (loop for ch across "clip"
                                               collect (char-code ch))
                                         (list 0)))))
    (isa.avm2:avm2-swf-bytes
      (isa.avm2:avm2-abc-bytes
        :strings '("trace" "Main" "MovieClip" "Clip" "clip" "name" "parent"
                   "made" "clip ctor")
        :namespaces '((22 1))
        :multinames (loop for i from 1 to 8 collect (list 7 1 i))
        :methods (list
                   '(:nparams 0 :locals 2 :maxstack 2
                     :code ((returnvoid)))
                   '(:nparams 0 :locals 2 :maxstack 6
                     :code ((getlocal_0) (pushscope)
                            (getlocal_0) (constructsuper 0)
                            (getlocal_0) (getproperty 5) (setlocal_1)
                            (findpropstrict 1)
                            (getlocal_1) (getproperty 6)
                            (callpropvoid 1 1)
                            (getlocal_1) (pushbyte 42) (setproperty 8)
                            (findpropstrict 1)
                            (getlocal_1) (getproperty 7) (getproperty 6)
                            (callpropvoid 1 1)
                            (returnvoid)))
                   '(:nparams 0 :locals 2 :maxstack 5
                     :code ((getlocal_0) (pushscope)
                            (getlocal_0) (constructsuper 0)
                            (findpropstrict 1) (pushstring 9) (callpropvoid 1 1)
                            (findpropstrict 1) (getlocal_0) (getproperty 6)
                            (callpropvoid 1 1)
                            (findpropstrict 1) (getlocal_0) (getproperty 8)
                            (callpropvoid 1 1)
                            (returnvoid))))
        :classes (list '(:name 2 :super 3 :init 1 :itraits nil)
                       '(:name 4 :super 3 :init 2 :itraits nil))
        :scripts (list '(:init 0 :straits ((:class 2 0) (:class 4 1)))))
      :symbols '((0 "Main") (2 "Clip"))
      :extra-tags (list shape sprite place-root))))
(defconstant +avm2-clip-size+ (length *avm2-clip-swf-bytes*))
(defparameter *avm2-clip-swf*
  (make-array +avm2-clip-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm2-clip-swf-bytes*))

;; An AVM2 SWF that calls an instance method through callmethod by dispatch id
;; and a static method through callstatic by method index.  Strings are 1-based:
;; 1 trace, 2 Main, 3 MovieClip, 4 m1, 5 m2, 6 inst arg, 7 static arg.
(defparameter *avm2-call-swf-bytes*
  (isa.avm2:avm2-swf-bytes
    (isa.avm2:avm2-abc-bytes
      :strings '("trace" "Main" "MovieClip" "m1" "m2" "inst arg" "static arg")
      :namespaces '((22 1))
      :multinames (loop for i from 1 to 7 collect (list 7 1 i))
      :methods (list
                 '(:nparams 0 :locals 2 :maxstack 2
                   :code ((returnvoid)))
                 '(:nparams 0 :locals 2 :maxstack 8
                   :code ((getlocal_0) (pushscope)
                          (getlocal_0) (constructsuper 0)
                          (findpropstrict 1)
                          (getlocal_0) (pushstring 6) (callmethod 1 1)
                          (callpropvoid 1 1)
                          (findpropstrict 1)
                          (getlex 2) (pushstring 7) (callstatic 3 1)
                          (callpropvoid 1 1)
                          (returnvoid)))
                 '(:nparams 1 :locals 2 :maxstack 4
                   :code ((getlocal_0) (pushscope)
                          (getlocal_1) (returnvalue)))
                 '(:nparams 1 :locals 2 :maxstack 4
                   :code ((getlocal_0) (pushscope)
                          (getlocal_1) (returnvalue))))
      :classes (list '(:name 2 :super 3 :init 1
                       :itraits ((:method 4 2 1))
                       :ctraits ((:method 5 3 2))))
      :scripts (list '(:init 0 :straits ((:class 2 0)))))
    :symbols '((0 "Main"))))
(defconstant +avm2-call-size+ (length *avm2-call-swf-bytes*))
(defparameter *avm2-call-swf*
  (make-array +avm2-call-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm2-call-swf-bytes*))

;; An AVM2 SWF whose document class Main registers a keyDown listener and a
;; mouseDown listener on the stage and traces the event fields.  Strings are
;; 1-based: 1 trace, 2 Main, 3 MovieClip, 4 stage, 5 onKey, 6 onMouse,
;; 7 keyDown, 8 mouseDown, 9 addEventListener, 10 type, 11 keyCode,
;; 12 stageX, 13 stageY.
(defparameter *avm2-input-swf-bytes*
  (isa.avm2:avm2-swf-bytes
    (isa.avm2:avm2-abc-bytes
      :strings '("trace" "Main" "MovieClip" "stage" "onKey" "onMouse"
                 "keyDown" "mouseDown" "addEventListener" "type" "keyCode"
                 "stageX" "stageY")
      :namespaces '((22 1))
      :multinames (loop for i from 1 to 13 collect (list 7 1 i))
      :methods (list
                 '(:nparams 0 :locals 2 :maxstack 2
                   :code ((returnvoid)))
                 '(:nparams 0 :locals 2 :maxstack 6
                   :code ((getlocal_0) (pushscope)
                          (getlocal_0) (constructsuper 0)
                          (getlocal_0) (getproperty 4) (setlocal_1)
                          (getlocal_1) (pushstring 7)
                          (getlocal_0) (getproperty 5)
                          (callpropvoid 9 2)
                          (getlocal_1) (pushstring 8)
                          (getlocal_0) (getproperty 6)
                          (callpropvoid 9 2)
                          (returnvoid)))
                 '(:nparams 1 :locals 2 :maxstack 4
                   :code ((getlocal_0) (pushscope)
                          (findpropstrict 1)
                          (getlocal_1) (getproperty 10)
                          (callpropvoid 1 1)
                          (findpropstrict 1)
                          (getlocal_1) (getproperty 11)
                          (callpropvoid 1 1)
                          (returnvoid)))
                 '(:nparams 1 :locals 2 :maxstack 4
                   :code ((getlocal_0) (pushscope)
                          (findpropstrict 1)
                          (getlocal_1) (getproperty 10)
                          (callpropvoid 1 1)
                          (findpropstrict 1)
                          (getlocal_1) (getproperty 12)
                          (callpropvoid 1 1)
                          (findpropstrict 1)
                          (getlocal_1) (getproperty 13)
                          (callpropvoid 1 1)
                          (returnvoid))))
      :classes (list '(:name 2 :super 3 :init 1
                       :itraits ((:method 5 2) (:method 6 3))))
      :scripts (list '(:init 0 :straits ((:class 2 0)))))
    :symbols '((0 "Main"))))
(defconstant +avm2-input-size+ (length *avm2-input-swf-bytes*))
(defparameter *avm2-input-swf*
  (make-array +avm2-input-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm2-input-swf-bytes*))

;; An AVM2 SWF that serializes a plain object containing numeric, string,
;; boolean, null, array, nested object, ByteArray and Date properties with
;; ByteArray.writeObject, resets the position and reads it back.  Strings are
;; 1-based: 1 trace, 2 Object, 3 a, 4 s, 5 n, 6 b, 7 z, 8 arr, 9 inner, 10 v,
;; 11 bb, 12 ByteArray, 13 writeObject, 14 readObject, 15 position, 16 length,
;; 17 hello, 18 nested, 19 date, 20 getTime, 21 back, 22 readByte, 23 Date,
;; 24 writeByte, 25 Array.
(defparameter *avm2-amf-swf-bytes*
  (isa.avm2:avm2-swf-bytes
    (isa.avm2:avm2-abc-bytes
      :strings '("trace" "Object" "a" "s" "n" "b" "z" "arr" "inner" "v"
                 "bb" "ByteArray" "writeObject" "readObject" "position"
                 "length" "hello" "nested" "date" "getTime" "back"
                 "readByte" "Date" "writeByte" "Array")
      :namespaces '((22 1))
      :multinames (loop for i from 1 to 25 collect (list 7 1 i))
      :doubles '(1.5 0.0)
      :methods (list
                 '(:nparams 0 :locals 8 :maxstack 8
                   :code ((findpropstrict 2) (constructprop 2 0) (setlocal_1)
                          (getlocal_1) (pushbyte 42) (setproperty 3)
                          (getlocal_1) (pushstring 17) (setproperty 4)
                          (getlocal_1) (pushdouble 1) (setproperty 5)
                          (getlocal_1) (pushtrue) (setproperty 6)
                          (getlocal_1) (pushnull) (setproperty 7)
                          (findpropstrict 25) (pushstring 17) (pushbyte 7)
                          (constructprop 25 2) (setlocal_2)
                          (getlocal_1) (getlocal_2) (setproperty 8)
                          (findpropstrict 2) (constructprop 2 0) (setlocal_3)
                          (getlocal_3) (pushbyte 9) (setproperty 10)
                          (getlocal_1) (getlocal_3) (setproperty 9)
                          (findpropstrict 12) (constructprop 12 0) (setlocal 4)
                          (getlocal 4) (pushbyte 77) (callpropvoid 24 1)
                          (getlocal 4) (pushbyte 88) (callpropvoid 24 1)
                          (getlocal_1) (getlocal 4) (setproperty 11)
                          (findpropstrict 23) (pushbyte 0)
                          (constructprop 23 1) (setlocal 5)
                          (getlocal_1) (getlocal 5) (setproperty 19)
                          (findpropstrict 12) (constructprop 12 0) (setlocal 6)
                          (getlocal 6) (getlocal_1) (callpropvoid 13 1)
                          (findpropstrict 1) (getlocal 6) (getproperty 16)
                          (callpropvoid 1 1)
                          (getlocal 6) (pushbyte 0) (setproperty 15)
                          (getlocal 6) (callproperty 14 0) (setlocal 7)
                          (findpropstrict 1) (getlocal 7) (getproperty 3)
                          (callpropvoid 1 1)
                          (findpropstrict 1) (getlocal 7) (getproperty 4)
                          (callpropvoid 1 1)
                          (findpropstrict 1) (getlocal 7) (getproperty 5)
                          (callpropvoid 1 1)
                          (findpropstrict 1) (getlocal 7) (getproperty 6)
                          (callpropvoid 1 1)
                          (findpropstrict 1) (getlocal 7) (getproperty 7)
                          (callpropvoid 1 1)
                          (findpropstrict 1) (getlocal 7) (getproperty 8)
                          (getproperty 16) (callpropvoid 1 1)
                          (findpropstrict 1) (getlocal 7) (getproperty 9)
                          (getproperty 10) (callpropvoid 1 1)
                          (findpropstrict 1) (getlocal 7) (getproperty 11)
                          (getproperty 16) (callpropvoid 1 1)
                          (findpropstrict 1) (getlocal 7) (getproperty 11)
                          (callproperty 22 0) (callpropvoid 1 1)
                          (findpropstrict 1) (getlocal 7) (getproperty 19)
                          (callproperty 20 0) (callpropvoid 1 1)
                          (findpropstrict 1) (getlocal 6) (getproperty 15)
                          (callpropvoid 1 1)
                          (returnvoid)))))))
(defconstant +avm2-amf-size+ (length *avm2-amf-swf-bytes*))
(defparameter *avm2-amf-swf*
  (make-array +avm2-amf-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm2-amf-swf-bytes*))

;; An AVM2 SWF that opens the SharedObject slot "xspe_so_test", clears
;; stale state, fills data properties counter=7, label="persist", flag=true
;; and arr=["item",42], flushes it and traces both the flush status and the
;; encoded size.  Strings are 1-based: 1 trace, 2 SharedObject, 3 getLocal,
;; 4 clear, 5 data, 6 counter, 7 label, 8 flag, 9 arr, 10 Array, 11 flush,
;; 12 getSize, 13 xspe_so_test, 14 item, 15 persist.
(defparameter *avm2-so-write-swf-bytes*
  (isa.avm2:avm2-swf-bytes
    (isa.avm2:avm2-abc-bytes
      :strings '("trace" "SharedObject" "getLocal" "clear" "data"
                 "counter" "label" "flag" "arr" "Array" "flush"
                 "getSize" "xspe_so_test" "item" "persist")
      :namespaces '((22 1))
      :multinames (loop for i from 1 to 12 collect (list 7 1 i))
      :methods (list
                 '(:nparams 0 :locals 5 :maxstack 8
                   :code ((findpropstrict 1)
                          (getlex 2)
                          (pushstring 13)
                          (callproperty 3 1)
                          (setlocal_1)
                          (getlocal_1) (callpropvoid 4 0)
                          (getlocal_1) (getproperty 5) (pushbyte 7) (setproperty 6)
                          (getlocal_1) (getproperty 5) (pushstring 15) (setproperty 7)
                          (getlocal_1) (getproperty 5) (pushtrue) (setproperty 8)
                          (findpropstrict 10) (pushstring 14) (pushbyte 42)
                          (constructprop 10 2) (setlocal_2)
                          (getlocal_1) (getproperty 5) (getlocal_2) (setproperty 9)
                          (getlocal_1) (callproperty 11 0) (setlocal_3)
                          (findpropstrict 1) (getlocal_3) (callpropvoid 1 1)
                          (getlocal_1) (callproperty 12 0) (setlocal 4)
                          (findpropstrict 1) (getlocal 4) (callpropvoid 1 1)
                          (returnvoid)))))))
(defconstant +avm2-so-write-size+ (length *avm2-so-write-swf-bytes*))
(defparameter *avm2-so-write-swf*
  (make-array +avm2-so-write-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm2-so-write-swf-bytes*))

;; A second AVM2 movie that reopens the same slot in a fresh VM, traces the
;; persisted counter, label, flag and arr.length, then clears the slot.
;; Strings: 1 trace, 2 SharedObject, 3 getLocal, 4 data, 5 counter, 6 label,
;; 7 flag, 8 arr, 9 length, 10 clear, 11 xspe_so_test.
(defparameter *avm2-so-read-swf-bytes*
  (isa.avm2:avm2-swf-bytes
    (isa.avm2:avm2-abc-bytes
      :strings '("trace" "SharedObject" "getLocal" "data" "counter"
                 "label" "flag" "arr" "length" "clear" "xspe_so_test")
      :namespaces '((22 1))
      :multinames (loop for i from 1 to 10 collect (list 7 1 i))
      :methods (list
                 '(:nparams 0 :locals 2 :maxstack 8
                   :code ((findpropstrict 1)
                          (getlex 2)
                          (pushstring 11)
                          (callproperty 3 1)
                          (setlocal_1)
                          (findpropstrict 1) (getlocal_1) (getproperty 4)
                          (getproperty 5) (callpropvoid 1 1)
                          (findpropstrict 1) (getlocal_1) (getproperty 4)
                          (getproperty 6) (callpropvoid 1 1)
                          (findpropstrict 1) (getlocal_1) (getproperty 4)
                          (getproperty 7) (callpropvoid 1 1)
                          (findpropstrict 1) (getlocal_1) (getproperty 4)
                          (getproperty 8) (getproperty 9) (callpropvoid 1 1)
                          (getlocal_1) (callpropvoid 10 0)
                          (returnvoid)))))))
(defconstant +avm2-so-read-size+ (length *avm2-so-read-swf-bytes*))
(defparameter *avm2-so-read-swf*
  (make-array +avm2-so-read-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm2-so-read-swf-bytes*))

;; A third AVM2 movie that reopens the same slot after clear and traces
;; data.counter to confirm the persisted slot was removed.  Strings are
;; 1-based: 1 trace, 2 SharedObject, 3 getLocal, 4 data, 5 counter,
;; 6 xspe_so_test.
(defparameter *avm2-so-gone-swf-bytes*
  (isa.avm2:avm2-swf-bytes
    (isa.avm2:avm2-abc-bytes
      :strings '("trace" "SharedObject" "getLocal" "data" "counter"
                 "xspe_so_test")
      :namespaces '((22 1))
      :multinames (loop for i from 1 to 5 collect (list 7 1 i))
      :methods (list
                 '(:nparams 0 :locals 2 :maxstack 6
                   :code ((findpropstrict 1)
                          (getlex 2)
                          (pushstring 6)
                          (callproperty 3 1)
                          (setlocal_1)
                          (findpropstrict 1) (getlocal_1) (getproperty 4)
                          (getproperty 5) (callpropvoid 1 1)
                          (returnvoid)))))))
(defconstant +avm2-so-gone-size+ (length *avm2-so-gone-swf-bytes*))
(defparameter *avm2-so-gone-swf*
  (make-array +avm2-so-gone-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm2-so-gone-swf-bytes*))

;; An AVM2 SWF whose array literal comes from the newarray opcode rather
;; than the Array constructor.  It traces the literal length, writes it
;; with ByteArray.writeObject, reads it back and traces the decoded
;; length, which requires the literal object to carry the Array class.
;; Strings are 1-based: 1 trace, 2 length, 3 ByteArray, 4 writeObject,
;; 5 position, 6 readObject.
(defparameter *avm2-arrlit-swf-bytes*
  (isa.avm2:avm2-swf-bytes
    (isa.avm2:avm2-abc-bytes
      :strings '("trace" "length" "ByteArray" "writeObject" "position"
                 "readObject")
      :namespaces '((22 1))
      :multinames (loop for i from 1 to 6 collect (list 7 1 i))
      :methods (list
                 '(:nparams 0 :locals 4 :maxstack 8
                   :code ((pushbyte 11) (pushbyte 22) (pushbyte 33)
                          (newarray 3) (setlocal_1)
                          (findpropstrict 1) (getlocal_1) (getproperty 2)
                          (callpropvoid 1 1)
                          (findpropstrict 3) (constructprop 3 0) (setlocal_2)
                          (getlocal_2) (getlocal_1) (callpropvoid 4 1)
                          (getlocal_2) (pushbyte 0) (setproperty 5)
                          (getlocal_2) (callproperty 6 0) (setlocal_3)
                          (findpropstrict 1) (getlocal_3) (getproperty 2)
                          (callpropvoid 1 1)
                          (returnvoid)))))))
(defconstant +avm2-arrlit-size+ (length *avm2-arrlit-swf-bytes*))
(defparameter *avm2-arrlit-swf*
  (make-array +avm2-arrlit-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm2-arrlit-swf-bytes*))

;; An AVM2 SWF that reads spec AMF3 U29 integer encodings with two-byte
;; and four-byte forms, then writes 300 and traces the encoded bytes and
;; decoded value.  Strings are 1-based: 1 trace, 2 ByteArray, 3 writeByte,
;; 4 position, 5 readObject, 6 writeObject, 7 length, 8 readByte.
(defparameter *avm2-amf-u29-swf-bytes*
  (isa.avm2:avm2-swf-bytes
    (isa.avm2:avm2-abc-bytes
      :strings '("trace" "ByteArray" "writeByte" "position" "readObject"
                 "writeObject" "length" "readByte")
      :namespaces '((22 1))
      :multinames (loop for i from 1 to 8 collect (list 7 1 i))
      :methods (list
                 '(:nparams 0 :locals 2 :maxstack 8
                   :code ((findpropstrict 2) (constructprop 2 0) (setlocal_1)
                          (getlocal_1) (pushbyte 4) (callpropvoid 3 1)
                          (getlocal_1) (pushshort 130) (callpropvoid 3 1)
                          (getlocal_1) (pushbyte 44) (callpropvoid 3 1)
                          (getlocal_1) (pushbyte 0) (setproperty 4)
                          (findpropstrict 1) (getlocal_1) (callproperty 5 0)
                          (callpropvoid 1 1)
                          (findpropstrict 2) (constructprop 2 0) (setlocal_1)
                          (getlocal_1) (pushbyte 4) (callpropvoid 3 1)
                          (getlocal_1) (pushshort 255) (callpropvoid 3 1)
                          (getlocal_1) (pushshort 255) (callpropvoid 3 1)
                          (getlocal_1) (pushshort 255) (callpropvoid 3 1)
                          (getlocal_1) (pushshort 255) (callpropvoid 3 1)
                          (getlocal_1) (pushbyte 0) (setproperty 4)
                          (findpropstrict 1) (getlocal_1) (callproperty 5 0)
                          (callpropvoid 1 1)
                          (findpropstrict 2) (constructprop 2 0) (setlocal_1)
                          (getlocal_1) (pushshort 300) (callpropvoid 6 1)
                          (findpropstrict 1) (getlocal_1) (getproperty 7)
                          (callpropvoid 1 1)
                          (getlocal_1) (pushbyte 0) (setproperty 4)
                          (findpropstrict 1) (getlocal_1) (callproperty 8 0)
                          (callpropvoid 1 1)
                          (findpropstrict 1) (getlocal_1) (callproperty 8 0)
                          (callpropvoid 1 1)
                          (findpropstrict 1) (getlocal_1) (callproperty 8 0)
                          (callpropvoid 1 1)
                          (getlocal_1) (pushbyte 0) (setproperty 4)
                          (findpropstrict 1) (getlocal_1) (callproperty 5 0)
                          (callpropvoid 1 1)
                          (returnvoid)))))))
(defconstant +avm2-amf-u29-size+ (length *avm2-amf-u29-swf-bytes*))
(defparameter *avm2-amf-u29-swf*
  (make-array +avm2-amf-u29-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm2-amf-u29-swf-bytes*))

;; An AVM2 SWF that round trips an XML value through ByteArray AMF3 and
;; decodes a hand-encoded XML value.  Strings are 1-based: 1 trace, 2 XML,
;; 3 ByteArray, 4 writeObject, 5 position, 6 readObject, 7 toXMLString,
;; 8 writeByte, 9 markup, 10 xmarkup, 11 length.
(defparameter *avm2-amf-xml-swf-bytes*
  (isa.avm2:avm2-swf-bytes
    (isa.avm2:avm2-abc-bytes
      :strings '("trace" "XML" "ByteArray" "writeObject" "position"
                 "readObject" "toXMLString" "writeByte"
                 "<root><a>hi</a></root>" "<x/>" "length")
      :namespaces '((22 1))
      :multinames (loop for i from 1 to 11 collect (list 7 1 i))
      :methods (list
                 '(:nparams 0 :locals 4 :maxstack 10
                   :code ((findpropstrict 2) (pushstring 9)
                          (constructprop 2 1) (setlocal_1)
                          (findpropstrict 3) (constructprop 3 0) (setlocal_2)
                          (getlocal_2) (getlocal_1) (callpropvoid 4 1)
                          (findpropstrict 1) (getlocal_2) (getproperty 11)
                          (callpropvoid 1 1)
                          (getlocal_2) (pushbyte 0) (setproperty 5)
                          (getlocal_2) (callproperty 6 0) (setlocal_3)
                          (findpropstrict 1) (getlocal_3) (callproperty 7 0)
                          (callpropvoid 1 1)
                          (findpropstrict 3) (constructprop 3 0) (setlocal_2)
                          (getlocal_2) (pushbyte 11) (callpropvoid 8 1)
                          (getlocal_2) (pushbyte 9) (callpropvoid 8 1)
                          (getlocal_2) (pushbyte 60) (callpropvoid 8 1)
                          (getlocal_2) (pushbyte 120) (callpropvoid 8 1)
                          (getlocal_2) (pushbyte 47) (callpropvoid 8 1)
                          (getlocal_2) (pushbyte 62) (callpropvoid 8 1)
                          (getlocal_2) (pushbyte 0) (setproperty 5)
                          (getlocal_2) (callproperty 6 0) (setlocal_3)
                          (findpropstrict 1) (getlocal_3) (callproperty 7 0)
                          (callpropvoid 1 1)
                          (returnvoid)))))))
(defconstant +avm2-amf-xml-size+ (length *avm2-amf-xml-swf-bytes*))
(defparameter *avm2-amf-xml-swf*
  (make-array +avm2-amf-xml-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm2-amf-xml-swf-bytes*))

;; An AVM2 SWF that reads an AMF3 Vector.<int> and a Vector.<Object>
;; stream and writes each decoded vector back.  Strings are 1-based:
;; 1 trace, 2 ByteArray, 3 writeByte, 4 position, 5 readObject, 6 length,
;; 7 join, 8 comma, 9 writeObject.
(defparameter *avm2-amf-vec-swf-bytes*
  (isa.avm2:avm2-swf-bytes
    (isa.avm2:avm2-abc-bytes
      :strings '("trace" "ByteArray" "writeByte" "position" "readObject"
                 "length" "join" "," "writeObject")
      :namespaces '((22 1))
      :multinames (loop for i from 1 to 9 collect (list 7 1 i))
      :methods (list
                 '(:nparams 0 :locals 3 :maxstack 10
                   :code ((findpropstrict 2) (constructprop 2 0) (setlocal_1)
                          (getlocal_1) (pushbyte 13) (callpropvoid 3 1)
                          (getlocal_1) (pushbyte 7) (callpropvoid 3 1)
                          (getlocal_1) (pushbyte 0) (callpropvoid 3 1)
                          (getlocal_1) (pushbyte 0) (callpropvoid 3 1)
                          (getlocal_1) (pushbyte 0) (callpropvoid 3 1)
                          (getlocal_1) (pushbyte 0) (callpropvoid 3 1)
                          (getlocal_1) (pushbyte 1) (callpropvoid 3 1)
                          (getlocal_1) (pushbyte 0) (callpropvoid 3 1)
                          (getlocal_1) (pushbyte 0) (callpropvoid 3 1)
                          (getlocal_1) (pushbyte 0) (callpropvoid 3 1)
                          (getlocal_1) (pushbyte 2) (callpropvoid 3 1)
                          (getlocal_1) (pushbyte 0) (callpropvoid 3 1)
                          (getlocal_1) (pushbyte 0) (callpropvoid 3 1)
                          (getlocal_1) (pushbyte 1) (callpropvoid 3 1)
                          (getlocal_1) (pushbyte 44) (callpropvoid 3 1)
                          (getlocal_1) (pushbyte 0) (setproperty 4)
                          (getlocal_1) (callproperty 5 0) (setlocal_2)
                                                    (findpropstrict 1) (getlocal_2) (pushstring 8)
                          (callproperty 7 1) (callpropvoid 1 1)
                          (findpropstrict 2) (constructprop 2 0) (setlocal_1)
                          (getlocal_1) (getlocal_2) (callpropvoid 9 1)
                          (findpropstrict 1) (getlocal_1) (getproperty 6)
                          (callpropvoid 1 1)
                          (getlocal_1) (pushbyte 0) (setproperty 4)
                          (getlocal_1) (callproperty 5 0) (setlocal_2)
                          (findpropstrict 1) (getlocal_2) (pushstring 8)
                          (callproperty 7 1) (callpropvoid 1 1)
                          (findpropstrict 2) (constructprop 2 0) (setlocal_1)
                          (getlocal_1) (pushbyte 16) (callpropvoid 3 1)
                          (getlocal_1) (pushbyte 5) (callpropvoid 3 1)
                          (getlocal_1) (pushbyte 0) (callpropvoid 3 1)
                          (getlocal_1) (pushbyte 3) (callpropvoid 3 1)
                          (getlocal_1) (pushbyte 42) (callpropvoid 3 1)
                          (getlocal_1) (pushbyte 6) (callpropvoid 3 1)
                          (getlocal_1) (pushbyte 5) (callpropvoid 3 1)
                          (getlocal_1) (pushbyte 104) (callpropvoid 3 1)
                          (getlocal_1) (pushbyte 105) (callpropvoid 3 1)
                          (getlocal_1) (pushbyte 4) (callpropvoid 3 1)
                          (getlocal_1) (pushbyte 9) (callpropvoid 3 1)
                          (getlocal_1) (pushbyte 0) (setproperty 4)
                          (getlocal_1) (callproperty 5 0) (setlocal_2)
                                                    (findpropstrict 1) (getlocal_2) (pushstring 8)
                          (callproperty 7 1) (callpropvoid 1 1)
                          (findpropstrict 2) (constructprop 2 0) (setlocal_1)
                          (getlocal_1) (getlocal_2) (callpropvoid 9 1)
                          (findpropstrict 1) (getlocal_1) (getproperty 6)
                          (callpropvoid 1 1)
                          (getlocal_1) (pushbyte 0) (setproperty 4)
                          (getlocal_1) (callproperty 5 0) (setlocal_2)
                          (findpropstrict 1) (getlocal_2) (pushstring 8)
                          (callproperty 7 1) (callpropvoid 1 1)
                          ;; Vector.<uint> with 4000000000
                          (findpropstrict 2) (constructprop 2 0) (setlocal_1)
                          (getlocal_1) (pushbyte 14) (callpropvoid 3 1)
                          (getlocal_1) (pushbyte 3) (callpropvoid 3 1)
                          (getlocal_1) (pushbyte 0) (callpropvoid 3 1)
                          (getlocal_1) (pushshort 238) (callpropvoid 3 1)
                          (getlocal_1) (pushbyte 107) (callpropvoid 3 1)
                          (getlocal_1) (pushbyte 40) (callpropvoid 3 1)
                          (getlocal_1) (pushbyte 0) (callpropvoid 3 1)
                          (getlocal_1) (pushbyte 0) (setproperty 4)
                          (getlocal_1) (callproperty 5 0) (setlocal_2)
                          (findpropstrict 1) (getlocal_2) (pushstring 8)
                          (callproperty 7 1) (callpropvoid 1 1)
                          (findpropstrict 2) (constructprop 2 0) (setlocal_1)
                          (getlocal_1) (getlocal_2) (callpropvoid 9 1)
                          (findpropstrict 1) (getlocal_1) (getproperty 6)
                          (callpropvoid 1 1)
                          (getlocal_1) (pushbyte 0) (setproperty 4)
                          (getlocal_1) (callproperty 5 0) (setlocal_2)
                          (findpropstrict 1) (getlocal_2) (pushstring 8)
                          (callproperty 7 1) (callpropvoid 1 1)
                          ;; Vector.<Number> with 1.5
                          (findpropstrict 2) (constructprop 2 0) (setlocal_1)
                          (getlocal_1) (pushbyte 15) (callpropvoid 3 1)
                          (getlocal_1) (pushbyte 3) (callpropvoid 3 1)
                          (getlocal_1) (pushbyte 0) (callpropvoid 3 1)
                          (getlocal_1) (pushbyte 63) (callpropvoid 3 1)
                          (getlocal_1) (pushshort 248) (callpropvoid 3 1)
                          (getlocal_1) (pushbyte 0) (callpropvoid 3 1)
                          (getlocal_1) (pushbyte 0) (callpropvoid 3 1)
                          (getlocal_1) (pushbyte 0) (callpropvoid 3 1)
                          (getlocal_1) (pushbyte 0) (callpropvoid 3 1)
                          (getlocal_1) (pushbyte 0) (callpropvoid 3 1)
                          (getlocal_1) (pushbyte 0) (callpropvoid 3 1)
                          (getlocal_1) (pushbyte 0) (setproperty 4)
                          (getlocal_1) (callproperty 5 0) (setlocal_2)
                          (findpropstrict 1) (getlocal_2) (pushstring 8)
                          (callproperty 7 1) (callpropvoid 1 1)
                          (findpropstrict 2) (constructprop 2 0) (setlocal_1)
                          (getlocal_1) (getlocal_2) (callpropvoid 9 1)
                          (findpropstrict 1) (getlocal_1) (getproperty 6)
                          (callpropvoid 1 1)
                          (getlocal_1) (pushbyte 0) (setproperty 4)
                          (getlocal_1) (callproperty 5 0) (setlocal_2)
                          (findpropstrict 1) (getlocal_2) (pushstring 8)
                          (callproperty 7 1) (callpropvoid 1 1)
                          (returnvoid)))))))
(defconstant +avm2-amf-vec-size+ (length *avm2-amf-vec-swf-bytes*))
(defparameter *avm2-amf-vec-swf*
  (make-array +avm2-amf-vec-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm2-amf-vec-swf-bytes*))

;; An AVM2 SWF that registers a class alias, reads an AMF3 class instance
;; with a sealed slot and a dynamic member, and checks the class, slot,
;; property and alias query.  Strings are 1-based: 1 trace, 2 Box, 3 v,
;; 4 Object, 5 com.TestBox, 6 registerClassAlias, 7 getQualifiedClassName,
;; 8 getClassByAlias, 9 d, 10 ByteArray, 11 writeByte, 12 position,
;; 13 readObject, 14 writeObject, 15 length.
(defparameter *avm2-amf-class-swf-bytes*
  (let ((code
          (append
            (list '(pushnull) '(newclass 0) '(pop)
                  '(findpropstrict 6) '(pushstring 5) '(getlex 2)
                  '(callproperty 6 2) '(pop)
                  '(findpropstrict 10) '(constructprop 10 0) '(setlocal_1))
            (loop for b in '(10 27 23 99 111 109 46 84 101 115 116 66 111 120
                             3 118 4 42 3 100 6 5 104 105 1)
                  append (list '(getlocal_1) (list 'pushshort b)
                               '(callpropvoid 11 1)))
            (list '(getlocal_1) '(pushbyte 0) '(setproperty 12)
                  '(getlocal_1) '(callproperty 13 0) '(setlocal_2)
                  '(findpropstrict 1) '(findpropstrict 7) '(getlocal_2)
                  '(callproperty 7 1) '(callpropvoid 1 1)
                  '(findpropstrict 1) '(getlocal_2) '(getproperty 3)
                  '(callpropvoid 1 1)
                  '(findpropstrict 1) '(getlocal_2) '(getslot 1)
                  '(callpropvoid 1 1)
                  '(findpropstrict 1) '(getlocal_2) '(getproperty 9)
                  '(callpropvoid 1 1)
                  '(findpropstrict 1) '(findpropstrict 7) '(findpropstrict 8)
                  '(pushstring 5) '(callproperty 8 1) '(callproperty 7 1)
                  '(callpropvoid 1 1)
                  '(findpropstrict 10) '(constructprop 10 0) '(setlocal_1)
                  '(getlocal_1) '(getlocal_2) '(callpropvoid 14 1)
                  '(findpropstrict 1) '(getlocal_1) '(getproperty 15)
                  '(callpropvoid 1 1)
                  '(getlocal_1) '(pushbyte 0) '(setproperty 12)
                  '(getlocal_1) '(callproperty 13 0) '(setlocal_2)
                  '(findpropstrict 1) '(findpropstrict 7) '(getlocal_2)
                  '(callproperty 7 1) '(callpropvoid 1 1)
                  '(findpropstrict 1) '(getlocal_2) '(getproperty 3)
                  '(callpropvoid 1 1)
                  '(findpropstrict 1) '(getlocal_2) '(getslot 1)
                  '(callpropvoid 1 1)
                  '(findpropstrict 1) '(getlocal_2) '(getproperty 9)
                  '(callpropvoid 1 1)
                  '(returnvoid)))))
    (isa.avm2:avm2-swf-bytes
      (isa.avm2:avm2-abc-bytes
        :strings '("trace" "Box" "v" "Object" "com.TestBox"
                   "registerClassAlias" "getQualifiedClassName"
                   "getClassByAlias" "d" "ByteArray" "writeByte"
                   "position" "readObject" "writeObject" "length")
        :namespaces '((22 1))
        :multinames (loop for i from 1 to 15 collect (list 7 1 i))
        :classes (list '(:name 2 :super 4 :init 1
                         :itraits ((:slot 3 1 0 0))))
        :scripts (list '(:init 0 :straits ((:class 2 0))))
        :methods (list
                   (list :nparams 0 :locals 3 :maxstack 16 :code code)
                   '(:nparams 0 :locals 2 :maxstack 4
                     :code ((getlocal_0) (pushscope)
                            (getlocal_0) (constructsuper 0)
                            (returnvoid)))))
      :symbols '((0 "Box")))))
(defconstant +avm2-amf-class-size+ (length *avm2-amf-class-swf-bytes*))
(defparameter *avm2-amf-class-swf*
  (make-array +avm2-amf-class-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm2-amf-class-swf-bytes*))

;; An AVM2 SWF that creates a weak-key Dictionary, stores a property, writes
;; it with AMF3, reads it back and writes the decoded dictionary again.
;; Strings are 1-based: 1 trace, 2 Dictionary, 3 a, 4 getQualifiedClassName,
;; 5 ByteArray, 6 writeObject, 7 position, 8 readObject, 9 length, 10 Object.
(defparameter *avm2-dict-swf-bytes*
  (isa.avm2:avm2-swf-bytes
    (isa.avm2:avm2-abc-bytes
      :strings '("trace" "Dictionary" "a" "getQualifiedClassName"
                 "ByteArray" "writeObject" "position" "readObject" "length"
                 "Object")
      :namespaces '((22 1))
      :multinames (append (loop for i from 1 to 10 collect (list 7 1 i))
                          (list (list 27 0)))
      :methods (list
                 '(:nparams 0 :locals 5 :maxstack 10
                   :code ((findpropstrict 2) (pushtrue)
                          (constructprop 2 1) (setlocal_1)
                          (getlocal_1) (pushbyte 7) (setproperty 3)
                          (findpropstrict 1) (getlocal_1) (getproperty 3)
                          (callpropvoid 1 1)
                          (findpropstrict 1) (findpropstrict 4) (getlocal_1)
                          (callproperty 4 1) (callpropvoid 1 1)
                          (findpropstrict 5) (constructprop 5 0) (setlocal_2)
                          (getlocal_2) (getlocal_1) (callpropvoid 6 1)
                          (findpropstrict 1) (getlocal_2) (getproperty 9)
                          (callpropvoid 1 1)
                          (getlocal_2) (pushbyte 0) (setproperty 7)
                          (getlocal_2) (callproperty 8 0) (setlocal_3)
                          (findpropstrict 1) (getlocal_3) (getproperty 3)
                          (callpropvoid 1 1)
                          (findpropstrict 1) (findpropstrict 4) (getlocal_3)
                          (callproperty 4 1) (callpropvoid 1 1)
                          (findpropstrict 5) (constructprop 5 0) (setlocal_2)
                          (getlocal_2) (getlocal_3) (callpropvoid 6 1)
                          (findpropstrict 1) (getlocal_2) (getproperty 9)
                          (callpropvoid 1 1)
                          ;; an object key is stored and written through the side table
                          (findpropstrict 10) (constructprop 10 0) (setlocal 4)
                          (getlocal_1) (getlocal 4) (pushbyte 42) (setproperty 11)
                          (findpropstrict 1) (getlocal_1) (getlocal 4)
                          (getproperty 11) (callpropvoid 1 1)
                          (findpropstrict 5) (constructprop 5 0) (setlocal_2)
                          (getlocal_2) (getlocal_1) (callpropvoid 6 1)
                          (findpropstrict 1) (getlocal_2) (getproperty 9)
                          (callpropvoid 1 1)
                          (getlocal_2) (pushbyte 0) (setproperty 7)
                          (getlocal_2) (callproperty 8 0) (setlocal_3)
                          (findpropstrict 1) (getlocal_3) (getproperty 3)
                          (callpropvoid 1 1)
                          (findpropstrict 1) (findpropstrict 4) (getlocal_3)
                          (callproperty 4 1) (callpropvoid 1 1)
                          (findpropstrict 5) (constructprop 5 0) (setlocal_2)
                          (getlocal_2) (getlocal_3) (callpropvoid 6 1)
                          (findpropstrict 1) (getlocal_2) (getproperty 9)
                          (callpropvoid 1 1)
                          (returnvoid)))))))
(defconstant +avm2-dict-size+ (length *avm2-dict-swf-bytes*))
(defparameter *avm2-dict-swf*
  (make-array +avm2-dict-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm2-dict-swf-bytes*))

;; An AVM2 SWF that sets ByteArray.objectEncoding to AMF0, writes an object
;; with string, number, boolean and array members, reads it back and decodes a
;; hand-encoded AMF0 object.  Strings are 1-based: 1 trace, 2 ByteArray,
;; 3 objectEncoding, 4 Object, 5 writeObject, 6 length, 7 position, 8 readByte,
;; 9 readObject, 10 name, 11 alice, 12 age, 13 active, 14 arr, 15 join,
;; 16 comma, 17 writeByte, 18 a.
(defparameter *avm2-amf0-swf-bytes*
  (isa.avm2:avm2-swf-bytes
    (isa.avm2:avm2-abc-bytes
      :strings '("trace" "ByteArray" "objectEncoding" "Object" "writeObject"
                 "length" "position" "readByte" "readObject" "name" "alice"
                 "age" "active" "arr" "join" "," "writeByte" "a")
      :namespaces '((22 1))
      :multinames (loop for i from 1 to 18 collect (list 7 1 i))
      :methods (list
                 '(:nparams 0 :locals 4 :maxstack 10
                   :code ((findpropstrict 2) (constructprop 2 0) (setlocal_1)
                          (findpropstrict 1) (getlocal_1) (getproperty 3)
                          (callpropvoid 1 1)
                          (getlocal_1) (pushbyte 0) (setproperty 3)
                          (findpropstrict 1) (getlocal_1) (getproperty 3)
                          (callpropvoid 1 1)
                          (findpropstrict 4) (constructprop 4 0) (setlocal_2)
                          (getlocal_2) (pushstring 11) (setproperty 10)
                          (getlocal_2) (pushbyte 30) (setproperty 12)
                          (getlocal_2) (pushtrue) (setproperty 13)
                          (pushbyte 1) (pushbyte 2) (pushbyte 3) (newarray 3)
                          (setlocal_3)
                          (getlocal_2) (getlocal_3) (setproperty 14)
                          (getlocal_1) (getlocal_2) (callpropvoid 5 1)
                          (findpropstrict 1) (getlocal_1) (getproperty 6)
                          (callpropvoid 1 1)
                          (getlocal_1) (pushbyte 0) (setproperty 7)
                          (findpropstrict 1) (getlocal_1) (callproperty 8 0)
                          (callpropvoid 1 1)
                          (getlocal_1) (pushbyte 0) (setproperty 7)
                          (getlocal_1) (callproperty 9 0) (setlocal_2)
                          (findpropstrict 1) (getlocal_2) (getproperty 10)
                          (callpropvoid 1 1)
                          (findpropstrict 1) (getlocal_2) (getproperty 12)
                          (callpropvoid 1 1)
                          (findpropstrict 1) (getlocal_2) (getproperty 13)
                          (callpropvoid 1 1)
                          (findpropstrict 1) (getlocal_2) (getproperty 14)
                          (getproperty 6) (callpropvoid 1 1)
                          (findpropstrict 1) (getlocal_2) (getproperty 14)
                          (pushstring 16) (callproperty 15 1)
                          (callpropvoid 1 1)
                          ;; hand-encoded AMF0 object {a: "ok"}
                          (findpropstrict 2) (constructprop 2 0) (setlocal_1)
                          (getlocal_1) (pushbyte 0) (setproperty 3)
                          (getlocal_1) (pushbyte 3) (callpropvoid 17 1)
                          (getlocal_1) (pushbyte 0) (callpropvoid 17 1)
                          (getlocal_1) (pushbyte 1) (callpropvoid 17 1)
                          (getlocal_1) (pushbyte 97) (callpropvoid 17 1)
                          (getlocal_1) (pushbyte 2) (callpropvoid 17 1)
                          (getlocal_1) (pushbyte 0) (callpropvoid 17 1)
                          (getlocal_1) (pushbyte 2) (callpropvoid 17 1)
                          (getlocal_1) (pushbyte 111) (callpropvoid 17 1)
                          (getlocal_1) (pushbyte 107) (callpropvoid 17 1)
                          (getlocal_1) (pushbyte 0) (callpropvoid 17 1)
                          (getlocal_1) (pushbyte 0) (callpropvoid 17 1)
                          (getlocal_1) (pushbyte 9) (callpropvoid 17 1)
                          (getlocal_1) (pushbyte 0) (setproperty 7)
                          (getlocal_1) (callproperty 9 0) (setlocal_2)
                          (findpropstrict 1) (getlocal_2) (getproperty 18)
                          (callpropvoid 1 1)
                          (returnvoid)))))))
(defconstant +avm2-amf0-size+ (length *avm2-amf0-swf-bytes*))
(defparameter *avm2-amf0-swf*
  (make-array +avm2-amf0-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm2-amf0-swf-bytes*))

;; An AVM2 SWF whose Ext class implements writeExternal and readExternal.
;; Strings are 1-based: 1 trace, 2 Ext, 3 Object, 4 writeExternal,
;; 5 readExternal, 6 writeByte, 7 readByte, 8 write, 9 read, 10 ByteArray,
;; 11 writeObject, 12 readObject, 13 position, 14 length,
;; 15 getQualifiedClassName.
(defparameter *avm2-amf-ext-swf-bytes*
  (isa.avm2:avm2-swf-bytes
    (isa.avm2:avm2-abc-bytes
      :strings '("trace" "Ext" "Object" "writeExternal" "readExternal"
                 "writeByte" "readByte" "write" "read" "ByteArray"
                 "writeObject" "readObject" "position" "length"
                 "getQualifiedClassName")
      :namespaces '((22 1))
      :multinames (loop for i from 1 to 15 collect (list 7 1 i))
      :classes (list '(:name 2 :super 3 :init 1
                       :itraits ((:method 4 2) (:method 5 3))))
      :scripts (list '(:init 0 :straits ((:class 2 0))))
      :methods (list
                 '(:nparams 0 :locals 4 :maxstack 10
                   :code ((pushnull) (newclass 0) (pop)
                          (findpropstrict 10) (constructprop 10 0) (setlocal_1)
                          (findpropstrict 2) (constructprop 2 0) (setlocal_2)
                          (getlocal_1) (getlocal_2) (callpropvoid 11 1)
                          (findpropstrict 1) (getlocal_1) (getproperty 14)
                          (callpropvoid 1 1)
                          (getlocal_1) (pushbyte 0) (setproperty 13)
                          (getlocal_1) (callproperty 12 0) (setlocal_3)
                          (findpropstrict 1) (findpropstrict 15) (getlocal_3)
                          (callproperty 15 1) (callpropvoid 1 1)
                          (returnvoid)))
                 '(:nparams 0 :locals 2 :maxstack 4
                   :code ((getlocal_0) (pushscope)
                          (getlocal_0) (constructsuper 0) (returnvoid)))
                 '(:nparams 1 :locals 2 :maxstack 4
                   :code ((getlocal_0) (pushscope)
                          (findpropstrict 1) (pushstring 8) (callpropvoid 1 1)
                          (getlocal_1) (pushbyte 42) (callpropvoid 6 1)
                          (returnvoid)))
                 '(:nparams 1 :locals 2 :maxstack 4
                   :code ((getlocal_0) (pushscope)
                          (findpropstrict 1) (pushstring 9) (callpropvoid 1 1)
                          (findpropstrict 1) (getlocal_1) (callproperty 7 0)
                          (callpropvoid 1 1) (returnvoid)))))
      :symbols '((0 "Ext"))))
(defconstant +avm2-amf-ext-size+ (length *avm2-amf-ext-swf-bytes*))
(defparameter *avm2-amf-ext-swf*
  (make-array +avm2-amf-ext-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm2-amf-ext-swf-bytes*))

;; An AVM1 SWF with a DefineFont2 named TestFont and a centred HTML
;; DefineEditText whose visible initial text is A in red.
(defparameter *avm1-edit-text-swf-bytes*
  (let* ((glyph (append (list #x10) (tsw-font-records)))
         (nlen 8)
         (q (+ 5 nlen))
         (goff 4)
         (ctoff (+ goff (length glyph)))
         (font (tsw-tag 48 (append (tsw-u16 8) (list 0 0 nlen)
                                   (loop for ch across "TestFont" collect (char-code ch))
                                   (tsw-u16 1) (tsw-u16 goff) (tsw-u16 ctoff)
                                   glyph (list 1 65))))
         (edit (tsw-tag 37
                        (append (tsw-u16 9)
                                (tsw-rect 200 1200 200 800)
                                (list #x85 #x22)
                                (tsw-u16 8) (tsw-u16 400)
                                (list 255 0 0 255)
                                (list 2 0 0 0 0 0 0 40 0)
                                (loop for ch across "label" collect (char-code ch))
                                (list 0)
                                (loop for ch across "<p align=\"center\"><font color=\"#ff0000\">A</font></p>"
                                      collect (char-code ch))
                                (list 0))))
         (edit2 (tsw-tag 37
                         (append (tsw-u16 10)
                                 (tsw-rect 400 1200 600 1000)
                                 (list #x85 0)
                                 (tsw-u16 8) (tsw-u16 400)
                                 (list 0 0 255 255)
                                 (loop for ch across "blank" collect (char-code ch))
                                 (list 0)
                                 (loop for ch across "A" collect (char-code ch))
                                 (list 0))))
         (act (tsw-tag 12
                       (isa.avm1:avm1-assemble
                         '((isa.avm1::action-push (:str "blank") (:str ""))
                           (isa.avm1::action-set-variable)
                           (isa.avm1::action-end)))))
         (place (tsw-tag 26 (append (list 6 1 0 9 0) (tsw-matrix-identity))))
         (place2 (tsw-tag 26 (append (list 6 2 0 10 0) (tsw-matrix-identity))))
         (bg (tsw-tag 9 (list 0 0 0)))
         (show (tsw-tag 1 nil))
         (end (tsw-tag 0 nil))
         (body (append (tsw-rect 0 1280 0 1280) (list 0 24) (tsw-u16 1)
                       font edit edit2 bg act place place2 show end))
         (flen (+ 8 (length body))))
    (append (list 70 87 83 8) (tsw-u32 flen) body)))
(defconstant +avm1-edit-text-size+ (length *avm1-edit-text-swf-bytes*))
(defparameter *avm1-edit-text-swf*
  (make-array +avm1-edit-text-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm1-edit-text-swf-bytes*))

;; An AVM1 SWF whose frame action draws a red square and a green line with the
;; MovieClip drawing API.
(defparameter *draw-swf-bytes*
  (let* ((act (tsw-tag 12
                 (isa.avm1:avm1-assemble
                   '((isa.avm1::action-push (:i32 16711680))
                     (isa.avm1::action-push (:i32 1))
                     (isa.avm1::action-push (:str "_root"))
                     (isa.avm1::action-get-variable)
                     (isa.avm1::action-push (:str "beginFill"))
                     (isa.avm1::action-call-method)
                     (isa.avm1::action-push (:i32 0))
                     (isa.avm1::action-push (:i32 0))
                     (isa.avm1::action-push (:i32 2))
                     (isa.avm1::action-push (:str "_root"))
                     (isa.avm1::action-get-variable)
                     (isa.avm1::action-push (:str "moveTo"))
                     (isa.avm1::action-call-method)
                     (isa.avm1::action-push (:i32 0))
                     (isa.avm1::action-push (:i32 50))
                     (isa.avm1::action-push (:i32 2))
                     (isa.avm1::action-push (:str "_root"))
                     (isa.avm1::action-get-variable)
                     (isa.avm1::action-push (:str "lineTo"))
                     (isa.avm1::action-call-method)
                     (isa.avm1::action-push (:i32 50))
                     (isa.avm1::action-push (:i32 50))
                     (isa.avm1::action-push (:i32 2))
                     (isa.avm1::action-push (:str "_root"))
                     (isa.avm1::action-get-variable)
                     (isa.avm1::action-push (:str "lineTo"))
                     (isa.avm1::action-call-method)
                     (isa.avm1::action-push (:i32 50))
                     (isa.avm1::action-push (:i32 0))
                     (isa.avm1::action-push (:i32 2))
                     (isa.avm1::action-push (:str "_root"))
                     (isa.avm1::action-get-variable)
                     (isa.avm1::action-push (:str "lineTo"))
                     (isa.avm1::action-call-method)
                     (isa.avm1::action-push (:i32 0))
                     (isa.avm1::action-push (:str "_root"))
                     (isa.avm1::action-get-variable)
                     (isa.avm1::action-push (:str "endFill"))
                     (isa.avm1::action-call-method)
                     ;; lineStyle(4, 0x00FF00, 100)
                     (isa.avm1::action-push (:i32 100))
                     (isa.avm1::action-push (:i32 65280))
                     (isa.avm1::action-push (:i32 4))
                     (isa.avm1::action-push (:i32 3))
                     (isa.avm1::action-push (:str "_root"))
                     (isa.avm1::action-get-variable)
                     (isa.avm1::action-push (:str "lineStyle"))
                     (isa.avm1::action-call-method)
                     (isa.avm1::action-push (:i32 90))
                     (isa.avm1::action-push (:i32 10))
                     (isa.avm1::action-push (:i32 2))
                     (isa.avm1::action-push (:str "_root"))
                     (isa.avm1::action-get-variable)
                     (isa.avm1::action-push (:str "moveTo"))
                     (isa.avm1::action-call-method)
                     (isa.avm1::action-push (:i32 90))
                     (isa.avm1::action-push (:i32 90))
                     (isa.avm1::action-push (:i32 2))
                     (isa.avm1::action-push (:str "_root"))
                     (isa.avm1::action-get-variable)
                     (isa.avm1::action-push (:str "lineTo"))
                     (isa.avm1::action-call-method)))))
         (bg (tsw-tag 9 (list 255 255 255)))
         (tags (append bg act (tsw-tag 1 nil) (tsw-tag 0 nil)))
         (body (append (tsw-rect 0 2000 0 2000) (tsw-u16 (ash 24 8)) (tsw-u16 1) tags))
         (flen (+ 8 (length body))))
    (append (list 70 87 83 8) (tsw-u32 flen) body)))
(defconstant +draw-swf-size+ (length *draw-swf-bytes*))
(defparameter *draw-swf*
  (make-array +draw-swf-size+ :element-type '(unsigned-byte 8) :initial-contents *draw-swf-bytes*))

;; An AVM1 SWF creates an empty clip, draws a red square and green line with
;; the drawing API, duplicates it and removes the original. Only the copy's
;; drawing remains on screen.
(defparameter *avm1-draw-copy-swf-bytes*
  (let* ((act (tsw-tag 12
                 (isa.avm1:avm1-assemble
                   '(
                                    (isa.avm1::action-push (:i32 1) (:str "art") (:i32 2) (:str "_root"))
                                    (isa.avm1::action-get-variable)
                                    (isa.avm1::action-push (:str "createEmptyMovieClip"))
                                    (isa.avm1::action-call-method)
                                    (isa.avm1::action-store-register 1)
                                    (isa.avm1::action-pop)
                                    (isa.avm1::action-push (:i32 100) (:i32 16711680))
                                    (isa.avm1::action-push (:i32 2) (:reg 1) (:str "beginFill"))
                                    (isa.avm1::action-call-method)
                                    (isa.avm1::action-pop)
                                    (isa.avm1::action-push (:i32 10) (:i32 10))
                                    (isa.avm1::action-push (:i32 2) (:reg 1) (:str "moveTo"))
                                    (isa.avm1::action-call-method)
                                    (isa.avm1::action-pop)
                                    (isa.avm1::action-push (:i32 10) (:i32 50))
                                    (isa.avm1::action-push (:i32 2) (:reg 1) (:str "lineTo"))
                                    (isa.avm1::action-call-method)
                                    (isa.avm1::action-pop)
                                    (isa.avm1::action-push (:i32 50) (:i32 50))
                                    (isa.avm1::action-push (:i32 2) (:reg 1) (:str "lineTo"))
                                    (isa.avm1::action-call-method)
                                    (isa.avm1::action-pop)
                                    (isa.avm1::action-push (:i32 50) (:i32 10))
                                    (isa.avm1::action-push (:i32 2) (:reg 1) (:str "lineTo"))
                                    (isa.avm1::action-call-method)
                                    (isa.avm1::action-pop)
                                    (isa.avm1::action-push (:i32 10) (:i32 10))
                                    (isa.avm1::action-push (:i32 2) (:reg 1) (:str "lineTo"))
                                    (isa.avm1::action-call-method)
                                    (isa.avm1::action-pop)
                                    (isa.avm1::action-push (:i32 0) (:reg 1) (:str "endFill"))
                                    (isa.avm1::action-call-method)
                                    (isa.avm1::action-pop)
                                    (isa.avm1::action-push (:i32 100) (:i32 65280) (:i32 4))
                                    (isa.avm1::action-push (:i32 3) (:reg 1) (:str "lineStyle"))
                                    (isa.avm1::action-call-method)
                                    (isa.avm1::action-pop)
                                    (isa.avm1::action-push (:i32 80) (:i32 10))
                                    (isa.avm1::action-push (:i32 2) (:reg 1) (:str "moveTo"))
                                    (isa.avm1::action-call-method)
                                    (isa.avm1::action-pop)
                                    (isa.avm1::action-push (:i32 80) (:i32 90))
                                    (isa.avm1::action-push (:i32 2) (:reg 1) (:str "lineTo"))
                                    (isa.avm1::action-call-method)
                                    (isa.avm1::action-pop)
                                    (isa.avm1::action-push (:i32 2) (:str "copy"))
                                    (isa.avm1::action-push (:i32 2) (:reg 1) (:str "duplicateMovieClip"))
                                    (isa.avm1::action-call-method)
                                    (isa.avm1::action-pop)
                                    (isa.avm1::action-push (:i32 0) (:reg 1) (:str "removeMovieClip"))
                                    (isa.avm1::action-call-method)
                                    (isa.avm1::action-pop)))))
         (bg (tsw-tag 9 (list 255 255 255)))
         (show (tsw-tag 1 nil))
         (end (tsw-tag 0 nil))
         (body (append (tsw-rect 0 2000 0 2000) (list 0 24) (tsw-u16 1)
                       bg act show end))
         (flen (+ 8 (length body))))
    (append (list 70 87 83 8) (tsw-u32 flen) body)))
(defconstant +avm1-draw-copy-size+ (length *avm1-draw-copy-swf-bytes*))
(defparameter *avm1-draw-copy-swf*
  (make-array +avm1-draw-copy-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm1-draw-copy-swf-bytes*))

;; An AVM1 SWF with a 1 x 1 red DefineBitsJPEG2 bitmap on frame 1.
(defparameter *avm1-jpeg-swf-bytes*
  (let* ((img (tsw-tag 21 (append (tsw-u16 1) *tsw-tiny-jpeg-bytes*)))
         (place (tsw-tag 26 (append (list 6 1 0 1 0) (tsw-matrix-identity))))
         (bg (tsw-tag 9 (list 255 255 255)))
         (show (tsw-tag 1 nil))
         (end (tsw-tag 0 nil))
         (tags (append bg img place show end))
         (body (append (tsw-rect 0 1280 0 1280) (list 0 24) (tsw-u16 1) tags))
         (flen (+ 8 (length body))))
    (append (list 70 87 83 8) (tsw-u32 flen) body)))
(defconstant +avm1-jpeg-size+ (length *avm1-jpeg-swf-bytes*))
(defparameter *avm1-jpeg-swf*
  (make-array +avm1-jpeg-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm1-jpeg-swf-bytes*))

;; An AVM1 SWF with a 10 x 10 red DefineBitsJPEG2 PNG bitmap on frame 1.
(defparameter *avm1-png-swf-bytes*
  (let* ((img (tsw-tag 21 (append (tsw-u16 1) *tsw-tiny-png-bytes*)))
         (place (tsw-tag 26 (append (list 6 1 0 1 0) (tsw-matrix-identity))))
         (bg (tsw-tag 9 (list 255 255 255)))
         (show (tsw-tag 1 nil))
         (end (tsw-tag 0 nil))
         (tags (append bg img place show end))
         (body (append (tsw-rect 0 1280 0 1280) (list 0 24) (tsw-u16 1) tags))
         (flen (+ 8 (length body))))
    (append (list 70 87 83 8) (tsw-u32 flen) body)))
(defconstant +avm1-png-size+ (length *avm1-png-swf-bytes*))
(defparameter *avm1-png-swf*
  (make-array +avm1-png-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm1-png-swf-bytes*))

;; An AVM1 SWF that stops frame 1, gives an empty clip an onUnload handler
;; that resumes the root and traces, removes the clip, traces after the
;; call, and shows frame 2 with a trace.
(defparameter *avm1-unload-swf-bytes*
  (let* ((act1 (tsw-tag 12
                 (isa.avm1:avm1-assemble
                   '((isa.avm1::action-push (:i32 0) (:str "_root"))
                     (isa.avm1::action-get-variable)
                     (isa.avm1::action-push (:str "stop"))
                     (isa.avm1::action-call-method)
                     (isa.avm1::action-pop)
                     (isa.avm1::action-push (:i32 1) (:str "mc") (:i32 2)
                                            (:str "_root"))
                     (isa.avm1::action-get-variable)
                     (isa.avm1::action-push (:str "createEmptyMovieClip"))
                     (isa.avm1::action-call-method)
                     (isa.avm1::action-store-register 1)
                     (isa.avm1::action-pop)
                     (isa.avm1::action-push (:reg 1) (:str "onUnload"))
                     (isa.avm1::action-define-function ""
                       ()
                       ((isa.avm1::action-push (:str "unloaded"))
                        (isa.avm1::action-trace)
                        (isa.avm1::action-push (:i32 0) (:str "_root"))
                        (isa.avm1::action-get-variable)
                        (isa.avm1::action-push (:str "play"))
                        (isa.avm1::action-call-method)
                        (isa.avm1::action-pop)
                        (isa.avm1::action-push :undef)
                        (isa.avm1::action-return)))
                     (isa.avm1::action-set-member)
                     (isa.avm1::action-push (:i32 0) (:reg 1)
                                            (:str "removeMovieClip"))
                     (isa.avm1::action-call-method)
                     (isa.avm1::action-pop)
                     (isa.avm1::action-push (:str "after"))
                     (isa.avm1::action-trace)))))
         (show1 (tsw-tag 1 nil))
         (act2 (tsw-tag 12
                 (isa.avm1:avm1-assemble
                   '((isa.avm1::action-push (:str "frame2"))
                     (isa.avm1::action-trace)))))
         (show2 (tsw-tag 1 nil))
         (end (tsw-tag 0 nil))
         (body (append (tsw-rect 0 1280 0 1280) (list 0 24) (tsw-u16 2)
                       act1 show1 act2 show2 end))
         (flen (+ 8 (length body))))
    (append (list 70 87 83 8) (tsw-u32 flen) body)))
(defconstant +avm1-unload-size+ (length *avm1-unload-swf-bytes*))
(defparameter *avm1-unload-swf*
  (make-array +avm1-unload-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm1-unload-swf-bytes*))

;; An AVM1 SWF that duplicates a scaled and translated timeline sprite
;; into a new named clip at depth 5 and traces the copied state.
(defparameter *avm1-duplicate-swf-bytes*
  (let* ((shape (tsw-tag 2 (append (tsw-u16 1) (tsw-rect 500 1500 500 1500)
                                   (list 1 0 255 0 0) (list 0) (list #x10)
                                   (tsw-shape-records))))
         (sprite (tsw-tag 39 (append (tsw-u16 2) (tsw-u16 1)
                                     (tsw-tag 26 (append (list 6 1 0 1 0)
                                                         (tsw-matrix-identity)))
                                     (tsw-tag 1 nil) (tsw-tag 0 nil))))
         (place (tsw-tag 26 (append (list 38 1 0 2 0)
                                    (tsw-matrix-full 131072 131072 2000 1000 22 12)
                                    (loop for ch across "src" collect (char-code ch))
                                    (list 0))))
         (act (tsw-tag 12
                (isa.avm1:avm1-assemble
                  '(
                                    (isa.avm1::action-push (:i32 5))
                                    (isa.avm1::action-push (:str "copy"))
                                    (isa.avm1::action-push (:i32 2))
                                    (isa.avm1::action-push (:str "_root"))
                                    (isa.avm1::action-get-variable)
                                    (isa.avm1::action-push (:str "src"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-push (:str "duplicateMovieClip"))
                                    (isa.avm1::action-call-method)
                                    (isa.avm1::action-pop)
                                    (isa.avm1::action-push (:str "src name"))
                                    (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:str "_root"))
                                    (isa.avm1::action-get-variable)
                                    (isa.avm1::action-push (:str "src"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-push (:str "_name"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:str "copy name"))
                                    (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:str "_root"))
                                    (isa.avm1::action-get-variable)
                                    (isa.avm1::action-push (:str "copy"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-push (:str "_name"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:str "copy x"))
                                    (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:str "_root"))
                                    (isa.avm1::action-get-variable)
                                    (isa.avm1::action-push (:str "copy"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-push (:str "_x"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:str "copy y"))
                                    (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:str "_root"))
                                    (isa.avm1::action-get-variable)
                                    (isa.avm1::action-push (:str "copy"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-push (:str "_y"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:str "copy xscale"))
                                    (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:str "_root"))
                                    (isa.avm1::action-get-variable)
                                    (isa.avm1::action-push (:str "copy"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-push (:str "_xscale"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:str "copy yscale"))
                                    (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:str "_root"))
                                    (isa.avm1::action-get-variable)
                                    (isa.avm1::action-push (:str "copy"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-push (:str "_yscale"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:str "copy alpha"))
                                    (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:str "_root"))
                                    (isa.avm1::action-get-variable)
                                    (isa.avm1::action-push (:str "copy"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-push (:str "_alpha"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:str "copy frame"))
                                    (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:str "_root"))
                                    (isa.avm1::action-get-variable)
                                    (isa.avm1::action-push (:str "copy"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-push (:str "_currentframe"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-trace)))))
         (show (tsw-tag 1 nil))
         (end (tsw-tag 0 nil))
         (body (append (tsw-rect 0 6400 0 4800) (list 0 24) (tsw-u16 1)
                       shape sprite place act show end))
         (flen (+ 8 (length body))))
    (append (list 70 87 83 8) (tsw-u32 flen) body)))
(defconstant +avm1-duplicate-size+ (length *avm1-duplicate-swf-bytes*))
(defparameter *avm1-duplicate-swf*
  (make-array +avm1-duplicate-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm1-duplicate-swf-bytes*))

;; An AVM1 SWF calls MovieClip.loadVariables and global loadVariables, sets
;; onData on the target clip and root, and checks values on the next frame.
(defparameter *avm1-loadvars-swf-bytes*
  (let* ((act1 (tsw-tag 12
                 (isa.avm1:avm1-assemble
                   '(
                                    (isa.avm1::action-push (:i32 1) (:str "mc") (:i32 2) (:str "_root"))
                                    (isa.avm1::action-get-variable) (isa.avm1::action-push (:str "createEmptyMovieClip"))
                                    (isa.avm1::action-call-method) (isa.avm1::action-store-register 1) (isa.avm1::action-pop)
                                    (isa.avm1::action-push (:reg 1) (:str "onData"))
                                    (isa.avm1::action-define-function "" () ((isa.avm1::action-push (:str "mc data")) (isa.avm1::action-trace) (isa.avm1::action-push (:str "_root")) (isa.avm1::action-get-variable) (isa.avm1::action-push (:str "mc")) (isa.avm1::action-get-member) (isa.avm1::action-push (:str "a")) (isa.avm1::action-get-member) (isa.avm1::action-trace) (isa.avm1::action-push (:str "_root")) (isa.avm1::action-get-variable) (isa.avm1::action-push (:str "mc")) (isa.avm1::action-get-member) (isa.avm1::action-push (:str "b")) (isa.avm1::action-get-member) (isa.avm1::action-trace) (isa.avm1::action-push :undef) (isa.avm1::action-return)))
                                    (isa.avm1::action-set-member) (isa.avm1::action-push (:str "_root"))
                                    (isa.avm1::action-get-variable) (isa.avm1::action-push (:str "onData"))
                                    (isa.avm1::action-define-function "" () ((isa.avm1::action-push (:str "root data")) (isa.avm1::action-trace) (isa.avm1::action-push (:str "_root")) (isa.avm1::action-get-variable) (isa.avm1::action-push (:str "a")) (isa.avm1::action-get-member) (isa.avm1::action-trace) (isa.avm1::action-push (:str "_root")) (isa.avm1::action-get-variable) (isa.avm1::action-push (:str "c")) (isa.avm1::action-get-member) (isa.avm1::action-trace) (isa.avm1::action-push :undef) (isa.avm1::action-return)))
                                    (isa.avm1::action-set-member) (isa.avm1::action-push (:str "frame1"))
                                    (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:str "vars.txt") (:i32 1) (:reg 1) (:str "loadVariables"))
                                    (isa.avm1::action-call-method) (isa.avm1::action-pop)
                                    (isa.avm1::action-push (:str "_root") (:str "vars.txt") (:i32 2) (:str "loadVariables"))
                                    (isa.avm1::action-call-function)
                                    (isa.avm1::action-push (:i32 0) (:str "vars2.txt") (:i32 2) (:str "loadVariablesNum"))
                                    (isa.avm1::action-call-function)
                                    (isa.avm1::action-push (:str "frame1 after"))
                                    (isa.avm1::action-trace)))))
         (act2 (tsw-tag 12
                 (isa.avm1:avm1-assemble
                   '(
                                    (isa.avm1::action-push (:str "frame2")) (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:str "frame2 mc a")) (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:str "_root")) (isa.avm1::action-get-variable)
                                    (isa.avm1::action-push (:str "mc")) (isa.avm1::action-get-member)
                                    (isa.avm1::action-push (:str "a")) (isa.avm1::action-get-member) (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:str "frame2 mc b")) (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:str "_root")) (isa.avm1::action-get-variable)
                                    (isa.avm1::action-push (:str "mc")) (isa.avm1::action-get-member)
                                    (isa.avm1::action-push (:str "b")) (isa.avm1::action-get-member) (isa.avm1::action-trace)))))
         (act3 (tsw-tag 12
                 (isa.avm1:avm1-assemble
                   '(
                                    (isa.avm1::action-push (:str "frame3")) (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:str "frame3 root a")) (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:str "_root")) (isa.avm1::action-get-variable)
                                    (isa.avm1::action-push (:str "a")) (isa.avm1::action-get-member) (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:str "frame3 root c")) (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:str "_root")) (isa.avm1::action-get-variable)
                                    (isa.avm1::action-push (:str "c")) (isa.avm1::action-get-member) (isa.avm1::action-trace)))))
         (act4 (tsw-tag 12
                 (isa.avm1:avm1-assemble
                   '(
                                    (isa.avm1::action-push (:str "frame4")) (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:str "frame4 root a")) (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:str "_root")) (isa.avm1::action-get-variable)
                                    (isa.avm1::action-push (:str "a")) (isa.avm1::action-get-member) (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:str "frame4 root c")) (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:str "_root")) (isa.avm1::action-get-variable)
                                    (isa.avm1::action-push (:str "c")) (isa.avm1::action-get-member) (isa.avm1::action-trace)))))
         (bg (tsw-tag 9 (list 255 255 255)))
         (show (tsw-tag 1 nil))
         (end (tsw-tag 0 nil))
         (body (append (tsw-rect 0 2000 0 2000) (list 0 24) (tsw-u16 4)
                       bg act1 show act2 show act3 show act4 show end))
         (flen (+ 8 (length body))))
    (append (list 70 87 83 8) (tsw-u32 flen) body)))
(defconstant +avm1-loadvars-size+ (length *avm1-loadvars-swf-bytes*))
(defparameter *avm1-loadvars-swf*
  (make-array +avm1-loadvars-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm1-loadvars-swf-bytes*))

;; AVM1 loadMovie and MovieClipLoader fixtures.  child.swf is the existing
;; two-frame AVM1 nested movie above: it draws a red square on frame 1, a blue
;; one on frame 2, traces each frame and stops on frame 2.
(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun tsw-avm1-loadmovie-shell (tags frames)
    (let* ((body (append (tsw-rect 0 3200 0 2000) (list 0 24) (tsw-u16 frames) tags))
           (flen (+ 8 (length body))))
      (append (list 70 87 83 8) (tsw-u32 flen) body))))

;; A host with a blue shape 1 at the origin: if the loaded movie shared the
;; root dictionary, its red shape 1 would replace this blue square.  Frame 1
;; creates a holder at (20,20) and calls loadMovie; frames 2 and 3 trace the
;; loaded clip's current frame as its timeline advances.
(defparameter *avm1-loadmovie-swf-bytes*
  (let* ((shape1 (tsw-tag 2 (append (tsw-u16 1) (tsw-rect 0 400 0 400)
                                    (list 2 0 0 0 255 0 0 0 255) (list 0) (list #x20)
                                    (tsw-square-records 0 0 400))))
         (place1 (tsw-tag 26 (append (list 6 1 0 1 0) (tsw-matrix-identity))))
         (act1 (tsw-tag 12 (isa.avm1:avm1-assemble
                   '((isa.avm1::action-push (:i32 10) (:str "holder") (:i32 2) (:str "_root"))
                     (isa.avm1::action-get-variable)
                     (isa.avm1::action-push (:str "createEmptyMovieClip"))
                     (isa.avm1::action-call-method) (isa.avm1::action-store-register 1)
                     (isa.avm1::action-pop)
                     (isa.avm1::action-push (:reg 1) (:str "_x") (:i32 20))
                     (isa.avm1::action-set-member)
                     (isa.avm1::action-push (:reg 1) (:str "_y") (:i32 20))
                     (isa.avm1::action-set-member)
                     (isa.avm1::action-push (:reg 1) (:str "onLoad"))
                     (isa.avm1::action-define-function ""
                       ()
                       ((isa.avm1::action-push (:str "holder onLoad"))
                        (isa.avm1::action-trace)
                        (isa.avm1::action-push :undef)
                        (isa.avm1::action-return)))
                     (isa.avm1::action-set-member)
                     (isa.avm1::action-push (:str "child.swf") (:i32 1) (:reg 1)
                                            (:str "loadMovie"))
                     (isa.avm1::action-call-method) (isa.avm1::action-pop)
                     (isa.avm1::action-push (:str "host frame1"))
                     (isa.avm1::action-trace)))))
         (act2 (tsw-tag 12 (isa.avm1:avm1-assemble
                   '((isa.avm1::action-push (:str "host frame2"))
                     (isa.avm1::action-trace)
                     (isa.avm1::action-push (:str "_root"))
                     (isa.avm1::action-get-variable)
                     (isa.avm1::action-push (:str "holder"))
                     (isa.avm1::action-get-member)
                     (isa.avm1::action-push (:str "_currentframe"))
                     (isa.avm1::action-get-member)
                     (isa.avm1::action-trace)))))
         (act3 (tsw-tag 12 (isa.avm1:avm1-assemble
                   '((isa.avm1::action-push (:str "host frame3"))
                     (isa.avm1::action-trace)
                     (isa.avm1::action-push (:str "_root"))
                     (isa.avm1::action-get-variable)
                     (isa.avm1::action-push (:str "holder"))
                     (isa.avm1::action-get-member)
                     (isa.avm1::action-push (:str "_currentframe"))
                     (isa.avm1::action-get-member)
                     (isa.avm1::action-trace)))))
         (show (tsw-tag 1 nil))
         (end (tsw-tag 0 nil)))
    (tsw-avm1-loadmovie-shell
      (append shape1 place1 act1 show act2 show act3 show end) 3)))

;; A one-frame host that creates a holder at (20,20) and loads a local image.
(defparameter *avm1-loadmovie-png-swf-bytes*
  (let* ((act1 (tsw-tag 12 (isa.avm1:avm1-assemble
                   '((isa.avm1::action-push (:i32 1) (:str "holder") (:i32 2) (:str "_root"))
                     (isa.avm1::action-get-variable)
                     (isa.avm1::action-push (:str "createEmptyMovieClip"))
                     (isa.avm1::action-call-method) (isa.avm1::action-store-register 1)
                     (isa.avm1::action-pop)
                     (isa.avm1::action-push (:reg 1) (:str "_x") (:i32 20))
                     (isa.avm1::action-set-member)
                     (isa.avm1::action-push (:reg 1) (:str "_y") (:i32 20))
                     (isa.avm1::action-set-member)
                     (isa.avm1::action-push (:reg 1) (:str "onLoad"))
                     (isa.avm1::action-define-function ""
                       ()
                       ((isa.avm1::action-push (:str "image onLoad"))
                        (isa.avm1::action-trace)
                        (isa.avm1::action-push :undef)
                        (isa.avm1::action-return)))
                     (isa.avm1::action-set-member)
                     (isa.avm1::action-push (:str "pic.png") (:i32 1) (:reg 1)
                                            (:str "loadMovie"))
                     (isa.avm1::action-call-method) (isa.avm1::action-pop)))))
         (show (tsw-tag 1 nil)) (end (tsw-tag 0 nil)))
    (tsw-avm1-loadmovie-shell (append act1 show end) 1)))
(defparameter *avm1-loadmovie-jpeg-swf-bytes*
  (let* ((act1 (tsw-tag 12 (isa.avm1:avm1-assemble
                   '((isa.avm1::action-push (:i32 1) (:str "holder") (:i32 2) (:str "_root"))
                     (isa.avm1::action-get-variable)
                     (isa.avm1::action-push (:str "createEmptyMovieClip"))
                     (isa.avm1::action-call-method) (isa.avm1::action-store-register 1)
                     (isa.avm1::action-pop)
                     (isa.avm1::action-push (:reg 1) (:str "_x") (:i32 20))
                     (isa.avm1::action-set-member)
                     (isa.avm1::action-push (:reg 1) (:str "_y") (:i32 20))
                     (isa.avm1::action-set-member)
                     (isa.avm1::action-push (:str "pic.jpg") (:i32 1) (:reg 1)
                                            (:str "loadMovie"))
                     (isa.avm1::action-call-method) (isa.avm1::action-pop)))))
         (show (tsw-tag 1 nil)) (end (tsw-tag 0 nil)))
    (tsw-avm1-loadmovie-shell (append act1 show end) 1)))

;; MovieClipLoader: callbacks on the loader trace the target name, progress
;; bytes, status and first-frame count; frame 2 requests a missing file.
(defparameter *avm1-loadmovie-loader-swf-bytes*
  (let* ((act1 (tsw-tag 12 (isa.avm1:avm1-assemble
                   '((isa.avm1::action-push (:i32 1) (:str "mc") (:i32 2) (:str "_root"))
                     (isa.avm1::action-get-variable)
                     (isa.avm1::action-push (:str "createEmptyMovieClip"))
                     (isa.avm1::action-call-method) (isa.avm1::action-store-register 1)
                     (isa.avm1::action-pop)
                     (isa.avm1::action-push (:reg 1) (:str "_x") (:i32 20))
                     (isa.avm1::action-set-member)
                     (isa.avm1::action-push (:reg 1) (:str "_y") (:i32 20))
                     (isa.avm1::action-set-member)
                     (isa.avm1::action-push (:i32 0) (:str "MovieClipLoader"))
                     (isa.avm1::action-new-object) (isa.avm1::action-store-register 2)
                     (isa.avm1::action-pop)
                     ;; _root.loader = loader
                     (isa.avm1::action-push (:str "_root"))
                     (isa.avm1::action-get-variable)
                     (isa.avm1::action-push (:str "loader"))
                     (isa.avm1::action-push (:reg 2))
                     (isa.avm1::action-set-member)
                     ;; loader.onLoadStart = function(mc) { ... }
                     (isa.avm1::action-push (:reg 2) (:str "onLoadStart"))
                     (isa.avm1::action-define-function "" ("mc")
                       ((isa.avm1::action-push (:str "loader start"))
                        (isa.avm1::action-trace)
                        (isa.avm1::action-push (:str "mc"))
                        (isa.avm1::action-get-variable)
                        (isa.avm1::action-push (:str "_name"))
                        (isa.avm1::action-get-member)
                        (isa.avm1::action-trace)
                        (isa.avm1::action-push :undef)
                        (isa.avm1::action-return)))
                     (isa.avm1::action-set-member)
                     ;; loader.onLoadProgress = function(mc, loaded, total) { ... }
                     (isa.avm1::action-push (:reg 2) (:str "onLoadProgress"))
                     (isa.avm1::action-define-function "" ("mc" "loaded" "total")
                       ((isa.avm1::action-push (:str "loader progress"))
                        (isa.avm1::action-trace)
                        (isa.avm1::action-push (:str "mc"))
                        (isa.avm1::action-get-variable)
                        (isa.avm1::action-push (:str "_name"))
                        (isa.avm1::action-get-member)
                        (isa.avm1::action-trace)
                        (isa.avm1::action-push (:str "loaded"))
                        (isa.avm1::action-get-variable)
                        (isa.avm1::action-trace)
                        (isa.avm1::action-push (:str "total"))
                        (isa.avm1::action-get-variable)
                        (isa.avm1::action-trace)
                        (isa.avm1::action-push :undef)
                        (isa.avm1::action-return)))
                     (isa.avm1::action-set-member)
                     ;; loader.onLoadComplete = function(mc, status) { ... }
                     (isa.avm1::action-push (:reg 2) (:str "onLoadComplete"))
                     (isa.avm1::action-define-function "" ("mc" "status")
                       ((isa.avm1::action-push (:str "loader complete"))
                        (isa.avm1::action-trace)
                        (isa.avm1::action-push (:str "mc"))
                        (isa.avm1::action-get-variable)
                        (isa.avm1::action-push (:str "_name"))
                        (isa.avm1::action-get-member)
                        (isa.avm1::action-trace)
                        (isa.avm1::action-push (:str "status"))
                        (isa.avm1::action-get-variable)
                        (isa.avm1::action-trace)
                        (isa.avm1::action-push :undef)
                        (isa.avm1::action-return)))
                     (isa.avm1::action-set-member)
                     ;; loader.onLoadInit = function(mc) { ... }
                     (isa.avm1::action-push (:reg 2) (:str "onLoadInit"))
                     (isa.avm1::action-define-function "" ("mc")
                       ((isa.avm1::action-push (:str "loader init"))
                        (isa.avm1::action-trace)
                        (isa.avm1::action-push (:str "mc"))
                        (isa.avm1::action-get-variable)
                        (isa.avm1::action-push (:str "_name"))
                        (isa.avm1::action-get-member)
                        (isa.avm1::action-trace)
                        (isa.avm1::action-push (:str "mc"))
                        (isa.avm1::action-get-variable)
                        (isa.avm1::action-push (:str "_currentframe"))
                        (isa.avm1::action-get-member)
                        (isa.avm1::action-trace)
                        (isa.avm1::action-push :undef)
                        (isa.avm1::action-return)))
                     (isa.avm1::action-set-member)
                     ;; loader.onLoadError = function(mc, msg) { ... }
                     (isa.avm1::action-push (:reg 2) (:str "onLoadError"))
                     (isa.avm1::action-define-function "" ("mc" "msg")
                       ((isa.avm1::action-push (:str "loader error"))
                        (isa.avm1::action-trace)
                        (isa.avm1::action-push (:str "mc"))
                        (isa.avm1::action-get-variable)
                        (isa.avm1::action-push (:str "_name"))
                        (isa.avm1::action-get-member)
                        (isa.avm1::action-trace)
                        (isa.avm1::action-push (:str "msg"))
                        (isa.avm1::action-get-variable)
                        (isa.avm1::action-trace)
                        (isa.avm1::action-push :undef)
                        (isa.avm1::action-return)))
                     (isa.avm1::action-set-member)
                     ;; var listener = new Object()
                     (isa.avm1::action-push (:i32 0) (:str "Object"))
                     (isa.avm1::action-new-object) (isa.avm1::action-store-register 3)
                     (isa.avm1::action-pop)
                     ;; _root.listener = listener
                     (isa.avm1::action-push (:str "_root"))
                     (isa.avm1::action-get-variable)
                     (isa.avm1::action-push (:str "listener"))
                     (isa.avm1::action-push (:reg 3))
                     (isa.avm1::action-set-member)
                     ;; listener.onLoadInit = function(mc) { trace("listener init"); trace(mc._name); }
                     (isa.avm1::action-push (:reg 3) (:str "onLoadInit"))
                     (isa.avm1::action-define-function "" ("mc")
                       ((isa.avm1::action-push (:str "listener init"))
                        (isa.avm1::action-trace)
                        (isa.avm1::action-push (:str "mc"))
                        (isa.avm1::action-get-variable)
                        (isa.avm1::action-push (:str "_name"))
                        (isa.avm1::action-get-member)
                        (isa.avm1::action-trace)
                        (isa.avm1::action-push :undef)
                        (isa.avm1::action-return)))
                     (isa.avm1::action-set-member)
                     ;; listener.onLoadError = function(mc, msg) { trace("listener error"); }
                     (isa.avm1::action-push (:reg 3) (:str "onLoadError"))
                     (isa.avm1::action-define-function "" ("mc" "msg")
                       ((isa.avm1::action-push (:str "listener error"))
                        (isa.avm1::action-trace)
                        (isa.avm1::action-push :undef)
                        (isa.avm1::action-return)))
                     (isa.avm1::action-set-member)
                     ;; loader.addListener(listener)
                     (isa.avm1::action-push (:reg 3) (:i32 1) (:reg 2)
                                            (:str "addListener"))
                     (isa.avm1::action-call-method) (isa.avm1::action-pop)
                     ;; loader.loadClip("child.swf", mc)
                     (isa.avm1::action-push (:reg 1) (:str "child.swf") (:i32 2)
                                            (:reg 2) (:str "loadClip"))
                     (isa.avm1::action-call-method) (isa.avm1::action-pop)
                     (isa.avm1::action-push (:str "loader frame1"))
                     (isa.avm1::action-trace)))))
         (act2 (tsw-tag 12 (isa.avm1:avm1-assemble
                   '((isa.avm1::action-push (:str "loader frame2"))
                     (isa.avm1::action-trace)
                     ;; trace(_root.loader.unloadClip(_root.mc))
                     (isa.avm1::action-push (:str "_root"))
                     (isa.avm1::action-get-variable)
                     (isa.avm1::action-push (:str "mc"))
                     (isa.avm1::action-get-member)
                     (isa.avm1::action-push (:i32 1))
                     (isa.avm1::action-push (:str "_root"))
                     (isa.avm1::action-get-variable)
                     (isa.avm1::action-push (:str "loader"))
                     (isa.avm1::action-get-member)
                     (isa.avm1::action-push (:str "unloadClip"))
                     (isa.avm1::action-call-method)
                     (isa.avm1::action-trace)
                     ;; _root.loader.removeListener(_root.listener)
                     (isa.avm1::action-push (:str "_root"))
                     (isa.avm1::action-get-variable)
                     (isa.avm1::action-push (:str "listener"))
                     (isa.avm1::action-get-member)
                     (isa.avm1::action-push (:i32 1))
                     (isa.avm1::action-push (:str "_root"))
                     (isa.avm1::action-get-variable)
                     (isa.avm1::action-push (:str "loader"))
                     (isa.avm1::action-get-member)
                     (isa.avm1::action-push (:str "removeListener"))
                     (isa.avm1::action-call-method) (isa.avm1::action-pop)
                     ;; trace(_root.loader.loadClip("missing.swf", _root.mc))
                     (isa.avm1::action-push (:str "_root"))
                     (isa.avm1::action-get-variable)
                     (isa.avm1::action-push (:str "mc"))
                     (isa.avm1::action-get-member)
                     (isa.avm1::action-push (:str "missing.swf"))
                     (isa.avm1::action-push (:i32 2))
                     (isa.avm1::action-push (:str "_root"))
                     (isa.avm1::action-get-variable)
                     (isa.avm1::action-push (:str "loader"))
                     (isa.avm1::action-get-member)
                     (isa.avm1::action-push (:str "loadClip"))
                     (isa.avm1::action-call-method)
                     (isa.avm1::action-trace)))))
         (show (tsw-tag 1 nil)) (end (tsw-tag 0 nil)))
    (tsw-avm1-loadmovie-shell (append act1 show act2 show end) 2)))

;; A one-frame nested movie that draws green and traces, used for unloadMovie
;; and reload into the same clip.
(defparameter *avm1-loadmovie-unloadchild-bytes*
  (let* ((shape1 (tsw-tag 2 (append (tsw-u16 1) (tsw-rect 500 1500 500 1500)
                                    (list 1 0 0 255 0) (list 0) (list #x10)
                                    (tsw-shape-records))))
         (place1 (tsw-tag 26 (append (list 6 1 0 1 0) (tsw-matrix-identity))))
         (act1 (tsw-tag 12 (isa.avm1:avm1-assemble
                   '((isa.avm1::action-push (:str "unloadchild f1"))
                     (isa.avm1::action-trace)))))
         (show (tsw-tag 1 nil)) (end (tsw-tag 0 nil))
         (body (append (tsw-rect 0 1280 0 1280) (list 0 24) (tsw-u16 1)
                       shape1 place1 act1 show end))
         (flen (+ 8 (length body))))
    (append (list 70 87 83 8) (tsw-u32 flen) body)))

;; Frame 1 loads unloadchild.swf, frame 2 unloads it and renders blank, frame 3
;; loads it again and frame 4 checks the reused slot's timeline.
(defparameter *avm1-loadmovie-unload-swf-bytes*
  (let* ((act1 (tsw-tag 12 (isa.avm1:avm1-assemble
                   '((isa.avm1::action-push (:i32 1) (:str "holder") (:i32 2) (:str "_root"))
                     (isa.avm1::action-get-variable)
                     (isa.avm1::action-push (:str "createEmptyMovieClip"))
                     (isa.avm1::action-call-method) (isa.avm1::action-store-register 1)
                     (isa.avm1::action-pop)
                     (isa.avm1::action-push (:reg 1) (:str "_x") (:i32 20))
                     (isa.avm1::action-set-member)
                     (isa.avm1::action-push (:reg 1) (:str "_y") (:i32 20))
                     (isa.avm1::action-set-member)
                     (isa.avm1::action-push (:reg 1) (:str "onLoad"))
                     (isa.avm1::action-define-function ""
                       ()
                       ((isa.avm1::action-push (:str "holder onLoad"))
                        (isa.avm1::action-trace)
                        (isa.avm1::action-push :undef)
                        (isa.avm1::action-return)))
                     (isa.avm1::action-set-member)
                     (isa.avm1::action-push (:reg 1) (:str "onUnload"))
                     (isa.avm1::action-define-function ""
                       ()
                       ((isa.avm1::action-push (:str "holder onUnload"))
                        (isa.avm1::action-trace)
                        (isa.avm1::action-push :undef)
                        (isa.avm1::action-return)))
                     (isa.avm1::action-set-member)
                     (isa.avm1::action-push (:str "unloadchild.swf") (:i32 1)
                                            (:reg 1) (:str "loadMovie"))
                     (isa.avm1::action-call-method) (isa.avm1::action-pop)
                     (isa.avm1::action-push (:str "unload host frame1"))
                     (isa.avm1::action-trace)))))
         (act2 (tsw-tag 12 (isa.avm1:avm1-assemble
                   '((isa.avm1::action-push (:str "unload host frame2"))
                     (isa.avm1::action-trace)
                     (isa.avm1::action-push (:str "before unload frame"))
                     (isa.avm1::action-trace)
                     (isa.avm1::action-push (:str "_root"))
                     (isa.avm1::action-get-variable)
                     (isa.avm1::action-push (:str "holder"))
                     (isa.avm1::action-get-member)
                     (isa.avm1::action-push (:str "_currentframe"))
                     (isa.avm1::action-get-member)
                     (isa.avm1::action-trace)
                     (isa.avm1::action-push (:i32 0) (:str "_root"))
                     (isa.avm1::action-get-variable)
                     (isa.avm1::action-push (:str "holder"))
                     (isa.avm1::action-get-member)
                     (isa.avm1::action-push (:str "unloadMovie"))
                     (isa.avm1::action-call-method) (isa.avm1::action-pop)
                     (isa.avm1::action-push (:str "after unload frame"))
                     (isa.avm1::action-trace)
                     (isa.avm1::action-push (:str "_root"))
                     (isa.avm1::action-get-variable)
                     (isa.avm1::action-push (:str "holder"))
                     (isa.avm1::action-get-member)
                     (isa.avm1::action-push (:str "_currentframe"))
                     (isa.avm1::action-get-member)
                     (isa.avm1::action-trace)))))
         (act3 (tsw-tag 12 (isa.avm1:avm1-assemble
                   '((isa.avm1::action-push (:str "unload host frame3"))
                     (isa.avm1::action-trace)
                     (isa.avm1::action-push (:str "unloadchild.swf") (:i32 1)
                                            (:str "_root"))
                     (isa.avm1::action-get-variable)
                     (isa.avm1::action-push (:str "holder"))
                     (isa.avm1::action-get-member)
                     (isa.avm1::action-push (:str "loadMovie"))
                     (isa.avm1::action-call-method) (isa.avm1::action-pop)
                     (isa.avm1::action-push (:str "reload requested"))
                     (isa.avm1::action-trace)))))
         (act4 (tsw-tag 12 (isa.avm1:avm1-assemble
                   '((isa.avm1::action-push (:str "unload host frame4"))
                     (isa.avm1::action-trace)
                     (isa.avm1::action-push (:str "_root"))
                     (isa.avm1::action-get-variable)
                     (isa.avm1::action-push (:str "holder"))
                     (isa.avm1::action-get-member)
                     (isa.avm1::action-push (:str "_currentframe"))
                     (isa.avm1::action-get-member)
                     (isa.avm1::action-trace)))))
         (show (tsw-tag 1 nil)) (end (tsw-tag 0 nil)))
    (tsw-avm1-loadmovie-shell
      (append act1 show act2 show act3 show act4 show end) 4)))

(defconstant +avm1-loadmovie-size+ (length *avm1-loadmovie-swf-bytes*))
(defparameter *avm1-loadmovie-swf*
  (make-array +avm1-loadmovie-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm1-loadmovie-swf-bytes*))
(defconstant +avm1-loadmovie-png-size+ (length *avm1-loadmovie-png-swf-bytes*))
(defparameter *avm1-loadmovie-png-swf*
  (make-array +avm1-loadmovie-png-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm1-loadmovie-png-swf-bytes*))
(defconstant +avm1-loadmovie-jpeg-size+ (length *avm1-loadmovie-jpeg-swf-bytes*))
(defparameter *avm1-loadmovie-jpeg-swf*
  (make-array +avm1-loadmovie-jpeg-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm1-loadmovie-jpeg-swf-bytes*))
(defconstant +avm1-loadmovie-loader-size+ (length *avm1-loadmovie-loader-swf-bytes*))
(defparameter *avm1-loadmovie-loader-swf*
  (make-array +avm1-loadmovie-loader-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm1-loadmovie-loader-swf-bytes*))
(defconstant +avm1-loadmovie-unloadchild-size+ (length *avm1-loadmovie-unloadchild-bytes*))
(defparameter *avm1-loadmovie-unloadchild*
  (make-array +avm1-loadmovie-unloadchild-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm1-loadmovie-unloadchild-bytes*))
;; A two-frame level-0 movie that draws green and unloads itself on frame 2.
(defparameter *avm1-loadmovie-levelchild-bytes*
  (let* ((shape1 (tsw-tag 2 (append (tsw-u16 1) (tsw-rect 500 1500 500 1500)
                                    (list 1 0 0 255 0) (list 0) (list #x10)
                                    (tsw-shape-records))))
         (place1 (tsw-tag 26 (append (list 6 1 0 1 0) (tsw-matrix-identity))))
         (act1 (tsw-tag 12 (isa.avm1:avm1-assemble
                   '((isa.avm1::action-push (:str "level child f1"))
                     (isa.avm1::action-trace)))))
         (act2 (tsw-tag 12 (isa.avm1:avm1-assemble
                   '((isa.avm1::action-push (:str "level child f2"))
                     (isa.avm1::action-trace)
                     (isa.avm1::action-push (:i32 0) (:i32 1)
                                            (:str "unloadMovieNum"))
                     (isa.avm1::action-call-function) (isa.avm1::action-pop)
                     (isa.avm1::action-push (:str "after level unload"))
                     (isa.avm1::action-trace)))))
         (show (tsw-tag 1 nil)) (end (tsw-tag 0 nil))
         (body (append (tsw-rect 0 3200 0 2000) (list 0 24) (tsw-u16 2)
                       shape1 place1 act1 show act2 show end))
         (flen (+ 8 (length body))))
    (append (list 70 87 83 8) (tsw-u32 flen) body)))

;; Global loadMovie/unloadMovie and global loadMovieNum("...", 0) replacing the
;; root, followed by the level movie calling unloadMovieNum(0).
(defparameter *avm1-loadmovie-global-swf-bytes*
  (let* ((act1 (tsw-tag 12 (isa.avm1:avm1-assemble
                   '((isa.avm1::action-push (:i32 1) (:str "g") (:i32 2) (:str "_root"))
                     (isa.avm1::action-get-variable)
                     (isa.avm1::action-push (:str "createEmptyMovieClip"))
                     (isa.avm1::action-call-method) (isa.avm1::action-store-register 1)
                     (isa.avm1::action-pop)
                     (isa.avm1::action-push (:reg 1) (:str "_x") (:i32 20))
                     (isa.avm1::action-set-member)
                     (isa.avm1::action-push (:reg 1) (:str "_y") (:i32 20))
                     (isa.avm1::action-set-member)
                     (isa.avm1::action-push (:reg 1) (:str "child.swf") (:i32 2)
                                            (:str "loadMovie"))
                     (isa.avm1::action-call-function) (isa.avm1::action-pop)
                     (isa.avm1::action-push (:str "global host frame1"))
                     (isa.avm1::action-trace)))))
         (act2 (tsw-tag 12 (isa.avm1:avm1-assemble
                   '((isa.avm1::action-push (:str "global host frame2"))
                     (isa.avm1::action-trace)
                     (isa.avm1::action-push (:str "_root"))
                     (isa.avm1::action-get-variable)
                     (isa.avm1::action-push (:str "g"))
                     (isa.avm1::action-get-member)
                     (isa.avm1::action-push (:str "_currentframe"))
                     (isa.avm1::action-get-member)
                     (isa.avm1::action-trace)
                     ;; global unloadMovie(_root.g)
                     (isa.avm1::action-push (:str "_root"))
                     (isa.avm1::action-get-variable)
                     (isa.avm1::action-push (:str "g"))
                     (isa.avm1::action-get-member)
                     (isa.avm1::action-push (:i32 1) (:str "unloadMovie"))
                     (isa.avm1::action-call-function) (isa.avm1::action-pop)
                     (isa.avm1::action-push (:str "after global unload"))
                     (isa.avm1::action-trace)
                     ;; loadMovieNum("levelchild.swf", 0)
                     (isa.avm1::action-push (:i32 0) (:str "levelchild.swf")
                                            (:i32 2) (:str "loadMovieNum"))
                     (isa.avm1::action-call-function) (isa.avm1::action-pop)
                     (isa.avm1::action-push (:str "global queued root"))
                     (isa.avm1::action-trace)))))
         (show (tsw-tag 1 nil)) (end (tsw-tag 0 nil)))
    (tsw-avm1-loadmovie-shell (append act1 show act2 show end) 2)))

(defconstant +avm1-loadmovie-unload-size+ (length *avm1-loadmovie-unload-swf-bytes*))
(defparameter *avm1-loadmovie-unload-swf*
  (make-array +avm1-loadmovie-unload-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm1-loadmovie-unload-swf-bytes*))
;; A level-1 movie: frame 1 draws a red 40 x 40 square at (10, 20) pixels,
;; sets _root.mark to "L1" and traces. Frame 2 replaces it with green, stops
;; and traces.
(defparameter *avm1-level1-swf-bytes*
  (let* ((shape1 (tsw-tag 2 (append (tsw-u16 1) (tsw-rect 200 1000 200 1000)
                                    (list 2 0 255 0 0 0 255 0 0)
                                    (list 0) (list #x20)
                                    (tsw-square-records 200 200 800))))
         (shape2 (tsw-tag 2 (append (tsw-u16 2) (tsw-rect 200 1000 200 1000)
                                    (list 2 0 0 255 0 0 0 255 0)
                                    (list 0) (list #x20)
                                    (tsw-square-records 200 200 800))))
         (place1 (tsw-tag 26 (append (list 6 1 0 1 0) (tsw-matrix-identity))))
         (remove1 (tsw-tag 28 (tsw-u16 1)))
         (place2 (tsw-tag 26 (append (list 6 2 0 2 0) (tsw-matrix-identity))))
         (act1 (tsw-tag 12 (isa.avm1:avm1-assemble
                   '((isa.avm1::action-push (:str "_root"))
                     (isa.avm1::action-get-variable)
                     (isa.avm1::action-push (:str "mark"))
                     (isa.avm1::action-push (:str "L1"))
                     (isa.avm1::action-set-member)
                     (isa.avm1::action-push (:str "level1 f1"))
                     (isa.avm1::action-trace)))))
         (act2 (tsw-tag 12 (isa.avm1:avm1-assemble
                   '((isa.avm1::action-push (:str "level1 f2"))
                     (isa.avm1::action-trace)
                     (isa.avm1::action-push (:i32 0) (:str "_root"))
                     (isa.avm1::action-get-variable)
                     (isa.avm1::action-push (:str "stop"))
                     (isa.avm1::action-call-method)
                     (isa.avm1::action-pop)))))
         (show (tsw-tag 1 nil)) (end (tsw-tag 0 nil))
         (body (append (tsw-rect 0 3200 0 2000) (list 0 24) (tsw-u16 2)
                       shape1 shape2 place1 act1 show remove1 place2 act2 show end))
         (flen (+ 8 (length body))))
    (append (list 70 87 83 8) (tsw-u32 flen) body)))

;; A level-0 host with a blue 40 x 40 square at the origin. It loads level 1
;; with loadMovieNum, checks marks and frames on both levels, unloads level 1
;; with unloadMovieNum(1), then reloads it through MovieClipLoader.loadClip
;; with numeric target 1 and an onLoadInit callback.
(defparameter *avm1-loadmovie-levels-swf-bytes*
  (let* ((shape1 (tsw-tag 2 (append (tsw-u16 1) (tsw-rect 0 800 0 800)
                                    (list 2 0 0 0 255 0 0 0 255)
                                    (list 0) (list #x20)
                                    (tsw-square-records 0 0 800))))
         (place1 (tsw-tag 26 (append (list 6 1 0 1 0) (tsw-matrix-identity))))
         (act1 (tsw-tag 12 (isa.avm1:avm1-assemble
                   '((isa.avm1::action-push (:str "_root"))
                     (isa.avm1::action-get-variable)
                     (isa.avm1::action-push (:str "mark"))
                     (isa.avm1::action-push (:str "L0"))
                     (isa.avm1::action-set-member)
                     (isa.avm1::action-push (:str "level host f1"))
                     (isa.avm1::action-trace)
                     (isa.avm1::action-push (:i32 1) (:str "level1.swf")
                                            (:i32 2) (:str "loadMovieNum"))
                     (isa.avm1::action-call-function)
                     (isa.avm1::action-pop)))))
         (act2 (tsw-tag 12 (isa.avm1:avm1-assemble
                   '((isa.avm1::action-push (:str "level host f2"))
                     (isa.avm1::action-trace)
                     (isa.avm1::action-push (:str "_root"))
                     (isa.avm1::action-get-variable)
                     (isa.avm1::action-push (:str "mark"))
                     (isa.avm1::action-get-member)
                     (isa.avm1::action-trace)
                     (isa.avm1::action-push (:str "_level1"))
                     (isa.avm1::action-get-variable)
                     (isa.avm1::action-push (:str "mark"))
                     (isa.avm1::action-get-member)
                     (isa.avm1::action-trace)
                     (isa.avm1::action-push (:str "_level1"))
                     (isa.avm1::action-get-variable)
                     (isa.avm1::action-push (:str "_currentframe"))
                     (isa.avm1::action-get-member)
                     (isa.avm1::action-trace)))))
         (act3 (tsw-tag 12 (isa.avm1:avm1-assemble
                   '((isa.avm1::action-push (:str "level host f3"))
                     (isa.avm1::action-trace)
                     (isa.avm1::action-push (:str "_level1"))
                     (isa.avm1::action-get-variable)
                     (isa.avm1::action-push (:str "_currentframe"))
                     (isa.avm1::action-get-member)
                     (isa.avm1::action-trace)))))
         (act4 (tsw-tag 12 (isa.avm1:avm1-assemble
                   '((isa.avm1::action-push (:str "level host f4"))
                     (isa.avm1::action-trace)
                     (isa.avm1::action-push (:i32 1) (:i32 1)
                                            (:str "unloadMovieNum"))
                     (isa.avm1::action-call-function)
                     (isa.avm1::action-pop)
                     (isa.avm1::action-push (:str "unloaded level1"))
                     (isa.avm1::action-trace)))))
         (act5 (tsw-tag 12 (isa.avm1:avm1-assemble
                   '((isa.avm1::action-push (:str "level host f5"))
                     (isa.avm1::action-trace)
                     (isa.avm1::action-push (:i32 0) (:str "MovieClipLoader"))
                     (isa.avm1::action-new-object)
                     (isa.avm1::action-store-register 1)
                     (isa.avm1::action-pop)
                     (isa.avm1::action-push (:reg 1) (:str "onLoadInit"))
                     (isa.avm1::action-define-function "" ("mc")
                       ((isa.avm1::action-push (:str "level loader init"))
                        (isa.avm1::action-trace)
                        (isa.avm1::action-push (:str "mc"))
                        (isa.avm1::action-get-variable)
                        (isa.avm1::action-push (:str "_currentframe"))
                        (isa.avm1::action-get-member)
                        (isa.avm1::action-trace)
                        (isa.avm1::action-push (:str "mc"))
                        (isa.avm1::action-get-variable)
                        (isa.avm1::action-push (:str "mark"))
                        (isa.avm1::action-get-member)
                        (isa.avm1::action-trace)
                        (isa.avm1::action-push :undef)
                        (isa.avm1::action-return)))
                     (isa.avm1::action-set-member)
                     (isa.avm1::action-push (:i32 1) (:str "level1.swf")
                                            (:i32 2) (:reg 1)
                                            (:str "loadClip"))
                     (isa.avm1::action-call-method)
                     (isa.avm1::action-trace)))))
         (act6 (tsw-tag 12 (isa.avm1:avm1-assemble
                   '((isa.avm1::action-push (:str "level host f6"))
                     (isa.avm1::action-trace)
                     (isa.avm1::action-push (:str "_level1"))
                     (isa.avm1::action-get-variable)
                     (isa.avm1::action-push (:str "_currentframe"))
                     (isa.avm1::action-get-member)
                     (isa.avm1::action-trace)))))
         (show (tsw-tag 1 nil)) (end (tsw-tag 0 nil)))
    (tsw-avm1-loadmovie-shell
      (append shape1 place1 act1 show act2 show act3 show act4 show act5 show act6 show end)
      6)))

(defconstant +avm1-loadmovie-levelchild-size+ (length *avm1-loadmovie-levelchild-bytes*))
(defparameter *avm1-loadmovie-levelchild*
  (make-array +avm1-loadmovie-levelchild-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm1-loadmovie-levelchild-bytes*))
(defconstant +avm1-loadmovie-global-size+ (length *avm1-loadmovie-global-swf-bytes*))
(defparameter *avm1-loadmovie-global-swf*
  (make-array +avm1-loadmovie-global-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm1-loadmovie-global-swf-bytes*))
(defconstant +avm1-level1-size+ (length *avm1-level1-swf-bytes*))
(defparameter *avm1-level1-swf*
  (make-array +avm1-level1-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm1-level1-swf-bytes*))
(defconstant +avm1-loadmovie-levels-size+ (length *avm1-loadmovie-levels-swf-bytes*))
(defparameter *avm1-loadmovie-levels-swf*
  (make-array +avm1-loadmovie-levels-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm1-loadmovie-levels-swf-bytes*))

;; An AVM1 SWF runs CloneSprite, RemoveSprite, StartDrag and EndDrag frame
;; actions on placed sprites and traces the cloned and dragged state.
(defparameter *avm1-sprite-actions-swf-bytes*
  (let* ((shape (tsw-tag 2 (append (tsw-u16 1) (tsw-rect 500 1500 500 1500)
                                   (list 1 0 255 0 0) (list 0) (list #x10)
                                   (tsw-shape-records))))
         (sprite (tsw-tag 39 (append (tsw-u16 2) (tsw-u16 1)
                                     (tsw-tag 26 (append (list 6 1 0 1 0)
                                                         (tsw-matrix-identity)))
                                     (tsw-tag 1 nil) (tsw-tag 0 nil))))
         (src (tsw-tag 26 (append (list 38 1 0 2 0)
                                  (tsw-matrix-full 131072 131072 2000 1000 22 12)
                                  (loop for ch across "src" collect (char-code ch))
                                  (list 0))))
         (btn (tsw-tag 26 (append (list 38 2 0 2 0)
                                  (tsw-matrix-full 65536 65536 1000 1000 22 13)
                                  (loop for ch across "btn" collect (char-code ch))
                                  (list 0))))
         (act1 (tsw-tag 12
                 (isa.avm1:avm1-assemble
                   '(
                                    (isa.avm1::action-push (:str "_root"))
                                    (isa.avm1::action-get-variable)
                                    (isa.avm1::action-push (:str "src"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-push (:str "copy"))
                                    (isa.avm1::action-push (:i32 5))
                                    (isa.avm1::action-clone-sprite)
                                    (isa.avm1::action-push (:str "clone name"))
                                    (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:str "_root"))
                                    (isa.avm1::action-get-variable)
                                    (isa.avm1::action-push (:str "copy"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-push (:str "_name"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:str "clone x"))
                                    (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:str "_root"))
                                    (isa.avm1::action-get-variable)
                                    (isa.avm1::action-push (:str "copy"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-push (:str "_x"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:str "_root"))
                                    (isa.avm1::action-get-variable)
                                    (isa.avm1::action-push (:str "copy"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-push (:str "onUnload"))
                                    (isa.avm1::action-define-function "" () ((isa.avm1::action-push (:str "clone unloaded")) (isa.avm1::action-trace) (isa.avm1::action-push :undef) (isa.avm1::action-return)))
                                    (isa.avm1::action-set-member)
                                    (isa.avm1::action-push (:str "_root"))
                                    (isa.avm1::action-get-variable)
                                    (isa.avm1::action-push (:str "copy"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-remove-sprite)
                                    (isa.avm1::action-push (:str "_root.src"))
                                    (isa.avm1::action-push (:str "copy2"))
                                    (isa.avm1::action-push (:i32 6))
                                    (isa.avm1::action-clone-sprite)
                                    (isa.avm1::action-push (:str "path name"))
                                    (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:str "_root"))
                                    (isa.avm1::action-get-variable)
                                    (isa.avm1::action-push (:str "copy2"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-push (:str "_name"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:str "drag ready"))
                                    (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:i32 120))
                                    (isa.avm1::action-push (:i32 80))
                                    (isa.avm1::action-push (:i32 140))
                                    (isa.avm1::action-push (:i32 100))
                                    (isa.avm1::action-push (:i32 1))
                                    (isa.avm1::action-push (:i32 1))
                                    (isa.avm1::action-push (:str "_root"))
                                    (isa.avm1::action-get-variable)
                                    (isa.avm1::action-push (:str "btn"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-start-drag)
                                    (isa.avm1::action-push (:str "started"))
                                    (isa.avm1::action-trace)))))
         (show (tsw-tag 1 nil))
         (act2 (tsw-tag 12
                 (isa.avm1:avm1-assemble
                   '(
                                    (isa.avm1::action-push (:str "frame2"))
                                    (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:str "frame2 x"))
                                    (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:str "_root"))
                                    (isa.avm1::action-get-variable)
                                    (isa.avm1::action-push (:str "btn"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-push (:str "_x"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:str "frame2 y"))
                                    (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:str "_root"))
                                    (isa.avm1::action-get-variable)
                                    (isa.avm1::action-push (:str "btn"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-push (:str "_y"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-trace)
                                    (isa.avm1::action-end-drag)
                                    (isa.avm1::action-push (:str "ended"))
                                    (isa.avm1::action-trace)))))
         (act3 (tsw-tag 12
                 (isa.avm1:avm1-assemble
                   '(
                                    (isa.avm1::action-push (:str "frame3 x"))
                                    (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:str "_root"))
                                    (isa.avm1::action-get-variable)
                                    (isa.avm1::action-push (:str "btn"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-push (:str "_x"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:str "frame3 y"))
                                    (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:str "_root"))
                                    (isa.avm1::action-get-variable)
                                    (isa.avm1::action-push (:str "btn"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-push (:str "_y"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-trace)))))
         (end (tsw-tag 0 nil))
         (body (append (tsw-rect 0 6400 0 4800) (list 0 24) (tsw-u16 3)
                       shape sprite src btn act1 show act2 show act3 show end))
         (flen (+ 8 (length body))))
    (append (list 70 87 83 8) (tsw-u32 flen) body)))
(defconstant +avm1-sprite-actions-size+ (length *avm1-sprite-actions-swf-bytes*))
(defparameter *avm1-sprite-actions-swf*
  (make-array +avm1-sprite-actions-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm1-sprite-actions-swf-bytes*))

;; An AVM2 document exercises Matrix clone, invert, copyFrom, setTo,
;; translate, scale, transformPoint, concat, createBox, rotate and
;; createGradientBox.
(defparameter *avm2-matrix-ops-swf-bytes*
  (isa.avm2:avm2-swf-bytes
    (isa.avm2:avm2-abc-bytes
      :strings '("trace" "Main" "MovieClip" "Matrix" "Point" "a" "b" "c" "d" "tx" "ty" "Math" "round" "translate" "scale" "rotate" "concat" "invert" "clone" "setTo" "copyFrom" "createBox" "createGradientBox" "transformPoint" "x" "y")
      :namespaces '((22 1))
      :multinames (loop for i from 1 to 26 collect (list 7 1 i))
      :doubles '(3.141592653589793 1.5707963267948966 3276.8 4915.2 -1000.0 -2000.0)
      :methods (list
                '(:nparams 0 :locals 2 :maxstack 2
                  :code ((returnvoid)))
                '(:nparams 0 :locals 7 :maxstack 12
                  :code ((getlocal_0) (pushscope) (getlocal_0) (constructsuper 0) (findpropstrict 4) (pushbyte 2)
                           (pushbyte 1) (pushbyte 1) (pushbyte 1) (pushbyte 10) (pushbyte 20) (constructprop 4 6)
                           (setlocal 1) (getlocal 1) (callproperty 19 0) (setlocal 2) (getlocal 1) (callpropvoid 18 0)
                           (findpropstrict 1) (getlocal 1) (getproperty 6) (callpropvoid 1 1) (findpropstrict 1)
                           (getlocal 1) (getproperty 7) (callpropvoid 1 1) (findpropstrict 1) (getlocal 1)
                           (getproperty 8) (callpropvoid 1 1) (findpropstrict 1) (getlocal 1) (getproperty 9)
                           (callpropvoid 1 1) (findpropstrict 1) (getlocal 1) (getproperty 10) (callpropvoid 1 1)
                           (findpropstrict 1) (getlocal 1) (getproperty 11) (callpropvoid 1 1) (findpropstrict 1)
                           (getlocal 2) (getproperty 6) (callpropvoid 1 1) (findpropstrict 1) (getlocal 2)
                           (getproperty 7) (callpropvoid 1 1) (findpropstrict 1) (getlocal 2) (getproperty 8)
                           (callpropvoid 1 1) (findpropstrict 1) (getlocal 2) (getproperty 9) (callpropvoid 1 1)
                           (findpropstrict 1) (getlocal 2) (getproperty 10) (callpropvoid 1 1) (findpropstrict 1)
                           (getlocal 2) (getproperty 11) (callpropvoid 1 1) (getlocal 2) (getlocal 1)
                           (callpropvoid 21 1) (findpropstrict 1) (getlocal 2) (getproperty 6) (callpropvoid 1 1)
                           (findpropstrict 1) (getlocal 2) (getproperty 7) (callpropvoid 1 1) (findpropstrict 1)
                           (getlocal 2) (getproperty 8) (callpropvoid 1 1) (findpropstrict 1) (getlocal 2)
                           (getproperty 9) (callpropvoid 1 1) (findpropstrict 1) (getlocal 2) (getproperty 10)
                           (callpropvoid 1 1) (findpropstrict 1) (getlocal 2) (getproperty 11) (callpropvoid 1 1)
                           (getlocal 2) (pushbyte 3) (pushbyte 4) (pushbyte 5) (pushbyte 6) (pushbyte 7) (pushbyte 8)
                           (callpropvoid 20 6) (findpropstrict 1) (getlocal 2) (getproperty 6) (callpropvoid 1 1)
                           (findpropstrict 1) (getlocal 2) (getproperty 7) (callpropvoid 1 1) (findpropstrict 1)
                           (getlocal 2) (getproperty 8) (callpropvoid 1 1) (findpropstrict 1) (getlocal 2)
                           (getproperty 9) (callpropvoid 1 1) (findpropstrict 1) (getlocal 2) (getproperty 10)
                           (callpropvoid 1 1) (findpropstrict 1) (getlocal 2) (getproperty 11) (callpropvoid 1 1)
                           (findpropstrict 4) (constructprop 4 0) (setlocal 3) (getlocal 3) (pushbyte 10)
                           (pushbyte 20) (callpropvoid 14 2) (getlocal 3) (pushbyte 2) (pushbyte 3)
                           (callpropvoid 15 2) (findpropstrict 1) (getlocal 3) (getproperty 6) (callpropvoid 1 1)
                           (findpropstrict 1) (getlocal 3) (getproperty 7) (callpropvoid 1 1) (findpropstrict 1)
                           (getlocal 3) (getproperty 8) (callpropvoid 1 1) (findpropstrict 1) (getlocal 3)
                           (getproperty 9) (callpropvoid 1 1) (findpropstrict 1) (getlocal 3) (getproperty 10)
                           (callpropvoid 1 1) (findpropstrict 1) (getlocal 3) (getproperty 11) (callpropvoid 1 1)
                           (getlocal 3) (findpropstrict 5) (pushbyte 1) (pushbyte 2) (constructprop 5 2)
                           (callproperty 24 1) (setlocal 6) (findpropstrict 1) (getlocal 6) (getproperty 25)
                           (callpropvoid 1 1) (findpropstrict 1) (getlocal 6) (getproperty 26) (callpropvoid 1 1)
                           (findpropstrict 4) (pushbyte 0) (pushbyte 1) (pushbyte -1) (pushbyte 0) (pushbyte 5)
                           (pushbyte 7) (constructprop 4 6) (setlocal 4) (getlocal 3) (getlocal 4) (callpropvoid 17 1)
                           (findpropstrict 1) (getlocal 3) (getproperty 6) (callpropvoid 1 1) (findpropstrict 1)
                           (getlocal 3) (getproperty 7) (callpropvoid 1 1) (findpropstrict 1) (getlocal 3)
                           (getproperty 8) (callpropvoid 1 1) (findpropstrict 1) (getlocal 3) (getproperty 9)
                           (callpropvoid 1 1) (findpropstrict 1) (getlocal 3) (getproperty 10) (callpropvoid 1 1)
                           (findpropstrict 1) (getlocal 3) (getproperty 11) (callpropvoid 1 1) (getlocal 3)
                           (pushbyte 2) (pushbyte 3) (pushdouble 2) (pushbyte 0) (pushbyte 0) (callpropvoid 22 5)
                           (findpropstrict 1) (getlex 12) (getlocal 3) (getproperty 6) (callproperty 13 1)
                           (callpropvoid 1 1) (findpropstrict 1) (getlex 12) (getlocal 3) (getproperty 7)
                           (callproperty 13 1) (callpropvoid 1 1) (findpropstrict 1) (getlex 12) (getlocal 3)
                           (getproperty 8) (callproperty 13 1) (callpropvoid 1 1) (findpropstrict 1) (getlex 12)
                           (getlocal 3) (getproperty 9) (callproperty 13 1) (callpropvoid 1 1) (findpropstrict 1)
                           (getlex 12) (getlocal 3) (getproperty 10) (callproperty 13 1) (callpropvoid 1 1)
                           (findpropstrict 1) (getlex 12) (getlocal 3) (getproperty 11) (callproperty 13 1)
                           (callpropvoid 1 1) (findpropstrict 4) (constructprop 4 0) (setlocal 5) (getlocal 5)
                           (pushbyte 10) (pushbyte 20) (callpropvoid 14 2) (getlocal 5) (pushdouble 1)
                           (callpropvoid 16 1) (findpropstrict 1) (getlex 12) (getlocal 5) (getproperty 6)
                           (callproperty 13 1) (callpropvoid 1 1) (findpropstrict 1) (getlex 12) (getlocal 5)
                           (getproperty 7) (callproperty 13 1) (callpropvoid 1 1) (findpropstrict 1) (getlex 12)
                           (getlocal 5) (getproperty 8) (callproperty 13 1) (callpropvoid 1 1) (findpropstrict 1)
                           (getlex 12) (getlocal 5) (getproperty 9) (callproperty 13 1) (callpropvoid 1 1)
                           (findpropstrict 1) (getlex 12) (getlocal 5) (getproperty 10) (callproperty 13 1)
                           (callpropvoid 1 1) (findpropstrict 1) (getlex 12) (getlocal 5) (getproperty 11)
                           (callproperty 13 1) (callpropvoid 1 1) (getlocal 3) (pushdouble 3) (pushdouble 4)
                           (pushbyte 0) (pushdouble 5) (pushdouble 6) (callpropvoid 23 5) (findpropstrict 1)
                           (getlex 12) (getlocal 3) (getproperty 6) (callproperty 13 1) (callpropvoid 1 1)
                           (findpropstrict 1) (getlex 12) (getlocal 3) (getproperty 7) (callproperty 13 1)
                           (callpropvoid 1 1) (findpropstrict 1) (getlex 12) (getlocal 3) (getproperty 8)
                           (callproperty 13 1) (callpropvoid 1 1) (findpropstrict 1) (getlex 12) (getlocal 3)
                           (getproperty 9) (callproperty 13 1) (callpropvoid 1 1) (findpropstrict 1) (getlex 12)
                           (getlocal 3) (getproperty 10) (callproperty 13 1) (callpropvoid 1 1) (findpropstrict 1)
                           (getlex 12) (getlocal 3) (getproperty 11) (callproperty 13 1) (callpropvoid 1 1)
                           (returnvoid))))
      :classes (list '(:name 2 :super 3 :init 1))
      :scripts (list '(:init 0 :straits ((:class 2 0)))))
    :symbols '((0 "Main"))))
(defconstant +avm2-matrix-ops-size+ (length *avm2-matrix-ops-swf-bytes*))
(defparameter *avm2-matrix-ops-swf*
  (make-array +avm2-matrix-ops-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm2-matrix-ops-swf-bytes*))

;; An AVM2 URLLoader loads bytes and listens for open, progress and complete.
;; Progress traces the event type plus bytesLoaded and bytesTotal.
(defparameter *avm2-url-events-swf-bytes*
  (isa.avm2:avm2-swf-bytes
    (isa.avm2:avm2-abc-bytes
      :strings '("trace" "Main" "MovieClip" "URLLoader" "ByteArray"
                 "writeByte" "loadBytes" "addEventListener" "open" "progress"
                 "complete" "type" "bytesLoaded" "bytesTotal" "onOpen"
                 "onProgress" "onComplete" "Loader" "contentLoaderInfo")
      :namespaces '((22 1))
      :multinames (loop for i from 1 to 19 collect (list 7 1 i))
      :methods (list
                '(:nparams 0 :locals 2 :maxstack 2
                  :code ((returnvoid)))
                '(:nparams 0 :locals 5 :maxstack 6
                  :code ((getlocal_0) (pushscope)
                         (getlocal_0) (constructsuper 0)
                         (findpropstrict 4) (constructprop 4 0) (setlocal_1)
                         (findpropstrict 5) (constructprop 5 0) (setlocal_2)
                         (getlocal_2) (pushbyte 1) (callpropvoid 6 1)
                         (getlocal_2) (pushbyte 2) (callpropvoid 6 1)
                         (getlocal_2) (pushbyte 3) (callpropvoid 6 1)
                         (getlocal_2) (pushbyte 4) (callpropvoid 6 1)
                         (getlocal_1) (pushstring 9) (getlocal_0)
                         (getproperty 15) (callpropvoid 8 2)
                         (getlocal_1) (pushstring 10) (getlocal_0)
                         (getproperty 16) (callpropvoid 8 2)
                         (getlocal_1) (pushstring 11) (getlocal_0)
                         (getproperty 17) (callpropvoid 8 2)
                         (getlocal_1) (getlocal_2) (callpropvoid 7 1)
                         (findpropstrict 18) (constructprop 18 0) (setlocal_3)
                         (getlocal_3) (getproperty 19) (setlocal 4)
                         (getlocal 4) (pushstring 9) (getlocal_0)
                         (getproperty 15) (callpropvoid 8 2)
                         (getlocal 4) (pushstring 10) (getlocal_0)
                         (getproperty 16) (callpropvoid 8 2)
                         (getlocal 4) (pushstring 11) (getlocal_0)
                         (getproperty 17) (callpropvoid 8 2)
                         (getlocal_3) (getlocal_2) (callpropvoid 7 1)
                         (returnvoid)))
                '(:nparams 1 :locals 2 :maxstack 4
                  :code ((findpropstrict 1) (getlocal_1) (getproperty 12)
                         (callpropvoid 1 1) (returnvoid)))
                '(:nparams 1 :locals 2 :maxstack 4
                  :code ((findpropstrict 1) (getlocal_1) (getproperty 12)
                         (callpropvoid 1 1)
                         (findpropstrict 1) (getlocal_1) (getproperty 13)
                         (callpropvoid 1 1)
                         (findpropstrict 1) (getlocal_1) (getproperty 14)
                         (callpropvoid 1 1) (returnvoid)))
                '(:nparams 1 :locals 2 :maxstack 4
                  :code ((findpropstrict 1) (getlocal_1) (getproperty 12)
                         (callpropvoid 1 1) (returnvoid))))
      :classes (list '(:name 2 :super 3 :init 1
                       :itraits ((:method 15 2) (:method 16 3)
                                 (:method 17 4))))
      :scripts (list '(:init 0 :straits ((:class 2 0)))))
    :symbols '((0 "Main"))))
(defconstant +avm2-url-events-size+ (length *avm2-url-events-swf-bytes*))
(defparameter *avm2-url-events-swf*
  (make-array +avm2-url-events-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm2-url-events-swf-bytes*))

;; An AVM2 document creates a scaled, translated red box and traces
;; localToGlobal, globalToLocal, getBounds and getRect results.
(defparameter *avm2-bounds-swf-bytes*
  (isa.avm2:avm2-swf-bytes
    (isa.avm2:avm2-abc-bytes
      :strings '("trace" "Main" "Sprite" "graphics" "beginFill" "drawRect" "endFill" "addChild" "x" "y" "scaleX" "scaleY" "Point" "localToGlobal" "globalToLocal" "getBounds" "getRect" "width" "height" "lg" "gl" "bounds self" "bounds root" "rect root" "bounds default" "rect default" "lineStyle" "moveTo" "lineTo" "stroke bounds" "stroke rect")
      :namespaces '((22 1))
      :multinames (loop for i from 1 to 31 collect (list 7 1 i))
      :methods (list
                '(:nparams 0 :locals 2 :maxstack 2
                  :code ((returnvoid)))
                '(:nparams 0 :locals 5 :maxstack 8
                  :code ((getlocal_0) (pushscope) (getlocal_0) (constructsuper 0) (findpropstrict 3)
                          (constructprop 3 0) (setlocal 1) (getlocal 1) (getproperty 4) (pushshort 16711680)
                          (callpropvoid 5 1) (getlocal 1) (getproperty 4) (pushbyte 10) (pushbyte 20) (pushbyte 30)
                          (pushbyte 40) (callpropvoid 6 4) (getlocal 1) (getproperty 4) (callpropvoid 7 0)
                          (getlocal 1) (pushbyte 100) (setproperty 9) (getlocal 1) (pushbyte 50) (setproperty 10)
                          (getlocal 1) (pushbyte 2) (setproperty 11) (getlocal 1) (pushbyte 2) (setproperty 12)
                          (getlocal_0) (getlocal 1) (callpropvoid 8 1) (findpropstrict 13) (pushbyte 10)
                          (pushbyte 20) (constructprop 13 2) (setlocal 2) (getlocal 1) (getlocal 2)
                          (callproperty 14 1) (setlocal 3) (findpropstrict 1) (pushstring 20) (callpropvoid 1 1)
                          (findpropstrict 1) (getlocal 3) (getproperty 9) (callpropvoid 1 1) (findpropstrict 1)
                          (getlocal 3) (getproperty 10) (callpropvoid 1 1) (findpropstrict 13) (pushbyte 120)
                          (pushbyte 90) (constructprop 13 2) (setlocal 2) (getlocal 1) (getlocal 2)
                          (callproperty 15 1) (setlocal 3) (findpropstrict 1) (pushstring 21) (callpropvoid 1 1)
                          (findpropstrict 1) (getlocal 3) (getproperty 9) (callpropvoid 1 1) (findpropstrict 1)
                          (getlocal 3) (getproperty 10) (callpropvoid 1 1) (getlocal 1) (getlocal 1)
                          (callproperty 16 1) (setlocal 4) (findpropstrict 1) (pushstring 22) (callpropvoid 1 1)
                          (findpropstrict 1) (getlocal 4) (getproperty 9) (callpropvoid 1 1) (findpropstrict 1)
                          (getlocal 4) (getproperty 10) (callpropvoid 1 1) (findpropstrict 1) (getlocal 4)
                          (getproperty 18) (callpropvoid 1 1) (findpropstrict 1) (getlocal 4) (getproperty 19)
                          (callpropvoid 1 1) (getlocal 1) (getlocal_0) (callproperty 16 1) (setlocal 4)
                          (findpropstrict 1) (pushstring 23) (callpropvoid 1 1) (findpropstrict 1) (getlocal 4)
                          (getproperty 9) (callpropvoid 1 1) (findpropstrict 1) (getlocal 4) (getproperty 10)
                          (callpropvoid 1 1) (findpropstrict 1) (getlocal 4) (getproperty 18) (callpropvoid 1 1)
                          (findpropstrict 1) (getlocal 4) (getproperty 19) (callpropvoid 1 1) (getlocal 1)
                          (getlocal_0) (callproperty 17 1) (setlocal 4) (findpropstrict 1) (pushstring 24)
                          (callpropvoid 1 1) (findpropstrict 1) (getlocal 4) (getproperty 9) (callpropvoid 1 1)
                          (findpropstrict 1) (getlocal 4) (getproperty 10) (callpropvoid 1 1) (findpropstrict 1)
                          (getlocal 4) (getproperty 18) (callpropvoid 1 1) (findpropstrict 1) (getlocal 4)
                          (getproperty 19) (callpropvoid 1 1) (getlocal 1) (callproperty 16 0) (setlocal 4)
                          (findpropstrict 1) (pushstring 25) (callpropvoid 1 1) (findpropstrict 1) (getlocal 4)
                          (getproperty 9) (callpropvoid 1 1) (findpropstrict 1) (getlocal 4) (getproperty 10)
                          (callpropvoid 1 1) (findpropstrict 1) (getlocal 4) (getproperty 18) (callpropvoid 1 1)
                          (findpropstrict 1) (getlocal 4) (getproperty 19) (callpropvoid 1 1) (getlocal 1)
                          (callproperty 17 0) (setlocal 4) (findpropstrict 1) (pushstring 26) (callpropvoid 1 1)
                          (findpropstrict 1) (getlocal 4) (getproperty 9) (callpropvoid 1 1) (findpropstrict 1)
                          (getlocal 4) (getproperty 10) (callpropvoid 1 1) (findpropstrict 1) (getlocal 4)
                          (getproperty 18) (callpropvoid 1 1) (findpropstrict 1) (getlocal 4) (getproperty 19)
                          (callpropvoid 1 1)
                          (getlocal 1) (getproperty 4) (pushbyte 8) (pushshort 65280)
                          (pushbyte 100) (callpropvoid 27 3)
                          (getlocal 1) (getproperty 4) (pushbyte 10) (pushbyte 10)
                          (callpropvoid 28 2)
                          (getlocal 1) (getproperty 4) (pushbyte 50) (pushbyte 10)
                          (callpropvoid 29 2)
                          (getlocal 1) (getlocal 1) (callproperty 16 1) (setlocal 4)
                          (findpropstrict 1) (pushstring 30) (callpropvoid 1 1)
                          (findpropstrict 1) (getlocal 4) (getproperty 9) (callpropvoid 1 1)
                          (findpropstrict 1) (getlocal 4) (getproperty 10) (callpropvoid 1 1)
                          (findpropstrict 1) (getlocal 4) (getproperty 18) (callpropvoid 1 1)
                          (findpropstrict 1) (getlocal 4) (getproperty 19) (callpropvoid 1 1)
                          (getlocal 1) (getlocal 1) (callproperty 17 1) (setlocal 4)
                          (findpropstrict 1) (pushstring 31) (callpropvoid 1 1)
                          (findpropstrict 1) (getlocal 4) (getproperty 9) (callpropvoid 1 1)
                          (findpropstrict 1) (getlocal 4) (getproperty 10) (callpropvoid 1 1)
                          (findpropstrict 1) (getlocal 4) (getproperty 18) (callpropvoid 1 1)
                          (findpropstrict 1) (getlocal 4) (getproperty 19) (callpropvoid 1 1)
                          (returnvoid))))
      :classes (list '(:name 2 :super 3 :init 1))
      :scripts (list '(:init 0 :straits ((:class 2 0)))))
    :symbols '((0 "Main"))))
(defconstant +avm2-bounds-size+ (length *avm2-bounds-swf-bytes*))
(defparameter *avm2-bounds-swf*
  (make-array +avm2-bounds-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm2-bounds-swf-bytes*))

;; An AVM1 SWF with a placed sprite carrying clip actions for load,
;; enterFrame, unload and press. Frame 1 traces load, a pointer press
;; traces press, frame 2 traces enterFrame and frame 3 removes the clip
;; to trace unload.
(defparameter *avm1-clip-actions-swf-bytes*
  (let* ((load-act (isa.avm1:avm1-assemble
                     '((isa.avm1::action-push (:str "load"))
                       (isa.avm1::action-trace))))
         (enter-act (isa.avm1:avm1-assemble
                      '((isa.avm1::action-push (:str "enter"))
                        (isa.avm1::action-trace))))
         (unload-act (isa.avm1:avm1-assemble
                       '((isa.avm1::action-push (:str "unload"))
                         (isa.avm1::action-trace))))
         (press-act (isa.avm1:avm1-assemble
                      '((isa.avm1::action-push (:str "press"))
                        (isa.avm1::action-trace))))
         (mousedown-act (isa.avm1:avm1-assemble
                         '((isa.avm1::action-push (:str "mousedown"))
                           (isa.avm1::action-trace))))
         (keydown-act (isa.avm1:avm1-assemble
                       '((isa.avm1::action-push (:str "keydown"))
                         (isa.avm1::action-trace))))
         (init-act (isa.avm1:avm1-assemble
                     '((isa.avm1::action-push (:str "init"))
                       (isa.avm1::action-trace))))
         (keypress-act (isa.avm1:avm1-assemble
                         '((isa.avm1::action-push (:str "keypress A"))
                           (isa.avm1::action-trace))))
         (other-press-act (isa.avm1:avm1-assemble
                            '((isa.avm1::action-push (:str "keypress B"))
                              (isa.avm1::action-trace))))
         (data-act (isa.avm1:avm1-assemble
                     '((isa.avm1::action-push (:str "data"))
                       (isa.avm1::action-trace))))
         (rec-load (append (tsw-u32 1) (tsw-u32 (length load-act)) load-act))
         (rec-enter (append (tsw-u32 2) (tsw-u32 (length enter-act)) enter-act))
         (rec-unload (append (tsw-u32 4) (tsw-u32 (length unload-act)) unload-act))
         (rec-press (append (tsw-u32 #x400) (tsw-u32 (length press-act)) press-act))
         (rec-mousedown (append (tsw-u32 #x10) (tsw-u32 (length mousedown-act)) mousedown-act))
         (rec-keydown (append (tsw-u32 #x40) (tsw-u32 (length keydown-act)) keydown-act))
         (rec-init (append (tsw-u32 #x200) (tsw-u32 (length init-act)) init-act))
         (rec-keypress (append (tsw-u32 #x20000)
                               (tsw-u32 (+ 1 (length keypress-act)))
                               (list 65) keypress-act))
         (rec-otherpress (append (tsw-u32 #x20000)
                                 (tsw-u32 (+ 1 (length other-press-act)))
                                 (list 66) other-press-act))
         (rec-data (append (tsw-u32 #x100) (tsw-u32 (length data-act)) data-act))
         (clip-actions (append (tsw-u16 0) (tsw-u32 #x20757)
                               rec-load rec-enter rec-unload rec-press
                               rec-mousedown rec-keydown rec-init
                               rec-keypress rec-otherpress rec-data (tsw-u32 0)))
         (shape (tsw-tag 2 (append (tsw-u16 1) (tsw-rect 500 1500 500 1500)
                                   (list 1 0 255 0 0) (list 0) (list #x10)
                                   (tsw-shape-records))))
         (sprite (tsw-tag 39 (append (tsw-u16 2) (tsw-u16 1)
                                     (tsw-tag 26 (append (list 6 1 0 1 0)
                                                         (tsw-matrix-identity)))
                                     (tsw-tag 1 nil) (tsw-tag 0 nil))))
         (place (tsw-tag 26 (append (list 166 1 0 2 0)
                                    (tsw-matrix-translate 2000 1000)
                                    (loop for ch across "clip" collect (char-code ch))
                                    (list 0)
                                    clip-actions)))
         (load (tsw-tag 12
                 (isa.avm1:avm1-assemble
                   '((isa.avm1::action-push (:str "vars.txt") (:i32 1))
                     (isa.avm1::action-push (:str "_root"))
                     (isa.avm1::action-get-variable)
                     (isa.avm1::action-push (:str "clip"))
                     (isa.avm1::action-get-member)
                     (isa.avm1::action-push (:str "loadVariables"))
                     (isa.avm1::action-call-method)
                     (isa.avm1::action-pop)))))
         (remove (tsw-tag 12
                  (isa.avm1:avm1-assemble
                    '((isa.avm1::action-push (:i32 0))
                      (isa.avm1::action-push (:str "_root"))
                      (isa.avm1::action-get-variable)
                      (isa.avm1::action-push (:str "clip"))
                      (isa.avm1::action-get-member)
                      (isa.avm1::action-push (:str "removeMovieClip"))
                      (isa.avm1::action-call-method)
                      (isa.avm1::action-pop)))))
         (show (tsw-tag 1 nil))
         (end (tsw-tag 0 nil))
         (body (append (tsw-rect 0 6400 0 4800) (list 0 24) (tsw-u16 3)
                       shape sprite place load show show remove show end))
         (flen (+ 8 (length body))))
    (append (list 70 87 83 8) (tsw-u32 flen) body)))
(defconstant +avm1-clip-actions-size+ (length *avm1-clip-actions-swf-bytes*))
(defparameter *avm1-clip-actions-swf*
  (make-array +avm1-clip-actions-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm1-clip-actions-swf-bytes*))

;; An AVM1 SWF with a placed button-mode clip over a drop target clip.
;; Pressing starts a clamped center drag, release outside stops it, and
;; frame scripts trace the moved position and drop target path.
(defparameter *avm1-drag-swf-bytes*
  (let* ((shape (tsw-tag 2 (append (tsw-u16 1) (tsw-rect 500 1500 500 1500)
                                   (list 1 0 255 0 0) (list 0) (list #x10)
                                   (tsw-shape-records))))
         (sprite (tsw-tag 39 (append (tsw-u16 2) (tsw-u16 1)
                                     (tsw-tag 26 (append (list 6 1 0 1 0)
                                                         (tsw-matrix-identity)))
                                     (tsw-tag 1 nil) (tsw-tag 0 nil))))
         (place (lambda (depth name tx ty)
                  (tsw-tag 26 (append (list 38 depth 0 2 0)
                                      (tsw-matrix-full 65536 65536 tx ty 22 13)
                                      (loop for ch across name collect (char-code ch))
                                      (list 0)))))
         (pbtn (funcall place 1 "btn" 2000 1000))
         (pdrop (funcall place 2 "drop" 4000 1000))
         (act1 (tsw-tag 12
                 (isa.avm1:avm1-assemble
                   '(
                                    (isa.avm1::action-push (:str "_root"))
                                    (isa.avm1::action-get-variable)
                                    (isa.avm1::action-push (:str "btn"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-push (:str "onPress"))
                                    (isa.avm1::action-define-function "" () ((isa.avm1::action-push (:str "press")) (isa.avm1::action-trace) (isa.avm1::action-push (:i32 140)) (isa.avm1::action-push (:i32 200)) (isa.avm1::action-push (:i32 0)) (isa.avm1::action-push (:i32 0)) (isa.avm1::action-push (:bool t)) (isa.avm1::action-push (:i32 5)) (isa.avm1::action-push (:str "_root")) (isa.avm1::action-get-variable) (isa.avm1::action-push (:str "btn")) (isa.avm1::action-get-member) (isa.avm1::action-push (:str "startDrag")) (isa.avm1::action-call-method) (isa.avm1::action-pop) (isa.avm1::action-push :undef) (isa.avm1::action-return)))
                                    (isa.avm1::action-set-member)
                                    (isa.avm1::action-push (:str "_root"))
                                    (isa.avm1::action-get-variable)
                                    (isa.avm1::action-push (:str "btn"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-push (:str "onRelease"))
                                    (isa.avm1::action-define-function "" () ((isa.avm1::action-push (:str "release")) (isa.avm1::action-trace) (isa.avm1::action-push (:i32 0)) (isa.avm1::action-push (:str "_root")) (isa.avm1::action-get-variable) (isa.avm1::action-push (:str "btn")) (isa.avm1::action-get-member) (isa.avm1::action-push (:str "stopDrag")) (isa.avm1::action-call-method) (isa.avm1::action-pop) (isa.avm1::action-push :undef) (isa.avm1::action-return)))
                                    (isa.avm1::action-set-member)
                                    (isa.avm1::action-push (:str "_root"))
                                    (isa.avm1::action-get-variable)
                                    (isa.avm1::action-push (:str "btn"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-push (:str "onReleaseOutside"))
                                    (isa.avm1::action-define-function "" () ((isa.avm1::action-push (:str "outside")) (isa.avm1::action-trace) (isa.avm1::action-push (:i32 0)) (isa.avm1::action-push (:str "_root")) (isa.avm1::action-get-variable) (isa.avm1::action-push (:str "btn")) (isa.avm1::action-get-member) (isa.avm1::action-push (:str "stopDrag")) (isa.avm1::action-call-method) (isa.avm1::action-pop) (isa.avm1::action-push :undef) (isa.avm1::action-return)))
                                    (isa.avm1::action-set-member)))))
         (act2 (tsw-tag 12
                 (isa.avm1:avm1-assemble
                   '(
                                    (isa.avm1::action-push (:str "drag x"))
                                    (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:str "_root"))
                                    (isa.avm1::action-get-variable)
                                    (isa.avm1::action-push (:str "btn"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-push (:str "_x"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:str "drag y"))
                                    (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:str "_root"))
                                    (isa.avm1::action-get-variable)
                                    (isa.avm1::action-push (:str "btn"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-push (:str "_y"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:str "drag drop"))
                                    (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:str "_root"))
                                    (isa.avm1::action-get-variable)
                                    (isa.avm1::action-push (:str "btn"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-push (:str "_droptarget"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-trace)))))
         (act3 (tsw-tag 12
                 (isa.avm1:avm1-assemble
                   '(
                                    (isa.avm1::action-push (:str "after x"))
                                    (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:str "_root"))
                                    (isa.avm1::action-get-variable)
                                    (isa.avm1::action-push (:str "btn"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-push (:str "_x"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:str "after y"))
                                    (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:str "_root"))
                                    (isa.avm1::action-get-variable)
                                    (isa.avm1::action-push (:str "btn"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-push (:str "_y"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-trace)))))
         (show (tsw-tag 1 nil))
         (end (tsw-tag 0 nil))
         (body (append (tsw-rect 0 6400 0 4800) (list 0 24) (tsw-u16 3)
                       shape sprite pbtn pdrop act1 show act2 show act3 show end))
         (flen (+ 8 (length body))))
    (append (list 70 87 83 8) (tsw-u32 flen) body)))
(defconstant +avm1-drag-size+ (length *avm1-drag-swf-bytes*))
(defparameter *avm1-drag-swf*
  (make-array +avm1-drag-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm1-drag-swf-bytes*))

;; An AVM1 SWF with a placed sprite that receives clip pointer handlers:
;; press, release, release outside, roll over, roll out and drag over and out.
(defparameter *avm1-clip-event-swf-bytes*
  (let* ((shape (tsw-tag 2 (append (tsw-u16 1) (tsw-rect 500 1500 500 1500)
                                   (list 1 0 255 0 0) (list 0) (list #x10)
                                   (tsw-shape-records))))
         (sprite (tsw-tag 39 (append (tsw-u16 2) (tsw-u16 1)
                                     (tsw-tag 26 (append (list 6 1 0 1 0)
                                                         (tsw-matrix-identity)))
                                     (tsw-tag 1 nil) (tsw-tag 0 nil))))
         (place (tsw-tag 26 (append (list 38 1 0 2 0)
                                    (tsw-matrix-translate 2000 1000)
                                    (loop for ch across "btn" collect (char-code ch))
                                    (list 0))))
         (act (tsw-tag 12
                (isa.avm1:avm1-assemble
                  '(
                                    (isa.avm1::action-push (:str "_root"))
                                    (isa.avm1::action-get-variable)
                                    (isa.avm1::action-push (:str "btn"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-push (:str "onPress"))
                                    (isa.avm1::action-define-function "" () ((isa.avm1::action-push (:str "press")) (isa.avm1::action-trace) (isa.avm1::action-push :undef) (isa.avm1::action-return)))
                                    (isa.avm1::action-set-member)
                                    (isa.avm1::action-push (:str "_root"))
                                    (isa.avm1::action-get-variable)
                                    (isa.avm1::action-push (:str "btn"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-push (:str "onRelease"))
                                    (isa.avm1::action-define-function "" () ((isa.avm1::action-push (:str "release")) (isa.avm1::action-trace) (isa.avm1::action-push :undef) (isa.avm1::action-return)))
                                    (isa.avm1::action-set-member)
                                    (isa.avm1::action-push (:str "_root"))
                                    (isa.avm1::action-get-variable)
                                    (isa.avm1::action-push (:str "btn"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-push (:str "onReleaseOutside"))
                                    (isa.avm1::action-define-function "" () ((isa.avm1::action-push (:str "outside")) (isa.avm1::action-trace) (isa.avm1::action-push :undef) (isa.avm1::action-return)))
                                    (isa.avm1::action-set-member)
                                    (isa.avm1::action-push (:str "_root"))
                                    (isa.avm1::action-get-variable)
                                    (isa.avm1::action-push (:str "btn"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-push (:str "onRollOver"))
                                    (isa.avm1::action-define-function "" () ((isa.avm1::action-push (:str "over")) (isa.avm1::action-trace) (isa.avm1::action-push :undef) (isa.avm1::action-return)))
                                    (isa.avm1::action-set-member)
                                    (isa.avm1::action-push (:str "_root"))
                                    (isa.avm1::action-get-variable)
                                    (isa.avm1::action-push (:str "btn"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-push (:str "onRollOut"))
                                    (isa.avm1::action-define-function "" () ((isa.avm1::action-push (:str "out")) (isa.avm1::action-trace) (isa.avm1::action-push :undef) (isa.avm1::action-return)))
                                    (isa.avm1::action-set-member)
                                    (isa.avm1::action-push (:str "_root"))
                                    (isa.avm1::action-get-variable)
                                    (isa.avm1::action-push (:str "btn"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-push (:str "onDragOver"))
                                    (isa.avm1::action-define-function "" () ((isa.avm1::action-push (:str "dragover")) (isa.avm1::action-trace) (isa.avm1::action-push :undef) (isa.avm1::action-return)))
                                    (isa.avm1::action-set-member)
                                    (isa.avm1::action-push (:str "_root"))
                                    (isa.avm1::action-get-variable)
                                    (isa.avm1::action-push (:str "btn"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-push (:str "onDragOut"))
                                    (isa.avm1::action-define-function "" () ((isa.avm1::action-push (:str "dragout")) (isa.avm1::action-trace) (isa.avm1::action-push :undef) (isa.avm1::action-return)))
                                    (isa.avm1::action-set-member)))))
         (show (tsw-tag 1 nil))
         (end (tsw-tag 0 nil))
         (body (append (tsw-rect 0 6400 0 4800) (list 0 24) (tsw-u16 1)
                       shape sprite place act show end))
         (flen (+ 8 (length body))))
    (append (list 70 87 83 8) (tsw-u32 flen) body)))
(defconstant +avm1-clip-event-size+ (length *avm1-clip-event-swf-bytes*))
(defparameter *avm1-clip-event-swf*
  (make-array +avm1-clip-event-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm1-clip-event-swf-bytes*))

;; An AVM1 SWF that publishes Mouse, mirrors _xmouse and _ymouse on
;; MovieClips and calls Mouse listeners on pointer move, down and up.
(defparameter *avm1-mouse-swf-bytes*
  (let* ((shape (tsw-tag 2 (append (tsw-u16 1) (tsw-rect 500 1500 500 1500)
                                   (list 1 0 255 0 0) (list 0) (list #x10)
                                   (tsw-shape-records))))
         (sprite (tsw-tag 39 (append (tsw-u16 2) (tsw-u16 1)
                                     (tsw-tag 26 (append (list 6 1 0 1 0)
                                                         (tsw-matrix-identity)))
                                     (tsw-tag 1 nil) (tsw-tag 0 nil))))
         (place (tsw-tag 26 (append (list 38 1 0 2 0)
                                    (tsw-matrix-full 131072 131072 2000 1000
                                                     22 12)
                                    (loop for ch across "mc" collect (char-code ch))
                                    (list 0))))
         (act1 (tsw-tag 12
                 (isa.avm1:avm1-assemble
                   '(
                                    (isa.avm1::action-push (:str "root x"))
                                    (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:str "_root"))
                                    (isa.avm1::action-get-variable)
                                    (isa.avm1::action-push (:str "_xmouse"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:str "root y"))
                                    (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:str "_root"))
                                    (isa.avm1::action-get-variable)
                                    (isa.avm1::action-push (:str "_ymouse"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:str "mc x"))
                                    (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:str "_root"))
                                    (isa.avm1::action-get-variable)
                                    (isa.avm1::action-push (:str "mc"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-push (:str "_xmouse"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:str "mc y"))
                                    (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:str "_root"))
                                    (isa.avm1::action-get-variable)
                                    (isa.avm1::action-push (:str "mc"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-push (:str "_ymouse"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:str "_root"))
                                    (isa.avm1::action-get-variable)
                                    (isa.avm1::action-push (:str "mc"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-push (:str "onMouseMove"))
                                    (isa.avm1::action-define-function "" () ((isa.avm1::action-push (:str "mm")) (isa.avm1::action-trace) (isa.avm1::action-push (:str "_xmouse")) (isa.avm1::action-get-variable) (isa.avm1::action-trace) (isa.avm1::action-push (:str "_ymouse")) (isa.avm1::action-get-variable) (isa.avm1::action-trace) (isa.avm1::action-push :undef) (isa.avm1::action-return)))
                                    (isa.avm1::action-set-member)
                                    (isa.avm1::action-push (:str "_root"))
                                    (isa.avm1::action-get-variable)
                                    (isa.avm1::action-push (:str "mc"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-push (:str "onMouseDown"))
                                    (isa.avm1::action-define-function "" () ((isa.avm1::action-push (:str "md")) (isa.avm1::action-trace) (isa.avm1::action-push (:str "_xmouse")) (isa.avm1::action-get-variable) (isa.avm1::action-trace) (isa.avm1::action-push (:str "_ymouse")) (isa.avm1::action-get-variable) (isa.avm1::action-trace) (isa.avm1::action-push :undef) (isa.avm1::action-return)))
                                    (isa.avm1::action-set-member)
                                    (isa.avm1::action-push (:str "_root"))
                                    (isa.avm1::action-get-variable)
                                    (isa.avm1::action-push (:str "mc"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-push (:str "onMouseUp"))
                                    (isa.avm1::action-define-function "" () ((isa.avm1::action-push (:str "mu")) (isa.avm1::action-trace) (isa.avm1::action-push (:str "_xmouse")) (isa.avm1::action-get-variable) (isa.avm1::action-trace) (isa.avm1::action-push (:str "_ymouse")) (isa.avm1::action-get-variable) (isa.avm1::action-trace) (isa.avm1::action-push :undef) (isa.avm1::action-return)))
                                    (isa.avm1::action-set-member)
                                    (isa.avm1::action-push (:str "added"))
                                    (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:str "_root"))
                                    (isa.avm1::action-get-variable)
                                    (isa.avm1::action-push (:str "mc"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-push (:i32 1))
                                    (isa.avm1::action-push (:str "Mouse"))
                                    (isa.avm1::action-get-variable)
                                    (isa.avm1::action-push (:str "addListener"))
                                    (isa.avm1::action-call-method)
                                    (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:i32 0))
                                    (isa.avm1::action-push (:str "Mouse"))
                                    (isa.avm1::action-get-variable)
                                    (isa.avm1::action-push (:str "hide"))
                                    (isa.avm1::action-call-method)
                                    (isa.avm1::action-pop)))))
         (act2 (tsw-tag 12
                 (isa.avm1:avm1-assemble
                   '(
                                    (isa.avm1::action-push (:str "removed"))
                                    (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:str "_root"))
                                    (isa.avm1::action-get-variable)
                                    (isa.avm1::action-push (:str "mc"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-push (:i32 1))
                                    (isa.avm1::action-push (:str "Mouse"))
                                    (isa.avm1::action-get-variable)
                                    (isa.avm1::action-push (:str "removeListener"))
                                    (isa.avm1::action-call-method)
                                    (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:i32 0))
                                    (isa.avm1::action-push (:str "Mouse"))
                                    (isa.avm1::action-get-variable)
                                    (isa.avm1::action-push (:str "show"))
                                    (isa.avm1::action-call-method)
                                    (isa.avm1::action-pop)))))
         (show (tsw-tag 1 nil))
         (end (tsw-tag 0 nil))
         (body (append (tsw-rect 0 6400 0 4800) (list 0 24) (tsw-u16 2)
                       shape sprite place act1 show act2 show end))
         (flen (+ 8 (length body))))
    (append (list 70 87 83 8) (tsw-u32 flen) body)))
(defconstant +avm1-mouse-size+ (length *avm1-mouse-swf-bytes*))
(defparameter *avm1-mouse-swf*
  (make-array +avm1-mouse-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm1-mouse-swf-bytes*))

;; An AVM1 SWF that places three sprites from one 50 x 50 red square:
;; mc at (100, 50), scaled by two at (100, 50) and far at (200, 50).
;; The root action traces point, bounds, optional flag and object hitTest
;; calls, then hides mc and checks that geometry hit testing continues.
(defparameter *avm1-hit-swf-bytes*
  (let* ((shape (tsw-tag 2 (append (tsw-u16 1) (tsw-rect 500 1500 500 1500)
                                   (list 1 0 255 0 0) (list 0) (list #x10)
                                   (tsw-shape-records))))
         (sprite (tsw-tag 39 (append (tsw-u16 2) (tsw-u16 1)
                                     (tsw-tag 26 (append (list 6 1 0 1 0)
                                                         (tsw-matrix-identity)))
                                     (tsw-tag 1 nil) (tsw-tag 0 nil))))
         (place (lambda (depth name tx ty a sb tb)
                  (tsw-tag 26 (append (list 38 depth 0 2 0)
                                      (tsw-matrix-full a a tx ty sb tb)
                                      (loop for ch across name collect (char-code ch))
                                      (list 0)))))
         (pmc (funcall place 1 "mc" 2000 1000 65536 22 12))
         (pfar (funcall place 2 "far" 4000 1000 65536 22 13))
         (pscaled (funcall place 3 "scaled" 2000 1000 131072 22 12))
         (act (tsw-tag 12
                (isa.avm1:avm1-assemble
                  '(
                                    (isa.avm1::action-push (:str "mc point"))
                                    (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:i32 1))
                                    (isa.avm1::action-push (:i32 100))
                                    (isa.avm1::action-push (:i32 150))
                                    (isa.avm1::action-push (:i32 3))
                                    (isa.avm1::action-push (:str "_root"))
                                    (isa.avm1::action-get-variable)
                                    (isa.avm1::action-push (:str "mc"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-push (:str "hitTest"))
                                    (isa.avm1::action-call-method)
                                    (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:str "mc bounds"))
                                    (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:i32 0))
                                    (isa.avm1::action-push (:i32 100))
                                    (isa.avm1::action-push (:i32 150))
                                    (isa.avm1::action-push (:i32 3))
                                    (isa.avm1::action-push (:str "_root"))
                                    (isa.avm1::action-get-variable)
                                    (isa.avm1::action-push (:str "mc"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-push (:str "hitTest"))
                                    (isa.avm1::action-call-method)
                                    (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:str "mc noflag"))
                                    (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:i32 100))
                                    (isa.avm1::action-push (:i32 150))
                                    (isa.avm1::action-push (:i32 2))
                                    (isa.avm1::action-push (:str "_root"))
                                    (isa.avm1::action-get-variable)
                                    (isa.avm1::action-push (:str "mc"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-push (:str "hitTest"))
                                    (isa.avm1::action-call-method)
                                    (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:str "mc left"))
                                    (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:i32 1))
                                    (isa.avm1::action-push (:i32 100))
                                    (isa.avm1::action-push (:i32 120))
                                    (isa.avm1::action-push (:i32 3))
                                    (isa.avm1::action-push (:str "_root"))
                                    (isa.avm1::action-get-variable)
                                    (isa.avm1::action-push (:str "mc"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-push (:str "hitTest"))
                                    (isa.avm1::action-call-method)
                                    (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:str "mc right"))
                                    (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:i32 1))
                                    (isa.avm1::action-push (:i32 110))
                                    (isa.avm1::action-push (:i32 180))
                                    (isa.avm1::action-push (:i32 3))
                                    (isa.avm1::action-push (:str "_root"))
                                    (isa.avm1::action-get-variable)
                                    (isa.avm1::action-push (:str "mc"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-push (:str "hitTest"))
                                    (isa.avm1::action-call-method)
                                    (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:str "mc origin"))
                                    (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:i32 0))
                                    (isa.avm1::action-push (:i32 0))
                                    (isa.avm1::action-push (:i32 0))
                                    (isa.avm1::action-push (:i32 3))
                                    (isa.avm1::action-push (:str "_root"))
                                    (isa.avm1::action-get-variable)
                                    (isa.avm1::action-push (:str "mc"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-push (:str "hitTest"))
                                    (isa.avm1::action-call-method)
                                    (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:str "scaled point"))
                                    (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:i32 1))
                                    (isa.avm1::action-push (:i32 150))
                                    (isa.avm1::action-push (:i32 200))
                                    (isa.avm1::action-push (:i32 3))
                                    (isa.avm1::action-push (:str "_root"))
                                    (isa.avm1::action-get-variable)
                                    (isa.avm1::action-push (:str "scaled"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-push (:str "hitTest"))
                                    (isa.avm1::action-call-method)
                                    (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:str "scaled outside"))
                                    (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:i32 1))
                                    (isa.avm1::action-push (:i32 150))
                                    (isa.avm1::action-push (:i32 140))
                                    (isa.avm1::action-push (:i32 3))
                                    (isa.avm1::action-push (:str "_root"))
                                    (isa.avm1::action-get-variable)
                                    (isa.avm1::action-push (:str "scaled"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-push (:str "hitTest"))
                                    (isa.avm1::action-call-method)
                                    (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:str "mc scaled"))
                                    (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:str "_root"))
                                    (isa.avm1::action-get-variable)
                                    (isa.avm1::action-push (:str "scaled"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-push (:i32 1))
                                    (isa.avm1::action-push (:str "_root"))
                                    (isa.avm1::action-get-variable)
                                    (isa.avm1::action-push (:str "mc"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-push (:str "hitTest"))
                                    (isa.avm1::action-call-method)
                                    (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:str "mc far"))
                                    (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:str "_root"))
                                    (isa.avm1::action-get-variable)
                                    (isa.avm1::action-push (:str "far"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-push (:i32 1))
                                    (isa.avm1::action-push (:str "_root"))
                                    (isa.avm1::action-get-variable)
                                    (isa.avm1::action-push (:str "mc"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-push (:str "hitTest"))
                                    (isa.avm1::action-call-method)
                                    (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:str "mc self"))
                                    (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:str "_root"))
                                    (isa.avm1::action-get-variable)
                                    (isa.avm1::action-push (:str "mc"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-push (:i32 1))
                                    (isa.avm1::action-push (:str "_root"))
                                    (isa.avm1::action-get-variable)
                                    (isa.avm1::action-push (:str "mc"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-push (:str "hitTest"))
                                    (isa.avm1::action-call-method)
                                    (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:str "root point"))
                                    (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:i32 1))
                                    (isa.avm1::action-push (:i32 100))
                                    (isa.avm1::action-push (:i32 150))
                                    (isa.avm1::action-push (:i32 3))
                                    (isa.avm1::action-push (:str "_root"))
                                    (isa.avm1::action-get-variable)
                                    (isa.avm1::action-push (:str "hitTest"))
                                    (isa.avm1::action-call-method)
                                    (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:str "_root"))
                                    (isa.avm1::action-get-variable)
                                    (isa.avm1::action-push (:str "mc"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-push (:str "_visible") (:i32 0))
                                    (isa.avm1::action-set-member)
                                    (isa.avm1::action-push (:str "mc hidden"))
                                    (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:i32 1))
                                    (isa.avm1::action-push (:i32 100))
                                    (isa.avm1::action-push (:i32 150))
                                    (isa.avm1::action-push (:i32 3))
                                    (isa.avm1::action-push (:str "_root"))
                                    (isa.avm1::action-get-variable)
                                    (isa.avm1::action-push (:str "mc"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-push (:str "hitTest"))
                                    (isa.avm1::action-call-method)
                                    (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:str "_root"))
                                    (isa.avm1::action-get-variable)
                                    (isa.avm1::action-push (:str "mc"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-push (:str "_visible") (:i32 1))
                                    (isa.avm1::action-set-member)
                                    (isa.avm1::action-push (:str "mc shown"))
                                    (isa.avm1::action-trace)
                                    (isa.avm1::action-push (:i32 1))
                                    (isa.avm1::action-push (:i32 100))
                                    (isa.avm1::action-push (:i32 150))
                                    (isa.avm1::action-push (:i32 3))
                                    (isa.avm1::action-push (:str "_root"))
                                    (isa.avm1::action-get-variable)
                                    (isa.avm1::action-push (:str "mc"))
                                    (isa.avm1::action-get-member)
                                    (isa.avm1::action-push (:str "hitTest"))
                                    (isa.avm1::action-call-method)
                                    (isa.avm1::action-trace)))))
         (show (tsw-tag 1 nil))
         (end (tsw-tag 0 nil))
         (body (append (tsw-rect 0 6400 0 4800) (list 0 24) (tsw-u16 2)
                       shape sprite pmc pfar pscaled show act show end))
         (flen (+ 8 (length body))))
    (append (list 70 87 83 8) (tsw-u32 flen) body)))
(defconstant +avm1-hit-size+ (length *avm1-hit-swf-bytes*))
(defparameter *avm1-hit-swf*
  (make-array +avm1-hit-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm1-hit-swf-bytes*))

;; An AVM1 SWF whose root places a sprite with a 50 x 50 pixel red square at
;; scale 2 and position (100, 50).  The frame action traces the placed clip's
;; initial transform properties.
(defparameter *avm1-place-sync-swf-bytes*
  (let* ((shape (tsw-tag 2 (append (tsw-u16 1) (tsw-rect 500 1500 500 1500)
                                   (list 1 0 255 0 0) (list 0) (list #x10)
                                   (tsw-shape-records))))
         (sprite (tsw-tag 39 (append (tsw-u16 2) (tsw-u16 1)
                                     (tsw-tag 26 (append (list 6 1 0 1 0)
                                                         (tsw-matrix-identity)))
                                     (tsw-tag 1 nil) (tsw-tag 0 nil))))
         (place (tsw-tag 26 (append (list 38 1 0 2 0)
                                    (tsw-matrix-full 131072 131072 2000 1000
                                                     22 12)
                                    (loop for ch across "mc" collect (char-code ch))
                                    (list 0))))
         (act (tsw-tag 12
                (isa.avm1:avm1-assemble
                  '((isa.avm1::action-push (:str "place x"))
                    (isa.avm1::action-trace)
                    (isa.avm1::action-push (:str "_root"))
                    (isa.avm1::action-get-variable)
                    (isa.avm1::action-push (:str "mc"))
                    (isa.avm1::action-get-member)
                    (isa.avm1::action-push (:str "_x"))
                    (isa.avm1::action-get-member)
                    (isa.avm1::action-trace)
                    (isa.avm1::action-push (:str "place y"))
                    (isa.avm1::action-trace)
                    (isa.avm1::action-push (:str "_root"))
                    (isa.avm1::action-get-variable)
                    (isa.avm1::action-push (:str "mc"))
                    (isa.avm1::action-get-member)
                    (isa.avm1::action-push (:str "_y"))
                    (isa.avm1::action-get-member)
                    (isa.avm1::action-trace)
                    (isa.avm1::action-push (:str "place xscale"))
                    (isa.avm1::action-trace)
                    (isa.avm1::action-push (:str "_root"))
                    (isa.avm1::action-get-variable)
                    (isa.avm1::action-push (:str "mc"))
                    (isa.avm1::action-get-member)
                    (isa.avm1::action-push (:str "_xscale"))
                    (isa.avm1::action-get-member)
                    (isa.avm1::action-trace)
                    (isa.avm1::action-push (:str "place yscale"))
                    (isa.avm1::action-trace)
                    (isa.avm1::action-push (:str "_root"))
                    (isa.avm1::action-get-variable)
                    (isa.avm1::action-push (:str "mc"))
                    (isa.avm1::action-get-member)
                    (isa.avm1::action-push (:str "_yscale"))
                    (isa.avm1::action-get-member)
                    (isa.avm1::action-trace)
                    (isa.avm1::action-push (:str "place rotation"))
                    (isa.avm1::action-trace)
                    (isa.avm1::action-push (:str "_root"))
                    (isa.avm1::action-get-variable)
                    (isa.avm1::action-push (:str "mc"))
                    (isa.avm1::action-get-member)
                    (isa.avm1::action-push (:str "_rotation"))
                    (isa.avm1::action-get-member)
                    (isa.avm1::action-trace)
                    (isa.avm1::action-push (:str "place alpha"))
                    (isa.avm1::action-trace)
                    (isa.avm1::action-push (:str "_root"))
                    (isa.avm1::action-get-variable)
                    (isa.avm1::action-push (:str "mc"))
                    (isa.avm1::action-get-member)
                    (isa.avm1::action-push (:str "_alpha"))
                    (isa.avm1::action-get-member)
                    (isa.avm1::action-trace)))))
         (show (tsw-tag 1 nil))
         (end (tsw-tag 0 nil))
         (body (append (tsw-rect 0 6400 0 4800) (list 0 24) (tsw-u16 1)
                       shape sprite place act show end))
         (flen (+ 8 (length body))))
    (append (list 70 87 83 8) (tsw-u32 flen) body)))
(defconstant +avm1-place-sync-size+ (length *avm1-place-sync-swf-bytes*))
(defparameter *avm1-place-sync-swf*
  (make-array +avm1-place-sync-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm1-place-sync-swf-bytes*))

;; A closure defined while the root scope is active reads the defining
;; scope before a stale global of the same name.  Its callback runs on an
;; empty child clip, so the executing clip scope differs from the defining
;; scope at call time.
(defparameter *avm1-closure-swf-bytes*
  (let* ((act1 (tsw-tag 12
                 (isa.avm1:avm1-assemble
                   '((isa.avm1::action-push (:str "captured") (:str "root-value"))
                     (isa.avm1::action-set-variable)
                     (isa.avm1::action-push (:str "_global"))
                     (isa.avm1::action-get-variable)
                     (isa.avm1::action-push (:str "captured") (:str "global-value"))
                     (isa.avm1::action-set-member)
                     (isa.avm1::action-push (:i32 1) (:str "mco") (:i32 2)
                                            (:str "_root"))
                     (isa.avm1::action-get-variable)
                     (isa.avm1::action-push (:str "createEmptyMovieClip"))
                     (isa.avm1::action-call-method)
                     (isa.avm1::action-store-register 1)
                     (isa.avm1::action-pop)
                     (isa.avm1::action-push (:reg 1) (:str "fn"))
                     (isa.avm1::action-define-function ""
                       ()
                       ((isa.avm1::action-push (:str "captured"))
                        (isa.avm1::action-get-variable)
                        (isa.avm1::action-trace)
                        (isa.avm1::action-push :undef)
                        (isa.avm1::action-return)))
                     (isa.avm1::action-set-member)
                     (isa.avm1::action-push (:reg 1) (:str "onEnterFrame"))
                     (isa.avm1::action-define-function ""
                       ()
                       ((isa.avm1::action-push (:i32 0) (:str "this"))
                        (isa.avm1::action-get-variable)
                        (isa.avm1::action-push (:str "fn"))
                        (isa.avm1::action-call-method)
                        (isa.avm1::action-pop)
                        (isa.avm1::action-push :undef)
                        (isa.avm1::action-return)))
                     (isa.avm1::action-set-member)
                     (isa.avm1::action-stop)))))
         (show (tsw-tag 1 nil))
         (body (append (tsw-rect 0 1280 0 1280) (list 0 24) (tsw-u16 1)
                       act1 show (tsw-tag 0 nil)))
         (flen (+ 8 (length body))))
    (append (list 70 87 83 8) (tsw-u32 flen) body)))
(defconstant +avm1-closure-size+ (length *avm1-closure-swf-bytes*))
(defparameter *avm1-closure-swf*
  (make-array +avm1-closure-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm1-closure-swf-bytes*))

;; An AVM1 SWF whose frame action traces the loaded and total byte counts.
(defparameter *avm1-bytes-swf-bytes*
  (let* ((bg (tsw-tag 9 (list 255 255 255)))
         (act (tsw-tag 12
                (isa.avm1:avm1-assemble
                  '((isa.avm1::action-push (:i32 0) (:str "_root"))
                    (isa.avm1::action-get-variable)
                    (isa.avm1::action-push (:str "getBytesLoaded"))
                    (isa.avm1::action-call-method)
                    (isa.avm1::action-trace)
                    (isa.avm1::action-push (:i32 0) (:str "_root"))
                    (isa.avm1::action-get-variable)
                    (isa.avm1::action-push (:str "getBytesTotal"))
                    (isa.avm1::action-call-method)
                    (isa.avm1::action-trace)))))
         (show (tsw-tag 1 nil))
         (end (tsw-tag 0 nil))
         (tags (append bg act show end))
         (body (append (tsw-rect 0 1280 0 1280) (list 0 24) (tsw-u16 1) tags))
         (flen (+ 8 (length body))))
    (append (list 70 87 83 8) (tsw-u32 flen) body)))
(defconstant +avm1-bytes-size+ (length *avm1-bytes-swf-bytes*))
(defparameter *avm1-bytes-swf*
  (make-array +avm1-bytes-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm1-bytes-swf-bytes*))

;; An AVM1 SWF whose frame action creates a TextField at (10, 10) and sets
;; its text to HELLO in red.
(defparameter *avm1-text-swf-bytes*
  (let* ((act (tsw-tag 12
                 (isa.avm1:avm1-assemble
                   '((isa.avm1::action-push (:i32 20) (:i32 80) (:i32 10) (:i32 10)
                                            (:i32 1) (:str "tf") (:i32 6) (:str "_root"))
                     (isa.avm1::action-get-variable)
                     (isa.avm1::action-push (:str "createTextField"))
                     (isa.avm1::action-call-method)
                     (isa.avm1::action-pop)
                     ;; _root.tf.text = "HELLO"
                     (isa.avm1::action-push (:str "_root"))
                     (isa.avm1::action-get-variable)
                     (isa.avm1::action-push (:str "tf"))
                     (isa.avm1::action-get-member)
                     (isa.avm1::action-push (:str "text") (:str "HELLO"))
                     (isa.avm1::action-set-member)
                     ;; _root.tf.textColor = 0xFF0000
                     (isa.avm1::action-push (:str "_root"))
                     (isa.avm1::action-get-variable)
                     (isa.avm1::action-push (:str "tf"))
                     (isa.avm1::action-get-member)
                     (isa.avm1::action-push (:str "textColor") (:i32 16711680))
                     (isa.avm1::action-set-member)
                     ;; _root.tf.variable = "_root.msg"
                     (isa.avm1::action-push (:str "_root"))
                     (isa.avm1::action-get-variable)
                     (isa.avm1::action-push (:str "tf"))
                     (isa.avm1::action-get-member)
                     (isa.avm1::action-push (:str "variable") (:str "_root.msg"))
                     (isa.avm1::action-set-member)
                     ;; _root.msg = "A"
                     (isa.avm1::action-push (:str "_root"))
                     (isa.avm1::action-get-variable)
                     (isa.avm1::action-push (:str "msg") (:str "A"))
                     (isa.avm1::action-set-member)
                     (isa.avm1::action-end)))))
         (bg (tsw-tag 9 (list 0 0 0)))
         (tags (append bg act (tsw-tag 1 nil) (tsw-tag 0 nil)))
         (body (append (tsw-rect 0 1280 0 1280) (tsw-u16 (ash 24 8)) (tsw-u16 1) tags))
         (flen (+ 8 (length body))))
    (append (list 70 87 83 8) (tsw-u32 flen) body)))
(defconstant +avm1-text-size+ (length *avm1-text-swf-bytes*))
(defparameter *avm1-text-swf*
  (make-array +avm1-text-size+ :element-type '(unsigned-byte 8) :initial-contents *avm1-text-swf-bytes*))

;; An AVM1 SWF with an exported 5512 Hz mono 16-bit sound that a Sound object
;; attaches, starts, sets volume and pan and queries.
(defparameter *avm1-snd-swf-bytes*
  (let* ((snd (tsw-tag 14 (append (tsw-u16 7) (list #x02) (tsw-u32 5512)
                                  (loop for i from 0 below 5512
                                        append (tsw-u16 (if (= (logand i 1) 0)
                                                            1000 -1000))))))
         (exp (tsw-tag 56 (append (tsw-u16 1) (tsw-u16 7)
                                  (loop for ch across "shot" collect (char-code ch))
                                  (list 0))))
         (act (tsw-tag 12
                       (isa.avm1:avm1-assemble
                         '((isa.avm1::action-push (:i32 0) (:str "Sound"))
                           (isa.avm1::action-new-object)
                           (isa.avm1::action-store-register 1)
                           (isa.avm1::action-pop)
                           ;; attachSound("shot")
                           (isa.avm1::action-push (:str "shot") (:i32 1) (:reg 1)
                                                  (:str "attachSound"))
                           (isa.avm1::action-call-method)
                           (isa.avm1::action-pop)
                           ;; start()
                           (isa.avm1::action-push (:i32 0) (:reg 1) (:str "start"))
                           (isa.avm1::action-call-method)
                           (isa.avm1::action-pop)
                           ;; setVolume(50) and trace(getVolume())
                           (isa.avm1::action-push (:i32 50) (:i32 1) (:reg 1)
                                                  (:str "setVolume"))
                           (isa.avm1::action-call-method)
                           (isa.avm1::action-pop)
                           (isa.avm1::action-push (:i32 0) (:reg 1) (:str "getVolume"))
                           (isa.avm1::action-call-method)
                           (isa.avm1::action-trace)
                           ;; setPan(-100) and trace(getPan())
                           (isa.avm1::action-push (:i32 -100) (:i32 1) (:reg 1)
                                                  (:str "setPan"))
                           (isa.avm1::action-call-method)
                           (isa.avm1::action-pop)
                           (isa.avm1::action-push (:i32 0) (:reg 1) (:str "getPan"))
                           (isa.avm1::action-call-method)
                           (isa.avm1::action-trace)
                           ;; stop() then start() reuses the first channel
                           (isa.avm1::action-push (:i32 0) (:reg 1) (:str "stop"))
                           (isa.avm1::action-call-method)
                           (isa.avm1::action-pop)
                           (isa.avm1::action-push (:i32 0) (:reg 1) (:str "start"))
                           (isa.avm1::action-call-method)
                           (isa.avm1::action-pop)
                           (isa.avm1::action-end)))))
         (show (tsw-tag 1 nil))
         (end (tsw-tag 0 nil))
         (body (append (tsw-rect 0 1280 0 1280) (list 0 24) (tsw-u16 1)
                       exp snd act show end))
         (flen (+ 8 (length body))))
    (append (list 70 87 83 8) (tsw-u32 flen) body)))
(defconstant +avm1-snd-size+ (length *avm1-snd-swf-bytes*))
(defparameter *avm1-snd-swf*
  (make-array +avm1-snd-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm1-snd-swf-bytes*))

;; An AVM1 SWF with a 44100 Hz 10 ms exported DefineSound.  Frame 1 attaches
;; it to a Sound, sets onSoundComplete, starts at 5 ms with two loops and
;; traces duration and position.  Frame 2 stops the timeline and traces the
;; position after mixing 100 output frames.
(defparameter *avm1-snd2-swf-bytes*
  (let* ((snd (tsw-tag 14 (append (tsw-u16 7) (list #x0E) (tsw-u32 441)
                                  (loop repeat 441 append (tsw-u16 1000)))))
         (exp (tsw-tag 56 (append (tsw-u16 1) (tsw-u16 7)
                                  (loop for ch across "tick" collect (char-code ch))
                                  (list 0))))
         (act1 (tsw-tag 12
                 (isa.avm1:avm1-assemble
                   '((isa.avm1::action-push (:i32 0) (:str "Sound"))
                     (isa.avm1::action-new-object)
                     (isa.avm1::action-store-register 1)
                     (isa.avm1::action-pop)
                     (isa.avm1::action-push (:str "tick") (:i32 1) (:reg 1)
                                            (:str "attachSound"))
                     (isa.avm1::action-call-method)
                     (isa.avm1::action-pop)
                     ;; trace(snd.duration)
                     (isa.avm1::action-push (:reg 1) (:str "duration"))
                     (isa.avm1::action-get-member)
                     (isa.avm1::action-trace)
                     ;; snd.onSoundComplete = function () { trace("complete"); }
                     (isa.avm1::action-push (:reg 1) (:str "onSoundComplete"))
                     (isa.avm1::action-define-function "" ()
                       ((isa.avm1::action-push (:str "complete"))
                        (isa.avm1::action-trace)
                        (isa.avm1::action-push :undef)
                        (isa.avm1::action-return)))
                     (isa.avm1::action-set-member)
                     ;; snd.start(0.005, 2)
                     (isa.avm1::action-push (:i32 2) (:f64 0.005d0) (:i32 2)
                                            (:reg 1) (:str "start"))
                     (isa.avm1::action-call-method)
                     (isa.avm1::action-pop)
                     ;; trace(snd.position)
                     (isa.avm1::action-push (:reg 1) (:str "position"))
                     (isa.avm1::action-get-member)
                     (isa.avm1::action-trace)))))
         (act2 (tsw-tag 12
                 (isa.avm1:avm1-assemble
                   '((isa.avm1::action-push (:i32 0) (:str "this"))
                     (isa.avm1::action-get-variable)
                     (isa.avm1::action-push (:str "stop"))
                     (isa.avm1::action-call-method)
                     (isa.avm1::action-pop)
                     (isa.avm1::action-push (:reg 1) (:str "position"))
                     (isa.avm1::action-get-member)
                     (isa.avm1::action-trace)
                     (isa.avm1::action-push (:str "frame2"))
                     (isa.avm1::action-trace)))))
         (show (tsw-tag 1 nil))
         (end (tsw-tag 0 nil))
         (body (append (tsw-rect 0 1280 0 1280) (list 0 24) (tsw-u16 2)
                       exp snd act1 show act2 show end))
         (flen (+ 8 (length body))))
    (append (list 70 87 83 8) (tsw-u32 flen) body)))
(defconstant +avm1-snd2-size+ (length *avm1-snd2-swf-bytes*))
(defparameter *avm1-snd2-swf*
  (make-array +avm1-snd2-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm1-snd2-swf-bytes*))

;; An AVM2 Sound subclass mapped to a 5512 Hz mono 16-bit DefineSound by
;; SymbolClass.  Strings are 1-based: 1 Sound, 2 MySound, 3 play, 4 stop,
;; 5 length, 6 bytesTotal, 7 bytesLoaded, 8 isBuffering, 9 position, 10 sound,
;; 11 soundTransform, 12 volume, 13 pan, 14 SoundTransform, 15 trace,
;; 16 ok, 17 bad, 18 ch ok, 19 null ch, 20 vol ok, 21 vol bad,
;; 22 pan ok, 23 pan bad.
(defparameter *avm2-snd-swf-bytes*
  (let ((snd (tsw-tag 14 (append (tsw-u16 7) (list #x02) (tsw-u32 5512)
                                 (loop for i from 0 below 5512
                                       append (tsw-u16 (if (= (logand i 1) 0)
                                                           1000 -1000)))))))
    (isa.avm2:avm2-swf-bytes
      (isa.avm2:avm2-abc-bytes
        :strings '("Sound" "MySound" "play" "stop" "length" "bytesTotal"
                   "bytesLoaded" "isBuffering" "position" "sound"
                   "soundTransform" "volume" "pan" "SoundTransform" "trace"
                   "ok" "bad" "ch ok" "null ch" "vol ok" "vol bad"
                   "pan ok" "pan bad")
        :namespaces '((22 1))
        :multinames (loop for i from 1 to 23 collect (list 7 1 i))
        :doubles '(0.5 0.25 1.0 0.0 -1.0)
        :classes (list '(:name 2 :super 1 :init 1 :itraits nil))
        :scripts (list '(:init 0 :straits ((:class 2 0))))
        :methods (list
                   '(:nparams 0 :locals 7 :maxstack 12
                     :code ((pushnull) (newclass 0) (pop)
                            (findpropstrict 2) (constructprop 2 0) (setlocal_1)
                            (findpropstrict 15) (getlocal_1) (getproperty 5)
                            (callpropvoid 15 1)
                            (findpropstrict 15) (getlocal_1) (getproperty 6)
                            (callpropvoid 15 1)
                            (findpropstrict 15) (getlocal_1) (getproperty 7)
                            (callpropvoid 15 1)
                            (findpropstrict 15) (getlocal_1) (getproperty 8)
                            (callpropvoid 15 1)
                            (getlocal_1) (callproperty 3 0) (setlocal_2)
                            (findpropstrict 15)
                            (getlocal_2) (pushnull) (ifstricteq lnull)
                            (pushstring 18) (jump lprint1)
                            lnull (pushstring 19)
                            lprint1 (callpropvoid 15 1)
                            (findpropstrict 15) (getlocal_2) (getproperty 9)
                            (callpropvoid 15 1)
                            (findpropstrict 15)
                            (getlocal_2) (getproperty 10) (getlocal_1)
                            (ifstricteq lsok)
                            (pushstring 17) (jump lprint2)
                            lsok (pushstring 16)
                            lprint2 (callpropvoid 15 1)
                            (findpropstrict 15)
                            (getlocal_2) (getproperty 11) (getproperty 12)
                            (pushdouble 3) (ifstricteq lv0ok)
                            (pushstring 21) (jump lv0print)
                            lv0ok (pushstring 20)
                            lv0print (callpropvoid 15 1)
                            (findpropstrict 15)
                            (getlocal_2) (getproperty 11) (getproperty 13)
                            (pushdouble 4) (ifstricteq lp0ok)
                            (pushstring 23) (jump lp0print)
                            lp0ok (pushstring 22)
                            lp0print (callpropvoid 15 1)
                            (findpropstrict 14) (pushdouble 1) (pushdouble 2)
                            (constructprop 14 2) (setlocal_3)
                            (findpropstrict 15)
                            (getlocal_3) (getproperty 12) (pushdouble 1)
                            (ifstricteq lvok)
                            (pushstring 21) (jump lvprint)
                            lvok (pushstring 20)
                            lvprint (callpropvoid 15 1)
                            (findpropstrict 15)
                            (getlocal_3) (getproperty 13) (pushdouble 2)
                            (ifstricteq lpok)
                            (pushstring 23) (jump lpprint)
                            lpok (pushstring 22)
                            lpprint (callpropvoid 15 1)
                            (getlocal_1) (pushbyte 0) (getlocal_3)
                            (callproperty 3 2) (setlocal 4)
                            (findpropstrict 15)
                            (getlocal 4) (getproperty 11) (getproperty 12)
                            (pushdouble 1) (ifstricteq lv2ok)
                            (pushstring 21) (jump lv2print)
                            lv2ok (pushstring 20)
                            lv2print (callpropvoid 15 1)
                            (findpropstrict 15)
                            (getlocal 4) (getproperty 11) (getproperty 13)
                            (pushdouble 2) (ifstricteq lp2ok)
                            (pushstring 23) (jump lp2print)
                            lp2ok (pushstring 22)
                            lp2print (callpropvoid 15 1)
                            (getlocal_2) (callpropvoid 4 0)
                            ;; stop the transform channel, give the Sound the
                            ;; transform and play again with no transform arg
                            (getlocal 4) (callpropvoid 4 0)
                            (getlocal_1) (getlocal_3) (setproperty 11)
                            (getlocal_1) (pushbyte 0) (callpropvoid 3 1)
                            ;; lower the playing channel transform volume
                            (getlocal_3) (pushdouble 2) (setproperty 12)
                            ;; a second channel gets a new transform through
                            ;; SoundChannel.soundTransform
                            (findpropstrict 14) (pushdouble 2) (pushdouble 5)
                            (constructprop 14 2) (setlocal 5)
                            (getlocal_1) (pushbyte 0) (callproperty 3 1)
                            (setlocal 6)
                            (getlocal 6) (getlocal 5) (setproperty 11)
                            (returnvoid)))
                   '(:nparams 0 :locals 2 :maxstack 4
                     :code ((getlocal_0) (pushscope)
                            (getlocal_0) (constructsuper 0)
                            (returnvoid)))))
      :symbols '((7 "MySound"))
      :extra-tags (list snd))))
(defconstant +avm2-snd-size+ (length *avm2-snd-swf-bytes*))
(defparameter *avm2-snd-swf*
  (make-array +avm2-snd-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm2-snd-swf-bytes*))

;; An AVM2 Sound subclass mapped to a short DefineSound that plays it and
;; registers two soundComplete listeners plus a third removed listener.
;; Strings are 1-based: 1 Sound, 2 MySound, 3 play, 4 addEventListener,
;; 5 soundComplete, 6 onDoneA, 7 trace, 8 playing, 9 completeA, 10 type,
;; 11 onDoneB, 12 completeB, 13 onDoneC, 14 removeEventListener,
;; 15 hasEventListener, 16 true, 17 completeC.
(defparameter *avm2-sndcomplete-swf-bytes*
  (let ((snd (tsw-tag 14 (append (tsw-u16 7) (list #x02) (tsw-u32 64)
                                 (loop for i from 0 below 64
                                       append (tsw-u16 1000))))))
    (isa.avm2:avm2-swf-bytes
      (isa.avm2:avm2-abc-bytes
        :strings '("Sound" "MySound" "play" "addEventListener"
                   "soundComplete" "onDoneA" "trace" "playing" "completeA"
                   "type" "onDoneB" "completeB" "onDoneC"
                   "removeEventListener" "hasEventListener" "true"
                   "completeC")
        :namespaces '((22 1))
        :multinames (loop for i from 1 to 17 collect (list 7 1 i))
        :classes (list '(:name 2 :super 1 :init 1
                         :itraits ((:method 6 2) (:method 11 3)
                                   (:method 13 4))))
        :scripts (list '(:init 0 :straits ((:class 2 0))))
        :methods (list
                   '(:nparams 0 :locals 4 :maxstack 12
                     :code ((pushnull) (newclass 0) (pop)
                            (findpropstrict 2) (constructprop 2 0) (setlocal_1)
                            (getlocal_1) (callproperty 3 0) (setlocal_2)
                            (getlocal_2) (pushstring 5)
                            (getlocal_1) (getproperty 6)
                            (callpropvoid 4 2)
                            (getlocal_2) (pushstring 5)
                            (getlocal_1) (getproperty 11)
                            (callpropvoid 4 2)
                            (getlocal_1) (getproperty 13) (setlocal_3)
                            (getlocal_2) (pushstring 5) (getlocal_3)
                            (callpropvoid 4 2)
                            (findpropstrict 7)
                            (getlocal_2) (pushstring 5) (callproperty 15 1)
                            (callpropvoid 7 1)
                            (getlocal_2) (pushstring 5) (getlocal_3)
                            (callpropvoid 14 2)
                            (findpropstrict 7)
                            (getlocal_2) (pushstring 5) (callproperty 15 1)
                            (callpropvoid 7 1)
                            (findpropstrict 7) (pushstring 8) (callpropvoid 7 1)
                            (returnvoid)))
                   '(:nparams 0 :locals 2 :maxstack 4
                     :code ((getlocal_0) (pushscope)
                            (getlocal_0) (constructsuper 0)
                            (returnvoid)))
                   '(:nparams 1 :locals 2 :maxstack 4
                     :code ((getlocal_0) (pushscope)
                            (findpropstrict 7)
                            (getlocal_1) (getproperty 10)
                            (callpropvoid 7 1)
                            (returnvoid)))
                   '(:nparams 1 :locals 2 :maxstack 4
                     :code ((getlocal_0) (pushscope)
                            (findpropstrict 7) (pushstring 12)
                            (callpropvoid 7 1) (returnvoid)))
                   '(:nparams 1 :locals 2 :maxstack 4
                     :code ((getlocal_0) (pushscope)
                            (findpropstrict 7) (pushstring 17)
                            (callpropvoid 7 1) (returnvoid)))))
      :symbols '((7 "MySound"))
      :extra-tags (list snd))))
(defconstant +avm2-sndcomplete-size+ (length *avm2-sndcomplete-swf-bytes*))
(defparameter *avm2-sndcomplete-swf*
  (make-array +avm2-sndcomplete-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm2-sndcomplete-swf-bytes*))

;; linear, radial and focal gradient fills with rotated/translated matrices
(eval-when (:compile-toplevel :load-toplevel :execute)
  (defparameter *grad-swf-bytes*
    (let* ((records (tsw-square-records 0 0 1280))
           (linear (tsw-tag 2 (append (tsw-u16 1) (list 0)
                                      (list 2 0 255 0 0)
                                      (append (list #x10)
                                              (tsw-matrix-rot 0 -5120 5120 0 0 1280 14 14 14)
                                              (list 2)
                                              (list 0 255 0 0) (list 255 0 0 255))
                                      (list 0) (list #x20) records)))
           (radial (tsw-tag 2 (append (tsw-u16 2) (list 0)
                                      (list 2 0 255 0 0)
                                      (append (list #x12)
                                              (tsw-matrix-full 2560 2560 640 640 14 14)
                                              (list 2)
                                              (list 0 255 0 0) (list 255 0 0 255))
                                      (list 0) (list #x20) records)))
           (focal (tsw-tag 2 (append (tsw-u16 3) (list 0)
                                     (list 2 0 255 0 0)
                                     (append (list #x13)
                                             (tsw-matrix-full 2560 2560 640 640 14 14)
                                             (list 2)
                                             (list 0 255 0 0) (list 255 0 0 255)
                                             (tsw-u16 128))
                                     (list 0) (list #x20) records)))
           (place1 (tsw-tag 26 (append (list 6 1 0 1 0) (tsw-matrix-identity))))
           (place2 (tsw-tag 26 (append (list 6 2 0 2 0)
                                       (tsw-matrix-translate 1600 0))))
           (place3 (tsw-tag 26 (append (list 6 3 0 3 0)
                                       (tsw-matrix-full 65536 65536 3200 0 18 13))))
           (body (append (tsw-rect 0 5120 0 1280) (tsw-u16 (ash 24 8))
                         (tsw-u16 1)
                         linear radial focal place1 place2 place3
                         (tsw-tag 1 nil) (tsw-tag 0 nil)))
           (flen (+ 8 (length body))))
      (append (list 70 87 83 9) (tsw-u32 flen) body))))
(defconstant +grad-swf-size+ (length *grad-swf-bytes*))
(defparameter *grad-swf*
  (make-array +grad-swf-size+ :element-type '(unsigned-byte 8)
              :initial-contents *grad-swf-bytes*))

;; PlaceObject2 without Move at an occupied depth must keep the existing
;; sprite; a Move with no character at an empty depth adds no entry.
(defparameter *place2-swf-bytes*
  (let* ((shape1 (tsw-tag 2 (append (tsw-u16 1) (tsw-rect 500 1500 500 1500)
                                    (list 1 0 255 0 0) (list 0)
                                    (list #x10) (tsw-shape-records))))
         (act1 (tsw-tag 12 (isa.avm1:avm1-assemble
                             '((isa.avm1::action-push (:str "p2 f1"))
                               (isa.avm1::action-trace)))))
         (act2 (tsw-tag 12 (isa.avm1:avm1-assemble
                             '((isa.avm1::action-push (:str "p2 f2"))
                               (isa.avm1::action-trace)))))
         (act3 (tsw-tag 12 (isa.avm1:avm1-assemble
                             '((isa.avm1::action-push (:str "p2 f3"))
                               (isa.avm1::action-trace)))))
         (sprite3 (tsw-tag 39 (append (tsw-u16 3) (tsw-u16 3)
                                      act1 (tsw-tag 1 nil)
                                      act2 (tsw-tag 1 nil)
                                      act3 (tsw-tag 1 nil)
                                      (tsw-tag 0 nil))))
         (place3 (tsw-tag 26 (append (list 6 1 0 3 0) (tsw-matrix-identity))))
         (place1 (tsw-tag 26 (append (list 6 1 0 1 0) (tsw-matrix-identity))))
         (moveonly (tsw-tag 26 (append (list 1 2 0) (tsw-matrix-identity))))
         (show (tsw-tag 1 nil))
         (tags (append shape1 sprite3 place3 show show place1 show moveonly show
                       (tsw-tag 0 nil)))
         (body (append (tsw-rect 0 2000 0 2000) (tsw-u16 (ash 24 8))
                       (tsw-u16 4) tags))
         (flen (+ 8 (length body))))
    (append (list 70 87 83 9) (tsw-u32 flen) body)))
(defconstant +place2-swf-size+ (length *place2-swf-bytes*))
(defparameter *place2-swf*
  (make-array +place2-swf-size+ :element-type '(unsigned-byte 8)
              :initial-contents *place2-swf-bytes*))

;; A shape with two subpaths: an outer white square and a reversed inner
;; square reached by a second StyleChange MoveTo. MoveTo coordinates are
;; absolute pen positions, so the inner square is a hole at the stage centre.
(defparameter *moveto-swf-bytes*
  (let* ((shape (tsw-tag 2 (append (tsw-u16 1) (tsw-rect 500 1500 500 1500)
                                   (list 1 0 255 255 255) (list 0)
                                   (list #x10) (tsw-hollow-records))))
         (place1 (tsw-tag 26 (append (list 6 1 0 1 0) (tsw-matrix-identity))))
         (bg (tsw-tag 9 (list 255 0 0)))
         (show (tsw-tag 1 nil))
         (tags (append bg shape place1 show (tsw-tag 0 nil)))
         (body (append (tsw-rect 0 2000 0 2000) (list 0 24)
                       (tsw-u16 1) tags))
         (flen (+ 8 (length body))))
    (append (list 70 87 83 9) (tsw-u32 flen) body)))
(defconstant +moveto-swf-size+ (length *moveto-swf-bytes*))
(defparameter *moveto-swf*
  (make-array +moveto-swf-size+ :element-type '(unsigned-byte 8)
              :initial-contents *moveto-swf-bytes*))

;; DefineShape4 adds EdgeBounds and a flags byte before the fill styles.
;; The edge bounds differ from the shape bounds so a shifted parse fails.
(defparameter *shape4-swf-bytes*
  (let* ((shape (tsw-tag 83 (append (tsw-u16 1)
                                    (tsw-rect 500 1500 500 1500)
                                    (tsw-rect 0 2000 0 2000)
                                    (list 0) ; flags
                                    (list 1 0 255 0 0 255) ; one red RGBA fill
                                    (list 1) (tsw-u16 20) (tsw-u16 #x28)
                                    (tsw-u16 #x0200)
                                    (list 0 0 0 255 255) ; one filled line style
                                    (list #x11) (tsw-shape-records))))
         (place1 (tsw-tag 26 (append (list 6 1 0 1 0) (tsw-matrix-identity))))
         (show (tsw-tag 1 nil))
         (tags (append shape place1 show (tsw-tag 0 nil)))
         (body (append (tsw-rect 0 2000 0 2000) (list 0 24)
                       (tsw-u16 1) tags))
         (flen (+ 8 (length body))))
    (append (list 70 87 83 9) (tsw-u32 flen) body)))
(defconstant +shape4-swf-size+ (length *shape4-swf-bytes*))
(defparameter *shape4-swf*
  (make-array +shape4-swf-size+ :element-type '(unsigned-byte 8)
              :initial-contents *shape4-swf-bytes*))

;; A stopped root clip still lets its placed child timeline advance.
(defparameter *stop-child-swf-bytes*
  (let* ((act1 (tsw-tag 12 (isa.avm1:avm1-assemble
                             '((isa.avm1::action-push (:str "stopchild f1"))
                               (isa.avm1::action-trace)))))
         (act2 (tsw-tag 12 (isa.avm1:avm1-assemble
                             '((isa.avm1::action-push (:str "stopchild f2"))
                               (isa.avm1::action-trace)))))
         (act3 (tsw-tag 12 (isa.avm1:avm1-assemble
                             '((isa.avm1::action-push (:str "stopchild f3"))
                               (isa.avm1::action-trace)))))
         (sprite3 (tsw-tag 39 (append (tsw-u16 3) (tsw-u16 3)
                                      act1 (tsw-tag 1 nil)
                                      act2 (tsw-tag 1 nil)
                                      act3 (tsw-tag 1 nil)
                                      (tsw-tag 0 nil))))
         (place3 (tsw-tag 26 (append (list 6 1 0 3 0) (tsw-matrix-identity))))
         (actroot (tsw-tag 12 (isa.avm1:avm1-assemble
                                '((isa.avm1::action-push (:str "stop root"))
                                  (isa.avm1::action-trace)
                                  (isa.avm1::action-stop)))))
         (show (tsw-tag 1 nil))
         (tags (append sprite3 place3 actroot show show (tsw-tag 0 nil)))
         (body (append (tsw-rect 0 2000 0 2000) (list 0 24)
                       (tsw-u16 2) tags))
         (flen (+ 8 (length body))))
    (append (list 70 87 83 9) (tsw-u32 flen) body)))
(defconstant +stop-child-swf-size+ (length *stop-child-swf-bytes*))
(defparameter *stop-child-swf*
  (make-array +stop-child-swf-size+ :element-type '(unsigned-byte 8)
              :initial-contents *stop-child-swf-bytes*))

(eval-when (:compile-toplevel :load-toplevel :execute)
  ;; a StyleChange MoveTo a square and draw it with fill 1
  (defun tsw-move-rect-bits (bits x y sz mb eb)
    (let ((b bits))
      (setq b (tsw-bits b 1 0))       ; style change
      (setq b (tsw-bits b 1 0))       ; not new styles
      (setq b (tsw-bits b 1 0))       ; line style
      (setq b (tsw-bits b 1 1))       ; fill 1
      (setq b (tsw-bits b 1 0))       ; fill 0
      (setq b (tsw-bits b 1 1))       ; move to
      (setq b (tsw-bits b 5 mb))
      (setq b (tsw-bits b mb (logand x (1- (ash 1 mb)))))
      (setq b (tsw-bits b mb (logand y (1- (ash 1 mb)))))
      (setq b (tsw-bits b 1 1))       ; fill 1 index
      (dolist (d (list (list sz 0) (list 0 sz) (list (- sz) 0) (list 0 (- sz))))
        (setq b (tsw-bits b 1 1))     ; edge
        (setq b (tsw-bits b 1 1))     ; straight
        (setq b (tsw-bits b 4 (- eb 2)))
        (setq b (tsw-bits b 1 1))     ; general line
        (setq b (tsw-bits b eb (logand (first d) (1- (ash 1 eb)))))
        (setq b (tsw-bits b eb (logand (second d) (1- (ash 1 eb))))))
      b)))

;; A shape with two style layers: a red square, a NewStyles record replacing
;; fill 1 with blue, then a blue square.  Each layer keeps its own fills.
(defparameter *newstyles-swf-bytes*
  (let* ((layer1 (tsw-move-rect-bits '() 500 500 1000 12 12))
         (ns (tsw-bits layer1 1 0))    ; non-edge
         (ns (tsw-bits ns 1 1))        ; new styles
         (ns (tsw-bits ns 1 0))        ; line style
         (ns (tsw-bits ns 1 0))        ; fill 1
         (ns (tsw-bits ns 1 0))        ; fill 0
         (ns (tsw-bits ns 1 0))        ; no move
         (ns (append ns (make-list (mod (- 8 (mod (length ns) 8)) 8)
                                   :initial-element 0)))
         (b1 (tsw-bytes ns))
         ;; new fill 1 is blue, no line styles, fill bits 1 and line bits 0
         (styles (append (list 1 0 0 0 255) (list 0) (list #x10)))
         (layer2 (tsw-move-rect-bits '() 1700 500 1000 12 12))
         (layer2 (tsw-bits layer2 6 0))
         (b2 (tsw-bytes layer2))
         (shape (tsw-tag 2 (append (tsw-u16 1) (tsw-rect 500 2700 500 1500)
                                   (list 1 0 255 0 0) (list 0) (list #x10)
                                   b1 styles b2)))
         (place1 (tsw-tag 26 (append (list 6 1 0 1 0) (tsw-matrix-identity))))
         (show (tsw-tag 1 nil))
         (tags (append shape place1 show (tsw-tag 0 nil)))
         (body (append (tsw-rect 0 3200 0 2000) (list 0 24)
                       (tsw-u16 1) tags))
         (flen (+ 8 (length body))))
    (append (list 70 87 83 9) (tsw-u32 flen) body)))
(defconstant +newstyles-swf-size+ (length *newstyles-swf-bytes*))
(defparameter *newstyles-swf*
  (make-array +newstyles-swf-size+ :element-type '(unsigned-byte 8)
              :initial-contents *newstyles-swf-bytes*))

 ;; AVM2 activation slot properties run through getslot/setslot, getlex,
 ;; getproperty, in and lazy deleteproperty, and display children reorder via
 ;; addChildAt, removeChildAt, removeChild, contains and getChildByName.
;; Strings are 1-based: 1 trace, 2 Main, 3 MovieClip, 4 v, 5 gone, 6 A, 7 B,
;; 8 name, 9 parent, 10 numChildren, 11 addChildAt, 12 addChild, 13 removeChildAt,
;; 14 removeChild, 15 contains, 16 getChildAt, 17 getChildByName.
(defparameter *avm2-slot-swf-bytes*
  (isa.avm2:avm2-swf-bytes
    (isa.avm2:avm2-abc-bytes
      :strings '("trace" "Main" "MovieClip" "v" "gone" "A" "B" "name" "parent"
                 "numChildren" "addChildAt" "addChild" "removeChildAt"
                 "removeChild" "contains" "getChildAt" "getChildByName")
      :namespaces '((22 1))
      :multinames (append (loop for i from 1 to 17 collect (list 7 1 i))
                          (list (list 27 0)))
      :methods (list
                 '(:nparams 0 :locals 2 :maxstack 2
                   :code ((returnvoid)))
                 '(:nparams 0 :locals 8 :maxstack 12
                   :traits ((:slot 4 1 0 0))
                   :code ((getlocal_0) (pushscope)
                          (getlocal_0) (constructsuper 0)
                          (newactivation) (dup) (setlocal 2) (pushscope)
                          (getscopeobject 1) (pushbyte 42) (setslot 1)
                          (findpropstrict 1) (getlex 4) (callpropvoid 1 1)
                          (getscopeobject 1) (pushbyte 99) (setproperty 4)
                          (findpropstrict 1) (getscopeobject 1) (getslot 1)
                          (callpropvoid 1 1)
                          (findpropstrict 1) (pushstring 4) (getscopeobject 1)
                          (in) (callpropvoid 1 1)
                          (findpropstrict 1) (pushstring 5) (getscopeobject 1)
                          (in) (callpropvoid 1 1)
                          (getscopeobject 1) (pushstring 5) (pushbyte 7)
                          (setproperty 18)
                          (findpropstrict 1) (pushstring 5) (getscopeobject 1)
                          (in) (callpropvoid 1 1)
                          (getscopeobject 1) (pushstring 5) (deleteproperty 18) (pop)
                          (findpropstrict 1) (pushstring 5) (getscopeobject 1)
                          (in) (callpropvoid 1 1)
                          (findpropstrict 3) (constructprop 3 0) (setlocal 3)
                          (findpropstrict 3) (constructprop 3 0) (setlocal 4)
                          (findpropstrict 3) (constructprop 3 0) (setlocal 5)
                          (getlocal 4) (pushstring 6) (setproperty 8)
                          (getlocal 5) (pushstring 7) (setproperty 8)
                          (getlocal 3) (getlocal 4) (pushbyte 0) (callpropvoid 11 2)
                          (getlocal 3) (getlocal 5) (pushbyte 0) (callpropvoid 11 2)
                          (findpropstrict 1) (getlocal 3) (callproperty 10 0)
                          (callpropvoid 1 1)
                          (findpropstrict 1) (getlocal 3) (pushbyte 0)
                          (callproperty 16 1) (getproperty 8) (callpropvoid 1 1)
                          (findpropstrict 1) (getlocal 3) (pushbyte 1)
                          (callproperty 16 1) (getproperty 8) (callpropvoid 1 1)
                          (findpropstrict 1) (getlocal 3) (getlocal 4)
                          (callproperty 15 1) (callpropvoid 1 1)
                          (findpropstrict 1) (getlocal 3) (pushstring 6)
                          (callproperty 17 1) (getproperty 8) (callpropvoid 1 1)
                          (findpropstrict 1) (getlocal 3) (pushbyte 0)
                          (callproperty 13 1) (getproperty 8) (callpropvoid 1 1)
                          (findpropstrict 1) (getlocal 3) (getlocal 5)
                          (callproperty 15 1) (callpropvoid 1 1)
                          (findpropstrict 1) (getlocal 3) (callproperty 10 0)
                          (callpropvoid 1 1)
                          (getlocal 3) (getlocal 4) (callpropvoid 14 1)
                          (findpropstrict 1) (getlocal 3) (callproperty 10 0)
                          (callpropvoid 1 1)
                          (returnvoid))))
      :classes (list '(:name 2 :super 3 :init 1))
      :scripts (list '(:init 0 :straits ((:class 2 0)))))
    :symbols '((0 "Main"))))
(defconstant +avm2-slot-size+ (length *avm2-slot-swf-bytes*))
(defparameter *avm2-slot-swf*
  (make-array +avm2-slot-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm2-slot-swf-bytes*))

;; An AVM2 closure invoked on a display object reads the defining script's
;; class through getglobalscope and getslot 1, then calls a static method.
;; Strings are 1-based: 1 trace, 2 Main, 3 MovieClip, 4 ping, 5 static.
(defparameter *avm2-global-scope-swf-bytes*
  (isa.avm2:avm2-swf-bytes
    (isa.avm2:avm2-abc-bytes
      :strings '("trace" "Main" "MovieClip" "ping" "static")
      :namespaces '((22 1))
      :multinames (loop for i from 1 to 5 collect (list 7 1 i))
      :methods (list
                 '(:nparams 0 :locals 2 :maxstack 2
                   :code ((returnvoid)))
                 '(:nparams 0 :locals 3 :maxstack 6
                   :code ((getlocal_0) (pushscope)
                          (getlocal_0) (constructsuper 0)
                          (findpropstrict 3) (constructprop 3 0) (setlocal_1)
                          (newfunction 2) (getlocal_1) (call 0) (pop)
                          (returnvoid)))
                 '(:nparams 0 :locals 3 :maxstack 6
                   :code ((getglobalscope) (getslot 1)
                          (callpropvoid 4 0) (returnvoid)))
                 '(:nparams 0 :locals 2 :maxstack 4
                   :code ((findpropstrict 1) (pushstring 5)
                          (callpropvoid 1 1) (returnvoid))))
      :classes (list '(:name 2 :super 3 :init 1
                       :ctraits ((:method 4 3))))
      :scripts (list '(:init 0 :straits ((:class 2 0 1)))))
    :symbols '((0 "Main"))))
(defconstant +avm2-global-scope-size+ (length *avm2-global-scope-swf-bytes*))
(defparameter *avm2-global-scope-swf*
  (make-array +avm2-global-scope-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm2-global-scope-swf-bytes*))

;; AVM2 root loaderInfo delivers INIT before COMPLETE.
;; Strings are 1-based: 1 trace, 2 Main, 3 MovieClip, 4 loaderInfo, 5 init,
;; 6 addEventListener, 7 onInit, 8 complete, 9 onComplete, 10 stop,
;; 11 init event, 12 complete event.
(defparameter *avm2-loader-init-swf-bytes*
  (isa.avm2:avm2-swf-bytes
    (isa.avm2:avm2-abc-bytes
      :strings '("trace" "Main" "MovieClip" "loaderInfo" "init"
                 "addEventListener" "onInit" "complete" "onComplete" "stop"
                 "init event" "complete event")
      :namespaces '((22 1))
      :multinames (loop for i from 1 to 12 collect (list 7 1 i))
      :methods (list
                 '(:nparams 0 :locals 2 :maxstack 2
                   :code ((returnvoid)))
                 '(:nparams 0 :locals 2 :maxstack 8
                   :code ((getlocal_0) (pushscope)
                          (getlocal_0) (constructsuper 0)
                          (getlocal_0) (getproperty 4) (pushstring 5)
                          (getlocal_0) (getproperty 7) (callpropvoid 6 2)
                          (getlocal_0) (getproperty 4) (pushstring 8)
                          (getlocal_0) (getproperty 9) (callpropvoid 6 2)
                          (getlocal_0) (callpropvoid 10 0)
                          (returnvoid)))
                 '(:nparams 0 :locals 2 :maxstack 4
                   :code ((findpropstrict 1) (pushstring 11)
                          (callpropvoid 1 1) (returnvoid)))
                 '(:nparams 0 :locals 2 :maxstack 4
                   :code ((findpropstrict 1) (pushstring 12)
                          (callpropvoid 1 1) (returnvoid))))
      :classes (list '(:name 2 :super 3 :init 1
                       :itraits ((:method 7 2) (:method 9 3))))
      :scripts (list '(:init 0 :straits ((:class 2 0)))))
    :symbols '((0 "Main"))))
(defconstant +avm2-loader-init-size+ (length *avm2-loader-init-swf-bytes*))
(defparameter *avm2-loader-init-swf*
  (make-array +avm2-loader-init-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm2-loader-init-swf-bytes*))

 ;; AVM2 placed clip frame scripts run as the clip timeline advances.
;; Strings are 1-based: 1 trace, 2 Main, 3 MovieClip, 4 Clip, 5 f1, 6 f2,
;; 7 addFrameScript, 8 stop.
(defparameter *avm2-clip-frame-swf-bytes*
  (let* ((sprite (tsw-tag 39 (append (tsw-u16 2) (tsw-u16 2)
                                     (tsw-tag 1 nil) (tsw-tag 1 nil)
                                     (tsw-tag 0 nil))))
         (place (tsw-tag 26 (append (list 6 1 0 2 0) (tsw-matrix-identity)))))
    (isa.avm2:avm2-swf-bytes
      (isa.avm2:avm2-abc-bytes
        :strings '("trace" "Main" "MovieClip" "Clip" "f1" "f2"
                   "addFrameScript" "stop")
        :namespaces '((22 1))
        :multinames (loop for i from 1 to 8 collect (list 7 1 i))
        :methods (list
                   '(:nparams 0 :locals 2 :maxstack 2
                     :code ((returnvoid)))
                   '(:nparams 0 :locals 2 :maxstack 8
                     :code ((getlocal_0) (pushscope)
                            (getlocal_0) (constructsuper 0)
                            (getlocal_0)
                            (pushbyte 0) (newfunction 2)
                            (pushbyte 1) (newfunction 3)
                            (callpropvoid 7 4)
                            (returnvoid)))
                   '(:nparams 0 :locals 2 :maxstack 4
                     :code ((getlocal_0) (pushscope)
                            (findpropstrict 1) (pushstring 5)
                            (callpropvoid 1 1)
                            (returnvoid)))
                   '(:nparams 0 :locals 2 :maxstack 4
                     :code ((getlocal_0) (pushscope)
                            (findpropstrict 1) (pushstring 6)
                            (callpropvoid 1 1)
                            (getlocal_0) (callpropvoid 8 0)
                            (returnvoid)))
                   '(:nparams 0 :locals 2 :maxstack 4
                     :code ((getlocal_0) (pushscope)
                            (getlocal_0) (constructsuper 0)
                            (returnvoid))))
        :classes (list '(:name 2 :super 3 :init 4)
                       '(:name 4 :super 3 :init 1))
        :scripts (list '(:init 0 :straits ((:class 2 0) (:class 4 1)))))
      :symbols '((0 "Main") (2 "Clip"))
      :extra-tags (list sprite place))))
(defconstant +avm2-clip-frame-size+ (length *avm2-clip-frame-swf-bytes*))
(defparameter *avm2-clip-frame-swf*
  (make-array +avm2-clip-frame-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm2-clip-frame-swf-bytes*))

;; A timeline rewind removes and replaces the same character at one depth;
;; the placed child movie keeps its playhead and advances to frame 2.
(defparameter *rewind-child-swf-bytes*
  (let* ((sprite (tsw-tag 39 (append (tsw-u16 2) (tsw-u16 3)
                                     (tsw-tag 1 nil) (tsw-tag 1 nil)
                                     (tsw-tag 1 nil) (tsw-tag 0 nil))))
         (place (tsw-tag 26 (append (list 6 1 0 2 0) (tsw-matrix-identity))))
         (show (tsw-tag 1 nil))
         (remove (tsw-tag 28 (tsw-u16 1)))
         (tags (append sprite place show remove place show (tsw-tag 0 nil)))
         (body (append (tsw-rect 0 2000 0 2000) (list 0 24)
                       (tsw-u16 2) tags))
         (flen (+ 8 (length body))))
    (append (list 70 87 83 9) (tsw-u32 flen) body)))
(defconstant +rewind-child-size+ (length *rewind-child-swf-bytes*))
(defparameter *rewind-child-swf*
  (make-array +rewind-child-size+ :element-type '(unsigned-byte 8)
              :initial-contents *rewind-child-swf-bytes*))

 ;; AVM2 display properties written from a document constructor drive placed
;; timeline clips through the display list: faded, hidden and scaled/repositioned.
(defparameter *avm2-display-sync-swf-bytes*
  (let* ((shape (tsw-tag 2 (append (tsw-u16 1) (tsw-rect 500 1500 500 1500)
                                   (list 1 0 255 0 0) (list 0) (list #x10)
                                   (tsw-shape-records))))
         (sprite (tsw-tag 39 (append (tsw-u16 2) (tsw-u16 1)
                                     (tsw-tag 26 (append (list 6 1 0 1 0)
                                                         (tsw-matrix-identity)))
                                     (tsw-tag 1 nil) (tsw-tag 0 nil))))
         (place (lambda (depth name tx ty)
                  (tsw-tag 26
                           (append (list 38 depth 0 2 0)
                                   (tsw-matrix-translate tx ty)
                                   (loop for ch across name collect (char-code ch))
                                   (list 0)))))
         (p1 (funcall place 1 "half" 0 0))
         (p2 (funcall place 2 "hidden" 2000 0))
         (p3 (funcall place 3 "scaled" 6000 3000)))
    (isa.avm2:avm2-swf-bytes
      (isa.avm2:avm2-abc-bytes
        :strings '("trace" "Main" "MovieClip" "half" "hidden" "scaled"
                   "alpha" "visible" "scaleX" "x" "y" "Sprite" "graphics"
                   "beginFill" "drawRect" "endFill" "addChild")
        :namespaces '((22 1))
        :multinames (loop for i from 1 to 17 collect (list 7 1 i))
        :doubles '(0.5)
        :methods (list
                   '(:nparams 0 :locals 2 :maxstack 2
                     :code ((returnvoid)))
                   '(:nparams 0 :locals 5 :maxstack 12
                     :code ((getlocal_0) (pushscope)
                            (getlocal_0) (constructsuper 0)
                            (getlocal_0) (getproperty 4) (pushdouble 1)
                            (setproperty 7)
                            (getlocal_0) (getproperty 5) (pushfalse)
                            (setproperty 8)
                            (getlocal_0) (getproperty 6) (pushbyte 2)
                            (setproperty 9)
                            (getlocal_0) (getproperty 6) (pushbyte 100)
                            (setproperty 10)
                            (getlocal_0) (getproperty 6) (pushbyte 80)
                            (setproperty 11)
                            ;; a scripted half-alpha green sprite
                            (findpropstrict 12) (constructprop 12 0) (setlocal_1)
                            (getlocal_1) (getproperty 13) (pushshort 65280)
                            (callpropvoid 14 1)
                            (getlocal_1) (getproperty 13) (pushshort 260)
                            (pushbyte 10) (pushbyte 20) (pushbyte 20)
                            (callpropvoid 15 4)
                            (getlocal_1) (getproperty 13) (callpropvoid 16 0)
                            (getlocal_1) (pushdouble 1) (setproperty 7)
                            (getlocal_0) (getlocal_1) (callpropvoid 17 1)
                            ;; a scripted hidden blue sprite
                            (findpropstrict 12) (constructprop 12 0) (setlocal_3)
                            (getlocal_3) (getproperty 13) (pushshort 255)
                            (callpropvoid 14 1)
                            (getlocal_3) (getproperty 13) (pushshort 260)
                            (pushbyte 60) (pushbyte 20) (pushbyte 20)
                            (callpropvoid 15 4)
                            (getlocal_3) (getproperty 13) (callpropvoid 16 0)
                            (getlocal_3) (pushfalse) (setproperty 8)
                            (getlocal_0) (getlocal_3) (callpropvoid 17 1)
                            (returnvoid))))
        :classes (list '(:name 2 :super 3 :init 1))
        :scripts (list '(:init 0 :straits ((:class 2 0)))))
      :symbols '((0 "Main"))
      :extra-tags (list shape sprite p1 p2 p3))))
(defconstant +avm2-display-sync-size+ (length *avm2-display-sync-swf-bytes*))
(defparameter *avm2-display-sync-swf*
  (make-array +avm2-display-sync-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm2-display-sync-swf-bytes*))

;; AVM2-created display trees: scale and rotation of parent and child sprites
;; compose through the renderer.  Strings are 1-based: 1 stage, 2 Sprite,
;; 3 graphics, 4 beginFill, 5 drawRect, 6 endFill, 7 addChild, 8 x, 9 y,
;; 10 scaleX, 11 scaleY, 12 rotation, 13 trace.
(defparameter *avm2-transform-swf-bytes*
  (isa.avm2:avm2-swf-bytes
    (isa.avm2:avm2-abc-bytes
      :strings '("stage" "Sprite" "graphics" "beginFill" "drawRect" "endFill"
                 "addChild" "x" "y" "scaleX" "scaleY" "rotation" "trace")
      :namespaces '((22 1))
      :multinames (loop for i from 1 to 13 collect (list 7 1 i))
      :methods (list
                '(:nparams 0 :locals 5 :maxstack 8
                  :code ((getlex 1) (setlocal 1)
                         ;; red 10x10 rect scaled x2 and moved to (20, 10)
                         (findpropstrict 2) (constructprop 2 0) (setlocal 2)
                         (getlocal 2) (getproperty 3) (setlocal 3)
                         (getlocal 2) (pushbyte 20) (setproperty 8)
                         (getlocal 2) (pushbyte 10) (setproperty 9)
                         (getlocal 2) (pushbyte 2) (setproperty 10)
                         (getlocal 3) (pushshort 16711680) (callpropvoid 4 1)
                         (getlocal 3) (pushbyte 0) (pushbyte 0)
                         (pushbyte 10) (pushbyte 10) (callpropvoid 5 4)
                         (getlocal 3) (callpropvoid 6 0)
                         (getlocal 1) (getlocal 2) (callpropvoid 7 1)
                         ;; green 10x20 rect rotated 90 degrees at (70, 10)
                         (findpropstrict 2) (constructprop 2 0) (setlocal 2)
                         (getlocal 2) (getproperty 3) (setlocal 3)
                         (getlocal 2) (pushbyte 70) (setproperty 8)
                         (getlocal 2) (pushbyte 10) (setproperty 9)
                         (getlocal 2) (pushbyte 90) (setproperty 12)
                         (getlocal 3) (pushshort 65280) (callpropvoid 4 1)
                         (getlocal 3) (pushbyte 0) (pushbyte 0)
                         (pushbyte 10) (pushbyte 20) (callpropvoid 5 4)
                         (getlocal 3) (callpropvoid 6 0)
                         (getlocal 1) (getlocal 2) (callpropvoid 7 1)
                         ;; blue 10x10 child at x=5 inside a parent scaled x2
                         (findpropstrict 2) (constructprop 2 0) (setlocal 2)
                         (getlocal 2) (pushbyte 10) (setproperty 8)
                         (getlocal 2) (pushbyte 90) (setproperty 9)
                         (getlocal 2) (pushbyte 2) (setproperty 10)
                         (findpropstrict 2) (constructprop 2 0) (setlocal 4)
                         (getlocal 4) (pushbyte 5) (setproperty 8)
                         (getlocal 4) (getproperty 3) (setlocal 3)
                         (getlocal 3) (pushshort 255) (callpropvoid 4 1)
                         (getlocal 3) (pushbyte 0) (pushbyte 0)
                         (pushbyte 10) (pushbyte 10) (callpropvoid 5 4)
                         (getlocal 3) (callpropvoid 6 0)
                         (getlocal 2) (getlocal 4) (callpropvoid 7 1)
                         (getlocal 1) (getlocal 2) (callpropvoid 7 1)
                         ;; yellow 10x10 rect scaled x2 then rotated 90 degrees
                         (findpropstrict 2) (constructprop 2 0) (setlocal 2)
                         (getlocal 2) (getproperty 3) (setlocal 3)
                         (getlocal 2) (pushbyte 110) (setproperty 8)
                         (getlocal 2) (pushbyte 50) (setproperty 9)
                         (getlocal 2) (pushbyte 2) (setproperty 10)
                         (getlocal 2) (pushbyte 90) (setproperty 12)
                         (getlocal 3) (pushshort 16776960) (callpropvoid 4 1)
                         (getlocal 3) (pushbyte 0) (pushbyte 0)
                         (pushbyte 10) (pushbyte 10) (callpropvoid 5 4)
                         (getlocal 3) (callpropvoid 6 0)
                         (getlocal 1) (getlocal 2) (callpropvoid 7 1)
                         (returnvoid)))))))
(defconstant +avm2-transform-size+ (length *avm2-transform-swf-bytes*))
(defparameter *avm2-transform-swf*
  (make-array +avm2-transform-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm2-transform-swf-bytes*))

;; AVM2 placed clips replace at a depth and are removed from the timeline.
;; ClipA and ClipB draw red and blue Graphics on themselves and trace tick
;; events, and Main traces the number of children each frame.  Strings are
;; 1-based: 1 trace, 2 Main, 3 MovieClip, 4 ClipA, 5 ClipB, 6 a ctor,
;; 7 a tick, 8 b ctor, 9 b tick, 10 addEventListener, 11 enterFrame,
;; 12 numChildren, 13 graphics, 14 beginFill, 15 drawRect, 16 endFill.
(defparameter *avm2-lifecycle-swf-bytes*
  (let* ((sprite-a (tsw-tag 39 (append (tsw-u16 2) (tsw-u16 1)
                                       (tsw-tag 1 nil) (tsw-tag 0 nil))))
         (sprite-b (tsw-tag 39 (append (tsw-u16 3) (tsw-u16 1)
                                       (tsw-tag 1 nil) (tsw-tag 0 nil))))
         (name-bytes (loop for ch across "mc" collect (char-code ch)))
         (place-a (tsw-tag 26 (append (list 38 1 0 2 0)
                                      (tsw-matrix-identity) name-bytes (list 0))))
         (place-b (tsw-tag 26 (append (list 39 1 0 3 0)
                                      (tsw-matrix-identity) name-bytes (list 0))))
         (show (tsw-tag 1 nil))
         (remove (tsw-tag 28 (tsw-u16 1))))
    (isa.avm2:avm2-swf-bytes
      (isa.avm2:avm2-abc-bytes
        :strings '("trace" "Main" "MovieClip" "ClipA" "ClipB" "a ctor"
                   "a tick" "b ctor" "b tick" "addEventListener" "enterFrame"
                   "numChildren" "graphics" "beginFill" "drawRect" "endFill")
        :namespaces '((22 1))
        :multinames (loop for i from 1 to 16 collect (list 7 1 i))
        :methods (list
                  '(:nparams 0 :locals 2 :maxstack 2
                    :code ((returnvoid)))
                  '(:nparams 0 :locals 2 :maxstack 6
                    :code ((getlocal_0) (pushscope)
                           (getlocal_0) (constructsuper 0)
                           (getlocal_0) (pushstring 11) (newfunction 4)
                           (callpropvoid 10 2)
                           (returnvoid)))
                  '(:nparams 0 :locals 3 :maxstack 8
                    :code ((getlocal_0) (pushscope)
                           (getlocal_0) (constructsuper 0)
                           (findpropstrict 1) (pushstring 6)
                           (callpropvoid 1 1)
                           (getlocal_0) (pushstring 11) (newfunction 5)
                           (callpropvoid 10 2)
                           (getlocal_0) (getproperty 13) (setlocal_1)
                           (getlocal_1) (pushshort 16711680)
                           (callpropvoid 14 1)
                           (getlocal_1) (pushbyte 20) (pushbyte 20)
                           (pushbyte 10) (pushbyte 10) (callpropvoid 15 4)
                           (getlocal_1) (callpropvoid 16 0)
                           (returnvoid)))
                  '(:nparams 0 :locals 3 :maxstack 8
                    :code ((getlocal_0) (pushscope)
                           (getlocal_0) (constructsuper 0)
                           (findpropstrict 1) (pushstring 8)
                           (callpropvoid 1 1)
                           (getlocal_0) (pushstring 11) (newfunction 6)
                           (callpropvoid 10 2)
                           (getlocal_0) (getproperty 13) (setlocal_1)
                           (getlocal_1) (pushshort 255)
                           (callpropvoid 14 1)
                           (getlocal_1) (pushbyte 40) (pushbyte 40)
                           (pushbyte 10) (pushbyte 10) (callpropvoid 15 4)
                           (getlocal_1) (callpropvoid 16 0)
                           (returnvoid)))
                  '(:nparams 0 :locals 2 :maxstack 6
                    :code ((getlocal_0) (pushscope)
                           (findpropstrict 1) (getlocal_0) (callproperty 12 0)
                           (callpropvoid 1 1)
                           (returnvoid)))
                  '(:nparams 0 :locals 2 :maxstack 4
                    :code ((getlocal_0) (pushscope)
                           (findpropstrict 1) (pushstring 7)
                           (callpropvoid 1 1)
                           (returnvoid)))
                  '(:nparams 0 :locals 2 :maxstack 4
                    :code ((getlocal_0) (pushscope)
                           (findpropstrict 1) (pushstring 9)
                           (callpropvoid 1 1)
                           (returnvoid))))
        :classes (list '(:name 2 :super 3 :init 1)
                       '(:name 4 :super 3 :init 2)
                       '(:name 5 :super 3 :init 3))
        :scripts (list '(:init 0 :straits ((:class 2 0) (:class 4 1) (:class 5 2)))))
      :symbols '((0 "Main") (2 "ClipA") (3 "ClipB"))
      :frames 3
      :extra-tags (list sprite-a sprite-b place-a show place-b show remove))))
(defconstant +avm2-lifecycle-size+ (length *avm2-lifecycle-swf-bytes*))
(defparameter *avm2-lifecycle-swf*
  (make-array +avm2-lifecycle-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm2-lifecycle-swf-bytes*))

;; An AVM2 placed clip timeline has frame labels on three frames.  Main reads
;; currentFrameLabel, currentLabel and currentFrame and jumps by label.
;; Strings are 1-based: 1 trace, 2 Main, 3 MovieClip, 4 mc, 5 currentFrameLabel,
;; 6 currentLabel, 7 currentFrame, 8 gotoAndStop, 9 gotoAndPlay, 10 start,
;; 11 middle, 12 end, 13 r1, 14 r2, 15 r3.
(defparameter *avm2-label-swf-bytes*
  (let* ((label (lambda (name)
                  (tsw-tag 43 (append (loop for ch across name
                                            collect (char-code ch))
                                      (list 0)))))
         (show (tsw-tag 1 nil))
         (sprite (tsw-tag 39 (append (tsw-u16 2) (tsw-u16 3)
                                     (funcall label "start") show
                                     (funcall label "middle") show
                                     (funcall label "end") show
                                     (tsw-tag 0 nil))))
         (place (tsw-tag 26 (append (list 38 1 0 2 0) (tsw-matrix-identity)
                                    (loop for ch across "mc"
                                          collect (char-code ch))
                                    (list 0)))))
    (isa.avm2:avm2-swf-bytes
      (isa.avm2:avm2-abc-bytes
        :strings '("trace" "Main" "MovieClip" "mc" "currentFrameLabel"
                   "currentLabel" "currentFrame" "gotoAndStop" "gotoAndPlay"
                   "start" "middle" "end" "play" "addEventListener"
                   "enterFrame")
        :namespaces '((22 1))
        :multinames (loop for i from 1 to 15 collect (list 7 1 i))
        :methods (list
                  '(:nparams 0 :locals 2 :maxstack 2
                    :code ((returnvoid)))
                  '(:nparams 0 :locals 2 :maxstack 8
                    :code ((getlocal_0) (pushscope)
                           (getlocal_0) (constructsuper 0)
                           (findpropstrict 1) (getlocal_0) (getproperty 4)
                           (getproperty 5) (callpropvoid 1 1)
                           (findpropstrict 1) (getlocal_0) (getproperty 4)
                           (getproperty 6) (callpropvoid 1 1)
                           (findpropstrict 1) (getlocal_0) (getproperty 4)
                           (getproperty 7) (callpropvoid 1 1)
                           (getlocal_0) (getproperty 4) (pushstring 11)
                           (callpropvoid 8 1)
                           (findpropstrict 1) (getlocal_0) (getproperty 4)
                           (getproperty 5) (callpropvoid 1 1)
                           (findpropstrict 1) (getlocal_0) (getproperty 4)
                           (getproperty 6) (callpropvoid 1 1)
                           (findpropstrict 1) (getlocal_0) (getproperty 4)
                           (getproperty 7) (callpropvoid 1 1)
                           (getlocal_0) (getproperty 4) (pushstring 12)
                           (callpropvoid 9 1)
                           (findpropstrict 1) (getlocal_0) (getproperty 4)
                           (getproperty 5) (callpropvoid 1 1)
                           (findpropstrict 1) (getlocal_0) (getproperty 4)
                           (getproperty 6) (callpropvoid 1 1)
                           (findpropstrict 1) (getlocal_0) (getproperty 4)
                           (getproperty 7) (callpropvoid 1 1)
                           (getlocal_0) (getproperty 4) (pushstring 10)
                           (callpropvoid 8 1)
                           (findpropstrict 1) (getlocal_0) (getproperty 4)
                           (getproperty 5) (callpropvoid 1 1)
                           (findpropstrict 1) (getlocal_0) (getproperty 4)
                           (getproperty 6) (callpropvoid 1 1)
                           (findpropstrict 1) (getlocal_0) (getproperty 4)
                           (getproperty 7) (callpropvoid 1 1)
                           (getlocal_0) (getproperty 4) (callpropvoid 13 0)
                           (getlocal_0) (pushstring 15) (newfunction 2)
                           (callpropvoid 14 2)
                           (returnvoid)))
                  '(:nparams 0 :locals 2 :maxstack 8
                    :code ((getlocal_0) (pushscope)
                           (findpropstrict 1) (getlocal_0) (getproperty 4)
                           (getproperty 5) (callpropvoid 1 1)
                           (findpropstrict 1) (getlocal_0) (getproperty 4)
                           (getproperty 6) (callpropvoid 1 1)
                           (findpropstrict 1) (getlocal_0) (getproperty 4)
                           (getproperty 7) (callpropvoid 1 1)
                           (returnvoid))))
        :classes (list '(:name 2 :super 3 :init 1))
        :scripts (list '(:init 0 :straits ((:class 2 0)))))
      :symbols '((0 "Main"))
      :extra-tags (list sprite place))))
(defconstant +avm2-label-size+ (length *avm2-label-swf-bytes*))
(defparameter *avm2-label-swf*
  (make-array +avm2-label-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm2-label-swf-bytes*))

;; A detached AVM2 placed clip keeps its last frame, total and labels after the
;; timeline removes it.  Main saves this.mc in this.old and traces old on each
;; enterFrame while the placed four-frame clip advances and is removed.
;; Strings are 1-based: 1 trace, 2 Main, 3 MovieClip, 4 mc, 5 old,
;; 6 currentFrameLabel, 7 currentLabel, 8 currentFrame, 9 totalFrames,
;; 10 addEventListener, 11 enterFrame, 12 first, 13 second, 14 third, 15 fourth.
(defparameter *avm2-detach-label-swf-bytes*
  (let* ((label (lambda (name)
                  (tsw-tag 43 (append (loop for ch across name
                                            collect (char-code ch))
                                      (list 0)))))
         (show (tsw-tag 1 nil))
         (sprite (tsw-tag 39 (append (tsw-u16 2) (tsw-u16 4)
                                     (funcall label "first") show
                                     (funcall label "second") show
                                     (funcall label "third") show
                                     (funcall label "fourth") show
                                     (tsw-tag 0 nil))))
         (place (tsw-tag 26 (append (list 38 1 0 2 0) (tsw-matrix-identity)
                                    (loop for ch across "mc"
                                          collect (char-code ch))
                                    (list 0))))
         (remove (tsw-tag 28 (tsw-u16 1))))
    (isa.avm2:avm2-swf-bytes
      (isa.avm2:avm2-abc-bytes
        :strings '("trace" "Main" "MovieClip" "mc" "old"
                   "currentFrameLabel" "currentLabel" "currentFrame"
                   "totalFrames" "addEventListener" "enterFrame"
                   "first" "second" "third" "fourth")
        :namespaces '((22 1))
        :multinames (loop for i from 1 to 15 collect (list 7 1 i))
        :methods (list
                  '(:nparams 0 :locals 2 :maxstack 2
                    :code ((returnvoid)))
                  '(:nparams 0 :locals 2 :maxstack 6
                    :code ((getlocal_0) (pushscope)
                           (getlocal_0) (constructsuper 0)
                           (getlocal_0) (getlocal_0) (getproperty 4)
                           (setproperty 5)
                           (getlocal_0) (pushstring 11) (newfunction 2)
                           (callpropvoid 10 2)
                           (returnvoid)))
                  '(:nparams 0 :locals 2 :maxstack 6
                    :code ((getlocal_0) (pushscope)
                           (findpropstrict 1) (getlocal_0) (getproperty 5)
                           (getproperty 6) (callpropvoid 1 1)
                           (findpropstrict 1) (getlocal_0) (getproperty 5)
                           (getproperty 7) (callpropvoid 1 1)
                           (findpropstrict 1) (getlocal_0) (getproperty 5)
                           (getproperty 8) (callpropvoid 1 1)
                           (findpropstrict 1) (getlocal_0) (getproperty 5)
                           (getproperty 9) (callpropvoid 1 1)
                           (returnvoid))))
        :classes (list '(:name 2 :super 3 :init 1))
        :scripts (list '(:init 0 :straits ((:class 2 0)))))
      :symbols '((0 "Main"))
      :frames 3
      :extra-tags (list sprite place show show remove))))
(defconstant +avm2-detach-label-size+ (length *avm2-detach-label-swf-bytes*))
(defparameter *avm2-detach-label-swf*
  (make-array +avm2-detach-label-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm2-detach-label-swf-bytes*))

;; An AVM2 event dispatched on a nested sprite runs capture listeners from the
;; stage down, target listeners, and bubble listeners back to the stage.
;; Strings are 1-based: 1 trace, 2 Main, 3 MovieClip, 4 Sprite, 5 stage,
;; 6 name, 7 root, 8 outer, 9 inner, 10 addChild, 11 addEventListener, 12 ping,
;; 13 currentTarget, 14 eventPhase, 15 target, 16 dispatchEvent, 17 Event,
;; 18 bubbles, 19 cancelable, 20 ev.
(defparameter *avm2-event-bubble-swf-bytes*
  (isa.avm2:avm2-swf-bytes
    (isa.avm2:avm2-abc-bytes
      :strings '("trace" "Main" "MovieClip" "Sprite" "stage" "name" "root"
                 "outer" "inner" "addChild" "addEventListener" "ping"
                 "currentTarget" "eventPhase" "target" "dispatchEvent"
                 "Event" "bubbles" "cancelable" "ev")
      :namespaces '((22 1))
      :multinames (loop for i from 1 to 20 collect (list 7 1 i))
      :methods (list
                '(:nparams 0 :locals 2 :maxstack 2
                  :code ((returnvoid)))
                '(:nparams 0 :locals 6 :maxstack 8
                  :code ((getlocal_0) (pushscope)
                         (getlocal_0) (constructsuper 0)
                         (getlocal_0) (pushstring 7) (setproperty 6)
                         (getlocal_0) (getproperty 5) (setlocal_1)
                         (getlocal_1) (pushstring 5) (setproperty 6)
                         (findpropstrict 4) (constructprop 4 0) (setlocal_2)
                         (getlocal_2) (pushstring 8) (setproperty 6)
                         (getlocal_0) (getlocal_2) (callpropvoid 10 1)
                         (findpropstrict 4) (constructprop 4 0) (setlocal_3)
                         (getlocal_3) (pushstring 9) (setproperty 6)
                         (getlocal_2) (getlocal_3) (callpropvoid 10 1)
                         (newfunction 2) (setlocal 4)
                         (getlocal_1) (pushstring 12) (getlocal 4) (pushtrue)
                         (callpropvoid 11 3)
                         (getlocal_1) (pushstring 12) (getlocal 4) (pushfalse)
                         (callpropvoid 11 3)
                         (getlocal_0) (pushstring 12) (getlocal 4) (pushtrue)
                         (callpropvoid 11 3)
                         (getlocal_0) (pushstring 12) (getlocal 4) (pushfalse)
                         (callpropvoid 11 3)
                         (getlocal_2) (pushstring 12) (getlocal 4) (pushtrue)
                         (callpropvoid 11 3)
                         (getlocal_2) (pushstring 12) (getlocal 4) (pushfalse)
                         (callpropvoid 11 3)
                         (getlocal_3) (pushstring 12) (getlocal 4) (pushtrue)
                         (callpropvoid 11 3)
                         (getlocal_3) (pushstring 12) (getlocal 4) (pushfalse)
                         (callpropvoid 11 3)
                         (findpropstrict 17) (pushstring 12) (pushtrue)
                         (pushtrue) (constructprop 17 3) (setlocal 5)
                         (getlocal_3) (getlocal 5) (callpropvoid 16 1)
                         (returnvoid)))
                '(:nparams 1 :locals 2 :maxstack 8
                  :code ((getlocal_0) (pushscope)
                         (findpropstrict 1)
                         (getlocal_1) (getproperty 13) (getproperty 6)
                         (getlocal_1) (getproperty 14)
                         (getlocal_1) (getproperty 15) (getproperty 6)
                         (getlocal_1) (getproperty 18)
                         (getlocal_1) (getproperty 19)
                         (callpropvoid 1 5)
                         (returnvoid))))
      :classes (list '(:name 2 :super 3 :init 1))
      :scripts (list '(:init 0 :straits ((:class 2 0)))))
    :symbols '((0 "Main"))))
(defconstant +avm2-event-bubble-size+ (length *avm2-event-bubble-swf-bytes*))
(defparameter *avm2-event-bubble-swf*
  (make-array +avm2-event-bubble-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm2-event-bubble-swf-bytes*))

;; A capture listener on an ancestor calls stopPropagation at its node.  The
;; remaining listener on that node still runs, and target and bubble listeners
;; do not.  Strings are 1-based: 1 trace, 2 Main, 3 MovieClip, 4 Sprite,
;; 5 stage, 6 name, 7 root, 8 outer, 9 inner, 10 addChild, 11 addEventListener,
;; 12 halt, 13 currentTarget, 14 eventPhase, 15 target, 16 dispatchEvent,
;; 17 Event, 18 stop, 19 stopPropagation.
(defparameter *avm2-event-stop-swf-bytes*
  (isa.avm2:avm2-swf-bytes
    (isa.avm2:avm2-abc-bytes
      :strings '("trace" "Main" "MovieClip" "Sprite" "stage" "name" "root"
                 "outer" "inner" "addChild" "addEventListener" "halt"
                 "currentTarget" "eventPhase" "target" "dispatchEvent"
                 "Event" "stop" "stopPropagation")
      :namespaces '((22 1))
      :multinames (loop for i from 1 to 19 collect (list 7 1 i))
      :methods (list
                '(:nparams 0 :locals 2 :maxstack 2
                  :code ((returnvoid)))
                '(:nparams 0 :locals 7 :maxstack 8
                  :code ((getlocal_0) (pushscope)
                         (getlocal_0) (constructsuper 0)
                         (getlocal_0) (pushstring 7) (setproperty 6)
                         (getlocal_0) (getproperty 5) (setlocal_1)
                         (getlocal_1) (pushstring 5) (setproperty 6)
                         (findpropstrict 4) (constructprop 4 0) (setlocal_2)
                         (getlocal_2) (pushstring 8) (setproperty 6)
                         (getlocal_0) (getlocal_2) (callpropvoid 10 1)
                         (findpropstrict 4) (constructprop 4 0) (setlocal_3)
                         (getlocal_3) (pushstring 9) (setproperty 6)
                         (getlocal_2) (getlocal_3) (callpropvoid 10 1)
                         (newfunction 2) (setlocal 4)
                         (newfunction 3) (setlocal 5)
                         ;; stage and root capture
                         (getlocal_1) (pushstring 12) (getlocal 4) (pushtrue)
                         (callpropvoid 11 3)
                         (getlocal_0) (pushstring 12) (getlocal 4) (pushtrue)
                         (callpropvoid 11 3)
                         ;; outer capture: stopper first, then generic
                         (getlocal_2) (pushstring 12) (getlocal 5) (pushtrue)
                         (callpropvoid 11 3)
                         (getlocal_2) (pushstring 12) (getlocal 4) (pushtrue)
                         (callpropvoid 11 3)
                         ;; inner, outer, root and stage bubble listeners
                         (getlocal_3) (pushstring 12) (getlocal 4) (pushfalse)
                         (callpropvoid 11 3)
                         (getlocal_2) (pushstring 12) (getlocal 4) (pushfalse)
                         (callpropvoid 11 3)
                         (getlocal_0) (pushstring 12) (getlocal 4) (pushfalse)
                         (callpropvoid 11 3)
                         (getlocal_1) (pushstring 12) (getlocal 4) (pushfalse)
                         (callpropvoid 11 3)
                         (findpropstrict 17) (pushstring 12) (pushtrue)
                         (pushtrue) (constructprop 17 3) (setlocal 6)
                         (getlocal_3) (getlocal 6) (callpropvoid 16 1)
                         (returnvoid)))
                '(:nparams 1 :locals 2 :maxstack 6
                  :code ((getlocal_0) (pushscope)
                         (findpropstrict 1)
                         (getlocal_1) (getproperty 13) (getproperty 6)
                         (getlocal_1) (getproperty 14)
                         (getlocal_1) (getproperty 15) (getproperty 6)
                         (callpropvoid 1 3)
                         (returnvoid)))
                '(:nparams 1 :locals 2 :maxstack 4
                  :code ((getlocal_0) (pushscope)
                         (findpropstrict 1) (pushstring 18)
                         (callpropvoid 1 1)
                         (getlocal_1) (callpropvoid 19 0)
                         (returnvoid))))
      :classes (list '(:name 2 :super 3 :init 1))
      :scripts (list '(:init 0 :straits ((:class 2 0)))))
    :symbols '((0 "Main"))))
(defconstant +avm2-event-stop-size+ (length *avm2-event-stop-swf-bytes*))
(defparameter *avm2-event-stop-swf*
  (make-array +avm2-event-stop-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm2-event-stop-swf-bytes*))

;; An AVM2 scene of nested transformed Graphics sprites and a hollow bounding
;; box.  Main hit-tests points, then pointer down events resolve the deepest
;; transformed child and bubble to the display root and stage.  Strings are
;; 1-based: 1 trace, 2 Main, 3 MovieClip, 4 Sprite, 5 stage, 6 name, 7 root,
;; 8 parent, 9 child, 10 box, 11 addChild, 12 addEventListener, 13 mouseDown,
;; 14 currentTarget, 15 eventPhase, 16 target, 17 graphics, 18 beginFill,
;; 19 drawRect, 20 endFill, 21 x, 22 y, 23 scaleX, 24 hitTestPoint,
;; 25 child-true, 26 parent-true, 27 child-out, 28 gap-bounds, 29 gap-shape,
;; 30 box-in, 31 box-out.
(defparameter *avm2-hit-swf-bytes*
  (isa.avm2:avm2-swf-bytes
    (isa.avm2:avm2-abc-bytes
      :strings '("trace" "Main" "MovieClip" "Sprite" "stage" "name" "root"
                 "parent" "child" "box" "addChild" "addEventListener"
                 "mouseDown" "currentTarget" "eventPhase" "target" "graphics"
                 "beginFill" "drawRect" "endFill" "x" "y" "scaleX"
                 "hitTestPoint" "child-true" "parent-true" "child-out"
                 "gap-bounds" "gap-shape" "box-in" "box-out")
      :namespaces '((22 1))
      :multinames (loop for i from 1 to 31 collect (list 7 1 i))
      :methods (list
                '(:nparams 0 :locals 2 :maxstack 2
                  :code ((returnvoid)))
                '(:nparams 0 :locals 7 :maxstack 8
                  :code ((getlocal_0) (pushscope)
                         (getlocal_0) (constructsuper 0)
                         (getlocal_0) (pushstring 7) (setproperty 6)
                         (getlocal_0) (getproperty 5) (setlocal_1)
                         (getlocal_1) (pushstring 5) (setproperty 6)
                         (findpropstrict 4) (constructprop 4 0) (setlocal_2)
                         (getlocal_2) (pushstring 8) (setproperty 6)
                         (getlocal_2) (pushbyte 10) (setproperty 21)
                         (getlocal_2) (pushbyte 10) (setproperty 22)
                         (getlocal_2) (pushbyte 2) (setproperty 23)
                         (getlocal_2) (getproperty 17) (setlocal 5)
                         (getlocal 5) (pushshort 16711680) (callpropvoid 18 1)
                         (getlocal 5) (pushbyte 5) (pushbyte 5)
                         (pushbyte 10) (pushbyte 10) (callpropvoid 19 4)
                         (getlocal 5) (callpropvoid 20 0)
                         (getlocal_0) (getlocal_2) (callpropvoid 11 1)
                         (findpropstrict 4) (constructprop 4 0) (setlocal_3)
                         (getlocal_3) (pushstring 9) (setproperty 6)
                         (getlocal_3) (pushbyte 2) (setproperty 21)
                         (getlocal_3) (pushbyte 3) (setproperty 22)
                         (getlocal_3) (getproperty 17) (setlocal 5)
                         (getlocal 5) (pushshort 65280) (callpropvoid 18 1)
                         (getlocal 5) (pushbyte 1) (pushbyte 1)
                         (pushbyte 4) (pushbyte 4) (callpropvoid 19 4)
                         (getlocal 5) (callpropvoid 20 0)
                         (getlocal_2) (getlocal_3) (callpropvoid 11 1)
                         (findpropstrict 4) (constructprop 4 0) (setlocal 4)
                         (getlocal 4) (pushstring 10) (setproperty 6)
                         (getlocal 4) (pushbyte 50) (setproperty 21)
                         (getlocal 4) (getproperty 17) (setlocal 5)
                         (getlocal 5) (pushshort 255) (callpropvoid 18 1)
                         (getlocal 5) (pushbyte 0) (pushbyte 0)
                         (pushbyte 5) (pushbyte 20) (callpropvoid 19 4)
                         (getlocal 5) (pushbyte 15) (pushbyte 0)
                         (pushbyte 5) (pushbyte 20) (callpropvoid 19 4)
                         (getlocal 5) (callpropvoid 20 0)
                         (getlocal_0) (getlocal 4) (callpropvoid 11 1)
                         (newfunction 2) (setlocal 6)
                         (getlocal_3) (pushstring 13) (getlocal 6) (pushfalse)
                         (callpropvoid 12 3)
                         (getlocal_2) (pushstring 13) (getlocal 6) (pushfalse)
                         (callpropvoid 12 3)
                         (getlocal_0) (pushstring 13) (getlocal 6) (pushfalse)
                         (callpropvoid 12 3)
                         (getlocal_1) (pushstring 13) (getlocal 6) (pushfalse)
                         (callpropvoid 12 3)
                         ;; child hit inside its scaled shape
                         (findpropstrict 1) (pushstring 25)
                         (getlocal_3) (pushbyte 17) (pushbyte 15) (pushtrue)
                         (callproperty 24 3) (callpropvoid 1 2)
                         ;; parent local rectangle hit at 25,16
                         (findpropstrict 1) (pushstring 26)
                         (getlocal_2) (pushbyte 25) (pushbyte 16) (pushtrue)
                         (callproperty 24 3) (callpropvoid 1 2)
                         ;; child shape misses 25,16 even though parent rect hits
                         (findpropstrict 1) (pushstring 27)
                         (getlocal_3) (pushbyte 25) (pushbyte 16) (pushtrue)
                         (callproperty 24 3) (callpropvoid 1 2)
                         ;; hollow box bounds hit the gap, shape test does not
                         (findpropstrict 1) (pushstring 28)
                         (getlocal 4) (pushbyte 60) (pushbyte 10) (pushfalse)
                         (callproperty 24 3) (callpropvoid 1 2)
                         (findpropstrict 1) (pushstring 29)
                         (getlocal 4) (pushbyte 60) (pushbyte 10) (pushtrue)
                         (callproperty 24 3) (callpropvoid 1 2)
                         (findpropstrict 1) (pushstring 30)
                         (getlocal 4) (pushbyte 52) (pushbyte 2) (pushtrue)
                         (callproperty 24 3) (callpropvoid 1 2)
                         (findpropstrict 1) (pushstring 31)
                         (getlocal 4) (pushbyte 72) (pushbyte 10) (pushtrue)
                         (callproperty 24 3) (callpropvoid 1 2)
                         (returnvoid)))
                '(:nparams 1 :locals 2 :maxstack 6
                  :code ((getlocal_0) (pushscope)
                         (findpropstrict 1)
                         (getlocal_1) (getproperty 14) (getproperty 6)
                         (getlocal_1) (getproperty 15)
                         (getlocal_1) (getproperty 16) (getproperty 6)
                         (callpropvoid 1 3)
                         (returnvoid))))
      :classes (list '(:name 2 :super 3 :init 1))
      :scripts (list '(:init 0 :straits ((:class 2 0)))))
    :symbols '((0 "Main"))))
(defconstant +avm2-hit-size+ (length *avm2-hit-swf-bytes*))
(defparameter *avm2-hit-swf*
  (make-array +avm2-hit-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm2-hit-swf-bytes*))

;; An AVM2 document with a placed timeline sprite holding a red shape and a
;; fallback-font TextField.  Hit tests cover the placed clip's translated
;; timeline shape and the TextField's glyph pixels, then pointer clicks resolve
;; both as event targets.  Strings are 1-based: 1 trace, 2 Main, 3 MovieClip,
;; 4 placed, 5 TextField, 6 text, 7 name, 8 root, 9 field, 10 HI, 11 x, 12 y,
;; 13 addChild, 14 addEventListener, 15 mouseDown, 16 hitTestPoint,
;; 17 placed-in, 18 placed-out, 19 field-glyph-in, 20 field-gap,
;; 21 field-bounds-in, 22 field-out, 23 currentTarget, 24 eventPhase, 25 target,
;; 26 stage.
(defparameter *avm2-place-hit-swf-bytes*
  (let* ((shape (tsw-tag 2 (append (tsw-u16 1) (tsw-rect 100 500 100 500)
                                   (list 1 0 255 0 0) (list 0) (list #x10)
                                   (tsw-square-records 100 100 400))))
         (place-inner (tsw-tag 26 (list 2 1 0 1 0)))
         (show (tsw-tag 1 nil))
         (sprite (tsw-tag 39 (append (tsw-u16 2) (tsw-u16 1)
                                     place-inner show (tsw-tag 0 nil))))
         (place (tsw-tag 26 (append (list 38 1 0 2 0)
                                    (tsw-matrix-translate 200 120)
                                    (loop for ch across "placed"
                                          collect (char-code ch))
                                    (list 0)))))
    (isa.avm2:avm2-swf-bytes
      (isa.avm2:avm2-abc-bytes
        :strings '("trace" "Main" "MovieClip" "placed" "TextField"
                   "text" "name" "root" "field" "HI" "x" "y" "addChild"
                   "addEventListener" "mouseDown" "hitTestPoint"
                   "placed-in" "placed-out" "field-glyph-in" "field-gap"
                   "field-bounds-in" "field-out" "currentTarget" "eventPhase"
                   "target" "stage")
        :namespaces '((22 1))
        :multinames (loop for i from 1 to 26 collect (list 7 1 i))
        :methods (list
                  '(:nparams 0 :locals 2 :maxstack 2
                    :code ((returnvoid)))
                  '(:nparams 0 :locals 4 :maxstack 8
                    :code ((getlocal_0) (pushscope)
                           (getlocal_0) (constructsuper 0)
                           (getlocal_0) (pushstring 8) (setproperty 7)
                           (getlocal_0) (getproperty 26) (setlocal_1)
                           (getlocal_1) (pushstring 26) (setproperty 7)
                           (findpropstrict 5) (constructprop 5 0) (setlocal_2)
                           (getlocal_2) (pushstring 10) (setproperty 6)
                           (getlocal_2) (pushbyte 80) (setproperty 11)
                           (getlocal_2) (pushbyte 50) (setproperty 12)
                           (getlocal_2) (pushstring 9) (setproperty 7)
                           (getlocal_0) (getlocal_2) (callpropvoid 13 1)
                           (newfunction 2) (setlocal_3)
                           (getlocal_2) (pushstring 15) (getlocal_3) (pushfalse)
                           (callpropvoid 14 3)
                           (getlocal_0) (getproperty 4) (pushstring 15)
                           (getlocal_3) (pushfalse) (callpropvoid 14 3)
                           (getlocal_0) (pushstring 15) (getlocal_3) (pushfalse)
                           (callpropvoid 14 3)
                           (getlocal_1) (pushstring 15) (getlocal_3) (pushfalse)
                           (callpropvoid 14 3)
                           ;; placed timeline clip at stage 20,15
                           (findpropstrict 1) (pushstring 17)
                           (getlocal_0) (getproperty 4)
                           (pushbyte 20) (pushbyte 15) (pushtrue)
                           (callproperty 16 3) (callpropvoid 1 2)
                           (findpropstrict 1) (pushstring 18)
                           (getlocal_0) (getproperty 4)
                           (pushbyte 50) (pushbyte 50) (pushtrue)
                           (callproperty 16 3) (callpropvoid 1 2)
                           ;; TextField glyph pixel at 84,50, gap at 86,50
                           (findpropstrict 1) (pushstring 19)
                           (getlocal_2) (pushbyte 84) (pushbyte 50) (pushtrue)
                           (callproperty 16 3) (callpropvoid 1 2)
                           (findpropstrict 1) (pushstring 20)
                           (getlocal_2) (pushbyte 86) (pushbyte 50) (pushtrue)
                           (callproperty 16 3) (callpropvoid 1 2)
                           (findpropstrict 1) (pushstring 21)
                           (getlocal_2) (pushbyte 86) (pushbyte 50) (pushfalse)
                           (callproperty 16 3) (callpropvoid 1 2)
                           (findpropstrict 1) (pushstring 22)
                           (getlocal_2) (pushbyte 100) (pushbyte 50) (pushfalse)
                           (callproperty 16 3) (callpropvoid 1 2)
                           (returnvoid)))
                  '(:nparams 1 :locals 2 :maxstack 6
                    :code ((getlocal_0) (pushscope)
                           (findpropstrict 1)
                           (getlocal_1) (getproperty 23) (getproperty 7)
                           (getlocal_1) (getproperty 24)
                           (getlocal_1) (getproperty 25) (getproperty 7)
                           (callpropvoid 1 3)
                           (returnvoid))))
        :classes (list '(:name 2 :super 3 :init 1))
        :scripts (list '(:init 0 :straits ((:class 2 0)))))
      :symbols '((0 "Main"))
      :extra-tags (list shape sprite place))))
(defconstant +avm2-place-hit-size+ (length *avm2-place-hit-swf-bytes*))
(defparameter *avm2-place-hit-swf*
  (make-array +avm2-place-hit-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm2-place-hit-swf-bytes*))

;; An AVM2 scene with three masked sprites.  A red 100 x 100 sprite is masked by
;; a green 40 x 100 sibling.  A blue 100 x 60 sprite has an alpha-0 mask, so it
;; never draws or hits.  A yellow 60 x 60 sprite has an outer green 40 x 60 mask
;; which itself has an inner 20 x 60 mask, leaving 20 x 60 visible.  A cyan
;; target is masked by two separated green rectangles so bounds and shape mask
;; hit queries differ.  Strings are 1-based: 1 stage, 2 trace, 3 Main, 4 MovieClip,
;; 5 Sprite, 6 name, 7 root, 8 addChild, 9 graphics, 10 beginFill, 11 drawRect,
;; 12 endFill, 13 x, 14 y, 15 mask, 16 hitTestPoint, 17 mask-in, 18 mask-out,
;; 19 shape-out, 20 alpha-out, 21 nested-in, 22 nested-out, 23 bounds-in,
;; 24 shape-gap.
(defparameter *avm2-mask-swf-bytes*
  (isa.avm2:avm2-swf-bytes
    (isa.avm2:avm2-abc-bytes
      :strings '("stage" "trace" "Main" "MovieClip" "Sprite" "name" "root"
                 "addChild" "graphics" "beginFill" "drawRect" "endFill"
                 "x" "y" "mask" "hitTestPoint" "mask-in" "mask-out" "shape-out"
                 "alpha-out" "nested-in" "nested-out" "bounds-in" "shape-gap")
      :namespaces '((22 1))
      :multinames (loop for i from 1 to 24 collect (list 7 1 i))
      :methods (list
                '(:nparams 0 :locals 2 :maxstack 2
                  :code ((returnvoid)))
                '(:nparams 0 :locals 7 :maxstack 8
                  :code ((getlocal_0) (pushscope)
                         (getlocal_0) (constructsuper 0)
                         (getlocal_0) (pushstring 7) (setproperty 6)
                         (getlocal_0) (getproperty 1) (setlocal_1)
                         (getlocal_1) (pushstring 1) (setproperty 6)
                         (findpropstrict 5) (constructprop 5 0) (setlocal_2)
                         (getlocal_2) (pushbyte 20) (setproperty 13)
                         (getlocal_2) (pushbyte 20) (setproperty 14)
                         (getlocal_2) (getproperty 9) (setlocal_3)
                         (getlocal_3) (pushshort 16711680) (callpropvoid 10 1)
                         (getlocal_3) (pushbyte 0) (pushbyte 0)
                         (pushbyte 100) (pushbyte 100) (callpropvoid 11 4)
                         (getlocal_3) (callpropvoid 12 0)
                         (findpropstrict 5) (constructprop 5 0) (setlocal 4)
                         (getlocal 4) (pushbyte 20) (setproperty 13)
                         (getlocal 4) (pushbyte 20) (setproperty 14)
                         (getlocal 4) (getproperty 9) (setlocal 5)
                         (getlocal 5) (pushshort 65280) (callpropvoid 10 1)
                         (getlocal 5) (pushbyte 0) (pushbyte 0)
                         (pushbyte 40) (pushbyte 100) (callpropvoid 11 4)
                         (getlocal 5) (callpropvoid 12 0)
                         (getlocal_2) (getlocal 4) (setproperty 15)
                         (getlocal_0) (getlocal_2) (callpropvoid 8 1)
                         (getlocal_0) (getlocal 4) (callpropvoid 8 1)
                         (findpropstrict 2) (pushstring 17)
                         (getlocal_2) (pushbyte 30) (pushbyte 30) (pushtrue)
                         (callproperty 16 3) (callpropvoid 2 2)
                         (findpropstrict 2) (pushstring 18)
                         (getlocal_2) (pushbyte 80) (pushbyte 30) (pushtrue)
                         (callproperty 16 3) (callpropvoid 2 2)
                         (findpropstrict 2) (pushstring 19)
                         (getlocal_2) (pushshort 130) (pushbyte 30) (pushtrue)
                         (callproperty 16 3) (callpropvoid 2 2)
                         ;; blue sprite with a transparent mask never shows
                         (findpropstrict 5) (constructprop 5 0) (setlocal_2)
                         (getlocal_2) (pushbyte 20) (setproperty 13)
                         (getlocal_2) (pushshort 130) (setproperty 14)
                         (getlocal_2) (getproperty 9) (setlocal_3)
                         (getlocal_3) (pushshort 255) (callpropvoid 10 1)
                         (getlocal_3) (pushbyte 0) (pushbyte 0)
                         (pushbyte 100) (pushbyte 60) (callpropvoid 11 4)
                         (getlocal_3) (callpropvoid 12 0)
                         (findpropstrict 5) (constructprop 5 0) (setlocal 4)
                         (getlocal 4) (pushbyte 20) (setproperty 13)
                         (getlocal 4) (pushshort 130) (setproperty 14)
                         (getlocal 4) (getproperty 9) (setlocal 5)
                         (getlocal 5) (pushbyte 0) (pushbyte 0) (callpropvoid 10 2)
                         (getlocal 5) (pushbyte 0) (pushbyte 0)
                         (pushbyte 100) (pushbyte 60) (callpropvoid 11 4)
                         (getlocal 5) (callpropvoid 12 0)
                         (getlocal_2) (getlocal 4) (setproperty 15)
                         (getlocal_0) (getlocal_2) (callpropvoid 8 1)
                         (getlocal_0) (getlocal 4) (callpropvoid 8 1)
                         (findpropstrict 2) (pushstring 20)
                         (getlocal_2) (pushbyte 30) (pushshort 140) (pushtrue)
                         (callproperty 16 3) (callpropvoid 2 2)
                         ;; yellow sprite masked by a mask that has its own mask
                         (findpropstrict 5) (constructprop 5 0) (setlocal 6)
                         (getlocal 6) (pushshort 130) (setproperty 13)
                         (getlocal 6) (pushbyte 20) (setproperty 14)
                         (getlocal 6) (getproperty 9) (setlocal_3)
                         (getlocal_3) (pushshort 16776960) (callpropvoid 10 1)
                         (getlocal_3) (pushbyte 0) (pushbyte 0)
                         (pushbyte 60) (pushbyte 60) (callpropvoid 11 4)
                         (getlocal_3) (callpropvoid 12 0)
                         (findpropstrict 5) (constructprop 5 0) (setlocal 4)
                         (getlocal 4) (pushshort 130) (setproperty 13)
                         (getlocal 4) (pushbyte 20) (setproperty 14)
                         (getlocal 4) (getproperty 9) (setlocal_3)
                         (getlocal_3) (pushshort 65280) (callpropvoid 10 1)
                         (getlocal_3) (pushbyte 0) (pushbyte 0)
                         (pushbyte 40) (pushbyte 60) (callpropvoid 11 4)
                         (getlocal_3) (callpropvoid 12 0)
                         (getlocal 6) (getlocal 4) (setproperty 15)
                         (getlocal_0) (getlocal 6) (callpropvoid 8 1)
                         (findpropstrict 5) (constructprop 5 0) (setlocal_2)
                         (getlocal_2) (pushshort 130) (setproperty 13)
                         (getlocal_2) (pushbyte 20) (setproperty 14)
                         (getlocal_2) (getproperty 9) (setlocal_3)
                         (getlocal_3) (pushshort 65280) (callpropvoid 10 1)
                         (getlocal_3) (pushbyte 0) (pushbyte 0)
                         (pushbyte 20) (pushbyte 60) (callpropvoid 11 4)
                         (getlocal_3) (callpropvoid 12 0)
                         (getlocal 4) (getlocal_2) (setproperty 15)
                         (getlocal_0) (getlocal 4) (callpropvoid 8 1)
                         (getlocal_0) (getlocal_2) (callpropvoid 8 1)
                         (findpropstrict 2) (pushstring 21)
                         (getlocal 6) (pushshort 140) (pushbyte 30) (pushtrue)
                         (callproperty 16 3) (callpropvoid 2 2)
                         (findpropstrict 2) (pushstring 22)
                         (getlocal 6) (pushshort 160) (pushbyte 30) (pushtrue)
                         (callproperty 16 3) (callpropvoid 2 2)
                         ;; cyan target with a two-rectangle mask and a gap
                         (findpropstrict 5) (constructprop 5 0) (setlocal_2)
                         (getlocal_2) (pushshort 180) (setproperty 13)
                         (getlocal_2) (pushbyte 20) (setproperty 14)
                         (getlocal_2) (getproperty 9) (setlocal_3)
                         (getlocal_3) (pushshort 16711935) (callpropvoid 10 1)
                         (getlocal_3) (pushbyte 0) (pushbyte 0)
                         (pushbyte 30) (pushbyte 20) (callpropvoid 11 4)
                         (getlocal_3) (callpropvoid 12 0)
                         (findpropstrict 5) (constructprop 5 0) (setlocal 4)
                         (getlocal 4) (pushshort 185) (setproperty 13)
                         (getlocal 4) (pushbyte 20) (setproperty 14)
                         (getlocal 4) (getproperty 9) (setlocal_3)
                         (getlocal_3) (pushshort 65280) (callpropvoid 10 1)
                         (getlocal_3) (pushbyte 0) (pushbyte 0)
                         (pushbyte 5) (pushbyte 20) (callpropvoid 11 4)
                         (getlocal_3) (pushbyte 15) (pushbyte 0)
                         (pushbyte 5) (pushbyte 20) (callpropvoid 11 4)
                         (getlocal_3) (callpropvoid 12 0)
                         (getlocal_2) (getlocal 4) (setproperty 15)
                         (getlocal_0) (getlocal_2) (callpropvoid 8 1)
                         (getlocal_0) (getlocal 4) (callpropvoid 8 1)
                         (findpropstrict 2) (pushstring 23)
                         (getlocal_2) (pushshort 195) (pushbyte 30) (pushfalse)
                         (callproperty 16 3) (callpropvoid 2 2)
                         (findpropstrict 2) (pushstring 24)
                         (getlocal_2) (pushshort 195) (pushbyte 30) (pushtrue)
                         (callproperty 16 3) (callpropvoid 2 2)
                         (returnvoid))))
      :classes (list '(:name 3 :super 4 :init 1))
      :scripts (list '(:init 0 :straits ((:class 3 0)))))
    :symbols '((0 "Main"))))
(defconstant +avm2-mask-size+ (length *avm2-mask-swf-bytes*))
(defparameter *avm2-mask-swf*
  (make-array +avm2-mask-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm2-mask-swf-bytes*))

;; An AVM2 document with a DefineFont2 named TestFont and two red TextFields:
;; "A" at 10,10 in size 12, and eight "A" glyphs at 10,50 in size 60 so the
;; text spans more than 256 pixels.  Hit tests probe glyph pixels and gaps
;; inside both fields.  Strings are 1-based: 1 stage, 2 trace, 3 TextField,
;; 4 text, 5 A, 6 x, 7 y, 8 textColor, 9 addChild, 10 defaultTextFormat,
;; 11 TextFormat, 12 font, 13 TestFont, 14 size, 15 hitTestPoint, 16 glyph-in,
;; 17 glyph-gap, 18 glyph-edge, 19 glyph-out, 20 AAAAAAAA, 21 big-in,
;; 22 big-gap, 23 big-out.
(defparameter *avm2-font-hit-swf-bytes*
  (let* ((glyph (append (list #x10) (tsw-font-records)))
         (nlen 8)
         (goff 4)
         (ctoff (+ goff (length glyph)))
         (font (tsw-tag 48 (append (tsw-u16 8) (list 0 0 nlen)
                                   (loop for ch across "TestFont" collect (char-code ch))
                                   (tsw-u16 1) (tsw-u16 goff) (tsw-u16 ctoff)
                                   glyph (list 1 65)))))
    (isa.avm2:avm2-swf-bytes
      (isa.avm2:avm2-abc-bytes
        :strings '("stage" "trace" "TextField" "text" "A" "x" "y" "textColor"
                   "addChild" "defaultTextFormat" "TextFormat" "font"
                   "TestFont" "size" "hitTestPoint" "glyph-in" "glyph-gap"
                   "glyph-edge" "glyph-out" "AAAAAAAA" "big-in" "big-gap"
                   "big-out")
        :namespaces '((22 1))
        :multinames (loop for i from 1 to 23 collect (list 7 1 i))
        :methods (list
                  '(:nparams 0 :locals 5 :maxstack 8
                    :code ((getlex 1) (setlocal_1)
                           (findpropstrict 3) (constructprop 3 0) (setlocal_2)
                           (getlocal_2) (pushstring 5) (setproperty 4)
                           (getlocal_2) (pushbyte 10) (setproperty 6)
                           (getlocal_2) (pushbyte 10) (setproperty 7)
                           (getlocal_2) (pushshort 16711680) (setproperty 8)
                           (findpropstrict 11) (constructprop 11 0) (setlocal_3)
                           (getlocal_3) (pushstring 13) (setproperty 12)
                           (getlocal_3) (pushbyte 12) (setproperty 14)
                           (getlocal_2) (getlocal_3) (setproperty 10)
                           (getlocal_1) (getlocal_2) (callpropvoid 9 1)
                           (findpropstrict 2) (pushstring 16)
                           (getlocal_2) (pushbyte 12) (pushbyte 12) (pushtrue)
                           (callproperty 15 3) (callpropvoid 2 2)
                           (findpropstrict 2) (pushstring 17)
                           (getlocal_2) (pushbyte 16) (pushbyte 12) (pushtrue)
                           (callproperty 15 3) (callpropvoid 2 2)
                           (findpropstrict 2) (pushstring 18)
                           (getlocal_2) (pushbyte 11) (pushbyte 11) (pushtrue)
                           (callproperty 15 3) (callpropvoid 2 2)
                           (findpropstrict 2) (pushstring 19)
                           (getlocal_2) (pushbyte 12) (pushbyte 18) (pushtrue)
                           (callproperty 15 3) (callpropvoid 2 2)
                           (findpropstrict 3) (constructprop 3 0) (setlocal 4)
                           (getlocal 4) (pushstring 20) (setproperty 4)
                           (getlocal 4) (pushbyte 10) (setproperty 6)
                           (getlocal 4) (pushbyte 50) (setproperty 7)
                           (getlocal 4) (pushshort 16711680) (setproperty 8)
                           (findpropstrict 11) (constructprop 11 0) (setlocal_3)
                           (getlocal_3) (pushstring 13) (setproperty 12)
                           (getlocal_3) (pushbyte 60) (setproperty 14)
                           (getlocal 4) (getlocal_3) (setproperty 10)
                           (getlocal_1) (getlocal 4) (callpropvoid 9 1)
                           (findpropstrict 2) (pushstring 21)
                           (getlocal 4) (pushshort 270) (pushbyte 60) (pushtrue)
                           (callproperty 15 3) (callpropvoid 2 2)
                           (findpropstrict 2) (pushstring 22)
                           (getlocal 4) (pushshort 259) (pushbyte 60) (pushtrue)
                           (callproperty 15 3) (callpropvoid 2 2)
                           (findpropstrict 2) (pushstring 23)
                           (getlocal 4) (pushshort 310) (pushbyte 60) (pushtrue)
                           (callproperty 15 3) (callpropvoid 2 2)
                           (returnvoid)))))
      :symbols '((0 "Main"))
      :extra-tags (list font))))
(defconstant +avm2-font-hit-size+ (length *avm2-font-hit-swf-bytes*))
(defparameter *avm2-font-hit-swf*
  (make-array +avm2-font-hit-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm2-font-hit-swf-bytes*))

;; An AVM2 document with two placed timeline clips at identity.  The target
;; clip's timeline is a red 100 x 100 square and its bound object has blue
;; Graphics 100 x 20 across the top.  A green 80 x 80 placed timeline clip is
;; the target's mask, but it lives under a separate placed holder clip, so it
;; is a cross-parent mask.  The green mask clip is hidden, red remains 80 x 60
;; and blue is clipped to 80 x 20.  Hit tests probe inside and outside the mask,
;; the target shape and the holder subtree.  Strings are 1-based: 1 trace,
;; 2 Main, 3 MovieClip, 4 target, 5 mask, 6 graphics, 7 beginFill, 8 drawRect,
;; 9 endFill, 10 hitTestPoint, 11 mask-in, 12 mask-out, 13 shape-out,
;; 14 cutter, 15 holder, 16 holder-out.
(defparameter *avm2-placed-mask-swf-bytes*
  (let* ((red (tsw-tag 2 (append (tsw-u16 1) (tsw-rect 0 2000 0 2000)
                                 (list 2 0 255 0 0) (list 0 255 0 0)
                                 (list 0) (list #x20)
                                 (tsw-square-records 0 0 2000))))
         (green (tsw-tag 2 (append (tsw-u16 3) (tsw-rect 0 1600 0 1600)
                                   (list 2 0 0 255 0) (list 0 0 255 0)
                                   (list 0) (list #x20)
                                   (tsw-square-records 0 0 1600))))
         (show (tsw-tag 1 nil))
         (target-sprite (tsw-tag 39 (append (tsw-u16 2) (tsw-u16 1)
                                            (tsw-tag 26 (list 2 1 0 1 0))
                                            show (tsw-tag 0 nil))))
         (mask-sprite (tsw-tag 39 (append (tsw-u16 4) (tsw-u16 1)
                                          (tsw-tag 26 (list 2 1 0 3 0))
                                          show (tsw-tag 0 nil))))
         (holder-sprite (tsw-tag 39 (append (tsw-u16 5) (tsw-u16 1)
                                            (tsw-tag 26 (append (list 38 1 0 4 0)
                                                               (tsw-matrix-identity)
                                                               (loop for ch across "cutter"
                                                                     collect (char-code ch))
                                                               (list 0)))
                                            show (tsw-tag 0 nil))))
         (place-target (tsw-tag 26 (append (list 38 1 0 2 0)
                                           (tsw-matrix-identity)
                                           (loop for ch across "target"
                                                 collect (char-code ch))
                                           (list 0))))
         (place-holder (tsw-tag 26 (append (list 38 2 0 5 0)
                                           (tsw-matrix-identity)
                                           (loop for ch across "holder"
                                                 collect (char-code ch))
                                           (list 0)))))
    (isa.avm2:avm2-swf-bytes
      (isa.avm2:avm2-abc-bytes
        :strings '("trace" "Main" "MovieClip" "target" "mask" "graphics"
                   "beginFill" "drawRect" "endFill" "hitTestPoint" "mask-in"
                   "mask-out" "shape-out" "cutter" "holder" "holder-out")
        :namespaces '((22 1))
        :multinames (loop for i from 1 to 16 collect (list 7 1 i))
        :methods (list
                  '(:nparams 0 :locals 2 :maxstack 2
                    :code ((returnvoid)))
                  '(:nparams 0 :locals 4 :maxstack 10
                    :code ((getlocal_0) (pushscope)
                           (getlocal_0) (constructsuper 0)
                           (getlocal_0) (getproperty 4) (setlocal_1)
                           (getlocal_0) (getproperty 15) (getproperty 14) (setlocal_2)
                           (getlocal_1) (getlocal_2) (setproperty 5)
                           (getlocal_1) (getproperty 6) (setlocal_3)
                           (getlocal_3) (pushshort 255) (callpropvoid 7 1)
                           (getlocal_3) (pushbyte 0) (pushbyte 0)
                           (pushbyte 100) (pushbyte 20) (callpropvoid 8 4)
                           (getlocal_3) (callpropvoid 9 0)
                           (findpropstrict 1) (pushstring 11)
                           (getlocal_1) (pushbyte 40) (pushbyte 40) (pushtrue)
                           (callproperty 10 3) (callpropvoid 1 2)
                           (findpropstrict 1) (pushstring 12)
                           (getlocal_1) (pushbyte 90) (pushbyte 40) (pushtrue)
                           (callproperty 10 3) (callpropvoid 1 2)
                           (findpropstrict 1) (pushstring 13)
                           (getlocal_1) (pushbyte 40) (pushbyte 100) (pushtrue)
                           (callproperty 10 3) (callpropvoid 1 2)
                           (findpropstrict 1) (pushstring 16)
                           (getlocal_0) (getproperty 15)
                           (pushbyte 40) (pushbyte 40) (pushtrue)
                           (callproperty 10 3) (callpropvoid 1 2)
                           (returnvoid))))
        :classes (list '(:name 2 :super 3 :init 1))
        :scripts (list '(:init 0 :straits ((:class 2 0)))))
      :symbols '((0 "Main"))
      :extra-tags (list red green target-sprite mask-sprite holder-sprite
                        place-target place-holder))))
(defconstant +avm2-placed-mask-size+ (length *avm2-placed-mask-swf-bytes*))
(defparameter *avm2-placed-mask-swf*
  (make-array +avm2-placed-mask-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm2-placed-mask-swf-bytes*))

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun tsw-mouse-pair-code (pname cname x p-enabled p-children c-enabled)
    "bytecode creating a parent Sprite at X and a 20 x 20 red child Sprite"
    (append
      (list '(findpropstrict 4) '(constructprop 4 0) '(setlocal_1)
            '(getlocal_1) (list 'pushstring pname) '(setproperty 6)
            '(getlocal_1) (list 'pushshort x) '(setproperty 17)
            '(getlocal_1) '(pushbyte 10) '(setproperty 18)
            '(findpropstrict 4) '(constructprop 4 0) '(setlocal_2)
            '(getlocal_2) (list 'pushstring cname) '(setproperty 6)
            '(getlocal_2) '(getproperty 8) '(setlocal_3)
            '(getlocal_3) '(pushshort 16711680) '(callpropvoid 9 1)
            '(getlocal_3) '(pushbyte 0) '(pushbyte 0)
            '(pushbyte 20) '(pushbyte 20) '(callpropvoid 10 4)
            '(getlocal_3) '(callpropvoid 11 0))
      (when (not p-enabled)
        (list '(getlocal_1) '(pushfalse) '(setproperty 15)))
      (when (not p-children)
        (list '(getlocal_1) '(pushfalse) '(setproperty 16)))
      (when (not c-enabled)
        (list '(getlocal_2) '(pushfalse) '(setproperty 15)))
      (list '(getlocal_1) '(getlocal_2) '(callpropvoid 12 1)
            '(getlocal_0) '(getlocal_1) '(callpropvoid 12 1)))))
;; An AVM2 document with six parent/child Sprite pairs.  Each child draws a red
;; 20 x 20 square at its parent's (x, 10).  The pairs set different
;; mouseEnabled and mouseChildren combinations to check geometric hitTestPoint
;; unchanged, getter values and mouseDown target resolution.  Strings are
;; 1-based: 1 trace, 2 Main, 3 MovieClip, 4 Sprite, 5 stage, 6 name, 7 root,
;; 8 graphics, 9 beginFill, 10 drawRect, 11 endFill, 12 addChild,
;; 13 addEventListener, 14 mouseDown, 15 mouseEnabled, 16 mouseChildren, 17 x,
;; 18 y, 19 target, 20 p0, 21 c0, 22 p1, 23 c1, 24 p2, 25 c2, 26 p3, 27 c3,
;; 28 p4, 29 c4, 30 p5, 31 c5, 32 c1-point, 33 p3-point, 34 c1-enabled,
;; 35 p3-children, 36 hitTestPoint.
(defparameter *avm2-mouse-flags-swf-bytes*
  (isa.avm2:avm2-swf-bytes
    (isa.avm2:avm2-abc-bytes
      :strings '("trace" "Main" "MovieClip" "Sprite" "stage" "name" "root"
                 "graphics" "beginFill" "drawRect" "endFill" "addChild"
                 "addEventListener" "mouseDown" "mouseEnabled" "mouseChildren"
                 "x" "y" "target" "p0" "c0" "p1" "c1" "p2" "c2" "p3" "c3"
                 "p4" "c4" "p5" "c5" "c1-point" "p3-point" "c1-enabled"
                 "p3-children" "hitTestPoint")
      :namespaces '((22 1))
      :multinames (loop for i from 1 to 36 collect (list 7 1 i))
      :methods (list
                '(:nparams 0 :locals 2 :maxstack 2
                  :code ((returnvoid)))
                (list :nparams 0 :locals 6 :maxstack 10
                      :code (append
                             (list '(getlocal_0) '(pushscope)
                                   '(getlocal_0) '(constructsuper 0)
                                   '(getlocal_0) '(pushstring 7) '(setproperty 6)
                                   '(getlocal_0) '(getproperty 5) '(setlocal 5)
                                   '(getlocal 5) '(pushstring 5) '(setproperty 6))
                             (tsw-mouse-pair-code 20 21 0 t t t)
                             (tsw-mouse-pair-code 22 23 25 t t nil)
                             (list '(findpropstrict 1) '(pushstring 34)
                                   '(getlocal_2) '(getproperty 15) '(callpropvoid 1 2)
                                   '(findpropstrict 1) '(pushstring 32)
                                   '(getlocal_2) '(pushshort 35) '(pushbyte 20) '(pushtrue)
                                   '(callproperty 36 3) '(callpropvoid 1 2))
                             (tsw-mouse-pair-code 24 25 50 nil t t)
                             (tsw-mouse-pair-code 26 27 75 t nil t)
                             (list '(findpropstrict 1) '(pushstring 35)
                                   '(getlocal_1) '(getproperty 16) '(callpropvoid 1 2)
                                   '(findpropstrict 1) '(pushstring 33)
                                   '(getlocal_1) '(pushshort 85) '(pushbyte 20) '(pushtrue)
                                   '(callproperty 36 3) '(callpropvoid 1 2))
                             (tsw-mouse-pair-code 28 29 100 nil nil t)
                             (tsw-mouse-pair-code 30 31 125 nil t nil)
                             (list '(newfunction 2) '(setlocal 4)
                                   '(getlocal 5) '(pushstring 14) '(getlocal 4) '(pushfalse)
                                   '(callpropvoid 13 3)
                                   '(returnvoid))))
                (list :nparams 1 :locals 2 :maxstack 6
                      :code (list '(getlocal_0) '(pushscope)
                                  '(findpropstrict 1)
                                  '(getlocal_1) '(getproperty 19) '(getproperty 6)
                                  '(callpropvoid 1 1)
                                  '(returnvoid))))
      :classes (list '(:name 2 :super 3 :init 1))
      :scripts (list '(:init 0 :straits ((:class 2 0)))))
    :symbols '((0 "Main"))))
(defconstant +avm2-mouse-flags-size+ (length *avm2-mouse-flags-swf-bytes*))
(defparameter *avm2-mouse-flags-swf*
  (make-array +avm2-mouse-flags-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm2-mouse-flags-swf-bytes*))

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun tsw-focus-sprite-code (nameidx x y)
    "bytecode creating a 20 x 20 red Sprite named NAMEIDX at (X, Y) on the document"
    (list '(findpropstrict 4) '(constructprop 4 0) '(setlocal_2)
          '(getlocal_2) (list 'pushstring nameidx) '(setproperty 6)
          '(getlocal_2) (list 'pushshort x) '(setproperty 25)
          '(getlocal_2) (list 'pushshort y) '(setproperty 26)
          '(getlocal_2) '(getproperty 8) '(setlocal_3)
          '(getlocal_3) '(pushshort 16711680) '(callpropvoid 9 1)
          '(getlocal_3) '(pushbyte 0) '(pushbyte 0)
          '(pushbyte 20) '(pushbyte 20) '(callpropvoid 10 4)
          '(getlocal_3) '(callpropvoid 11 0)
          '(getlocal_0) '(getlocal_2) '(callpropvoid 12 1))))
;; An AVM2 document with three red Sprite objects named a, b and d.  The
;; document focuses a, registers stage focusIn, focusOut and keyDown traces,
;; and gives d a mouseDown listener that calls preventDefault.  Strings are
;; 1-based: 1 trace, 2 Main, 3 MovieClip, 4 Sprite, 5 stage, 6 name, 7 root,
;; 8 graphics, 9 beginFill, 10 drawRect, 11 endFill, 12 addChild,
;; 13 addEventListener, 14 focusIn, 15 focusOut, 16 keyDown, 17 mouseDown,
;; 18 focus, 19 a, 20 b, 21 d, 22 preventDefault, 23 d-prevent, 24 focus-name,
;; 25 x, 26 y, 27 type, 28 target.
(defparameter *avm2-focus-swf-bytes*
  (isa.avm2:avm2-swf-bytes
    (isa.avm2:avm2-abc-bytes
      :strings '("trace" "Main" "MovieClip" "Sprite" "stage" "name" "root"
                 "graphics" "beginFill" "drawRect" "endFill" "addChild"
                 "addEventListener" "focusIn" "focusOut" "keyDown" "mouseDown"
                 "focus" "a" "b" "d" "preventDefault" "d-prevent" "focus-name"
                 "x" "y" "type" "target" "tabEnabled")
      :namespaces '((22 1))
      :multinames (loop for i from 1 to 29 collect (list 7 1 i))
      :methods (list
                '(:nparams 0 :locals 2 :maxstack 2
                  :code ((returnvoid)))
                (list :nparams 0 :locals 8 :maxstack 10
                      :code (append
                             (list '(getlocal_0) '(pushscope)
                                   '(getlocal_0) '(constructsuper 0)
                                   '(getlocal_0) '(pushstring 7) '(setproperty 6)
                                   '(getlocal_0) '(getproperty 5) '(setlocal_1)
                                   '(getlocal_1) '(pushstring 5) '(setproperty 6))
                             (tsw-focus-sprite-code 19 10 10)
                             (list '(getlocal_2) '(setlocal 4)
                                   '(getlocal 4) '(pushtrue) '(setproperty 29))
                             (tsw-focus-sprite-code 20 50 10)
                             (list '(getlocal_2) '(setlocal 5)
                                   '(getlocal 5) '(pushtrue) '(setproperty 29))
                             (tsw-focus-sprite-code 21 90 10)
                             (list '(getlocal_2) '(setlocal 6)
                                   '(getlocal 6) '(pushtrue) '(setproperty 29)
                                   '(newfunction 3) '(setlocal 7)
                                   '(getlocal 6) '(pushstring 17) '(getlocal 7) '(pushfalse)
                                   '(callpropvoid 13 3)
                                   '(newfunction 2) '(setlocal 7)
                                   '(getlocal_1) '(pushstring 14) '(getlocal 7) '(pushfalse)
                                   '(callpropvoid 13 3)
                                   '(getlocal_1) '(pushstring 15) '(getlocal 7) '(pushfalse)
                                   '(callpropvoid 13 3)
                                   '(getlocal_1) '(pushstring 16) '(getlocal 7) '(pushfalse)
                                   '(callpropvoid 13 3)
                                   '(getlocal_1) '(getlocal 4) '(setproperty 18)
                                   '(findpropstrict 1) '(pushstring 24)
                                   '(getlocal_1) '(getproperty 18) '(getproperty 6)
                                   '(callpropvoid 1 2)
                                   '(returnvoid))))
                (list :nparams 1 :locals 2 :maxstack 6
                      :code (list '(getlocal_0) '(pushscope)
                                  '(findpropstrict 1)
                                  '(getlocal_1) '(getproperty 27)
                                  '(getlocal_1) '(getproperty 28) '(getproperty 6)
                                  '(callpropvoid 1 2)
                                  '(returnvoid)))
                (list :nparams 1 :locals 2 :maxstack 6
                      :code (list '(getlocal_0) '(pushscope)
                                  '(findpropstrict 1) '(pushstring 23)
                                  '(callpropvoid 1 1)
                                  '(getlocal_1) '(callpropvoid 22 0)
                                  '(returnvoid))))
      :classes (list '(:name 2 :super 3 :init 1))
      :scripts (list '(:init 0 :straits ((:class 2 0)))))
    :symbols '((0 "Main"))))
(defconstant +avm2-focus-size+ (length *avm2-focus-swf-bytes*))
(defparameter *avm2-focus-swf*
  (make-array +avm2-focus-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm2-focus-swf-bytes*))

;; An AVM2 document with four Sprites.  Sprites a, b and c at x 10, 50 and
;; 90 are tabEnabled, so automatic tab order visits them left to right.
;; Sprite e at x 130 is not tabEnabled and removes the focused object in a
;; preventDefault mouseDown handler.  c cancels keyFocusChange to stay focused.
;; Strings are 1-based: 1 trace, 2 Main, 3 MovieClip, 4 Sprite, 5 stage,
;; 6 name, 7 root, 8 graphics, 9 beginFill, 10 drawRect, 11 endFill, 12 addChild,
;; 13 addEventListener, 14 focusIn, 15 focusOut, 16 keyDown, 17 mouseDown,
;; 18 keyFocusChange, 19 focus, 20 a, 21 b, 22 c, 23 e, 24 tabEnabled,
;; 25 type, 26 target, 27 relatedObject, 28 preventDefault, 29 cancel-key,
;; 30 removed, 31 parent, 32 removeChild.
(defparameter *avm2-tab-focus-swf-bytes*
  (isa.avm2:avm2-swf-bytes
    (isa.avm2:avm2-abc-bytes
      :strings '("trace" "Main" "MovieClip" "Sprite" "stage" "name" "root"
                 "graphics" "beginFill" "drawRect" "endFill" "addChild"
                 "addEventListener" "focusIn" "focusOut" "keyDown" "mouseDown"
                 "keyFocusChange" "focus" "a" "b" "c" "e" "tabEnabled" "x" "y"
                 "type" "target" "relatedObject" "preventDefault" "cancel-key"
                 "removed" "parent" "removeChild")
      :namespaces '((22 1))
      :multinames (loop for i from 1 to 34 collect (list 7 1 i))
      :methods (list
                '(:nparams 0 :locals 2 :maxstack 2
                  :code ((returnvoid)))
                (list :nparams 0 :locals 9 :maxstack 10
                      :code (append
                             (list '(getlocal_0) '(pushscope)
                                   '(getlocal_0) '(constructsuper 0)
                                   '(getlocal_0) '(pushstring 7) '(setproperty 6)
                                   '(getlocal_0) '(getproperty 5) '(setlocal_1)
                                   '(getlocal_1) '(pushstring 5) '(setproperty 6))
                             (tsw-focus-sprite-code 20 10 10)
                             (list '(getlocal_2) '(setlocal 4)
                                   '(getlocal 4) '(pushtrue) '(setproperty 24))
                             (tsw-focus-sprite-code 21 50 10)
                             (list '(getlocal_2) '(setlocal 5)
                                   '(getlocal 5) '(pushtrue) '(setproperty 24))
                             (tsw-focus-sprite-code 22 90 10)
                             (list '(getlocal_2) '(setlocal 6)
                                   '(getlocal 6) '(pushtrue) '(setproperty 24))
                             (tsw-focus-sprite-code 23 130 10)
                             (list '(getlocal_2) '(setlocal 7)
                                   ;; c cancels keyFocusChange
                                   '(newfunction 4) '(setlocal 8)
                                   '(getlocal 6) '(pushstring 18) '(getlocal 8) '(pushfalse)
                                   '(callpropvoid 13 3)
                                   ;; e removes the focused child on mouseDown
                                   '(newfunction 5) '(setlocal 8)
                                   '(getlocal 7) '(pushstring 17) '(getlocal 8) '(pushfalse)
                                   '(callpropvoid 13 3)
                                   ;; stage loggers
                                   '(newfunction 2) '(setlocal 8)
                                   '(getlocal_1) '(pushstring 14) '(getlocal 8) '(pushfalse)
                                   '(callpropvoid 13 3)
                                   '(getlocal_1) '(pushstring 15) '(getlocal 8) '(pushfalse)
                                   '(callpropvoid 13 3)
                                   '(getlocal_1) '(pushstring 16) '(getlocal 8) '(pushfalse)
                                   '(callpropvoid 13 3)
                                   '(newfunction 3) '(setlocal 8)
                                   '(getlocal_1) '(pushstring 18) '(getlocal 8) '(pushfalse)
                                   '(callpropvoid 13 3)
                                   '(returnvoid))))
                (list :nparams 1 :locals 2 :maxstack 6
                      :code (list '(getlocal_0) '(pushscope)
                                  '(findpropstrict 1)
                                  '(getlocal_1) '(getproperty 27)
                                  '(getlocal_1) '(getproperty 28) '(getproperty 6)
                                  '(callpropvoid 1 2)
                                  '(returnvoid)))
                (list :nparams 1 :locals 2 :maxstack 8
                      :code (list '(getlocal_0) '(pushscope)
                                  '(findpropstrict 1)
                                  '(getlocal_1) '(getproperty 27)
                                  '(getlocal_1) '(getproperty 28) '(getproperty 6)
                                  '(getlocal_1) '(getproperty 29) '(getproperty 6)
                                  '(callpropvoid 1 3)
                                  '(returnvoid)))
                (list :nparams 1 :locals 2 :maxstack 6
                      :code (list '(getlocal_0) '(pushscope)
                                  '(findpropstrict 1) '(pushstring 31)
                                  '(callpropvoid 1 1)
                                  '(getlocal_1) '(callpropvoid 30 0)
                                  '(returnvoid)))
                (list :nparams 1 :locals 4 :maxstack 8
                      :code (list '(getlocal_0) '(pushscope)
                                  '(findpropstrict 1) '(pushstring 32)
                                  '(callpropvoid 1 1)
                                  '(getlocal_1) '(getproperty 28) '(getproperty 5)
                                  '(getproperty 19) '(setlocal_2)
                                  '(getlocal_2) '(getproperty 33) '(setlocal_3)
                                  '(getlocal_3) '(getlocal_2) '(callpropvoid 34 1)
                                  '(getlocal_1) '(callpropvoid 30 0)
                                  '(returnvoid))))
      :classes (list '(:name 2 :super 3 :init 1))
      :scripts (list '(:init 0 :straits ((:class 2 0)))))
    :symbols '((0 "Main"))))
(defconstant +avm2-tab-focus-size+ (length *avm2-tab-focus-swf-bytes*))
(defparameter *avm2-tab-focus-swf*
  (make-array +avm2-tab-focus-size+ :element-type '(unsigned-byte 8)
              :initial-contents *avm2-tab-focus-swf-bytes*))

(defun grad-px (x y)
  "write the framebuffer pixel X,Y of the gradient fixture as 8 hex digits"
  (declare (type u32 x y))
  (host-write-string " ")
  (host-write-hex (mem-read 32 (+ *fb-ea* (* 4 (+ (* y *fb-w*) x)))) 8))

(define-entry main "main" ()
  ;; the ADPCM stream fields of 128 250 10 23 248 3: code 2 (4 bits a
  ;; sample), header sample 1000, step index 10
  (put-table +rt-swf+ (make-array 6 :element-type '(unsigned-byte 8)
                                  :initial-contents '(128 250 10 23 248 3))
             0 6)
  (host-write-string "adpcm")
  (host-write-string " code ") (host-write-udec (abr-read +rt-swf+ 0 2))
  (host-write-string " sample ") (host-write-udec (abr-sread +rt-swf+ 2 16))
  (host-write-string " index ") (host-write-udec (abr-read +rt-swf+ 18 6))
  (host-newline)
  ;; the six samples that follow, 4 bits each from bit 24
  (setf (aref *adpcm-smp* 0) (abr-sread +rt-swf+ 2 16)
        (aref *adpcm-st* 0) (abr-read +rt-swf+ 18 6))
  (host-write-string "adpcm seq")
  (dotimes (k 6)
    (host-write-string " ") (host-write-udec (adpcm-code +rt-swf+ (+ 24 (* k 4)) 4 0)))
  (host-newline)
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
    (sound-mix 16)
    (host-write-string "sound")
    (dotimes (i 16)
      (host-write-string " ") (host-write-dec (aref *snd-out* i)))
    (host-newline)
    ;; the ADPCM sound alone
    (sound-play (dict-find 22))
    (sound-mix 8)
    (host-write-string "sound3")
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
    ;; past the encoder's silent lead-in
    ;; the enveloped sound, while the MP3 is still in its lead-in
    (sound-mix 8)
    (host-write-string "sound4")
    (dotimes (i 8)
      (host-write-string " ") (host-write-dec (aref *snd-out* i)))
    (host-newline)
    (sound-mix 1500)
    (host-write-string "sound2")
    (dotimes (i 4)
      (host-write-string " ") (host-write-dec (aref *snd-out* (* (+ 1400 i) 2)))
      (host-write-string " ") (host-write-dec (aref *snd-out* (+ (* (+ 1400 i) 2) 1))))
    (host-newline)
    ;; the audio device: the mixer's frames land in the guest block
    (audio-start)
    (sound-stop-all)
    (sound-play (dict-find 13))
    (sound-submit 4)
    (host-write-string "audio")
    (dotimes (i 8)
      (host-write-string " ") (host-write-dec (sext 16 (mem-read 16 (+ *audio-buf* (* i 2)) :le))))
    (host-newline)
    (dump-dl 0)
    (dump-dl 1)
    (movie-render)
    (dump-picture))
  ;; a display offset past 65,535 is a 32-bit CXFORM address, not a u16
  (movie-draw-char 0 0 70000 0)
  (host-write-string "big cx-base ok")
  (host-newline)
  ;; a malformed DefineButton2 action record length is rejected, not wrapped
  (put-table +rt-swf+ *badbtn-swf* 0 +badbtn-swf-size+)
  (when (= (rt-load +badbtn-swf-size+) 1)
    (when (= (rt-start) 1) (movie-run) (movie-render))
    (when (= *fb-ok* 1) (hle-avm2-render))
    (host-write-string "malformed button ok")
    (host-newline))
  ;; AVM2: a Sprite drawn with the Graphics API, added to the stage
  (put-table +rt-swf+ *avm2-draw-swf* 0 +avm2-draw-size+)
  (when (= (rt-load +avm2-draw-size+) 1)
    (when (= (rt-start) 1) (mv-goto 0 1 0) (rt-run 100000))
    (rt-report)
    (when (= (fb-alloc 64 64) 1)
      (hle-avm2-render)
      (host-write-string "avm2 picture ") (host-write-udec *fb-w*)
      (host-write-string "x") (host-write-udec *fb-h*)
      (host-write-string " hash ") (host-write-hex (fb-hash) 16)
      (host-write-string " red ") (host-write-udec (fb-count #xFFFF0000))
      (host-write-string " px ") (host-write-hex (mem-read 32 (+ *fb-ea* (* 4 (+ (* 15 64) 15)))) 8)
      (host-write-string " blue ") (host-write-udec (fb-count #xFF0000FF))
      (host-write-string " px2 ") (host-write-hex (mem-read 32 (+ *fb-ea* (* 4 (+ (* 45 64) 45)))) 8)
      (host-write-string " green ") (host-write-udec (fb-count #xFF00FF00))
      (host-write-string " px3 ") (host-write-hex (mem-read 32 (+ *fb-ea* (* 4 (+ (* 55 64) 55)))) 8)
      (host-write-string " cyan ") (host-write-udec (fb-count #xFF00FFFF))
      (host-write-string " px4 ") (host-write-hex (mem-read 32 (+ *fb-ea* (* 4 (+ (* 55 64) 30)))) 8)
      (host-newline)))
  ;; AVM2 path drawing: lines, a filled triangle, a curve and a gradient fill
  (put-table +rt-swf+ *avm2-path-swf* 0 +avm2-path-size+)
  (when (= (rt-load +avm2-path-size+) 1)
    (when (= (rt-start) 1) (mv-goto 0 1 0) (rt-run 100000))
    (rt-report)
    (when (= (fb-alloc 64 64) 1)
      (hle-avm2-render)
      (host-write-string "avm2 path hash ") (host-write-hex (fb-hash) 16)
      (host-write-string " red ") (host-write-udec (fb-count #xFFFF0000))
      (host-write-string " green ") (host-write-udec (fb-count #xFF00FF00))
      (host-write-string " blue ") (host-write-udec (fb-count #xFF0000FF))
      (host-write-string " yellow ") (host-write-udec (fb-count #xFFFFFF00))
      (host-write-string " purple ") (host-write-udec (fb-count #xFF7F007F))
      (host-write-string " center ")
      (host-write-hex (mem-read 32 (+ *fb-ea* (* 4 (+ (* 20 64) 20)))) 8)
      (host-write-string " edge ")
      (host-write-hex (mem-read 32 (+ *fb-ea* (* 4 (+ (* 20 64) 10)))) 8)
      (host-write-string " tri ")
      (host-write-hex (mem-read 32 (+ *fb-ea* (* 4 (+ (* 15 64) 50)))) 8)
      (host-write-string " curve ")
      (host-write-hex (mem-read 32 (+ *fb-ea* (* 4 (+ (* 45 64) 20)))) 8)
      (host-write-string " grad ")
      (host-write-hex (mem-read 32 (+ *fb-ea* (* 4 (+ (* 50 64) 45)))) 8)
      (host-newline)))
  ;; AVM2 TextField fallback font rendering
  (put-table +rt-swf+ *avm2-text-swf* 0 +avm2-text-size+)
  (when (= (rt-load +avm2-text-size+) 1)
    (when (= (rt-start) 1) (mv-goto 0 1 0) (rt-run 100000))
    (rt-report)
    (when (= (fb-alloc 64 64) 1)
      (hle-avm2-render)
      (host-write-string "avm2 text hash ") (host-write-hex (fb-hash) 16)
      (host-write-string " red ") (host-write-udec (fb-count #xFFFF0000))
      (host-newline)))
  ;; AVM2 TextField with an embedded DefineFont2 glyph
  (put-table +rt-swf+ *avm2-font-swf* 0 +avm2-font-size+)
  (when (= (rt-load +avm2-font-size+) 1)
    (when (= (rt-start) 1) (mv-goto 0 1 0) (rt-run 100000))
    (rt-report)
    (when (= (fb-alloc 64 64) 1)
      (hle-avm2-render)
      (host-write-string "avm2 font hash ") (host-write-hex (fb-hash) 16)
      (host-write-string " red ") (host-write-udec (fb-count #xFFFF0000))
      (host-newline)))
  ;; AVM2 BitmapData and Bitmap rendering
  (put-table +rt-swf+ *avm2-bmp-swf* 0 +avm2-bmp-size+)
  (when (= (rt-load +avm2-bmp-size+) 1)
    (when (= (rt-start) 1) (mv-goto 0 1 0) (rt-run 100000))
    (rt-report)
    (when (= (fb-alloc 64 64) 1)
      (hle-avm2-render)
      (host-write-string "avm2 bmp hash ") (host-write-hex (fb-hash) 16)
      (host-write-string " red ") (host-write-udec (fb-count #xFFFF0000))
      (host-write-string " blue ") (host-write-udec (fb-count #xFF0000FF))
      (host-write-string " blue px ")
      (host-write-hex (mem-read 32 (+ *fb-ea* (* 4 (+ (* 7 64) 6)))) 8)
      (host-write-string " red px ")
      (host-write-hex (mem-read 32 (+ *fb-ea* (* 4 (+ (* 9 64) 8)))) 8)
      (host-newline)))
  ;; AVM2 Loader loadBytes displays and advances a multi-frame nested SWF
  (put-table +rt-swf+ *avm2-loader-swf* 0 +avm2-loader-swf-size+)
  (when (= (rt-load +avm2-loader-swf-size+) 1)
    (when (= (rt-start) 1)
      (mv-goto 0 1 0)
      (rt-slice 100000))
    (rt-report)
    (when (= (fb-alloc 64 64) 1)
      (hle-avm2-render)
      (host-write-string "avm2 loader swf f1 hash ")
      (host-write-hex (fb-hash) 16)
      (host-write-string " red ") (host-write-udec (fb-count #xFFFF0000))
      (host-write-string " blue ") (host-write-udec (fb-count #xFF0000FF))
      (host-write-string " black ") (host-write-udec (fb-count #xFF000000))
      (host-newline))
    (rt-slice 100000)
    (rt-report)
    (when (= (fb-alloc 64 64) 1)
      (hle-avm2-render)
      (host-write-string "avm2 loader swf f2 hash ")
      (host-write-hex (fb-hash) 16)
      (host-write-string " red ") (host-write-udec (fb-count #xFFFF0000))
      (host-write-string " blue ") (host-write-udec (fb-count #xFF0000FF))
      (host-write-string " black ") (host-write-udec (fb-count #xFF000000))
      (host-newline))
    (rt-slice 100000)
    (rt-report)
    (when (= (fb-alloc 64 64) 1)
      (hle-avm2-render)
      (host-write-string "avm2 loader swf f3 hash ")
      (host-write-hex (fb-hash) 16)
      (host-write-string " red ") (host-write-udec (fb-count #xFFFF0000))
      (host-write-string " blue ") (host-write-udec (fb-count #xFF0000FF))
      (host-write-string " black ") (host-write-udec (fb-count #xFF000000))
      (host-newline)))
  ;; Nested SWF AVM2 constructor, frame scripts, enterFrame and stop
  (put-table +rt-swf+ *avm2-loader-script-swf* 0 +avm2-loader-script-size+)
  (when (= (rt-load +avm2-loader-script-size+) 1)
    (when (= (rt-start) 1)
      (mv-goto 0 1 0)
      (rt-slice 100000))
    (rt-report)
    (when (= (fb-alloc 64 64) 1)
      (hle-avm2-render)
      (host-write-string "avm2 loaded script f1 hash ")
      (host-write-hex (fb-hash) 16)
      (host-write-string " red ") (host-write-udec (fb-count #xFFFF0000))
      (host-write-string " blue ") (host-write-udec (fb-count #xFF0000FF))
      (host-newline))
    (rt-slice 100000)
    (rt-report)
    (when (= (fb-alloc 64 64) 1)
      (hle-avm2-render)
      (host-write-string "avm2 loaded script f1b hash ")
      (host-write-hex (fb-hash) 16)
      (host-write-string " red ") (host-write-udec (fb-count #xFFFF0000))
      (host-write-string " blue ") (host-write-udec (fb-count #xFF0000FF))
      (host-newline))
    (rt-slice 100000)
    (rt-report)
    (when (= (fb-alloc 64 64) 1)
      (hle-avm2-render)
      (host-write-string "avm2 loaded script f2 hash ")
      (host-write-hex (fb-hash) 16)
      (host-write-string " red ") (host-write-udec (fb-count #xFFFF0000))
      (host-write-string " blue ") (host-write-udec (fb-count #xFF0000FF))
      (host-newline))
    (rt-slice 100000)
    (rt-report)
    (when (= (fb-alloc 64 64) 1)
      (hle-avm2-render)
      (host-write-string "avm2 loaded script stopped hash ")
      (host-write-hex (fb-hash) 16)
      (host-write-string " red ") (host-write-udec (fb-count #xFFFF0000))
      (host-write-string " blue ") (host-write-udec (fb-count #xFF0000FF))
      (host-newline)))
  ;; Nested AVM1 Loader frame actions trace and stop on frame 2
  (put-table +rt-swf+ *avm2-loader-avm1-swf* 0 +avm2-loader-avm1-size+)
  (when (= (rt-load +avm2-loader-avm1-size+) 1)
    (when (= (rt-start) 1)
      (mv-goto 0 1 0)
      (rt-slice 100000))
    (rt-report)
    (rt-slice 100000)
    (rt-report)
    (when (= (fb-alloc 64 64) 1)
      (hle-avm2-render)
      (host-write-string "avm2 loader avm1 f1 hash ")
      (host-write-hex (fb-hash) 16)
      (host-write-string " red ") (host-write-udec (fb-count #xFFFF0000))
      (host-write-string " blue ") (host-write-udec (fb-count #xFF0000FF))
      (host-newline))
    (rt-slice 100000)
    (rt-report)
    (when (= (fb-alloc 64 64) 1)
      (hle-avm2-render)
      (host-write-string "avm2 loader avm1 f2 hash ")
      (host-write-hex (fb-hash) 16)
      (host-write-string " red ") (host-write-udec (fb-count #xFFFF0000))
      (host-write-string " blue ") (host-write-udec (fb-count #xFF0000FF))
      (host-newline))
    (rt-slice 100000)
    (rt-report)
    (when (= (fb-alloc 64 64) 1)
      (hle-avm2-render)
      (host-write-string "avm2 loader avm1 stopped hash ")
      (host-write-hex (fb-hash) 16)
      (host-write-string " red ") (host-write-udec (fb-count #xFFFF0000))
      (host-write-string " blue ") (host-write-udec (fb-count #xFF0000FF))
      (host-newline)))
  ;; AVM1 DefineBitsJPEG2 decodes a 1 x 1 red JPEG bitmap
  (put-table +rt-swf+ *avm1-jpeg-swf* 0 +avm1-jpeg-size+)
  (when (= (rt-load +avm1-jpeg-size+) 1)
    (when (= (rt-start) 1)
      (movie-run)
      (movie-render))
    (host-write-string "avm1 jpeg hash ")
    (host-write-hex (fb-hash) 16)
    (host-write-string " red ") (host-write-udec (fb-count #xFFFF0000))
    (host-write-string " white ") (host-write-udec (fb-count #xFFFFFFFF))
    (host-write-string " px ")
    (host-write-hex (mem-read 32 (+ *fb-ea* 0)) 8)
    (host-newline))
  ;; AVM1 DefineBitsJPEG2 decodes a 10 x 10 red PNG bitmap
  (put-table +rt-swf+ *avm1-png-swf* 0 +avm1-png-size+)
  (when (= (rt-load +avm1-png-size+) 1)
    (when (= (rt-start) 1)
      (movie-run)
      (movie-render))
    (host-write-string "avm1 png hash ")
    (host-write-hex (fb-hash) 16)
    (host-write-string " red ") (host-write-udec (fb-count #xFFFF0000))
    (host-write-string " white ") (host-write-udec (fb-count #xFFFFFFFF))
    (host-newline))
  ;; AVM2 Matrix clone, invert, copyFrom, setTo, createBox and gradient box
  (put-table +rt-swf+ *avm2-matrix-ops-swf* 0 +avm2-matrix-ops-size+)
  (when (= (rt-load +avm2-matrix-ops-size+) 1)
    (host-write-string "avm2 matrix ops:") (host-newline)
    (when (= (rt-start) 1)
      (mv-goto 0 1 0)
      (rt-slice 100000)
      (rt-slice 100000))
    (rt-report))
  ;; AVM2 URLLoader loadBytes dispatches open, progress with counts, complete
  (put-table +rt-swf+ *avm2-url-events-swf* 0 +avm2-url-events-size+)
  (when (= (rt-load +avm2-url-events-size+) 1)
    (host-write-string "avm2 url events:") (host-newline)
    (when (= (rt-start) 1)
      (mv-goto 0 1 0)
      (rt-slice 100000)
      (rt-slice 100000)
      (rt-slice 100000)
      (rt-slice 100000))
    (rt-report))
  ;; AVM2 DisplayObject geometry: global/local points and bounds rectangles
  (put-table +rt-swf+ *avm2-bounds-swf* 0 +avm2-bounds-size+)
  (when (= (rt-load +avm2-bounds-size+) 1)
    (host-write-string "avm2 bounds:") (host-newline)
    (when (= (rt-start) 1)
      (rt-slice 100000)
      (rt-slice 100000))
    (rt-report))
  ;; AVM1 duplicateMovieClip copies the timeline transform and starts frame 1
  (put-table +rt-swf+ *avm1-duplicate-swf* 0 +avm1-duplicate-size+)
  (when (= (rt-load +avm1-duplicate-size+) 1)
    (host-write-string "avm1 duplicate:") (host-newline)
    (when (= (rt-start) 1)
      (movie-run))
    (rt-report))
  ;; AVM1 clip actions: load, enterFrame, data and unload from PlaceObject2
  (lib:ref-host-file-put "vars.txt"
                         (map 'list #'char-code "a=1&b=hi+there&c=hello%20world"))
  (put-table +rt-swf+ *avm1-clip-actions-swf* 0 +avm1-clip-actions-size+)
  (when (= (rt-load +avm1-clip-actions-size+) 1)
    (host-write-string "avm1 clip actions:") (host-newline)
    (when (= (rt-start) 1)
      (movie-run)
      (flash-pointer-move 150 100)
      (flash-pointer-down)
      (flash-pointer-up)
      (flash-key-down 65)
      (flash-key-up 65)
      (movie-run)
      (movie-run))
    (rt-report))
  ;; AVM1 loadVariables parses forms into clips, runs onData and reaches next frame
  (lib:ref-host-file-put "vars.txt"
                         (map 'list #'char-code "a=1&b=hi+there&c=hello%20world"))
  (lib:ref-host-file-put "vars2.txt"
                         (map 'list #'char-code "a=3&c=bye"))
  (put-table +rt-swf+ *avm1-loadvars-swf* 0 +avm1-loadvars-size+)
  (when (= (rt-load +avm1-loadvars-size+) 1)
    (host-write-string "avm1 loadvariables:") (host-newline)
    (when (= (rt-start) 1)
      (movie-run)
      (movie-run)
      (movie-run)
      (movie-run))
    (rt-report))
  ;; AVM1 loadMovie, images, MovieClipLoader and unloadMovie
  (lib:ref-host-file-put "child.swf" *hle-loader-avm1-inner-bytes*)
  (lib:ref-host-file-put "unloadchild.swf" *avm1-loadmovie-unloadchild-bytes*)
  (lib:ref-host-file-put "levelchild.swf" *avm1-loadmovie-levelchild-bytes*)
  (lib:ref-host-file-put "level1.swf" *avm1-level1-swf-bytes*)
  (lib:ref-host-file-put "pic.png" *tsw-tiny-png-bytes*)
  (lib:ref-host-file-put "pic.jpg" *tsw-tiny-jpeg-bytes*)
  (put-table +rt-swf+ *avm1-loadmovie-swf* 0 +avm1-loadmovie-size+)
  (when (= (rt-load +avm1-loadmovie-size+) 1)
    (host-write-string "avm1 loadmovie:") (host-newline)
    (when (= (rt-start) 1)
      (movie-run)
      (movie-render)
      (host-write-string "loadmovie f1 red ")
      (host-write-udec (fb-count #xFFFF0000))
      (host-write-string " blue ")
      (host-write-udec (fb-count #xFF0000FF))
      (host-write-string " hash ")
      (host-write-hex (fb-hash) 16)
      (host-newline)
      (movie-run)
      (movie-run)
      (movie-render)
      (host-write-string "loadmovie f2 red ")
      (host-write-udec (fb-count #xFFFF0000))
      (host-write-string " blue ")
      (host-write-udec (fb-count #xFF0000FF))
      (host-write-string " hash ")
      (host-write-hex (fb-hash) 16)
      (host-newline))
    (rt-report))
  (put-table +rt-swf+ *avm1-loadmovie-png-swf* 0 +avm1-loadmovie-png-size+)
  (when (= (rt-load +avm1-loadmovie-png-size+) 1)
    (host-write-string "avm1 loadmovie png:") (host-newline)
    (when (= (rt-start) 1)
      (movie-run)
      (movie-render)
      (host-write-string "loadmovie png red ")
      (host-write-udec (fb-count #xFFFF0000))
      (host-write-string " px ")
      (host-write-hex (mem-read 32 (+ *fb-ea* (* 4 (+ (* 20 *fb-w*) 20)))) 8)
      (host-newline))
    (rt-report))
  (put-table +rt-swf+ *avm1-loadmovie-jpeg-swf* 0 +avm1-loadmovie-jpeg-size+)
  (when (= (rt-load +avm1-loadmovie-jpeg-size+) 1)
    (host-write-string "avm1 loadmovie jpeg:") (host-newline)
    (when (= (rt-start) 1)
      (movie-run)
      (movie-render)
      (host-write-string "loadmovie jpeg near red ")
      (host-write-udec (fb-count #xFFFE0000))
      (host-write-string " px ")
      (host-write-hex (mem-read 32 (+ *fb-ea* (* 4 (+ (* 20 *fb-w*) 20)))) 8)
      (host-newline))
    (rt-report))
  (put-table +rt-swf+ *avm1-loadmovie-loader-swf* 0 +avm1-loadmovie-loader-size+)
  (when (= (rt-load +avm1-loadmovie-loader-size+) 1)
    (host-write-string "avm1 moviecliploader:") (host-newline)
    (when (= (rt-start) 1)
      (movie-run)
      (movie-render)
      (host-write-string "moviecliploader red ")
      (host-write-udec (fb-count #xFFFF0000))
      (host-newline)
      (movie-run)
      (movie-render)
      (host-write-string "moviecliploader cleared red ")
      (host-write-udec (fb-count #xFFFF0000))
      (host-newline))
    (rt-report))
  (put-table +rt-swf+ *avm1-loadmovie-unload-swf* 0 +avm1-loadmovie-unload-size+)
  (when (= (rt-load +avm1-loadmovie-unload-size+) 1)
    (host-write-string "avm1 unloadmovie:") (host-newline)
    (when (= (rt-start) 1)
      (movie-run)
      (movie-render)
      (host-write-string "unloadmovie f1 green ")
      (host-write-udec (fb-count #xFF00FF00))
      (host-newline)
      (movie-run)
      (movie-render)
      (host-write-string "unloadmovie f2 green ")
      (host-write-udec (fb-count #xFF00FF00))
      (host-newline)
      (movie-run)
      (movie-render)
      (host-write-string "unloadmovie f3 green ")
      (host-write-udec (fb-count #xFF00FF00))
      (host-newline)
      (movie-run)
      (movie-render)
      (host-write-string "unloadmovie f4 green ")
      (host-write-udec (fb-count #xFF00FF00))
      (host-newline))
    (rt-report))
  (put-table +rt-swf+ *avm1-loadmovie-global-swf* 0 +avm1-loadmovie-global-size+)
  (when (= (rt-load +avm1-loadmovie-global-size+) 1)
    (host-write-string "avm1 global loadmovie:") (host-newline)
    (when (= (rt-start) 1)
      (movie-run)
      (movie-run)
      (movie-render)
      (host-write-string "global root green ")
      (host-write-udec (fb-count #xFF00FF00))
      (host-newline)
      (movie-run)
      (movie-render)
      (host-write-string "global unloadnum green ")
      (host-write-udec (fb-count #xFF00FF00))
      (host-newline))
    (rt-report))
  (put-table +rt-swf+ *avm1-loadmovie-levels-swf* 0 +avm1-loadmovie-levels-size+)
  (when (= (rt-load +avm1-loadmovie-levels-size+) 1)
    (host-write-string "avm1 levels:") (host-newline)
    (when (= (rt-start) 1)
      (movie-run)
      (movie-render)
      (host-write-string "level f1 red ")
      (host-write-udec (fb-count #xFFFF0000))
      (host-write-string " blue ")
      (host-write-udec (fb-count #xFF0000FF))
      (host-write-string " px ")
      (host-write-hex (mem-read 32 (+ *fb-ea* (* 4 (+ (* 20 *fb-w*) 20)))) 8)
      (host-newline)
      (movie-run)
      (movie-render)
      (host-write-string "level f2 green ")
      (host-write-udec (fb-count #xFF00FF00))
      (host-write-string " blue ")
      (host-write-udec (fb-count #xFF0000FF))
      (host-write-string " px ")
      (host-write-hex (mem-read 32 (+ *fb-ea* (* 4 (+ (* 20 *fb-w*) 20)))) 8)
      (host-newline)
      (movie-run)
      (movie-run)
      (movie-render)
      (host-write-string "level unloaded blue ")
      (host-write-udec (fb-count #xFF0000FF))
      (host-write-string " red ")
      (host-write-udec (fb-count #xFFFF0000))
      (host-write-string " green ")
      (host-write-udec (fb-count #xFF00FF00))
      (host-write-string " px ")
      (host-write-hex (mem-read 32 (+ *fb-ea* (* 4 (+ (* 20 *fb-w*) 20)))) 8)
      (host-newline)
      (movie-run)
      (movie-render)
      (host-write-string "level loader f1 red ")
      (host-write-udec (fb-count #xFFFF0000))
      (host-write-string " blue ")
      (host-write-udec (fb-count #xFF0000FF))
      (host-newline)
      (movie-run)
      (movie-render)
      (host-write-string "level loader f2 green ")
      (host-write-udec (fb-count #xFF00FF00))
      (host-write-string " blue ")
      (host-write-udec (fb-count #xFF0000FF))
      (host-newline))
    (rt-report))
  ;; AVM1 CloneSprite, RemoveSprite, ActionStartDrag and ActionEndDrag
  (put-table +rt-swf+ *avm1-sprite-actions-swf* 0 +avm1-sprite-actions-size+)
  (when (= (rt-load +avm1-sprite-actions-size+) 1)
    (host-write-string "avm1 sprite actions:") (host-newline)
    (when (= (rt-start) 1)
      (movie-run)
      (flash-pointer-move 200 150)
      (movie-run)
      (flash-pointer-move 20 20)
      (movie-run))
    (rt-report))
  ;; AVM1 startDrag, stopDrag, constraints and _droptarget path
  (put-table +rt-swf+ *avm1-drag-swf* 0 +avm1-drag-size+)
  (when (= (rt-load +avm1-drag-size+) 1)
    (host-write-string "avm1 drag:") (host-newline)
    (when (= (rt-start) 1)
      (movie-run)
      (flash-pointer-move 150 100)
      (flash-pointer-down)
      (flash-pointer-move 260 100)
      (flash-pointer-up)
      (movie-run)
      (flash-pointer-move 20 20)
      (movie-run))
    (rt-report))
  ;; AVM1 clip pointer handlers: roll, press, release, drag and release outside
  (put-table +rt-swf+ *avm1-clip-event-swf* 0 +avm1-clip-event-size+)
  (when (= (rt-load +avm1-clip-event-size+) 1)
    (host-write-string "avm1 clip pointer:") (host-newline)
    (when (= (rt-start) 1)
      (movie-run)
      (flash-pointer-move 150 100)
      (flash-pointer-move 200 150)
      (flash-pointer-move 150 100)
      (flash-pointer-down)
      (flash-pointer-move 200 150)
      (flash-pointer-move 150 100)
      (flash-pointer-move 200 150)
      (flash-pointer-up)
      (flash-pointer-move 150 100)
      (flash-pointer-down)
      (flash-pointer-up)
      (flash-pointer-move 200 150))
    (rt-report))
  ;; AVM1 Mouse listeners, show/hide and per-clip _xmouse/_ymouse
  (put-table +rt-swf+ *avm1-mouse-swf* 0 +avm1-mouse-size+)
  (when (= (rt-load +avm1-mouse-size+) 1)
    (host-write-string "avm1 mouse:") (host-newline)
    (when (= (rt-start) 1)
      (flash-pointer-move 200 150)
      (movie-run)
      (host-write-string "avm1 mouse hidden ") (host-write-udec *avm1-mouse-visible*)
      (host-newline)
      (flash-pointer-move 210 160)
      (flash-pointer-down)
      (flash-pointer-up)
      (movie-run)
      (host-write-string "avm1 mouse shown ") (host-write-udec *avm1-mouse-visible*)
      (host-newline)
      (flash-pointer-move 220 170)
      (flash-pointer-down)
      (flash-pointer-up))
    (rt-report))
  ;; AVM1 MovieClip hitTest point, bounds, object and target-local forms
  (put-table +rt-swf+ *avm1-hit-swf* 0 +avm1-hit-size+)
  (when (= (rt-load +avm1-hit-size+) 1)
    (host-write-string "avm1 hit test:") (host-newline)
    (when (= (rt-start) 1) (movie-run) (movie-run))
    (rt-report))
  ;; AVM1 placement initializes a placed clip's transform properties
  (put-table +rt-swf+ *avm1-place-sync-swf* 0 +avm1-place-sync-size+)
  (when (= (rt-load +avm1-place-sync-size+) 1)
    (host-write-string "avm1 place sync:") (host-newline)
    (when (= (rt-start) 1)
      (movie-run)
      (when (= (fb-alloc 320 240) 1)
        (movie-render)
        (host-write-string "red ") (host-write-udec (fb-count #xFFFF0000))
        (host-write-string " px ")
        (host-write-hex (mem-read 32 (+ *fb-ea* (* 4 (+ (* 150 *fb-w*) 200)))) 8)
        (host-write-string " out ")
        (host-write-hex (mem-read 32 (+ *fb-ea* (* 4 (+ (* 100 *fb-w*) 140)))) 8)
        (host-newline)))
    (rt-report))
  ;; AVM1 removeMovieClip fires the clip's onUnload handler, which can
  ;; resume the root timeline
  (put-table +rt-swf+ *avm1-unload-swf* 0 +avm1-unload-size+)
  (when (= (rt-load +avm1-unload-size+) 1)
    (host-write-string "avm1 unload:") (host-newline)
    (when (= (rt-start) 1)
      (movie-run)
      (movie-run)))
  ;; An AVM1 closure reads its defining scope before a shadowing global
  (put-table +rt-swf+ *avm1-closure-swf* 0 +avm1-closure-size+)
  (when (= (rt-load +avm1-closure-size+) 1)
    (host-write-string "avm1 closure:") (host-newline)
    (when (= (rt-start) 1) (movie-run)))
  ;; AVM1 root MovieClip getBytesLoaded and getBytesTotal report the SWF size
  (put-table +rt-swf+ *avm1-bytes-swf* 0 +avm1-bytes-size+)
  (when (= (rt-load +avm1-bytes-size+) 1)
    (host-write-string "avm1 bytes:") (host-newline)
    (when (= (rt-start) 1) (movie-run)))
  ;; AVM2 Loader loadBytes displays a PNG Bitmap
  (put-table +rt-swf+ *avm2-loader-image-swf* 0 +avm2-loader-image-size+)
  (when (= (rt-load +avm2-loader-image-size+) 1)
    (when (= (rt-start) 1) (mv-goto 0 1 0) (rt-run 100000))
    (rt-report)
    (when (= (fb-alloc 64 64) 1)
      (hle-avm2-render)
      (host-write-string "avm2 loader image hash ") (host-write-hex (fb-hash) 16)
      (host-write-string " red ") (host-write-udec (fb-count #xFFFF0000))
      (host-write-string " white ") (host-write-udec (fb-count #xFFFFFFFF))
      (host-newline)))
  ;; AVM2 Loader loadBytes displays a JPEG Bitmap
  (put-table +rt-swf+ *avm2-loader-jpeg-swf* 0 +avm2-loader-jpeg-size+)
  (when (= (rt-load +avm2-loader-jpeg-size+) 1)
    (when (= (rt-start) 1) (mv-goto 0 1 0) (rt-run 100000))
    (rt-report)
    (when (= (fb-alloc 64 64) 1)
      (hle-avm2-render)
      (host-write-string "avm2 loader jpeg hash ") (host-write-hex (fb-hash) 16)
      (host-write-string " px ")
      (host-write-hex (mem-read 32 (+ *fb-ea* 0)) 8)
      (host-write-string " white ") (host-write-udec (fb-count #xFFFFFFFF))
      (host-newline)))
  ;; AVM2 Sound, SoundChannel and SoundTransform
  (put-table +rt-swf+ *avm2-snd-swf* 0 +avm2-snd-size+)
  (when (= (rt-load +avm2-snd-size+) 1)
    (when (= (rt-start) 1) (mv-goto 0 1 0) (rt-run 100000))
    (rt-report)
    (host-write-string "avm2 snd playing ")
    (let ((n 0))
      (dotimes (i +snd-max+)
        (when (/= (aref *snd-on* i) 0) (setq n (+ n 1))))
      (host-write-udec n))
    (host-newline)
    (host-write-string "avm2 snd mix")
    (sound-mix 4)
    (dotimes (i 4)
      (host-write-string " ")
      (host-write-dec (aref *snd-out* (* i 2)))
      (host-write-string " ")
      (host-write-dec (aref *snd-out* (+ (* i 2) 1))))
    (host-newline))
  ;; AVM2 SoundChannel soundComplete event
  (sound-stop-all)
  (put-table +rt-swf+ *avm2-sndcomplete-swf* 0 +avm2-sndcomplete-size+)
  (when (= (rt-load +avm2-sndcomplete-size+) 1)
    (when (= (rt-start) 1)
      (mv-goto 0 1 0)
      (rt-slice 100000))
    (rt-report)
    (sound-mix 1024)
    (rt-slice 100000)
    (rt-report))
  ;; AVM1 MovieClip drawing: a red square and a green stroked line
  (put-table +rt-swf+ *draw-swf* 0 +draw-swf-size+)
  (when (= (rt-load +draw-swf-size+) 1)
    (when (= (rt-start) 1)
      (movie-run)
      (movie-render)
      (host-write-string "draw ")
      (host-write-string "size ") (host-write-udec *fb-w*)
      (host-write-string "x") (host-write-udec *fb-h*)
      (host-write-string " red ") (host-write-udec (fb-count #xFFFF0000))
      (host-write-string " green ") (host-write-udec (fb-count #xFF00FF00))
      (host-write-string " px ")
      (host-write-hex (mem-read 32 (+ *fb-ea* (* 4 (+ (* 25 *fb-w*) 25)))) 8)
      (host-write-string " line ")
      (host-write-hex (mem-read 32 (+ *fb-ea* (* 4 (+ (* 90 *fb-w*) 50)))) 8)
      (host-newline)))
  ;; AVM1 drawing API state copied by duplicateMovieClip
  (put-table +rt-swf+ *avm1-draw-copy-swf* 0 +avm1-draw-copy-size+)
  (when (= (rt-load +avm1-draw-copy-size+) 1)
    (when (= (rt-start) 1)
      (movie-run)
      (movie-render)
      (host-write-string "draw clone red ") (host-write-udec (fb-count #xFFFF0000))
      (host-write-string " green ") (host-write-udec (fb-count #xFF00FF00))
      (host-write-string " red px ")
      (host-write-hex (mem-read 32 (+ *fb-ea* (* 4 (+ (* 30 *fb-w*) 30)))) 8)
      (host-write-string " green px ")
      (host-write-hex (mem-read 32 (+ *fb-ea* (* 4 (+ (* 80 *fb-w*) 50)))) 8)
      (host-newline)))
  ;; AVM1 Sound attachSound, start, volume and pan
  (sound-stop-all)
  (put-table +rt-swf+ *avm1-snd-swf* 0 +avm1-snd-size+)
  (when (= (rt-load +avm1-snd-size+) 1)
    (when (= (rt-start) 1)
      (movie-run)
      (let ((n 0))
        (dotimes (i +snd-max+)
          (when (/= (aref *snd-on* i) 0) (setq n (+ n 1))))
        (host-write-string "avm1 snd on ") (host-write-udec n)
        (host-newline))
      (host-write-string "avm1 snd mix")
      (sound-mix 4)
      (dotimes (i 4)
        (host-write-string " ")
        (host-write-dec (aref *snd-out* (* i 2)))
        (host-write-string " ")
        (host-write-dec (aref *snd-out* (+ (* i 2) 1))))
      (host-newline))
    (rt-report))
  ;; AVM1 Sound offsets, loops, position, duration and onSoundComplete
  (sound-stop-all)
  (put-table +rt-swf+ *avm1-snd2-swf* 0 +avm1-snd2-size+)
  (when (= (rt-load +avm1-snd2-size+) 1)
    (when (= (rt-start) 1)
      (movie-run)
      (sound-mix 100)
      (movie-run)
      (sound-mix 400)
      (movie-run)
      (let ((n 0))
        (dotimes (i +snd-max+)
          (when (= (aref *snd-on* i) 1) (setq n (+ n 1))))
        (host-write-string "avm1 snd2 on ") (host-write-udec n)
        (host-newline)))
    (rt-report))
  ;; AVM1 DefineEditText with an embedded font glyph
  (put-table +rt-swf+ *avm1-edit-text-swf* 0 +avm1-edit-text-size+)
  (when (= (rt-load +avm1-edit-text-size+) 1)
    (when (= (rt-start) 1)
      (movie-run)
      (movie-render)
      (host-write-string "avm1 edit text hash ") (host-write-hex (fb-hash) 16)
      (host-write-string " red ") (host-write-udec (fb-count #xFFFF0000))
      (host-write-string " blue ") (host-write-udec (fb-count #xFF0000FF))
      (host-write-string " black ") (host-write-udec (fb-count #xFF000000))
      (host-newline))
    (rt-report))
  ;; AVM1 dynamic TextField fallback text
  (put-table +rt-swf+ *avm1-text-swf* 0 +avm1-text-size+)
  (when (= (rt-load +avm1-text-size+) 1)
    (when (= (rt-start) 1)
      (movie-run)
      (movie-render)
      (host-write-string "avm1 text hash ") (host-write-hex (fb-hash) 16)
      (host-write-string " red ") (host-write-udec (fb-count #xFFFF0000))
      (host-write-string " black ") (host-write-udec (fb-count #xFF000000))
      (host-newline))
    (rt-report))
  ;; an edge wider than s32 does not trap the fill width arithmetic
  (setq *se-count* 0)
  (se-push -1500000000 0 1500000000 131072 1 0)
  (shape-fill 1 #xFF000000 0 0)
  (host-write-string "wide edge ok")
  (host-newline)
  ;; AVM2: a shape placed on the timeline draws in the stage picture
  ;; AVM2 addFrameScript accepts several frame/function pairs in one call
  (put-table +rt-swf+ *avm2-fs-swf* 0 +avm2-fs-size+)
  (when (= (rt-load +avm2-fs-size+) 1)
    (host-write-string "avm2 frame scripts:") (host-newline)
    (when (= (rt-start) 1)
      (rt-slice 100000)
      (rt-slice 100000))
    (rt-report))
  ;; AVM2 empty child clip, enterFrame listeners on the child and loaderInfo complete
  (put-table +rt-swf+ *avm2-ef-swf* 0 +avm2-ef-size+)
  (when (= (rt-load +avm2-ef-size+) 1)
    (host-write-string "avm2 enterframe:") (host-newline)
    (when (= (rt-start) 1)
      (rt-slice 100000)
      (rt-slice 100000))
    (host-write-string "avm2 ef frame ") (host-write-udec (aref *mv-frame* 0))
    (host-newline)
    (rt-report))
  (put-table +rt-swf+ *avm2-timeline-swf* 0 +avm2-timeline-size+)
  (when (= (rt-load +avm2-timeline-size+) 1)
    (when (= (rt-start) 1) (rt-slice 100000))
    (rt-report)
    (when (= *fb-ok* 1)
      (hle-avm2-render)
      (host-write-string "avm2 timeline ") (host-write-udec *fb-w*)
      (host-write-string "x") (host-write-udec *fb-h*)
      (host-write-string " hash ") (host-write-hex (fb-hash) 16)
      (host-write-string " red ") (host-write-udec (fb-count #xFFFF0000))
      (host-write-string " black ") (host-write-udec (fb-count #xFF000000))
      (host-write-string " at 0,0 ")
      (host-write-hex (mem-read 32 (+ *fb-ea* (* 4 (+ (* 0 *fb-w*) 0)))) 8)
      (host-write-string " at 25,25 ")
      (host-write-hex (mem-read 32 (+ *fb-ea* (* 4 (+ (* 25 *fb-w*) 25)))) 8)
      (host-write-string " at 75,75 ")
      (host-write-hex (mem-read 32 (+ *fb-ea* (* 4 (+ (* 75 *fb-w*) 75)))) 8)
      (host-write-string " going ") (host-write-udec (if (rt-going-p) 1 0))
      (mv-goto 0 1 0)
      (host-write-string " stopped ") (host-write-udec (if (rt-going-p) 1 0))
      (host-newline)))
  ;; AVM2 ByteArray AMF3 writeObject and readObject round trip
  (put-table +rt-swf+ *avm2-amf-swf* 0 +avm2-amf-size+)
  (when (= (rt-load +avm2-amf-size+) 1)
    (when (= (rt-start) 1) (mv-goto 0 1 0) (rt-run 100000))
    (rt-report))
  ;; AVM2 SharedObject persistence across movie loads
  (setq lib::*ref-host-user-settings* "xspe-flash-test/user-settings")
  (put-table +rt-swf+ *avm2-so-write-swf* 0 +avm2-so-write-size+)
  (when (= (rt-load +avm2-so-write-size+) 1)
    (when (= (rt-start) 1) (mv-goto 0 1 0) (rt-run 100000))
    (rt-report))
  (put-table +rt-swf+ *avm2-so-read-swf* 0 +avm2-so-read-size+)
  (when (= (rt-load +avm2-so-read-size+) 1)
    (when (= (rt-start) 1) (mv-goto 0 1 0) (rt-run 100000))
    (rt-report))
  (put-table +rt-swf+ *avm2-so-gone-swf* 0 +avm2-so-gone-size+)
  (when (= (rt-load +avm2-so-gone-size+) 1)
    (when (= (rt-start) 1) (mv-goto 0 1 0) (rt-run 100000))
    (rt-report))
  (setq lib::*ref-host-user-settings* nil)
  ;; AVM2 array literal newarray objects carry the Array class
  (put-table +rt-swf+ *avm2-arrlit-swf* 0 +avm2-arrlit-size+)
  (when (= (rt-load +avm2-arrlit-size+) 1)
    (when (= (rt-start) 1) (mv-goto 0 1 0) (rt-run 100000))
    (rt-report))
  ;; AVM2 AMF3 U29 byte order for multi-byte values
  (put-table +rt-swf+ *avm2-amf-u29-swf* 0 +avm2-amf-u29-size+)
  (when (= (rt-load +avm2-amf-u29-size+) 1)
    (when (= (rt-start) 1) (mv-goto 0 1 0) (rt-run 100000))
    (rt-report))
  ;; AVM2 AMF3 XML writeObject and readObject round trip
  (put-table +rt-swf+ *avm2-amf-xml-swf* 0 +avm2-amf-xml-size+)
  (when (= (rt-load +avm2-amf-xml-size+) 1)
    (when (= (rt-start) 1) (mv-goto 0 1 0) (rt-run 100000))
    (rt-report))
  ;; AVM2 AMF3 typed vector decode and re-encode
  (put-table +rt-swf+ *avm2-amf-vec-swf* 0 +avm2-amf-vec-size+)
  (when (= (rt-load +avm2-amf-vec-size+) 1)
    (when (= (rt-start) 1) (mv-goto 0 1 0) (rt-run 100000))
    (rt-report))
  ;; AVM2 AMF3 class identity, slot member and alias reader
  (put-table +rt-swf+ *avm2-amf-class-swf* 0 +avm2-amf-class-size+)
  (when (= (rt-load +avm2-amf-class-size+) 1)
    (when (= (rt-start) 1) (mv-goto 0 1 0) (rt-run 100000))
    (rt-report))
  ;; AVM2 Dictionary runtime and AMF3 dictionary round trip
  (put-table +rt-swf+ *avm2-dict-swf* 0 +avm2-dict-size+)
  (when (= (rt-load +avm2-dict-size+) 1)
    (when (= (rt-start) 1) (mv-goto 0 1 0) (rt-run 100000))
    (rt-report))
  ;; AVM2 ByteArray objectEncoding AMF0 writeObject and readObject
  (put-table +rt-swf+ *avm2-amf0-swf* 0 +avm2-amf0-size+)
  (when (= (rt-load +avm2-amf0-size+) 1)
    (when (= (rt-start) 1) (mv-goto 0 1 0) (rt-run 100000))
    (rt-report))
  ;; AVM2 AMF3 externalizable writeExternal and readExternal
  (put-table +rt-swf+ *avm2-amf-ext-swf* 0 +avm2-amf-ext-size+)
  (when (= (rt-load +avm2-amf-ext-size+) 1)
    (when (= (rt-start) 1) (mv-goto 0 1 0) (rt-run 100000))
    (rt-report))
  ;; AVM2 stage keyboard and mouse event listeners receive input events
  (put-table +rt-swf+ *avm2-input-swf* 0 +avm2-input-size+)
  (when (= (rt-load +avm2-input-size+) 1)
    (when (= (rt-start) 1)
      (mv-goto 0 1 0)
      (rt-slice 100000)
      (rt-report)
      (flash-key-down 65)
      (rt-slice 100000)
      (flash-key-up 65)
      (rt-slice 100000)
      (flash-pointer-move 12 34)
      (rt-slice 100000)
      (flash-pointer-down)
      (rt-slice 100000)
      (flash-pointer-up)
      (rt-slice 100000)
      (rt-report)))
  ;; AVM2 SymbolClass placed clip binding and constructor order
  (put-table +rt-swf+ *avm2-clip-swf* 0 +avm2-clip-size+)
  (when (= (rt-load +avm2-clip-size+) 1)
    (when (= (rt-start) 1) (rt-slice 100000))
    (rt-report)
    (when (= (fb-alloc 64 64) 1)
      (hle-avm2-render)
      (host-write-string "avm2 clip hash ") (host-write-hex (fb-hash) 16)
      (host-write-string " red ") (host-write-udec (fb-count #xFFFF0000))
      (host-write-string " px ")
      (host-write-hex (mem-read 32 (+ *fb-ea* (* 4 (+ (* 30 64) 30)))) 8)
      (host-newline)))

  ;; AVM2 callmethod dispatch id and callstatic method index
  (put-table +rt-swf+ *avm2-call-swf* 0 +avm2-call-size+)
  (when (= (rt-load +avm2-call-size+) 1)
    (when (= (rt-start) 1)
      (mv-goto 0 1 0)
      (rt-run 100000))
    (rt-report))
  ;; linear, radial and focal gradient fills with rotated and translated matrices
  (put-table +rt-swf+ *grad-swf* 0 +grad-swf-size+)
  (when (= (rt-load +grad-swf-size+) 1)
    (when (= (rt-start) 1) (movie-run))
    (rt-report)
    (when (= (fb-alloc 256 64) 1)
      (movie-render)
      (host-write-string "grad")
      (grad-px 5 5) (grad-px 50 5) (grad-px 5 58)
      (grad-px 112 32) (grad-px 80 0) (grad-px 80 32) (grad-px 104 32)
      (grad-px 208 32) (grad-px 192 32) (grad-px 223 32)
      (host-newline)))
  ;; A stopped clip keeps its own playhead but still steps its children
  (put-table +rt-swf+ *stop-child-swf* 0 +stop-child-swf-size+)
  (when (= (rt-load +stop-child-swf-size+) 1)
    (when (= (rt-start) 1)
      (movie-run) (movie-run) (movie-run) (movie-run))
    (rt-report))
  ;; a DefineShape NewStyles record keeps earlier edges in the old styles
  (put-table +rt-swf+ *newstyles-swf* 0 +newstyles-swf-size+)
  (when (= (rt-load +newstyles-swf-size+) 1)
    (when (= (rt-start) 1) (movie-run))
    (rt-report)
    (when (= (fb-alloc 160 100) 1)
      (movie-render)
      (host-write-string "newstyles red ") (host-write-udec (fb-count #xFFFF0000))
      (host-write-string " blue ") (host-write-udec (fb-count #xFF0000FF))
      (host-newline)))
  ;; DefineShape4 edge bounds and flags precede the fill styles
  (put-table +rt-swf+ *shape4-swf* 0 +shape4-swf-size+)
  (when (= (rt-load +shape4-swf-size+) 1)
    (when (= (rt-start) 1) (movie-run))
    (rt-report)
    (when (= (fb-alloc 100 100) 1)
      (movie-render)
      (host-write-string "shape4")
      (grad-px 50 50) (grad-px 5 5) (grad-px 75 75)
      (host-newline)))
  ;; DefineShape StyleChange MoveTo sets the pen absolutely, so the second
  ;; subpath carves the hole at the stage centre.
  (put-table +rt-swf+ *moveto-swf* 0 +moveto-swf-size+)
  (when (= (rt-load +moveto-swf-size+) 1)
    (when (= (rt-start) 1) (movie-run))
    (rt-report)
    (when (= (fb-alloc 100 100) 1)
      (movie-render)
      (host-write-string "moveto")
      (grad-px 50 50) (grad-px 30 30) (grad-px 5 5) (grad-px 70 70)
      (host-newline)))
  ;; PlaceObject2 without Move at an occupied depth, and Move without a character
  (put-table +rt-swf+ *place2-swf* 0 +place2-swf-size+)
  (when (= (rt-load +place2-swf-size+) 1)
    (when (= (rt-start) 1)
      (movie-run) (movie-run) (movie-run) (movie-run))
    (rt-report)
    (host-write-string "place2 count ") (host-write-udec (aref *mv-count* 0))
    (host-write-string " char ")
    (host-write-udec (aref *dl* (+ (dl-base 0) +dl-char+)))
    (host-write-string " child ")
    (host-write-udec (aref *dl* (+ (dl-base 0) +dl-child+)))
    (host-newline))

  ;; AVM2 activation slots, dynamic keys and display child order
  (put-table +rt-swf+ *avm2-slot-swf* 0 +avm2-slot-size+)
  (when (= (rt-load +avm2-slot-size+) 1)
    (host-write-string "avm2 slots and children:") (host-newline)
    (when (= (rt-start) 1)
      (mv-goto 0 1 0)
      (rt-run 100000))
    (rt-report))
  ;; AVM2 closure getglobalscope resolves its defining script class
  (put-table +rt-swf+ *avm2-global-scope-swf* 0 +avm2-global-scope-size+)
  (when (= (rt-load +avm2-global-scope-size+) 1)
    (host-write-string "avm2 global scope:") (host-newline)
    (when (= (rt-start) 1)
      (mv-goto 0 1 0)
      (rt-run 100000))
    (rt-report))
  ;; AVM2 root loaderInfo INIT precedes COMPLETE
  (put-table +rt-swf+ *avm2-loader-init-swf* 0 +avm2-loader-init-size+)
  (when (= (rt-load +avm2-loader-init-size+) 1)
    (host-write-string "avm2 loader init:") (host-newline)
    (when (= (rt-start) 1)
      (rt-slice 100000)
      (rt-slice 100000)
      (rt-slice 100000))
    (rt-report))
  ;; AVM2 placed clip frame scripts advance with its timeline
  (put-table +rt-swf+ *avm2-clip-frame-swf* 0 +avm2-clip-frame-size+)
  (when (= (rt-load +avm2-clip-frame-size+) 1)
    (host-write-string "avm2 clip frames:") (host-newline)
    (when (= (rt-start) 1)
      (rt-slice 100000)
      (rt-slice 100000)
      (rt-slice 100000))
    (mv-goto 0 1 0)
    (rt-report))
  ;; a rewind re-placement preserves the placed child playhead
  (put-table +rt-swf+ *rewind-child-swf* 0 +rewind-child-size+)
  (when (= (rt-load +rewind-child-size+) 1)
    (when (= (rt-start) 1)
      (movie-run)
      (movie-run))
    (let ((mid (wrap 16 (aref *dl* (+ (dl-base 0) +dl-child+)))))
      (declare (type u16 mid))
      (host-write-string "rewind child frame ") (host-write-udec (aref *mv-frame* mid))
      (host-newline))
    (rt-report))
  ;; AVM2 visible, alpha and placement properties sync to placed clip entries
  (put-table +rt-swf+ *avm2-display-sync-swf* 0 +avm2-display-sync-size+)
  (when (= (rt-load +avm2-display-sync-size+) 1)
    (when (= (rt-start) 1)
      (rt-slice 100000)
      (rt-slice 100000))
    (rt-report)
    (when (= (fb-alloc 300 180) 1)
      (hle-avm2-render)
      (host-write-string "avm2 display sync red ")
      (host-write-udec (fb-count #xFFFF0000))
      (host-write-string " white ") (host-write-udec (fb-count #xFFFFFFFF))
      (host-write-string " half ")
      (host-write-hex (mem-read 32 (+ *fb-ea* (* 4 (+ (* 50 300) 50)))) 8)
      (host-write-string " hidden ")
      (host-write-hex (mem-read 32 (+ *fb-ea* (* 4 (+ (* 50 300) 150)))) 8)
      (host-write-string " scaled ")
      (host-write-hex (mem-read 32 (+ *fb-ea* (* 4 (+ (* 130 300) 200)))) 8)
      (host-write-string " green ")
      (host-write-hex (mem-read 32 (+ *fb-ea* (* 4 (+ (* 20 300) 270)))) 8)
      (host-write-string " blue ")
      (host-write-hex (mem-read 32 (+ *fb-ea* (* 4 (+ (* 70 300) 270)))) 8)
      (host-newline)))
  ;; AVM2-created sprites render scaled, rotated and nested transforms
  (put-table +rt-swf+ *avm2-transform-swf* 0 +avm2-transform-size+)
  (when (= (rt-load +avm2-transform-size+) 1)
    (when (= (rt-start) 1) (mv-goto 0 1 0) (rt-run 100000))
    (rt-report)
    (when (= (fb-alloc 160 128) 1)
      (hle-avm2-render)
      (host-write-string "avm2 transform red ")
      (host-write-udec (fb-count #xFFFF0000))
      (host-write-string " green ") (host-write-udec (fb-count #xFF00FF00))
      (host-write-string " blue ") (host-write-udec (fb-count #xFF0000FF))
      (host-write-string " yellow ") (host-write-udec (fb-count #xFFFFFF00))
      (host-write-string " red px ")
      (host-write-hex (mem-read 32 (+ *fb-ea* (* 4 (+ (* 10 160) 20)))) 8)
      (host-write-string " red px2 ")
      (host-write-hex (mem-read 32 (+ *fb-ea* (* 4 (+ (* 19 160) 39)))) 8)
      (host-write-string " green px ")
      (host-write-hex (mem-read 32 (+ *fb-ea* (* 4 (+ (* 10 160) 50)))) 8)
      (host-write-string " green px2 ")
      (host-write-hex (mem-read 32 (+ *fb-ea* (* 4 (+ (* 19 160) 69)))) 8)
      (host-write-string " blue px ")
      (host-write-hex (mem-read 32 (+ *fb-ea* (* 4 (+ (* 90 160) 20)))) 8)
      (host-write-string " blue px2 ")
      (host-write-hex (mem-read 32 (+ *fb-ea* (* 4 (+ (* 99 160) 39)))) 8)
      (host-write-string " yellow px ")
      (host-write-hex (mem-read 32 (+ *fb-ea* (* 4 (+ (* 50 160) 100)))) 8)
      (host-write-string " yellow px2 ")
      (host-write-hex (mem-read 32 (+ *fb-ea* (* 4 (+ (* 69 160) 109)))) 8)
      (host-newline)))
  ;; AVM2 placed clips synchronise replacement and removal with bound objects
  (put-table +rt-swf+ *avm2-lifecycle-swf* 0 +avm2-lifecycle-size+)
  (when (= (rt-load +avm2-lifecycle-size+) 1)
    (host-write-string "avm2 lifecycle:") (host-newline)
    (when (= (rt-start) 1)
      (dotimes (i 3)
        (rt-slice 100000)
        (when (= (fb-alloc 80 80) 1)
          (hle-avm2-render)
          (host-write-string "frame ")
          (host-write-udec (+ i 1))
          (host-write-string " red ")
          (host-write-udec (fb-count #xFFFF0000))
          (host-write-string " blue ")
          (host-write-udec (fb-count #xFF0000FF))
          (host-newline))))
    (rt-report))
  ;; AVM2 placed clip frame labels and label-targeted timeline jumps
  (put-table +rt-swf+ *avm2-label-swf* 0 +avm2-label-size+)
  (when (= (rt-load +avm2-label-size+) 1)
    (host-write-string "avm2 labels:") (host-newline)
    (when (= (rt-start) 1)
      (rt-slice 100000)
      (rt-slice 100000)
      (rt-slice 100000)
      (rt-slice 100000))
    (rt-report))
  ;; A detached AVM2 placed clip keeps its last frame, total and labels
  (put-table +rt-swf+ *avm2-detach-label-swf* 0 +avm2-detach-label-size+)
  (when (= (rt-load +avm2-detach-label-size+) 1)
    (host-write-string "avm2 detach labels:") (host-newline)
    (when (= (rt-start) 1)
      (rt-slice 100000)
      (rt-slice 100000)
      (rt-slice 100000))
    (rt-report))
  ;; AVM2 event bubbling, capture and phase fields through the display tree
  (put-table +rt-swf+ *avm2-event-bubble-swf* 0 +avm2-event-bubble-size+)
  (when (= (rt-load +avm2-event-bubble-size+) 1)
    (host-write-string "avm2 event bubble:") (host-newline)
    (when (= (rt-start) 1)
      (rt-slice 100000)
      (rt-slice 100000))
    (rt-report))
  ;; AVM2 stopPropagation keeps the current node's remaining listeners
  (put-table +rt-swf+ *avm2-event-stop-swf* 0 +avm2-event-stop-size+)
  (when (= (rt-load +avm2-event-stop-size+) 1)
    (host-write-string "avm2 event stop:") (host-newline)
    (when (= (rt-start) 1)
      (rt-slice 100000)
      (rt-slice 100000))
    (rt-report))
  ;; AVM2 display hit testing and pointer target resolution
  (put-table +rt-swf+ *avm2-hit-swf* 0 +avm2-hit-size+)
  (when (= (rt-load +avm2-hit-size+) 1)
    (host-write-string "avm2 hit:") (host-newline)
    (when (= (rt-start) 1)
      (rt-slice 100000))
    (flash-pointer-move 17 15)
    (rt-slice 100000)
    (flash-pointer-down)
    (rt-slice 100000)
    (flash-pointer-up)
    (rt-slice 100000)
    (flash-pointer-move 25 16)
    (rt-slice 100000)
    (flash-pointer-down)
    (rt-slice 100000)
    (rt-report))
  ;; AVM2 placed timeline clip and TextField glyph hit testing
  (put-table +rt-swf+ *avm2-place-hit-swf* 0 +avm2-place-hit-size+)
  (when (= (rt-load +avm2-place-hit-size+) 1)
    (host-write-string "avm2 place hit:") (host-newline)
    (when (= (rt-start) 1)
      (rt-slice 100000))
    (flash-pointer-move 20 15)
    (rt-slice 100000)
    (flash-pointer-down)
    (rt-slice 100000)
    (flash-pointer-up)
    (rt-slice 100000)
    (flash-pointer-move 88 50)
    (rt-slice 100000)
    (flash-pointer-down)
    (rt-slice 100000)
    (rt-report))
  ;; AVM2 display masks clip rendering and hit testing
  (put-table +rt-swf+ *avm2-mask-swf* 0 +avm2-mask-size+)
  (when (= (rt-load +avm2-mask-size+) 1)
    (host-write-string "avm2 mask:") (host-newline)
    (when (= (rt-start) 1)
      (rt-slice 100000))
    (rt-report)
    (when (= (fb-alloc 240 200) 1)
      (hle-avm2-render)
      (host-write-string "avm2 mask hash ") (host-write-hex (fb-hash) 16)
      (host-write-string " red ") (host-write-udec (fb-count #xFFFF0000))
      (host-write-string " green ") (host-write-udec (fb-count #xFF00FF00))
      (host-write-string " blue ") (host-write-udec (fb-count #xFF0000FF))
      (host-write-string " yellow ") (host-write-udec (fb-count #xFFFFFF00))
      (host-write-string " magenta ") (host-write-udec (fb-count #xFFFF00FF))
      (host-write-string " in px ")
      (host-write-hex (mem-read 32 (+ *fb-ea* (* 4 (+ (* 30 240) 30)))) 8)
      (host-write-string " out px ")
      (host-write-hex (mem-read 32 (+ *fb-ea* (* 4 (+ (* 30 240) 80)))) 8)
      (host-write-string " alpha px ")
      (host-write-hex (mem-read 32 (+ *fb-ea* (* 4 (+ (* 140 240) 30)))) 8)
      (host-write-string " nested px ")
      (host-write-hex (mem-read 32 (+ *fb-ea* (* 4 (+ (* 30 240) 140)))) 8)
      (host-newline)))
  ;; AVM2 embedded-font TextField glyph hit testing
  (put-table +rt-swf+ *avm2-font-hit-swf* 0 +avm2-font-hit-size+)
  (when (= (rt-load +avm2-font-hit-size+) 1)
    (host-write-string "avm2 font hit:") (host-newline)
    (when (= (rt-start) 1)
      (rt-slice 100000))
    (rt-report)
    (when (= (fb-alloc 64 64) 1)
      (hle-avm2-render)
      (host-write-string "avm2 font hit hash ") (host-write-hex (fb-hash) 16)
      (host-write-string " red ") (host-write-udec (fb-count #xFFFF0000))
      (host-newline)))
  ;; AVM2 placed timeline clip masked by a placed timeline clip
  (put-table +rt-swf+ *avm2-placed-mask-swf* 0 +avm2-placed-mask-size+)
  (when (= (rt-load +avm2-placed-mask-size+) 1)
    (host-write-string "avm2 placed mask:") (host-newline)
    (when (= (rt-start) 1)
      (rt-slice 100000))
    (rt-report)
    (when (= (fb-alloc 160 128) 1)
      (hle-avm2-render)
      (host-write-string "avm2 placed mask hash ") (host-write-hex (fb-hash) 16)
      (host-write-string " red ") (host-write-udec (fb-count #xFFFF0000))
      (host-write-string " green ") (host-write-udec (fb-count #xFF00FF00))
      (host-write-string " blue ") (host-write-udec (fb-count #xFF0000FF))
      (host-write-string " blue px ")
      (host-write-hex (mem-read 32 (+ *fb-ea* (* 4 (+ (* 10 160) 10)))) 8)
      (host-write-string " red px ")
      (host-write-hex (mem-read 32 (+ *fb-ea* (* 4 (+ (* 40 160) 40)))) 8)
      (host-write-string " out px ")
      (host-write-hex (mem-read 32 (+ *fb-ea* (* 4 (+ (* 40 160) 90)))) 8)
      (host-newline)))
  ;; AVM2 mouseEnabled and mouseChildren pointer target filtering
  (put-table +rt-swf+ *avm2-mouse-flags-swf* 0 +avm2-mouse-flags-size+)
  (when (= (rt-load +avm2-mouse-flags-size+) 1)
    (host-write-string "avm2 mouse flags:") (host-newline)
    (when (= (rt-start) 1)
      (rt-slice 100000))
    (dotimes (i 6)
      (flash-pointer-move (+ 10 (* i 25)) 20)
      (rt-slice 100000)
      (flash-pointer-down)
      (rt-slice 100000)
      (flash-pointer-up)
      (rt-slice 100000))
    (rt-report))
  ;; AVM2 focus state, focus events and mouseDown focus default action
  (put-table +rt-swf+ *avm2-focus-swf* 0 +avm2-focus-size+)
  (when (= (rt-load +avm2-focus-size+) 1)
    (host-write-string "avm2 focus:") (host-newline)
    (when (= (rt-start) 1)
      (rt-slice 100000)
      (rt-slice 100000)
      (rt-slice 100000))
    ;; click b: default action focuses b
    (flash-pointer-move 60 20) (rt-slice 100000)
    (flash-pointer-down) (rt-slice 100000)
    (flash-pointer-up) (rt-slice 100000)
    (rt-slice 100000)
    (rt-slice 100000)
    ;; keyDown goes to focused b
    (flash-key-down 65) (rt-slice 100000)
    (flash-key-up 65) (rt-slice 100000)
    (rt-slice 100000)
    ;; click d: preventDefault keeps focus on b
    (flash-pointer-move 100 20) (rt-slice 100000)
    (flash-pointer-down) (rt-slice 100000)
    (flash-pointer-up) (rt-slice 100000)
    (rt-slice 100000)
    (rt-slice 100000)
    ;; keyDown still goes to b
    (flash-key-down 66) (rt-slice 100000)
    (flash-key-up 66) (rt-slice 100000)
    (rt-slice 100000)
    ;; click empty stage: default action clears focus
    (flash-pointer-move 10 80) (rt-slice 100000)
    (flash-pointer-down) (rt-slice 100000)
    (flash-pointer-up) (rt-slice 100000)
    (rt-slice 100000)
    (rt-slice 100000)
    ;; keyDown falls back to the document root
    (flash-key-down 67) (rt-slice 100000)
    (flash-key-up 67) (rt-slice 100000)
    (rt-slice 100000)
    (rt-report))
  ;; AVM2 Tab and arrow focus navigation, keyFocusChange and removal cleanup
  (put-table +rt-swf+ *avm2-tab-focus-swf* 0 +avm2-tab-focus-size+)
  (when (= (rt-load +avm2-tab-focus-size+) 1)
    (host-write-string "avm2 tab focus:") (host-newline)
    (when (= (rt-start) 1)
      (rt-slice 100000)
      (rt-slice 100000))
    ;; Tab from no focus -> a
    (flash-key-down 9) (rt-slice 100000)
    (flash-key-up 9) (rt-slice 100000)
    (rt-slice 100000)
    ;; Tab a -> b
    (flash-key-down 9) (rt-slice 100000)
    (flash-key-up 9) (rt-slice 100000)
    (rt-slice 100000)
    ;; Shift+Tab b -> a
    (flash-key-down 16) (rt-slice 100000)
    (flash-key-down 9) (rt-slice 100000)
    (flash-key-up 9) (rt-slice 100000)
    (flash-key-up 16) (rt-slice 100000)
    (rt-slice 100000)
    ;; Right arrow a -> b
    (flash-key-down 39) (rt-slice 100000)
    (flash-key-up 39) (rt-slice 100000)
    (rt-slice 100000)
    ;; Tab b -> c
    (flash-key-down 9) (rt-slice 100000)
    (flash-key-up 9) (rt-slice 100000)
    (rt-slice 100000)
    ;; Tab from c is canceled by keyFocusChange
    (flash-key-down 9) (rt-slice 100000)
    (flash-key-up 9) (rt-slice 100000)
    (rt-slice 100000)
    (rt-slice 100000)
    ;; keyDown still targets c
    (flash-key-down 65) (rt-slice 100000)
    (flash-key-up 65) (rt-slice 100000)
    (rt-slice 100000)
    ;; click e removes focused c and prevents its own focus default
    (flash-pointer-move 140 20) (rt-slice 100000)
    (flash-pointer-down) (rt-slice 100000)
    (flash-pointer-up) (rt-slice 100000)
    (rt-slice 100000)
    (rt-slice 100000)
    ;; focus cleanup sends keyDown to the document root
    (flash-key-down 66) (rt-slice 100000)
    (flash-key-up 66) (rt-slice 100000)
    (rt-slice 100000)
    (rt-report)))

#-ctil (main)
