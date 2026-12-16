;;;; host-a64.lisp - the A64 host layer's own guest: its register map.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;
;;; The identity pair (A64 as guest and as host, docs/isa.md) has no pair file of its own
;;; (tools/ci/check-pairings.py): its register map is the host layer's and lives here, loaded
;;; before emit.lisp as every pair's map is (files.cmake, when the pair has no <guest><host>m.lisp),
;;; and its guest declaration is the A64 guest's for every host (a64.lisp).
;;; The host layer is the A64 one (regmap.lisp's :a64 fact: X0 the calls' argument and result,
;;; X29 and X30 the frame record's, the callee-saved registers for the state, the hot guest
;;; registers and the scratch).

(in-package :rec)

(define-derived-regmap :a64 :state isa.a64::a64 :host :a64)
