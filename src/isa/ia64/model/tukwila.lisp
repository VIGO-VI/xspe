;;;; tukwila.lisp - the IA-64 model tukwila: the Itanium 9300 series (Tukwila).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; CPUID[3] family 0x20, model 0x02; "compared to the dual-core Itanium
;;;; processors, the 9300 series introduces no new instructions"
;;;; [ITANIUM9300] 2.1.1, 2.1.3: the application architecture of the
;;;; montecito model. The revision and the archrev *(unverified)*.

(in-package :isa.ia64)

(defmodel tukwila :family ia64 :isa ia64
  :doc "the Itanium 9300 series (Tukwila)"
  :cpuid-family #x20 :cpuid-model #x02 :cpuid-revision 4 :cpuid-archrev 0
  :cpuid4 #xD
  :features (:lb :ao :ru)
  :stacked-regs 96
  :alat-entries 32)
