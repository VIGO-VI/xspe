;;;; roots.lisp - the roots of the collector that the HLE builtins add (gc.lisp).
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :sys.flash)

(defun rt-mark-globals ()
  ;; the globals of every file before this one
  (gc-mark-all-globals)
  nil)

(defun hle-mark-saved-display ()
  "the display list of the movie while a loaded SWF has its place"
  (gc-mark-entries *hle-swf-save-dl* *hle-swf-sv-mv-used* *hle-swf-sv-mv-count*)
  nil)
