;;;; grvi915.lisp - print grv's plans and fusions on gen 9's EU forms (src/isel/grvrules.lisp; cmake/isplans.cmake runs it).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
(in-package :isel)
(grv-dump-host-plans :i915 (isel-host :i915-scalar))
