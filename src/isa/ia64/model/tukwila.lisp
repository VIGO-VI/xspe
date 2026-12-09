;;;; tukwila.lisp - the IA-64 model tukwila: the Itanium 9300 series (Tukwila).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; CPUID[3] family 0x20, model 0x02; "compared to the dual-core Itanium
;;;; processors, the 9300 series introduces no new instructions"
;;;; [ITANIUM9300] 2.1.1, 2.1.3: the application architecture of the
;;;; montecito model. The revision and the archrev *(unverified)*.
;;;;
;;;; :unaligned-hardware: with PSR.ac 0, a load that does not cross "the 0-7
;;;; or 8-15 byte boundary" and a store that does not cross "the 0-15 byte
;;;; boundary of a WB page" do not fault [ITANIUM9300] 4.16,
;;;; MISALIGNED_LOADS_RETIRED, MISALIGNED_STORES_RETIRED.

(in-package :isa.ia64)

(defmodel tukwila :family ia64 :isa ia64
  :doc "the Itanium 9300 series (Tukwila)"
  :cpuid-family #x20 :cpuid-model #x02 :cpuid-revision 4 :cpuid-archrev 0
  :cpuid4 #xD
  :features (:lb :ao :ru)
  :stacked-regs 96
  :alat-entries 32
  :unaligned-hardware (:load 8 :store 16))
