;;;; pp170.lisp - the peripheral processor of the Cyber 170 models 171 to 175 (the PPS).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; [C170HR] 4-65 to 4-76: the 6000 PP with the monitor exchange jumps
;;;; 261x and 262x, and bit 5 of d on the channel instructions (no hang).
;;;; Up to 24 channels (0-27 octal) [C170HR] 1-? *(unverified: the
;;;; count per model)*.

(in-package :isa.cdc12)

(defcdc12 pp170
  :doc "CDC Cyber 170 PP: monitor exchange jumps, channel instructions that do not hang"
  :line :pp :awidth 18 :wwidth 12 :banks 1 :pstep :binary :channels 24
  :features (:mxn :nohang))
