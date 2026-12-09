;;;; mt669.lisp - 669 nine-track tape units on a channel: the controller of the 6000 and Cyber 70 era, on the tape images of mt679.lisp.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The units, their images and their records are mt679.lisp's (MT-READ-RECORD
;;;; and the others); this file is the 669's functions and their words on the
;;;; channel. The facts are [DTCYBER] mt669.c's (facts, no code; no 669
;;;; manual is at hand, all of it *(unverified)*). A function with bits 9-11
;;;; not 0 (another equipment) is refused.
;;;;   0000 clear unit           0001, 0002, 0003 release
;;;;   0005, 0105, 0006-0306, 0007-0207 parity, density, clipping, sprocket
;;;;        delay: taken, no effect
;;;;   0010 rewind  0110 rewind, unload  0011 stop motion
;;;;   0012 general status: 2 words in, the channel disconnected after the last
;;;;        or 50 rounds after a word is put on it, taken or not
;;;;   0112, 0212 detailed, cumulative status: 8 words in
;;;;   0013 forespace  0113 backspace  0015, 0115 search tape mark forward, back
;;;;   0020+u connect unit u (0-7: units 0-3 here, empty or not)
;;;;   0030 format unit: 2 words out; word 1 bit 4 selects unit (bits 0-3),
;;;;        bit 11 the conversion (bits 8-10, 0 packed, 1-3 a table)
;;;;   0034 format the controller's unit status: 1 word out
;;;;   0040 read forward: the record's words in, disconnected after the last
;;;;   0050, 0150, 0250 write, 0051 tape mark, 0152 erase: no write ring here,
;;;;        so taken with no effect
;;;;   0131, 0231, 0331 load conversion table 1-3: words out until the
;;;;        disconnect, one per frame value: bits 0-5 the character
;;;;   0260+u connect unit u, rewind, read its first record packed
;;;;   0414 master clear
;;;; In packed mode an odd record gets a frame of 377 before three frames go
;;;; to two words. The general status word 1: 4000 alert, 0200 write
;;;; enabled, 0100 nine track, 0040 odd count, 0020 tape mark, 0010 end of
;;;; tape, 0004 load point, 0001 ready; word 2 the block's CRC (0 here).
;;;; The detailed status: word 1 the error code, word 3 bit 5 a flag
;;;; character and bit 10 an odd count, word 5 0600 + the unit, words 7 and
;;;; 8 the record's frames.

(in-package :sys.cyber)

(declaim (type u32 *mt9-left* *mt9-n* *mt9-ct*))
(defparameter *mt9-left* 0 "the words left of a status block or a format")
(defparameter *mt9-n* 0 "the status block's length")
(defparameter *mt9-ct* 0 "the next entry of a conversion table being loaded")

(defun mt9-unit-ok (u) (declare (type s32 u)) (and (>= u 0) (< u +mt-units+)))

(defun mt9-reset (u)
  (declare (type s32 u))
  (when (mt9-unit-ok u) (setf (aref *mt-flags* u) 0 (aref *mt-err* u) 0))
  nil)

