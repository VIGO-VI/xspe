;;;; cdc6600.lisp - the CDC 6600 central processor (and the 6400 and 6500: one instruction set).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; [C6000HR]; the program stop 00 stops the CP without an exit word
;;;; ([DTCYBER] cpu.c cpOp00, IsSeries6x00). No CMU. The exchange jump 013
;;;; with the monitor flag as the 170's *(unverified: a 6000 option)*.

(in-package :isa.cdc60)

(defcdc60 cdc6600
  :doc "CDC 6600 (6400, 6500) central processor"
  :series :s6000 :rawidth 18
  :features (:cejmej))
