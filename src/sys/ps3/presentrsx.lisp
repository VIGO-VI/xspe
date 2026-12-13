;;;; presentrsx.lisp - the PS3's RSX events to the presenter, whichever pair the build selected.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The RSX (src/isa/rsx/state.lisp) calls (rsx-event rsx kind) after each
;;;; clear, draw and flip. The pair the build selected (src/isel/rsxpair.lisp)
;;;; gives the draw, flip and sync, and the trace lives in src/isel/rsxtrace.lisp,
;;;; so this file is the one glue for every pair and names none.

(in-package :rsxpair)

(defun rsx-event (rsx kind)
  "the RSX's events while the presenter is open: clears and draws are
   recorded into the frame, a flip shows it"
  (declare (type rsx rsx) (type u8 kind))
  (when (= kind +rsx-event-draw+)
    (rsxtrace:dump-programs rsx))
  (let ((p *present*) (skipped (pr-skipped *present*)))
    (declare (type u32 skipped))
    (when (= (pr-open p) 1)
      (cond ((= kind +rsx-event-clear+) (present-clear p (rsx-gfx rsx)))
            ((= kind +rsx-event-draw+) (present-rsx-draw p rsx))
            ((= kind +rsx-event-flip+) (present-rsx-flip p rsx))
            ((= kind +rsx-event-sync+) (present-rsx-sync p rsx))))
    (when (and (= kind +rsx-event-draw+) (< (rsx-flips rsx) rsxtrace:*trace-until*))
      (rsxtrace:trace-draw rsx (if (= skipped (pr-skipped p)) 0 1))))
  nil)

(defpackage :sys.ps3.present
  (:use :cl :core :lib)
  (:export #:ps3-present-status #:ps3-present-forget-uploads #:ps3-trace-until))

(in-package :sys.ps3.present)

(defun ps3-present-status ()
  "the presenter's part of the control mode's status line: draws, those skipped
   and why, and the pair's own counters"
  (let ((p present:*present*))
    (say-on 0 " draws " (udec (present:pr-draws p))
            " skipped " (udec (present:pr-skipped p))
            " (programs " (udec (aref (present:pr-skip-why p) 0))
            " target " (udec (aref (present:pr-skip-why p) 1))
            " indices " (udec (aref (present:pr-skip-why p) 2))
            " vertices " (udec (aref (present:pr-skip-why p) 3))
            " pipeline " (udec (aref (present:pr-skip-why p) 4)) ")")
    (rsxpair:rsxpair-present-status-suffix)))

(defun ps3-present-forget-uploads ()
  "a state was loaded: the arrays the presenter keeps in the upload space for a draw to take again are forgotten"
  (setf (present:pr-uploads present:*present*) (wrap 32 (+ (present:pr-uploads present:*present*) 1)))
  nil)

(defun ps3-trace-until (frames)
  "trace the draws of the frames before FRAMES (the control mode's trace N)"
  (declare (type u64 frames))
  (setq rsxtrace:*trace-until* (wrap 32 frames))
  nil)
