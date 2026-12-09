;;;; itanium.lisp - the IA-64 model itanium: the Itanium processor (Merced, 2001).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; CPUID[3] family 0x07, model 0x00 [ITANIUM9300] 2.1.1. It has no long
;;;; branch: brl is an Illegal Operation fault whether it is taken or not
;;;; [ITANIUM] Vol. 3, brl; CPUID[4].lb is 0 [ITANIUM] Vol. 1, 3.1.11. The
;;;; revision, the archrev and the other bits of CPUID[4] *(unverified)*.
;;;;
;;;; :unaligned-hardware nil: every unaligned access faults *(unverified: no
;;;; source at hand says which unaligned accesses Merced does)*.

(in-package :isa.ia64)

(defmodel itanium :family ia64 :isa ia64
  :doc "the Itanium processor (Merced)"
  :cpuid-family #x07 :cpuid-model #x00 :cpuid-revision 0 :cpuid-archrev 0
  :cpuid4 #x0
  :features ()
  :stacked-regs 96
  :alat-entries 32
  :unaligned-hardware nil)
