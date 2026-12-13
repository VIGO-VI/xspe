;;;; rsxmtlsf.lisp - the RSX's render targets on Metal: the pass, the flip's image, write-back.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The Metal presenter owns the target cache: PRESENT-TARGET (mtlframe.lisp)
;;;; keys an image by the guest address, its size and its format, and makes
;;;; it on first use. This file therefore only asks for the images a draw and
;;;; a flip name; it keeps no cache of its own.
;;;;
;;;; Write-back is refused, with a name: the Metal resolute copies an image
;;;; into the upload buffer (HOST-MTLP-READ-IMAGE) but has no call that
;;;; copies the upload buffer back to guest memory (HOST-MTLP-GET-GUEST),
;;;; so a target the GPU drew cannot reach the guest's memory yet. The
;;;; counter PRESENT-MTL-NO-WRITE-BACK says how often that was asked.

(in-package :rsxmtl)

(defvar *present-mtl-no-write-back* 0 "flips whose target could not be written back: no upload-to-guest call")

(defun present-pass-rsx (p g)
  "open or reuse the Metal pass for the RSX's targets -> 1, or 0 when there is none"
  (declare (type present p) (type gfx g))
  (present-pass p g))

(defun present-display-target (p rsx)
  "the image of the flip's display buffer when the GPU drew it -> its image, or 0"
  (declare (type present p) (type rsx rsx))
  (let* ((g (rsx-gfx rsx))
         (address (present-display-address rsx))
         (w (gfx-ref g pass width)) (h (gfx-ref g pass height))
         (format (gfx-ref g color-target 0 format)))
    (declare (type u32 address w h format))
    (if (or (= address 0) (= w 0) (= h 0) (= format 0))
        0
        (present-target p address w h format))))

(defvar *present-mtl-show-display* 0 "flips whose buffer was not a GPU target: the CPU picture path")

(defun rsxmtl-show-display (p rsx)
  "show the CPU's picture when the flip's buffer is not a GPU target"
  (declare (type present p) (type rsx rsx) (ignore rsx))
  (setq *present-mtl-show-display* (+ *present-mtl-show-display* 1))
  (present-show))

(defun present-write-back-record (p rsx slot)
  "a target cannot be read back to guest memory yet: count it and refuse"
  (declare (type present p) (type rsx rsx) (type u32 slot) (ignore p rsx slot))
  (setq *present-mtl-no-write-back* (+ *present-mtl-no-write-back* 1))
  0)

(defun present-write-back-finish (p rsx slot)
  (declare (type present p) (type rsx rsx) (type u32 slot) (ignore p rsx slot))
  nil)

(defun present-sync-rsx (p rsx)
  "a back-end write semaphore's release cannot reach guest memory yet"
  (declare (type present p) (type rsx rsx) (ignore p rsx))
  nil)
