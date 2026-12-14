;;;; pm4pair.lisp - PM4 -> the presenter: the half of the PS4's pair that no host owns.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The counts, the skip's reason and the colour target's image are the same
;;;; whichever host answers the presenter's commands, so the machine reads them
;;;; here (src/sys/ps4/gpu.lisp, display.lisp, main.lisp) and names no pair, as
;;;; the RSX's machine reads rsxpair.lisp. PM4VK defines each of the hooks that
;;;; are a host's own again (pm4vk.lisp, pm4vkwg.lisp).
;;;;
;;;; The default here keeps each name defined so that the machine loads in a
;;;; build whose pair does not define it yet. It is never reached in a build
;;;; whose pair does.

(defpackage :pm4pair
  (:use :cl :core :present)
  (:export #:present-ps4-draw #:present-ps4-dispatch #:present-ps4-read-target
           #:present-ps4-target-image #:ps4-skip
           #:*ps4-draws* #:*ps4-skips* #:*ps4-why* #:*ps4-made*
           #:*ps4-dispatches* #:*ps4-dispatch-skips* #:*ps4-dispatch-why*))

(in-package :pm4pair)

(declaim (type u32 *ps4-draws* *ps4-skips* *ps4-why* *ps4-made*
               *ps4-dispatches* *ps4-dispatch-skips* *ps4-dispatch-why*))
(defparameter *ps4-draws* 0)            ; draws recorded
(defparameter *ps4-skips* 0)            ; draws skipped
(defparameter *ps4-why* 0)              ; the last draw skip's reason: 1 walk, 2 translate, 3 data, 4 pass, 5 pipeline
(defparameter *ps4-made* 0)             ; modules translated
(defparameter *ps4-dispatches* 0)       ; compute dispatches recorded
(defparameter *ps4-dispatch-skips* 0)   ; 1 walk, 2 translate, 3 data, 5 pipeline, 6 LDS, 7 storage image
(defparameter *ps4-dispatch-why* 0)     ; the last dispatch skip's reason

(defun ps4-skip (p why)
  "count a draw the pair could not record, with WHY, and skip it"
  (declare (type present p) (type u32 why))
  (setq *ps4-skips* (+ *ps4-skips* 1) *ps4-why* why)
  (present-skip p 0)
  nil)

(defun present-ps4-target-image (address)
  "the presenter's image of the colour target at ADDRESS (a buffer the GPU drew), 0 for none"
  (declare (type u64 address))
  (let ((p *present*))
    (when (= (pr-open p) 0) (return-from present-ps4-target-image 0))
    (dotimes (i (pr-target-count p))
      (when (= (aref (pr-target-address p) i) address)
        (return-from present-ps4-target-image (aref (pr-target-image p) i))))
    0))

;;; ---- the hooks a pair defines ----------------------------------------------------------------

(declaim (notinline present-ps4-draw present-ps4-dispatch present-ps4-read-target))

(defun present-ps4-draw (lvp)
  "the draw LVP's registers and derived state say, through the presenter"
  (declare (ignore lvp))
  nil)

(defun present-ps4-dispatch (lvp)
  "the compute dispatch LVP's registers and derived state say, through the presenter"
  (declare (ignore lvp))
  nil)

(defun present-ps4-read-target (address width height bytes)
  "the colour target at ADDRESS (WIDTH x HEIGHT, BYTES a texel) copied to the write-back buffer -> 1, or 0"
  (declare (ignore address width height bytes))
  0)