(defun mt9-general (u)
  "the general status of unit U (or none) in *MT-ST* 1-2"
  (declare (type s32 u))
  (dotimes (i 17) (setf (aref *mt-st* i) 0))
  (setf (aref *mt-st* 1) #o100)
  (when (mt9-unit-ok u)
    (let ((f (aref *mt-flags* u)))
      (setf (aref *mt-st* 1)
            (logior #o100
                    (if (/= (logand f +mtf-alert+) 0) #o4000 0)
                    (if (/= (logand f +mtf-odd+) 0) #o40 0)
                    (if (/= (logand f +mtf-mark+) 0) #o20 0)
                    (if (/= (logand f +mtf-eot+) 0) #o10 0)
                    (if (= (aref *mt-blk* u) 0) #o4 0)
                    (if (mt-ready u) 1 0)))))
  (setq *mt9-n* 2 *mt9-left* 2)
  nil)

(defun mt9-detailed (u)
  "the detailed status of unit U (or none) in *MT-ST* 1-8"
  (declare (type s32 u))
  (dotimes (i 17) (setf (aref *mt-st* i) 0))
  (when (mt9-unit-ok u)
    (let ((f (aref *mt-flags* u)))
      (setf (aref *mt-st* 1) (aref *mt-err* u)
            (aref *mt-st* 3) (logior (if (/= (logand f +mtf-flag+) 0) #o40 0)
                                     (if (/= (logand f +mtf-odd+) 0) #o2000 0))
            (aref *mt-st* 5) (+ #o600 u)
            (aref *mt-st* 7) (logand (ash *mt-frames* -12) #o7777)
            (aref *mt-st* 8) (logand *mt-frames* #o7777))))
  (setq *mt9-n* 8 *mt9-left* 8)
  nil)

(defun mt9-search-mark (u back)
  "forespace (or backspace, BACK 1) until a tape mark, the end or the load point"
  (declare (type s32 u) (type u32 back))
  (loop
    (if (= back 0)
        (mt-skip-record u)
        (let ((p (aref *mt-pos* u)))
          (mt-backspace u)
          (when (and (>= p 4) (= (mt-u32-at u (- p 4)) 0))
            (setf (aref *mt-flags* u) (logior (aref *mt-flags* u) +mtf-mark+)))))
    (when (or (/= (logand (aref *mt-flags* u) (logior +mtf-mark+ +mtf-alert+)) 0)
              (and (= back 1) (= (aref *mt-pos* u) 0)))
      (return)))
  (when (= back 1)
    (when (= (aref *mt-pos* u) 0)
      (setf (aref *mt-flags* u) (logior (aref *mt-flags* u) +mtf-alert+) (aref *mt-err* u) #o30))
    (setf (aref *mt-flags* u) (logand (aref *mt-flags* u) (lognot +mtf-mark+))))
  nil)

(defun mt9-function (ch code)
  (declare (type u32 ch code))
  (setf (aref *ch-fcode* ch) 0)
  (if (/= (logand (ash code -9) 7) 0)
      (the u32 +fc-declined+)
      (let* ((f (logand code #o777)) (u *mt-unit*) (ok (mt9-unit-ok u)) (rd (and ok (mt-ready u))))
        (the u32
             (cond ((= f #o0) (setq *mt-len* 0) (mt9-reset u) +fc-processed+)
                   ((and (>= f #o1) (<= f #o3)) (setq *mt-unit* -1) +fc-processed+)
                   ((or (= f #o5) (= f #o105) (= (logand f #o77) #o6) (= (logand f #o77) #o7) (= f #o11))
                    (mt9-reset u) +fc-processed+)
                   ((= f #o10)
                    (when rd (mt9-reset u) (setf (aref *mt-pos* u) 0 (aref *mt-blk* u) 0))
                    +fc-processed+)
                   ((= f #o110)
                    (when rd (mt9-reset u) (setf (aref *mt-pos* u) 0 (aref *mt-blk* u) 0 (aref *mt-h* u) -1))
                    +fc-processed+)
                   ((= f #o12) (mt9-general u) (setf (aref *ch-fcode* ch) #o12) +fc-accepted+)
                   ((or (= f #o112) (= f #o212)) (mt9-detailed u) (setf (aref *ch-fcode* ch) #o12) +fc-accepted+)
                   ((= f #o13) (when rd (mt9-reset u) (mt-skip-record u)) +fc-processed+)
                   ((= f #o113) (when rd (mt9-reset u) (mt-backspace u)) +fc-processed+)
                   ((= f #o15) (when rd (mt9-reset u) (mt9-search-mark u 0)) +fc-processed+)
                   ((= f #o115) (when rd (mt9-reset u) (mt9-search-mark u 1)) +fc-processed+)
                   ((and (>= f #o20) (<= f #o27))
                    (if (< (- f #o20) +mt-units+)
                        (progn (setq *mt-unit* (- f #o20)) +fc-processed+)
                        (progn (setq *mt-unit* -1) +fc-declined+)))
                   ((= f #o30) (mt9-reset u) (setq *mt9-left* 2) (setf (aref *ch-fcode* ch) f) +fc-accepted+)
                   ((= f #o34) (setq *mt9-left* 1) (setf (aref *ch-fcode* ch) f) +fc-accepted+)
                   ((= f #o40)
                    (if rd
                        (progn (mt9-reset u) (mt-read-record u) (setf (aref *ch-fcode* ch) f) +fc-accepted+)
                        +fc-processed+))
                   ((or (= f #o50) (= f #o150) (= f #o250) (= f #o51) (= f #o152)) +fc-processed+)
                   ((or (= f #o131) (= f #o231) (= f #o331))
                    (setq *mt9-ct* 0) (setf (aref *ch-fcode* ch) f) +fc-accepted+)
                   ((and (>= f #o260) (<= f #o267))
                    (let ((v (- f #o260)))
                      (if (and (< v +mt-units+) (mt-ready v))
                          (progn (setq *mt-unit* v)
                                 (mt9-reset v)
                                 (setf (aref *mt-pos* v) 0 (aref *mt-blk* v) 0 (aref *mt-conv* v) 0)
                                 (mt-read-record v)
                                 (setf (aref *ch-fcode* ch) #o40)
                                 +fc-accepted+)
                          (progn (setq *mt-unit* -1) +fc-declined+))))
                   ((= f #o414)
                    (setq *mt-unit* -1)
                    (setf (aref *ch-fcode* ch) f)
                    +fc-accepted+)
                   (t (when ok (setf (aref *mt-flags* u) (logior (aref *mt-flags* u) +mtf-alert+)
                                     (aref *mt-err* u) #o50))
                      +fc-declined+))))))

(defun mt9-format-word (ch k p)
  "word K (1 or 2) of a format unit, P"
  (declare (type u32 ch k p) (ignore ch))
  (when (= k 1)
    (when (= (logand (ash p -4) 1) 1)
      (let ((v (logand p #o17)))
        (setq *mt-unit* (if (< v +mt-units+) v -1))))
    (when (and (mt9-unit-ok *mt-unit*) (= (logand (ash p -11) 1) 1))
      (let ((c (logand (ash p -8) 7)))
        (setf (aref *mt-conv* *mt-unit*) (if (> c 3) 0 c)))))
  nil)

(defun mt9-io (ch)
  (declare (type u32 ch))
  (let ((f (aref *ch-fcode* ch)))
    (cond ((= f #o40)
           (when (= (aref *ch-full* ch) 0)
             (if (>= *mt-at* *mt-len*)
                 (setf (aref *ch-active* ch) 0 (aref *ch-sel* ch) 0 (aref *ch-fcode* ch) 0)
                 (progn (setf (aref *ch-data* ch) (aref *mt-buf* *mt-at*) (aref *ch-full* ch) 1)
                        (setq *mt-at* (+ *mt-at* 1))
                        (when (>= *mt-at* *mt-len*)
                          (setf (aref *ch-disc* ch) 1 (aref *ch-fcode* ch) 0))))))
          ((= f #o12)
           (when (and (= (aref *ch-full* ch) 0) (> *mt9-left* 0))
             (setf (aref *ch-data* ch) (aref *mt-st* (- (+ *mt9-n* 1) *mt9-left*)) (aref *ch-full* ch) 1)
             (setq *mt9-left* (- *mt9-left* 1))
             (when (= *mt9-n* 2) (chan-delay-disc ch 50))
             (when (= *mt9-left* 0) (setf (aref *ch-disc* ch) 1 (aref *ch-fcode* ch) 0))))
          ((or (= f #o30) (= f #o34))
           (when (= (aref *ch-full* ch) 1)
             (when (= f #o30) (mt9-format-word ch (- 3 *mt9-left*) (aref *ch-data* ch)))
             (setf (aref *ch-full* ch) 0)
             (setq *mt9-left* (- *mt9-left* 1))
             (when (= *mt9-left* 0) (setf (aref *ch-fcode* ch) 0))))
          ((or (= f #o131) (= f #o231) (= f #o331))
           (when (= (aref *ch-full* ch) 1)
             (when (< *mt9-ct* 256)
               (setf (aref *mt-rconv* (+ (* 256 (- (ash f -6) 1)) *mt9-ct*))
                     (logand (aref *ch-data* ch) #o77))
               (setq *mt9-ct* (+ *mt9-ct* 1)))
             (setf (aref *ch-full* ch) 0)))
          ((= f #o414) (setf (aref *ch-full* ch) 0))
          (t nil)))
  nil)

(defun mt9-disconnect (ch)
  (declare (type u32 ch))
  (setf (aref *ch-full* ch) 0 (aref *ch-sel* ch) 0 (aref *ch-fcode* ch) 0)
  nil)
