;;;; rsxmtlpg.lisp - the RSX's vertex and fragment programs as AIR modules: translated, loaded.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Before each draw, PRESENT-PROGRAMS makes sure the current vertex program
;;;; (the RSX's transform program from its start slot) and fragment program
;;;; (guest memory at the shader address) are AIR modules: the key is the RSX
;;;; shade key, the translation is src/isel/rsxairt.lisp, and the loader is
;;;; the presenter's PRESENT-MTL-PROGRAM.
;;;;
;;;; The first pass translates each draw. The cache and the constants binding
;;;; are the next slice, after the pair compiles.

(in-package :rsxmtl)

(defvar *rsxmtl-rs* (make-rsx-air-shade) "the translator's state for the bound programs")
(defvar *rsxmtl-rsx* nil "the RSX state of the bound programs")
(defvar *rsxmtl-vs* 0 "the bound vertex function")
(defvar *rsxmtl-fs* 0 "the bound fragment function")
(defvar *rsxmtl-mask* 0 "the texture units the bound programs sample")

(defun present-vertex-module (p rsx)
  "the bound vertex program's AIR module, loaded -> 1, or 0 on failure"
  (declare (type present p) (type rsx rsx))
  (let* ((rs *rsxmtl-rs*) (start (mreg NV4097_SET_TRANSFORM_PROGRAM_START)))
    (present-key (rsr-key rs) rsx)
    (rsx-air-vp-translate rs (rsx-program rsx) start)
    (setq *rsxmtl-vs-failures* (rsr-failures rs))
    (when (or (= (rsr-count rs) 0) (/= (rsr-failures rs) 0))
      (return-from present-vertex-module 0))
    (setq *rsxmtl-vs* (present-mtl-program *present-arena* (pr-device p)
                                           (gfx-code shade-stage vertex) (rsr-sh rs)))
    (if (= *rsxmtl-vs* 0) 0 1)))

(defun present-fragment-module (p rsx)
  "the bound fragment program's AIR module, loaded -> 1, or 0 on failure"
  (declare (type present p) (type rsx rsx))
  (let* ((rs *rsxmtl-rs*)
         (address (wrap 32 (gfx-ref (rsx-gfx rsx) program (gfx-code shade-stage fragment) identity))))
    (when (= address 0)
      (return-from present-fragment-module 0))
    (rsx-air-fp-translate rs address)
    (setq *rsxmtl-fs-failures* (rsr-failures rs))
    (when (or (= (rsr-count rs) 0) (/= (rsr-failures rs) 0))
      (return-from present-fragment-module 0))
    (setq *rsxmtl-fs* (present-mtl-program *present-arena* (pr-device p)
                                           (gfx-code shade-stage fragment) (rsr-sh rs)))
    (if (= *rsxmtl-fs* 0) 0 1)))

(defvar *rsxmtl-prog-fail* 0 "0 none, 1 vertex, 2 fragment")
(defvar *rsxmtl-vs-failures* 0)
(defvar *rsxmtl-fs-failures* 0)

(defun present-programs (p rsx)
  "the functions of the bound programs, ready for a draw -> 1, or 0 when they cannot be"
  (declare (type present p) (type rsx rsx))
  (setq *rsxmtl-prog-fail* 0)
  (if (= (present-vertex-module p rsx) 0)
      (progn (setq *rsxmtl-prog-fail* 1) 0)
      (if (= (present-fragment-module p rsx) 0)
          (progn (setq *rsxmtl-prog-fail* 2) 0)
          (let* ((start (mreg NV4097_SET_TRANSFORM_PROGRAM_START))
                 (address (wrap 32 (gfx-ref (rsx-gfx rsx) program (gfx-code shade-stage fragment) identity))))
            (setq *rsxmtl-mask* (logior (isel::rsx-vp-units (rsx-program rsx) start)
                                        (isel::rsx-fp-units address)))
            1))))

(defun present-program-vs () *rsxmtl-vs*)
(defun present-program-fs () *rsxmtl-fs*)

(defun present-program-texture-mask (p)
  (declare (type present p) (ignore p))
  *rsxmtl-mask*)

(define-rsx-viewport-params present-mtl-viewport-params host-mtlp-put32 -1.0)
(define-rsx-bank-words present-bank-words host-mtlp-put32 host-mtlp-put-constants present-mtl-viewport-params)

(defun present-bind-program-data (p rsx)
  "the bound programs' constant banks into the upload buffer, bound at argument-table 16 and 17 -> 1, or 0"
  (declare (type present p) (type rsx rsx))
  (let* ((g (rsx-gfx rsx)) (a *present-arena*) (rs *rsxmtl-rs*)
         (vbytes (* 16 (+ +rsx-vp-params+ 4)))
         (vat (present-align p)))
    (declare (type u32 vat vbytes))
    (when (> (+ vat vbytes) (pr-upload-size p))
      (return-from present-bind-program-data 0))
    (present-bank-words g (rsx-constants rsx) (mreg NV4097_SET_TRANSFORM_BRANCH_BITS) vat)
    (setf (pr-upload p) (+ vat vbytes))
    (mtl-emit-vertex-buffer a (pr-arg-table p) 16 (+ (pr-upload-buffer p) vat) 16)
    (let* ((fbytes (* 16 (+ +rsx-fp-params+ (rsr-const-count rs))))
           (fat (present-align p)))
      (declare (type u32 fat fbytes))
      (when (> (+ fat fbytes) (pr-upload-size p))
        (return-from present-bind-program-data 0))
      (host-mtlp-put32 fat (f32-bits (gfx-ref g alpha-test reference)))
      (host-mtlp-put32 (+ fat 4) (f32-bits (float (ldb (byte 12 0) (mreg NV4097_SET_SHADER_WINDOW)) 1.0)))
      (loop for i from 2 below (* 4 +rsx-fp-params+) do (host-mtlp-put32 (+ fat (* 4 i)) 0))
      (let ((address (wrap 32 (gfx-ref g program (gfx-code shade-stage fragment) identity))))
        (dotimes (i (rsr-const-count rs))
          (let ((slot (aref (rsr-const-slot rs) i)) (at (+ fat (* 16 (+ +rsx-fp-params+ i)))))
            (dotimes (k 4)
              (host-mtlp-put32 (+ at (* 4 k)) (fp-fetch-word (wrap 32 (+ address (* 16 slot) (* 4 k)))))))))
      (setf (pr-upload p) (+ fat fbytes))
      (mtl-emit-vertex-buffer a (pr-arg-table p) 17 (+ (pr-upload-buffer p) fat) 16))
    1))
