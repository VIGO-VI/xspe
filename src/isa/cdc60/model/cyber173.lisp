;;;; cyber173.lisp - the Cyber 173 central processor (171 to 174): the CMU, CEJ/MEJ.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; [C170HR]: the compare/move unit (464-467, models 172 to 174), the
;;;; exchange jumps, the program stop as an error exit.

(in-package :isa.cdc60)

(defcdc60 cyber173
  :doc "CDC Cyber 173 central processor"
  :series :s170 :rawidth 18
  :features (:cejmej :cmu))
