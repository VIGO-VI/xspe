;;;; cyber175.lisp - the Cyber 175 central processor: no CMU, the 175's floating point limits.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; [C170HR] (models 175, 176 where they differ); [DTCYBER] init.c
;;;; featuresCyber175 (Has175Float, no CMU).

(in-package :isa.cdc60)

(defcdc60 cyber175
  :doc "CDC Cyber 175 central processor"
  :series :s170 :rawidth 18
  :features (:cejmej :f175))
