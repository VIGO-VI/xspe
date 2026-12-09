;;;; montecito.lisp - the IA-64 model montecito: the Itanium 9000 and 9100 series (Montecito, Montvale).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; CPUID[3] family 0x20, model 0x00 (9000) or 0x01 (9100) [ITANIUM9300]
;;;; 2.1.1: this model is the 9000's. Beyond the Itanium 2: the 16-byte
;;;; atomic accesses ld16, st16 and cmp8xchg16 (CPUID[4].ao) and the
;;;; resource utilization counter ar.ruc (CPUID[4].ru) [ITANIUM] Vol. 1,
;;;; 3.1.11, Table 3-8 *(unverified: that the 9000 series is the first to
;;;; set them)*. The revision and the archrev *(unverified)*.
;;;;
;;;; :unaligned-hardware as the 9300's (tukwila.lisp) *(unverified for the
;;;; 9000)*.

(in-package :isa.ia64)

(defmodel montecito :family ia64 :isa ia64
  :doc "the Itanium 9000 series (Montecito)"
  :cpuid-family #x20 :cpuid-model #x00 :cpuid-revision 7 :cpuid-archrev 0
  :cpuid4 #xD
  :features (:lb :ao :ru)
  :stacked-regs 96
  :alat-entries 32
  :unaligned-hardware (:load 8 :store 16))
