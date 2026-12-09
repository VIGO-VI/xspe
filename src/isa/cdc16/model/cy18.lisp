;;;; cy18.lisp - the Cyber 18's processor in its 32K mode: the 1700's set and the enhanced instructions.
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :isa.cdc16)

(defcdc16 cy18
  :doc "Cyber 18 (the 1700 enhanced processor): R1-R4 and the enhanced set ([CY18HR]), the 32K mode"
  :mwords 32768
  :enhanced t)
