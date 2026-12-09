;;;; cyber865.lisp - the Cyber 170-865 (and 875) central processor: the 800 series in 170 state.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; [C170HR] does not cover the 800 series; [C170-800HR] 60469290 rev H
;;;; (no text layer, not read) *(unverified)*. As [DTCYBER] init.c
;;;; featuresCyber865: 21-bit RA and FL, RX and WX, the microsecond clock
;;;; (016), no wrap of central memory, the 175's floating point, no CMU.

(in-package :isa.cdc60)

(defcdc60 cyber865
  :doc "CDC Cyber 170-865 central processor (170 state)"
  :series :s800 :rawidth 21
  :features (:cejmej :f175 :ecsword :clock :nowrap))
