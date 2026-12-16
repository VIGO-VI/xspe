;;;; mtlrsxvx.lisp - the RSX's vertex arrays as Metal vertex input: the host hooks.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Input location i is RSX attribute i (what the translated vertex program
;;;; reads as v[i]), fed from binding i. The fetch itself is one algorithm in
;;;; src/isel/rsxpair.lisp; Metal binds it :interleaved, one buffer with the
;;;; enabled arrays' blocks at their offsets within one stride, and this file
;;;; gives the host calls it needs:
;;;;
;;;;   the format's Metal plan (src/isa/mtl/format.lisp): its host format, its
;;;;   block bytes and its transform (0 copy, 1 repack, n swap)
;;;;   the upload by that plan (PRESENT-CONVERT-VERTEX)
;;;;   a word and the constant bank into the upload buffer
;;;;   the four-float constant's format (#x11024, four floats)

(in-package :rsxmtl)

(define-present-convert present-convert-vertex :vertex)

;;; ---- the shared vertex fetch's host hooks (src/isel/rsxpair.lisp) --------------------------------

(defun rsxpair:rsxpair-vertex-mode ()
  :interleaved)

(defun rsxpair:rsxpair-format (code use)
  "the Metal format of guest format CODE for USE: the vertex format of a :vertex plan, else its pixel format"
  (declare (type u32 code))
  (case use
    (:vertex (mtl-vertex-format-of (mtl-format-of code :vertex)))
    (:texture (mtl-format-of code :texture))
    (:shadow (mtl-format-of code :shadow))
    (:color (mtl-format-of code :color))
    (otherwise 0)))

(defun rsxpair:rsxpair-host-bytes (code use)
  "the bytes of one host block of guest format CODE for USE"
  (declare (type u32 code))
  (case use
    (:vertex (mtl-format-host-bytes code :vertex))
    (:texture (mtl-format-host-bytes code :texture))
    (:texture-srgb (mtl-format-host-bytes code :texture-srgb))
    (:shadow (mtl-format-host-bytes code :shadow))
    (:color (mtl-format-host-bytes code :color))
    (otherwise 0)))

(defun rsxpair:rsxpair-transform (code use)
  "how guest bytes of CODE become host bytes for USE: 0 copy, 1 repack, n swap every n bytes"
  (declare (type u32 code))
  (case use
    (:vertex (mtl-format-transform code :vertex))
    (:texture (mtl-format-transform code :texture))
    (:texture-srgb (mtl-format-transform code :texture-srgb))
    (:shadow (mtl-format-transform code :shadow))
    (:color (mtl-format-transform code :color))
    (otherwise 0)))

(defun rsxpair:rsxpair-convert (code src dst n gbytes hbytes)
  "N blocks of format CODE from guest SRC to upload DST, by the Metal plan"
  (declare (type u32 code src dst n gbytes hbytes))
  (present-convert-vertex code src dst n gbytes hbytes))

(defun rsxpair:rsxpair-put32 (offset value)
  (declare (type u32 offset value))
  (host-mtlp-put32 offset value))

(defun rsxpair:rsxpair-put-constants (offset constants bytes)
  (declare (type u32 offset bytes) (type (simple-array (unsigned-byte 32) (1872)) constants))
  (host-mtlp-put-constants offset constants bytes))

(defun rsxpair:rsxpair-constant-format ()
  "four floats: the guest code the Metal presenter turns into a vertex format"
  #x11024)
