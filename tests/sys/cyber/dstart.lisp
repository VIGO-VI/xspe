;;;; dstart.lisp - the Cyber 175 mainframe deadstarts a panel program that writes "AB" on the console's left screen.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; No tape: the panel's words are the program (src/sys/cyber/dstart.lisp).
;;;; The deadstart loads them into PP 0 from location 1 by its IAM on
;;;; channel 0 (a block transfer resumed word by word, location 0 kept as
;;;; its P), and PP 0 starts at 1:
;;;;   1  DCN 10        (the deadstart leaves channels 0-13 active)
;;;;   2  FNC 7000 10   64 characters a line, left screen
;;;;   4  ACN 10
;;;;   5  LDC 6100      X = 100
;;;;   7  OAN 10
;;;;   10 LDC 7200      Y = 200
;;;;   12 OAN 10
;;;;   13 LDC 0102      "AB"
;;;;   15 OAN 10
;;;;   16 DCN 10
;;;;   17 UJN 0         (stays)
;;;; The other PPs wait in their input on their own channels. The CP stays
;;;; stopped (no exchange). Printed: the console's text, PP 0's P and A,
;;;; PP 1's state.

(in-package :sys.cyber)

(declaim (type (simple-array u32 (15)) *program*))
(defparameter *program*
  (make-array 15 :element-type 'u32 :initial-contents
              '(#o7510 #o7710 #o7000 #o7410 #o2000 #o6100 #o7210 #o2000 #o7200 #o7210 #o2000 #o0102
                #o7210 #o7510 #o0300)))

(define-entry main "main" ()
  (cyber-power-on)
  (setf (aref *ch-eq* +chan-console+) 2 (aref *ch-eq* +chan-clock+) 4)
  (dotimes (i 15) (panel-set i (aref *program* i)))
  (setq *panel-count* 15)
  (deadstart)
  (cyber-run 200)
  (dsp-text-dump)
  (say 0 "pp0 p " (hex (pp-pc 0) 4) " a " (hex (pp-a 0) 5) " loc 1 " (hex (pp-word 0 1) 4)
       " loc 17 " (hex (pp-word 0 #o17) 4))
  (say 0 "pp1 p " (hex (pp-pc 1) 4) " a " (hex (pp-a 1) 5) " waits " (udec (isa.cdc12:cdc12-wait (pp-by-number 1))))
  (say 0 "characters " (udec *dsp-chars*) " cp stop " (udec (isa.cdc60:cdc60-stop *cp*))))
