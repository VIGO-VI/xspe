;;;; scr.lisp - PP 0 sets, tests and reads bits of the Cyber 175's status and control register on channel 16.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The program is put in PP 0's memory from location 2, and the panel has
;;;; no words: the deadstart's input ends at once, which clears location 1
;;;; (the input's next location), and PP 0 starts there, a pass. Each
;;;; descriptor of the register (src/sys/cyber/scr.lisp, [C170HR] 5-46) is
;;;; an output on channel 16 followed by an input of the answer.
;;;;   2  LDC 4124      set bit 124 (word 7, bit 0)
;;;;   4  OAN 16
;;;;   5  IAN 16        (0)
;;;;   6  LDC 1124      test bit 124
;;;;   10 OAN 16
;;;;   11 IAN 16        1
;;;;   12 STD 40
;;;;   13 LDN 7         read word 7
;;;;   14 OAN 16
;;;;   15 IAN 16        1
;;;;   16 STD 41
;;;;   17 LDN 20        read word 20: bit 300, CP 0 stopped
;;;;   20 OAN 16
;;;;   21 IAN 16        1
;;;;   22 STD 42
;;;;   23 LDC 7000      test error: no error bit set
;;;;   25 OAN 16
;;;;   26 IAN 16        0
;;;;   27 STD 43
;;;;   30 DCN 16        leaves the channel active
;;;;   31 UJN 0         (stays)
;;;; Printed: direct cells 40 to 43, PP 0's P, channel 16 active.

(in-package :sys.cyber)

(declaim (type (simple-array u32 (25)) *program*))
(defparameter *program*
  (make-array 25 :element-type 'u32 :initial-contents
              '(#o2000 #o4124 #o7216 #o7016 #o2000 #o1124 #o7216 #o7016 #o3440
                #o1407 #o7216 #o7016 #o3441 #o1420 #o7216 #o7016 #o3442
                #o2000 #o7000 #o7216 #o7016 #o3443 #o7516 #o0300 #o0000)))

(define-entry main "main" ()
  (cyber-power-on)
  (setf (aref *ch-eq* +chan-console+) 2 (aref *ch-eq* +chan-clock+) 4)
  (setq *panel-count* 0)
  (deadstart)
  (let ((m (isa.cdc12:cdc12-m (pp-by-number 0))))
    (dotimes (i 25)
      (setf (aref m (* 2 (+ i 2))) (ash (aref *program* i) -8)
            (aref m (+ 1 (* 2 (+ i 2)))) (logand (aref *program* i) #o377))))
  (cyber-run 50)
  (say 0 "cells " (hex (pp-word 0 #o40) 4) " " (hex (pp-word 0 #o41) 4) " " (hex (pp-word 0 #o42) 4) " "
       (hex (pp-word 0 #o43) 4))
  (say 0 "pp0 p " (hex (pp-pc 0) 4) " ch16 active " (udec (aref *ch-active* #o16))))
