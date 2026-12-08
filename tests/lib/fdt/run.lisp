;;;; run.lisp - runs the entry of a test of src/lib/fdt under ctil --eval
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;; The lowered program calls it as main; ECL runs the file's own #-ctil (main).
(in-package :lib.fdt)
#+ctil (main)
