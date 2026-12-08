;;;; pkglen.lisp - PkgLength at its 4-byte limit: a Buffer of about 1 MiB written, read back, written again.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; [ACPI65] 20.2.4: three bytes of PkgLength hold up to 1048575 (20 bits); a Buffer (1 opcode byte) of N bytes
;;;; with its size as a DWordConst (5 bytes) has 3 + 5 + N bytes of content with 3 PkgLength bytes: N = 1048567
;;;; is the last that fits, 1048568 takes 4.

(in-package :lib.acpi)

(define-entry main "main" ()
  (aml-reset (stage-alloc #x400000) #x400000)
  (t-pkglength 1048567) (t-pkglength 1048568))

#-ctil (main)
