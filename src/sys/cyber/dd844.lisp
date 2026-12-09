;;;; dd844.lisp - the disks on a channel: none described yet, every function refused.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The 844 and 885 disk units behind their controllers (the 7054/7154
;;;; and 7155 of [DTCYBER] dd8xx.c) are the next step: until then the disk
;;;; channel's equipment refuses every function, which a PP program sees as
;;;; a channel that stays active and full (no answer).

(in-package :sys.cyber)

(declaim (type (simple-array (signed-byte 32) (8)) *dd-h*))
(defvar *dd-h* (make-array 8 :element-type '(signed-byte 32) :initial-element -1))

(defun dd-attach (unit h)
  "disk image handle H (open) as UNIT: kept for the disks' description"
  (declare (type u32 unit) (type s32 h))
  (when (< unit 8) (setf (aref *dd-h* unit) h))
  nil)

(defun dd-function (ch code)
  (declare (type u32 ch code) (ignore ch code))
  (the u32 +fc-declined+))

(defun dd-io (ch)
  (declare (type u32 ch) (ignore ch))
  nil)

(defun dd-disconnect (ch)
  (declare (type u32 ch))
  (setf (aref *ch-full* ch) 0 (aref *ch-sel* ch) 0)
  nil)
