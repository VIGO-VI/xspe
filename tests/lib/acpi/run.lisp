;;;; run.lisp - runs the entry of a test of src/lib/acpi under ctil --eval (the lowered program calls it as main).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
(in-package :lib.acpi)
#+ctil (main)
