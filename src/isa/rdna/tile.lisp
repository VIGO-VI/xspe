;;;; tile.lisp - the PS5 GPU's render-target tiling: where a pixel of a 64 KiB block lies.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; A colour surface of the render-target tile mode (Prospero's tile mode
;;;; #x1B, kRenderTarget; every VideoOut scan-out buffer of the PS5 has it)
;;;; is a row-major array of 64 KiB blocks, each 2^W x 2^H elements: 256 x
;;;; 256 of 1 byte, 256 x 128 of 2, 128 x 128 of 4, 128 x 64 of 8, 64 x 64
;;;; of 16. Inside a block, an element's byte offset is the XOR of terms
;;;; (x << s) & m and (y << s) & m, the bits of its column and row spread
;;;; and folded together (a gfx10 "R_X" swizzle). The terms, the block's
;;;; sizes and the mode's number as KytyPS5's
;;;; src/graphics/guest_gpu/tile.cpp (Gen5RenderTargetOffsetInBlock,
;;;; LOG2_BLOCK_THIN_64KB) and gpu_defs.h have them [KYTYPS5]; the
;;;; 4-byte terms checked against a PS5 test program's own pixel writes.
;;;; The blocks of a row: the surface's width over the block's, rounded up
;;;; (*unverified*: a width that is a multiple of the block's is all that was
;;;; seen). Slices (Z) and mip levels are not described.

