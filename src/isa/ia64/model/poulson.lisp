;;;; poulson.lisp - the IA-64 model poulson: the Itanium 9500 and 9700 series (Poulson, Kittson).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Beyond the tukwila model: clz (CPUID[4].cz) and mpy4 and mpyshl4
;;;; (CPUID[4].x2) [ITANIUM] Vol. 1, 3.1.11, Table 3-8, Vol. 3, clz, mpy4,
;;;; mpyshl4, tf *(unverified: that the 9500 series is the first to set
;;;; them)*. CPUID[3] family 0x21, model 0x00, the revision and the archrev
;;;; *(unverified)*.
;;;;
;;;; :unaligned-hardware as the 9300's (tukwila.lisp) *(unverified for the
;;;; 9500)*.

(in-package :isa.ia64)

(defmodel poulson :family ia64 :isa ia64
  :doc "the Itanium 9500 series (Poulson)"
  :cpuid-family #x21 :cpuid-model #x00 :cpuid-revision 4 :cpuid-archrev 0
  :cpuid4 #x30000000D
  :features (:lb :ao :ru :cz :x2)
  :stacked-regs 96
  :alat-entries 32
  :unaligned-hardware (:load 8 :store 16))
