;;;; itanium2.lisp - the IA-64 model itanium2: the Itanium 2 processor (McKinley and Madison).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; CPUID[3] family 0x1F; model 0x00 the processor of up to 3 MB of L3
;;;; cache (McKinley), 0x01 up to 6 MB and 0x02 up to 9 MB (Madison)
;;;; [ITANIUM9300] 2.1.1: this model is Madison's 0x01, the CPU of HP's
;;;; zx6000 and rx2600 *(unverified: those machines also shipped with
;;;; McKinley)*. It implements brl (CPUID[4].lb) [ITANIUM] Vol. 1, 3.1.11.
;;;; The revision, the archrev and CPUID[4]'s other bits *(unverified)*.
;;;;
;;;; :unaligned-hardware as the 9300's (tukwila.lisp) *(unverified: no source
;;;; at hand says which unaligned accesses the Itanium 2 does)*.

(in-package :isa.ia64)

(defmodel itanium2 :family ia64 :isa ia64
  :doc "the Itanium 2 processor (Madison)"
  :cpuid-family #x1F :cpuid-model #x01 :cpuid-revision 5 :cpuid-archrev 0
  :cpuid4 #x1
  :features (:lb)
  :stacked-regs 96
  :alat-entries 32
  :unaligned-hardware (:load 8 :store 16))