(in-package :isa.rdna)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defparameter *rt-tile-terms*
    ;; bytes an element -> (log2 width, log2 height, ((coordinate shift mask) ...))
    '((1 8 8 ((y 2 #x0008) (y 4 #x0010) (y 3 #x00A0) (y 5 #x0F00) (y 6 #x1000) (y 7 #x4000)
              (x 0 #x0007) (x 3 #x0040) (x 5 #x0300) (x 4 #x0400) (x 6 #x0800) (x 7 #x2000) (x 8 #x8000)))
      (2 8 7 ((y 4 #x0070) (y 5 #x0F00) (y 8 #x5000)
              (x 1 #x000E) (x 4 #x0480) (x 5 #x0300) (x 6 #x0800) (x 7 #x2000) (x 8 #x8000)))
      (4 7 7 ((y 4 #x0070) (y 5 #x0F00) (y 9 #x1000) (y 8 #x4000)
              (x 2 #x000C) (x 5 #x0380) (x 4 #x0400) (x 6 #x0800) (x 9 #xA000)))
      (8 7 6 ((y 4 #x0010) (y 6 #x0080) (y 5 #x0F00) (y 10 #x5000)
              (x 3 #x0008) (x 4 #x0460) (x 5 #x0300) (x 6 #x0800) (x 10 #x2000) (x 9 #x8000)))
      (16 6 6 ((x 4 #x0410) (x 5 #x0340) (x 6 #x0800) (x 11 #xA000)
               (y 5 #x0F20) (y 6 #x0080) (y 10 #x1000) (y 11 #x4000))))))

(defconstant +tile-mode-render-target+ #x1B)

(defmacro define-rt-tile-offset ()
  `(defun rt-tile-offset (bytes x y width)
     "the byte offset of element (X, Y) of a render-target surface WIDTH elements wide, of BYTES (1, 2,
      4, 8 or 16) an element, from its first byte"
     (declare (type u32 bytes x y width))
     (case bytes
       ,@(mapcar
          (lambda (e)
            (destructuring-bind (b lw lh terms) e
              `(,b (let ((bx (ash x ,(- lw))) (by (ash y ,(- lh)))
                         (ix (logand x ,(1- (ash 1 lw)))) (iy (logand y ,(1- (ash 1 lh)))))
                     (declare (type u32 bx by ix iy))
                     (wrap 32 (+ (* #x10000 (+ bx (* by (ash (+ width ,(1- (ash 1 lw))) ,(- lw)))))
                                 (logxor ,@(mapcar (lambda (tm)
                                                     (destructuring-bind (c s m) tm
                                                       `(logand (ash ,(if (eq c 'x) 'ix 'iy) ,s) ,m)))
                                                   terms))))))))
          *rt-tile-terms*)
       (otherwise 0))))

(define-rt-tile-offset)

;;; The standard swizzles: SW_256B_S (1), SW_4KB_S (5) and SW_64KB_S (9), the
;;; modes of Mesa's addrlib ([MESAADDR] gfx10SwizzlePattern.h; KytyPS5's
;;; kStandard256B, kStandard4KB, kStandard64KB [KYTYPS5]). An element's byte
;;; offset in a block has bit i from the coordinate bit named at place i of
;;; its bytes' pattern: GFX10_SW_64K_S_PATINFO's nibbles for one pipe (the
;;; standard modes take no pipe XOR), NIBBLE01 then NIBBLE2 then NIBBLE3.
;;; A block of 2^8 bytes takes places 0..7, one of 2^12 0..11, one of 2^16
;;; all 16; the block's width and height are the coordinate bits its places
;;; name. Blocks lie in rows, the surface's width rounded up to the block's
;;; (Gfx10Lib::ComputeSurfaceInfoMicroTiled and MacroTiled, PowTwoAlign). One
;;; level alone: a mip chain and its tail are not described.

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defparameter *std-tile-bits*
    ;; bytes an element -> the source of byte-offset bits 0..15 (0: none)
    '((1 (x0 x1 x2 x3 y0 y1 y2 y3  y4 x4 y5 x5  y6 x6 y7 x7))
      (2 (0 x0 x1 x2 y0 y1 y2 x3   y3 x4 y4 x5  y5 x6 y6 x7))
      (4 (0 0 x0 x1 y0 y1 y2 x2    y3 x3 y4 x4  y5 x5 y6 x6))
      (8 (0 0 0 x0 y0 y1 x1 x2     y2 x3 y3 x4  y4 x5 y5 x6))
      (16 (0 0 0 0 y0 y1 x0 x1     y2 x2 y3 x3  y4 x4 y5 x5))))

  (defun std-tile-source (s)
    "(axis . bit) of a pattern entry, nil for 0"
    (unless (eql s 0)
      (let ((n (symbol-name s)))
        (cons (if (char-equal (char n 0) #\x) 'x 'y) (parse-integer n :start 1)))))

  (defun std-tile-side (bits places axis)
    "log2 of the block's side along AXIS: the highest bit of AXIS its first PLACES name, plus 1"
    (1+ (loop for s in (subseq bits 0 places)
              for src = (std-tile-source s)
              when (and src (eq (car src) axis)) maximize (cdr src)))))

(defconstant +tile-mode-std-256b+ 1)
(defconstant +tile-mode-std-4kb+ 5)
(defconstant +tile-mode-std-64kb+ 9)

(defmacro define-std-tile-offset ()
  `(defun std-tile-offset (mode bytes x y width)
     "the byte offset of element (X, Y) of a surface of standard tile MODE (1, 5 or 9), WIDTH elements wide,
      of BYTES (1, 2, 4, 8 or 16) an element, from its first byte; 0 for another mode or size"
     (declare (type u32 mode bytes x y width))
     (case mode
       ,@(loop for (mode places) in '((1 8) (5 12) (9 16))
               collect
               `(,mode
                 (case bytes
                   ,@(loop for (b bits) in *std-tile-bits*
                           collect
                           (let ((lw (std-tile-side bits places 'x)) (lh (std-tile-side bits places 'y)))
                             `(,b (let ((bx (ash x ,(- lw))) (by (ash y ,(- lh))))
                                    (declare (type u32 bx by))
                                    (wrap 32 (+ (* ,(ash 1 places)
                                                   (+ bx (* by (ash (+ width ,(1- (ash 1 lw))) ,(- lw)))))
                                                (logior
                                                 ,@(loop for s in (subseq bits 0 places) for i from 0
                                                         for src = (std-tile-source s)
                                                         when src
                                                           collect `(ash (ldb (byte 1 ,(cdr src))
                                                                              ,(if (eq (car src) 'x) 'x 'y))
                                                                         ,i)))))))))
                   (otherwise 0))))
       (otherwise 0))))

(define-std-tile-offset)
