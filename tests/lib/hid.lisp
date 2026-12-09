;; hid.lisp - the abstract HID state's solver and transforms (src/lib/hid.lisp), with hidprove.lisp.
;; SPDX-License-Identifier: GPL-3.0-or-later
;;
;;   assign   HID-ASSIGN's sum is the least: against every permutation, on 200 matrices of 1 to 6 rows and up
;;            to 7 columns of costs 0..99 from a fixed LCG (a brute force over at most 7!/1! choices)
;;   identity a pad of the abstract controls' own places, kinds and roles solves to itself, its transform
;;            one AND; a wrong mapping is refuted
;;   kinds    a pad with more buttons than the abstract pad has near them takes a stick's directions for the
;;            rest (an N64's C buttons on the right stick), a button pad's analog trigger served by a button
;;   sample   the reference's HOST-HID-SAMPLE and HOST-HID-AXIS through a pad's transform and axis forms

(in-package :lib)

(defvar *lcg* 12345)
(defun lcg (n) (setq *lcg* (mod (+ (* *lcg* 1103515245) 12345) 2147483648)) (mod (ash *lcg* -8) n))

(defun brute (cost n m)
  "the least sum of N rows onto distinct columns of M, by every choice"
  (let ((best nil) (used (make-array m :initial-element nil)))
    (labels ((go-row (i sum)
               (if (= i n)
                   (when (or (null best) (< sum best)) (setq best sum))
                   (dotimes (j m)
                     (unless (aref used j)
                       (setf (aref used j) t)
                       (go-row (+ i 1) (+ sum (aref cost (+ (* i m) j))))
                       (setf (aref used j) nil))))))
      (go-row 0 0))
    best))

(format t "---- assign~%")
(let ((bad 0))
  (dotimes (k 200)
    (let* ((n (+ 1 (lcg 6))) (m (+ n (lcg (- 8 n)))) (cost (make-array (* n m))))
      (dotimes (i (* n m)) (setf (aref cost i) (lcg 100)))
      (let* ((cols (hid-assign cost n m))
             (sum (loop for i below n sum (aref cost (+ (* i m) (aref cols i)))))
             (distinct (= (length (remove-duplicates (coerce cols 'list))) n)))
        (unless (and distinct (= sum (brute cost n m))) (incf bad)))))
  (format t "200 matrices: ~d not least~%" bad))

(format t "~%---- identity~%")
(defhid-pad same-pad
  (select :button :place (-10 -5) :bit 0 :role :select) (l3 :button :place (-15 20) :bit 1 :role :press)
  (r3 :button :place (15 20) :bit 2 :role :press) (start :button :place (10 -5) :bit 3 :role :start)
  (up :button :place (-30 -10) :bit 4) (right :button :place (-20 0) :bit 5)
  (down :button :place (-30 10) :bit 6) (left :button :place (-40 0) :bit 7)
  (l2 :trigger :place (-30 -40) :bit 8) (r2 :trigger :place (30 -40) :bit 9)
  (l1 :button :place (-30 -30) :bit 10) (r1 :button :place (30 -30) :bit 11)
  (north :button :place (30 -10) :bit 12) (east :button :place (40 0) :bit 13)
  (south :button :place (30 10) :bit 14) (west :button :place (20 0) :bit 15))
(hid-check-pad 'same-pad '(logand b #xFFFF))
;; the prover is not vacuous: select's bit left out is a counterexample
(format t "  a wrong mapping: ~(~a~)~%"
        (car (isel:prove-same '(logand b #xFFFE) (hid-pad-buttons-expr 'same-pad 'b 0) :fields '((b . 33)))))

(format t "~%---- kinds~%")
;; an N64 pad's controls in the frame (*unverified* places): A and B the face's south and west, the four C
;; buttons on the right of the face, Z the left trigger, L and R the shoulders, the stick the left
(defhid-pad c-pad
  (a :button :place (30 10) :bit 15) (b :button :place (20 0) :bit 14)
  (z :button :place (-30 -40) :bit 13) (start :button :place (0 -5) :bit 12 :role :start)
  (up :button :place (-30 -10) :bit 11) (down :button :place (-30 10) :bit 10)
  (left :button :place (-40 0) :bit 9) (right :button :place (-20 0) :bit 8)
  (l :button :place (-30 -30) :bit 5) (r :button :place (30 -30) :bit 4)
  (c-up :button :place (15 10) :bit 3) (c-down :button :place (15 30) :bit 2)
  (c-left :button :place (5 20) :bit 1) (c-right :button :place (25 20) :bit 0))
(hid-show-pad 'c-pad)
(format t "  transform: ~(~s~)~%" (hid-pad-buttons-expr 'c-pad 'b 0))
(defhid-pad t-pad
  (fire :button :place (30 10) :bit 0)
  (gas :trigger :place (30 -40) :form :u8))
(hid-show-pad 't-pad)

(format t "~%---- sample~%")
(defhid-pad gcs (sx :axis :axis :x :place (-15 20) :form :u8) (sy :axis :axis :y :place (-15 20) :form :u8-up))
(ref-hid-reset)
(ref-hid-set 0 (logior (ash 1 14) (ash 1 8) (ash 1 3)) -32768 32767 0 -256 32767 0)  ; south, L2, start
(let ((b (host-hid-sample 0)))
  (format t "sample ~x: same-pad ~4,'0x, c-pad ~4,'0x~%" b (hid-pad-buttons same-pad b 0) (hid-pad-buttons c-pad b 0))
  (format t "t-pad gas ~d, gc-like sticks: x ~d y-up ~d~%" (hid-pad-axis t-pad gas 0 b)
          (hid-pad-axis gcs sx 0 b) (hid-pad-axis gcs sy 0 b)))
(setf (aref *ref-hid-connected* 1) 0)
(format t "slot 1 not connected: ~x~%" (host-hid-sample 1))
