;;;; rsxmtlsf.lisp - the RSX's render targets on Metal: the pass, the flip's image, write-back.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The Metal presenter owns the target cache: PRESENT-TARGET (mtlframe.lisp)
;;;; keys an image by the guest address, its size and its format, and makes
;;;; it on first use. This file therefore only asks for the images a draw and
;;;; a flip name; it keeps no cache of its own.
;;;;
;;;; Write-back is eager. At a flip, PRESENT-WRITE-BACK-RECORD says whether the
;;;; display target can be read back. After the present, PRESENT-WRITE-BACK-FINISH
;;;; copies the target into the upload buffer (HOST-MTLP-READ-IMAGE) and from
;;;; there into guest memory in rows (HOST-MTLP-GET-GUEST-RECT), the same two
;;;; calls the Vulkan pair uses for the same job. A surface format whose host
;;;; bytes a swap cannot undo (transform 1) is refused and counted in
;;;; PRESENT-MTL-NO-WRITE-BACK.

(in-package :rsxmtl)

(defvar *present-mtl-no-write-back* 0 "flips whose target was not read back: no format, or a repack")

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

(defun present-surface-transform (code)
  "how a colour surface's host bytes become guest bytes: 0 as they are, n every n swapped, 1 not at all"
  (declare (type u32 code))
  (let ((tr (mtl-format-transform code :color)))
    (declare (type u32 tr))
    ;; The plan reverses a whole guest word because the guest format is described
    ;; big-endian. The RSX writes its surfaces little-endian, so a reversal of the
    ;; whole word cancels, and the image and the guest hold the same bytes.
    (if (and (/= tr 0) (/= tr 1) (= tr (rsx-format-bytes code)))
        0
        tr)))

(defun present-write-back-record (p rsx image)
  "the flip's target when it can be read back -> IMAGE, else 0 and counted"
  (declare (type present p) (type rsx rsx) (type u32 image) (ignore p))
  (if (or (= image 0) (= *present-write-back* 0))
      0
      (let* ((g (rsx-gfx rsx))
             (w (gfx-ref g pass width)) (h (gfx-ref g pass height))
             (code (gfx-ref g color-target 0 format)))
        (declare (type u32 w h code))
        (if (or (= w 0) (= h 0) (= (rsx-format-bytes code) 0)
                (= (present-surface-transform code) 1))
            (progn
              (setq *present-mtl-no-write-back* (+ *present-mtl-no-write-back* 1))
              0)
            image))))

(defun present-write-back-finish (p rsx image)
  "store the pixels of IMAGE (PRESENT-WRITE-BACK-RECORD) in guest memory"
  (declare (type present p) (type rsx rsx) (type u32 image))
  (unless (= image 0)
    (let* ((g (rsx-gfx rsx))
           (w (gfx-ref g pass width)) (h (gfx-ref g pass height))
           (code (gfx-ref g color-target 0 format)) (bytes (rsx-format-bytes code))
           (b (ldb (byte 3 0) (rsx-flip-buffer rsx)))
           (stride (max (aref (rsx-display-pitch rsx) b) (* w bytes)))
           (address (wrap 32 (present-display-address rsx)))
           (swap (present-surface-transform code)))
      (declare (type u32 w h code bytes b stride address swap))
      (present-frame p)
      (when (= (host-mtlp-read-image image w h 0 bytes) 0)
        (present-flush p)
        (host-mtlp-wait)
        (rsx-display-wrote rsx address (* h stride))
        (host-mtlp-get-guest-rect address 0 (* w bytes) h stride swap))))
  nil)

(defun present-sync-rsx (p rsx)
  "a back-end write semaphore's release cannot reach guest memory yet"
  (declare (type present p) (type rsx rsx) (ignore p rsx))
  nil)
