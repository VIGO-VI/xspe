;;;; gxmpair.lisp - GXM -> the presenter: the half of the Vita's pair that no host owns.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The counts, the skip's reason, the shown frame's image and its pixels are the same whichever
;;;; host answers the presenter's commands, so the machine reads them here
;;;; (src/sys/vita/gpu.lisp, display.lisp, main.lisp) and names no pair, as the RSX's machine reads
;;;; rsxpair.lisp and the PS4's pm4pair.lisp. GXMVK defines each hook that is a host's own again.
;;;;
;;;; The default here keeps each name defined so that the machine loads in a build whose pair does
;;;; not define it yet, and counts what it cannot do instead of drawing nothing in silence. It is
;;;; never reached in a build whose pair does.

(defpackage :gxmpair
  (:use :cl :core :present)
  (:export #:present-vita-draw #:present-vita-scene-begin #:present-vita-scene-end
           #:present-vita-target-image #:present-vita-pixel #:present-vita-say-textures
           #:vita-skip #:vita-say-status
           #:*vita-draws* #:*vita-skips* #:*vita-why* #:*vita-why-count*
           #:*vita-made* #:*vita-failed* #:*vita-filled* #:*vita-msaa*
           #:*vita-loads* #:*vita-write-backs* #:*vita-write-backs-refused*
           #:*vita-write-backs-said*))

(in-package :gxmpair)

;; The skip's reasons are the pair's vocabulary, so they are counted here: 1 program, 2 data,
;; 3 vertices, 4 pass, 5 pipeline, 6 viewport, 7 indices, 8 descriptors, 9 no pair for this host.
(declaim (type u32 *vita-draws* *vita-skips* *vita-why* *vita-made* *vita-failed* *vita-filled*
               *vita-msaa* *vita-loads* *vita-write-backs* *vita-write-backs-refused*
               *vita-write-backs-said*)
         (type (simple-array u32 (10)) *vita-why-count*))
(defparameter *vita-draws* 0)
(defparameter *vita-skips* 0)
(defparameter *vita-why* 0)
(defparameter *vita-why-count* (make-array 10 :element-type 'u32 :initial-element 0))
(defparameter *vita-made* 0)            ; modules translated
(defparameter *vita-failed* 0)          ; programs that did not translate
(defparameter *vita-filled* 0)          ; draws with a line or point polygon mode, drawn filled
(defparameter *vita-msaa* 0)            ; draws to a multisampled target, at one sample
(defparameter *vita-loads* 0)           ; surfaces loaded
(defparameter *vita-write-backs* 0)     ; surfaces written back to guest memory
(defparameter *vita-write-backs-refused* 0)
(defparameter *vita-write-backs-said* 0) ; a bit for each write-back reason said

(defun vita-skip (p why)
  "count a draw the pair could not record, with WHY, and skip it"
  (declare (type present p) (type u32 why))
  (setq *vita-skips* (+ *vita-skips* 1) *vita-why* why)
  (when (< why 10) (setf (aref *vita-why-count* why) (+ (aref *vita-why-count* why) 1)))
  (present-skip p 0)
  nil)

;;; ---- the hooks a pair defines ----------------------------------------------------------------
;;; The scene's begin and end are the pair's (it frames them the way its host needs), the image of
;;; a surface the GPU drew is the pair's, and so is reading a pixel of the shown frame.

(declaim (notinline present-vita-draw present-vita-scene-begin present-vita-scene-end
                    present-vita-target-image present-vita-pixel present-vita-say-textures))

(defun present-vita-draw (g)
  "the draw of G's state, through the presenter. With no pair for this host the draw is counted as
   skipped, with reason 9, and the run says so once. The presenter's own skip table is not
   touched: no draw was attempted"
  (declare (ignore g))
  (let ((p *present*))
    (when (= (pr-open p) 1)
      (when (= (aref *vita-why-count* 9) 0)
        (lib:say 0 "vita: this build has no GXM pair for its GPU host: every draw is counted and skipped"))
      (vita-skip p 9)))
  nil)

(defun present-vita-scene-begin (g)
  "a scene of G's state begins. With no pair there is nothing to begin: the draw is what is counted"
  (declare (ignore g))
  nil)

(defun present-vita-scene-end (g)
  "a scene of G's state ends (the pair writes its surfaces back here). With no pair, nothing"
  (declare (ignore g))
  nil)

(defun present-vita-target-image (address)
  "the presenter's image of the colour surface at ADDRESS (one the GPU drew), 0 for none. With no
   pair, none"
  (declare (type u64 address) (ignore address))
  0)

(defun present-vita-pixel (x y)
  "the RGBA of the shown frame's pixel X, Y, as the display's hash reads it. With no pair, 0"
  (declare (type u32 x y) (ignore x y))
  0)

(defun present-vita-say-textures ()
  "the pair's texture line for the run's summary, if it has one"
  nil)

(defun vita-say-status ()
  "at the run's end: the draws, the skips by reason, the programs"
  (lib:say 0 "gxm: draws " (udec *vita-draws*) ", skipped " (udec *vita-skips*) " (programs "
           (udec (aref *vita-why-count* 1)) ", data " (udec (aref *vita-why-count* 2)) ", vertices "
           (udec (aref *vita-why-count* 3)) ", pass " (udec (aref *vita-why-count* 4)) ", pipeline "
           (udec (aref *vita-why-count* 5)) ", viewport " (udec (aref *vita-why-count* 6)) ", indices "
           (udec (aref *vita-why-count* 7)) ", descriptors " (udec (aref *vita-why-count* 8))
           "), modules " (udec *vita-made*) " made " (udec *vita-failed*)
           " failed, filled " (udec *vita-filled*) ", one-sample " (udec *vita-msaa*)
           ", surfaces loaded " (udec *vita-loads*) ", written back " (udec *vita-write-backs*)
           " (not: " (udec *vita-write-backs-refused*) ")")
  (when (> (aref *vita-why-count* 9) 0)
    (lib:say 0 "gxm: no pair " (udec (aref *vita-why-count* 9))))
  (present-vita-say-textures)
  nil)
