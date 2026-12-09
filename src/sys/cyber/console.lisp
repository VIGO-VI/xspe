;;;; console.lisp - the 6612 display console (the DD60's two screens and its keyboard) on a channel.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The console takes the functions 7000 to 7002 (characters on the left
;;;; screen: 64, 32 or 16 a line), 7100 to 7102 (the right screen), 7010 and
;;;; 7110 (dots), 7020 (one keyboard character in). An output word with its
;;;; upper six bits 60-67 sets X, 70-77 sets Y, both nine bits; any other
;;;; word is two characters of display code, each drawn at X, Y and X moved
;;;; on by the size (8, 16 or 32). In dot mode a Y word draws a dot at X, Y.
;;;; The keyboard gives one key's code, 0 when none is pressed. Facts from
;;;; [DTCYBER] console.c and charset.c (the codes, the sizes, the keys'
;;;; codes); no manual of the 6612 is at hand *(unverified)*.
;;;;
;;;; The picture: the two screens side by side, 512 by 512 each, Y up. The
;;;; characters are drawn from a 5 by 7 font made for this file, scaled to
;;;; the size. The PP's program draws the screens again and again (a frame
;;;; of the display); a dot stays lit for that frame and the next (*SCR*
;;;; 2, then 1), as the tube's phosphor keeps it.

(in-package :sys.cyber)

(defconstant +scr-w+ 1040)
(defconstant +scr-h+ 512)
(defconstant +scr-right+ 528)

