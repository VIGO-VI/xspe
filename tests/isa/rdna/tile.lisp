;;;; tile.lisp - the standard swizzles' offsets (src/isa/rdna/tile.lisp, STD-TILE-OFFSET) on sample elements.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Each want is worked out by hand from the masks of [KYTYPS5]'s
;;;; Gen5Standard4KBOffsetInBlock (the shift-and-mask terms, not addrlib's
;;;; pattern table that the code reads) and its 64 KiB bits 12..15
;;;; (Standard64KBTables' SOURCES); the block's place from its row: the
;;;; width rounded up to the block's.

(in-package :isa.rdna)

(defmacro check (mode bytes x y width want)
  `(let ((got (std-tile-offset ,mode ,bytes ,x ,y ,width)))
     (format t "mode ~D bytes ~2D (~3D, ~3D) width ~4D -> ~6,'0X~A~%" ,mode ,bytes ,x ,y ,width got
             (if (= got ,want) "" " WRONG"))))

;; 4 KiB, 4 bytes: x0 x1 at 2 3, y0..y2 at 4..6, x2 at 7, y3 8, x3 9, y4 10, x4 11; 32 x 32 a block
(check 5 4 1 0 4 4)
(check 5 4 0 1 4 #x10)
(check 5 4 3 3 4 #x3C)
(check 5 4 4 0 32 #x80)
(check 5 4 8 0 32 #x200)
(check 5 4 0 8 32 #x100)
(check 5 4 31 31 32 #xFFC)
(check 5 4 32 0 64 #x1000)          ; the next block of the row
(check 5 4 0 32 64 #x2000)          ; the next row of blocks: two blocks a row
(check 5 4 0 32 33 #x2000)          ; 33 wide rounds up to two blocks
;; 4 KiB, 8 bytes: (5, 6): y1 << 4, y2 << 6, x0 << 3, x2 << 5
(check 5 8 5 6 32 #x1A8)
;; 4 KiB, 1 and 16 bytes
(check 5 1 15 15 64 #xFF)
(check 5 1 16 0 64 #x200)
(check 5 16 1 0 16 #x40)
(check 5 16 0 1 16 #x10)
;; 256 bytes: the 4 KiB offset's low byte, 8 x 8 a block of 4 bytes
(check 1 4 7 7 8 #xFC)
(check 1 4 8 0 16 #x100)
;; 64 KiB, 4 bytes: y5 at 12, x5 13, y6 14, x6 15; 128 x 128 a block
(check 9 4 0 32 128 #x1000)
(check 9 4 32 0 128 #x2000)
(check 9 4 64 64 128 #xC000)
(check 9 4 128 0 256 #x10000)
;; a mode that is not a standard one
(check 27 4 1 1 4 0)
