;;;; ussairval.lisp - ussair.lisp's program evaluated (isel_ussair), its libraries printed for tests/isa/air/val.cmake.
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :isel)

(defun air-save (name n)
  (when (and (> n 0) (fboundp 'file-out-bytes)) (file-out-bytes (format nil "~A.metallib" name) (isa.air:air-shader-mtlb-bytes *ga-sh*) n)))
(main)