(declaim (type (simple-array (unsigned-byte 8) (532480)) *scr*))
(defvar *scr* (make-array 532480 :element-type '(unsigned-byte 8) :initial-element 0))

;; a character's text place, for a text dump of what the frame drew: 2 screens x 64 x 64 cells
(declaim (type (simple-array (unsigned-byte 8) (8192)) *dsp-text*))
(defvar *dsp-text* (make-array 8192 :element-type '(unsigned-byte 8) :initial-element 0))

;; the font: 64 display codes x 7 rows, bit 4 the left column
(declaim (type (simple-array (unsigned-byte 8) (448)) *font*))
(defparameter *font*
  (make-array 448 :element-type '(unsigned-byte 8) :initial-contents
              '(
   #b00000 #b00000 #b00000 #b00000 #b00000 #b00000 #b00000   #b01110 #b10001 #b10001 #b11111 #b10001 #b10001 #b10001
   #b11110 #b10001 #b10001 #b11110 #b10001 #b10001 #b11110   #b01110 #b10001 #b10000 #b10000 #b10000 #b10001 #b01110
   #b11110 #b10001 #b10001 #b10001 #b10001 #b10001 #b11110   #b11111 #b10000 #b10000 #b11110 #b10000 #b10000 #b11111
   #b11111 #b10000 #b10000 #b11110 #b10000 #b10000 #b10000   #b01110 #b10001 #b10000 #b10111 #b10001 #b10001 #b01111
   #b10001 #b10001 #b10001 #b11111 #b10001 #b10001 #b10001   #b01110 #b00100 #b00100 #b00100 #b00100 #b00100 #b01110
   #b00111 #b00010 #b00010 #b00010 #b00010 #b10010 #b01100   #b10001 #b10010 #b10100 #b11000 #b10100 #b10010 #b10001
   #b10000 #b10000 #b10000 #b10000 #b10000 #b10000 #b11111   #b10001 #b11011 #b10101 #b10101 #b10001 #b10001 #b10001
   #b10001 #b11001 #b10101 #b10011 #b10001 #b10001 #b10001   #b01110 #b10001 #b10001 #b10001 #b10001 #b10001 #b01110
   #b11110 #b10001 #b10001 #b11110 #b10000 #b10000 #b10000   #b01110 #b10001 #b10001 #b10001 #b10101 #b10010 #b01101
   #b11110 #b10001 #b10001 #b11110 #b10100 #b10010 #b10001   #b01111 #b10000 #b10000 #b01110 #b00001 #b00001 #b11110
   #b11111 #b00100 #b00100 #b00100 #b00100 #b00100 #b00100   #b10001 #b10001 #b10001 #b10001 #b10001 #b10001 #b01110
   #b10001 #b10001 #b10001 #b10001 #b10001 #b01010 #b00100   #b10001 #b10001 #b10001 #b10101 #b10101 #b10101 #b01010
   #b10001 #b10001 #b01010 #b00100 #b01010 #b10001 #b10001   #b10001 #b10001 #b01010 #b00100 #b00100 #b00100 #b00100
   #b11111 #b00001 #b00010 #b00100 #b01000 #b10000 #b11111   #b01110 #b10001 #b10011 #b10101 #b11001 #b10001 #b01110
   #b00100 #b01100 #b00100 #b00100 #b00100 #b00100 #b01110   #b01110 #b10001 #b00001 #b00010 #b00100 #b01000 #b11111
   #b11111 #b00010 #b00100 #b00010 #b00001 #b10001 #b01110   #b00010 #b00110 #b01010 #b10010 #b11111 #b00010 #b00010
   #b11111 #b10000 #b11110 #b00001 #b00001 #b10001 #b01110   #b00110 #b01000 #b10000 #b11110 #b10001 #b10001 #b01110
   #b11111 #b00001 #b00010 #b00100 #b01000 #b01000 #b01000   #b01110 #b10001 #b10001 #b01110 #b10001 #b10001 #b01110
   #b01110 #b10001 #b10001 #b01111 #b00001 #b00010 #b01100   #b00000 #b00100 #b00100 #b11111 #b00100 #b00100 #b00000
   #b00000 #b00000 #b00000 #b11111 #b00000 #b00000 #b00000   #b00000 #b00100 #b10101 #b01110 #b10101 #b00100 #b00000
   #b00000 #b00001 #b00010 #b00100 #b01000 #b10000 #b00000   #b00010 #b00100 #b01000 #b01000 #b01000 #b00100 #b00010
   #b01000 #b00100 #b00010 #b00010 #b00010 #b00100 #b01000   #b00000 #b00000 #b00000 #b00000 #b00000 #b00000 #b00000
   #b00000 #b00000 #b11111 #b00000 #b11111 #b00000 #b00000   #b00000 #b00000 #b00000 #b00000 #b00000 #b00000 #b00000
   #b00000 #b00000 #b00000 #b00000 #b01100 #b00100 #b01000   #b00000 #b00000 #b00000 #b00000 #b00000 #b01100 #b01100
   #b00000 #b00000 #b00000 #b00000 #b00000 #b00000 #b00000   #b00000 #b00000 #b00000 #b00000 #b00000 #b00000 #b00000
   #b00000 #b00000 #b00000 #b00000 #b00000 #b00000 #b00000   #b00000 #b00000 #b00000 #b00000 #b00000 #b00000 #b00000
   #b00000 #b00000 #b00000 #b00000 #b00000 #b00000 #b00000   #b00000 #b00000 #b00000 #b00000 #b00000 #b00000 #b00000
   #b00000 #b00000 #b00000 #b00000 #b00000 #b00000 #b00000   #b00000 #b00000 #b00000 #b00000 #b00000 #b00000 #b00000
   #b00000 #b00000 #b00000 #b00000 #b00000 #b00000 #b00000   #b00000 #b00000 #b00000 #b00000 #b00000 #b00000 #b00000
   #b00000 #b00000 #b00000 #b00000 #b00000 #b00000 #b00000   #b00000 #b00000 #b00000 #b00000 #b00000 #b00000 #b00000
   #b00000 #b00000 #b00000 #b00000 #b00000 #b00000 #b00000   #b00000 #b00000 #b00000 #b00000 #b00000 #b00000 #b00000
   #b00000 #b00000 #b00000 #b00000 #b00000 #b00000 #b00000   #b00000 #b00000 #b00000 #b00000 #b00000 #b00000 #b00000
)))

(declaim (type u32 *dsp-x* *dsp-y* *dsp-size* *dsp-screen* *dsp-dots* *key-in*)
         (type u64 *dsp-chars* *dsp-frames*))
(defparameter *dsp-x* 0)
(defparameter *dsp-y* 0)
(defparameter *dsp-size* 8)
(defparameter *dsp-screen* 0)
(defparameter *dsp-dots* 0)
(defparameter *dsp-chars* 0)
(defparameter *dsp-frames* 0)
(defparameter *key-in* 0 "a key's display code waiting for the keyboard function, 0 none")

(defun dsp-function (ch code)
  (declare (type u32 ch code))
  (setf (aref *ch-fcode* ch) code)
  (the u32
       (cond ((or (= code #o7000) (= code #o7001) (= code #o7002))
              (setq *dsp-screen* 0 *dsp-dots* 0 *dsp-size* (ash 8 (- code #o7000))) +fc-accepted+)
             ((or (= code #o7100) (= code #o7101) (= code #o7102))
              (setq *dsp-screen* 1 *dsp-dots* 0 *dsp-size* (ash 8 (- code #o7100))) +fc-accepted+)
             ((= code #o7010) (setq *dsp-screen* 0 *dsp-dots* 1) +fc-accepted+)
             ((= code #o7110) (setq *dsp-screen* 1 *dsp-dots* 1) +fc-accepted+)
             ((= code #o7020) +fc-accepted+)
             (t +fc-declined+))))

(defun dsp-plot (x y)
  "light the screen's point X, Y (Y up)"
  (declare (type u32 x y))
  (let ((px (+ x (if (= *dsp-screen* 1) +scr-right+ 0))) (py (- 511 (logand y 511))))
    (when (< px +scr-w+)
      (setf (aref *scr* (+ (* py +scr-w+) px)) 2)))
  nil)

(defun dsp-char (c)
  "display code C at X, Y in the size, then X on"
  (declare (type u32 c))
  (let ((s (ash *dsp-size* -3)))
    (when (and (> c 0) (< c #o60))
      (setq *dsp-chars* (+ *dsp-chars* 1))
      (let ((tx (ash *dsp-x* -3)) (ty (ash (- 511 (logand *dsp-y* 511)) -3)))
        (when (and (< tx 64) (< ty 64))
          (setf (aref *dsp-text* (+ (* *dsp-screen* 4096) (* ty 64) tx)) c)))
      ;; the cell's lower left at X, Y: 5 x 7 in its lower 7/8
      (dotimes (row 7)
        (let ((bits (aref *font* (+ (* c 7) row))))
          (dotimes (col 5)
            (when (= (logand (ash bits (- col 4)) 1) 1)
              (dotimes (dy s)
                (dotimes (dx s)
                  (dsp-plot (wrap 9 (+ *dsp-x* (* col s) dx)) (wrap 9 (- (+ *dsp-y* (* (- 7 row) s)) dy))))))))))
    (setq *dsp-x* (wrap 9 (+ *dsp-x* *dsp-size*))))
  nil)

(defun dsp-io (ch)
  (declare (type u32 ch))
  (let ((f (aref *ch-fcode* ch)))
    (cond ((= f #o7020)
           (when (= (aref *ch-full* ch) 0)
             (setf (aref *ch-data* ch) *key-in* (aref *ch-full* ch) 1 (aref *ch-fcode* ch) 0)
             (setq *key-in* 0)))
          ((= (aref *ch-full* ch) 1)
           (let* ((w (aref *ch-data* ch)) (hi (logand (ash w -6) #o77)))
             (setf (aref *ch-full* ch) 0)
             (cond ((>= hi #o70)
                    (setq *dsp-y* (logand w #o777))
                    (when (= *dsp-dots* 1) (dsp-plot *dsp-x* *dsp-y*)))
                   ((>= hi #o60) (setq *dsp-x* (logand w #o777)))
                   ((= *dsp-dots* 0) (dsp-char hi) (dsp-char (logand w #o77)))
                   (t nil))))
          (t nil)))
  nil)

(defun dsp-frame-end ()
  "a frame of the display ends: what it drew fades one step"
  (setq *dsp-frames* (+ *dsp-frames* 1))
  (dotimes (i 532480)
    (let ((v (aref *scr* i)))
      (when (> v 0) (setf (aref *scr* i) (- v 1)))))
  nil)

;; display code to ASCII, for the text dump ([DTCYBER] charset.c's consoleToAscii)
(defun dsp-ascii (c)
  (declare (type u32 c))
  (the u32 (cond ((= c 0) 32)
                 ((<= c #o32) (+ 64 c))
                 ((<= c #o44) (+ 48 (- c #o33)))
                 ((= c #o45) 43) ((= c #o46) 45) ((= c #o47) 42) ((= c #o50) 47)
                 ((= c #o51) 40) ((= c #o52) 41) ((= c #o54) 61) ((= c #o56) 44) ((= c #o57) 46)
                 (t 32))))

(defun dsp-text-dump ()
  "the characters the frames since the last dump drew, both screens, as text lines (blank lines left out)"
  (dotimes (scr 2)
    (host-write-string (if (= scr 0) "-- left screen" "-- right screen"))
    (host-newline)
    (dotimes (row 64)
      (let ((any 0))
        (dotimes (col 64) (when (/= (aref *dsp-text* (+ (* scr 4096) (* row 64) col)) 0) (setq any 1)))
        (when (= any 1)
          (dotimes (col 64)
            (host-write-char (dsp-ascii (aref *dsp-text* (+ (* scr 4096) (* row 64) col)))))
          (host-newline)))))
  (dotimes (i 8192) (setf (aref *dsp-text* i) 0))
  nil)

;; a host key (USB HID usage, src/lib/hosts.lisp's HOST-KEY-EVENT) to the 6612's code, 0 for none
;; ([DTCYBER] charset.c's asciiToConsole for the codes)
(defun hid-to-console (k shift)
  (declare (type u32 k shift))
  (the u32 (cond ((and (>= k 4) (<= k #x1D)) (- k 3))                        ; A-Z: 01-32
                 ((and (= shift 1) (= k #x25)) #o47)                          ; *
                 ((and (= shift 1) (= k #x26)) #o51)                          ; (
                 ((and (= shift 1) (= k #x27)) #o52)                          ; )
                 ((and (= shift 1) (= k #x2E)) #o45)                          ; +
                 ((and (>= k #x1E) (<= k #x26)) (+ #o34 (- k #x1E)))          ; 1-9
                 ((= k #x27) #o33)                                            ; 0
                 ((= k #x28) #o60) ((= k #x58) #o60)                          ; Enter
                 ((= k #x2A) #o61)                                            ; Backspace
                 ((= k #x2C) #o62)                                            ; space
                 ((= k #x2D) #o46) ((= k #x2E) #o54)                          ; - =
                 ((= k #x36) #o56) ((= k #x37) #o57) ((= k #x38) #o50)        ; , . /
                 ((= k #x57) #o45) ((= k #x56) #o46) ((= k #x55) #o47) ((= k #x54) #o50)
                 (t 0))))

(defun dsp-poll-keys ()
  "a waiting key press from the host into *KEY-IN*, when the console has taken the last"
  (when (= *key-in* 0)
    (loop
      (let ((e (host-key-event)))
        (when (= e 0) (return))
        (when (= (logand (ash e -16) 1) 1)
          (let ((c (hid-to-console (logand e #xFFFF) (if (/= (logand (ash e -24) #x22) 0) 1 0))))
            (when (/= c 0) (setq *key-in* c) (return)))))))
  nil)
