;;;; encasm.lisp - the samples (encgen.lisp) as gas's data8 lines, for enc.cmake.
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :isa.ia64)

(format t "	.data~%")
(dolist (s (ia64-samples))
  (format t "	data8 0x~16,'0X, 0x~16,'0X~%" (ldb (byte 64 0) (second s)) (ldb (byte 64 64) (second s))))
