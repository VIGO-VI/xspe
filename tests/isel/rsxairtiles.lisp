;;;; rsxairtiles.lisp - the AIR pair covers the RSX fragment lanes (isel_rsxairtiles).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; A regression for the operand/canon divergence: when the guest source macros reached
;;;; the matcher expanded, every lane map was rejected and only the constant-leaf plans
;;;; survived (2 of 26). The count is stated as the fact it is: the AIR float tiles cover
;;;; 26 of the fragment program's lane bodies under the strict AIR float environment.

(in-package :isel)

(let ((n (length (lane-tilings (isa-insn-list 'isa.rsx::rsx-fp) #'rsx-lane-map (rsx-air-host) :f32))))
  (format t "rsxairtiles: ~D tilings~%" n)
  (unless (= n 26)
    (error "rsxairtiles: the AIR pair covers ~D lane bodies, not 26" n)))
