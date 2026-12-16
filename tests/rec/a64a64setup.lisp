;;;; a64a64setup.lisp - a small A64 -> A64 plan set, set before src/rec/a64a64.lisp loads (rec_a64a64).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The pair's plans are generated ahead, in parts, with a bound (A64A64-PLANS, src/isel/a64a64.lisp).
;;;; The pinned rec test needs only that the register map, the emitters and the dispatch load, so it
;;;; searches three instructions and keeps their cache under a name of its own.

(in-package :isel)

(setq *a64a64-auto*
      (auto-pair-plans "a64 -> a64 (rec test)" 'isa.a64::a64 (isel-host :a64)
                       :names '(isa.a64::cls-int-32 isa.a64::clz-int-32 isa.a64::rbit-int-32)))
